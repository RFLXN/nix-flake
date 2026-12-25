# Put every USB device into USB suspend before the machine powers off, the way
# Windows does at shutdown.
#
# Linux only halts the xHCI controllers at shutdown and never tells the
# devices, so they stay in their working state for as long as the board keeps
# 5 V standby power on the ports: keyboard and mouse LEDs stay lit and a USB
# DAC never notices that the computer is off. A device that is already
# suspended when the controller halts stays suspended through S5, so this
# runtime-suspends each device (autosuspend with no delay) late in shutdown.
# VBUS stays on, so devices still charge from the ports.
#
# It runs as the ExecStop of a oneshot ordered before user.slice and
# systemd-user-sessions.service: units stop in reverse order, so by then every
# user session, the compositor, and PipeWire are gone and nothing holds the
# devices open. It only acts when poweroff.target or halt.target is queued; a
# reboot leaves the devices alone.
#
# Devices with a disk stay awake. The SCSI layer holds them active by default,
# and overriding that here could suspend a disk that is still being unmounted.
#
# `exclude` lists "vendor:product" IDs (as shown by `lsusb`) to keep awake.
# `timeout` is how many seconds to wait for the devices to report suspended;
# devices still awake by then are logged and left as they are.
{
  exclude ? [ ],
  timeout ? 5,
}:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  isUsbId = id: lib.isString id && builtins.match "[0-9a-f]{4}:[0-9a-f]{4}" id != null;

  systemctl = lib.getExe' config.systemd.package "systemctl";

  stopScript = pkgs.writeShellScript "suspend-usb-on-shutdown" ''
    set -u

    if ! ${systemctl} list-jobs --no-legend \
      | ${lib.getExe pkgs.gnugrep} -qE '^ *[0-9]+ +(poweroff|halt)\.target +start'; then
      exit 0
    fi

    excluded=${lib.escapeShellArg " ${lib.concatStringsSep " " exclude} "}
    devices=()

    for dev in /sys/bus/usb/devices/*; do
      name=''${dev##*/}
      # Interfaces (e.g. 1-2:1.0) are suspended together with their device.
      case "$name" in *:*) continue ;; esac
      [ -w "$dev/power/control" ] || continue

      id="$(< "$dev/idVendor"):$(< "$dev/idProduct")"
      if [[ $excluded == *" $id "* ]]; then
        echo "Leaving $name ($id) awake"
        continue
      fi

      echo 0 > "$dev/power/autosuspend_delay_ms"
      echo auto > "$dev/power/control"

      # Waiting for these could only run into the timeout: a hub follows once
      # everything below it is suspended, and a disk keeps its device awake.
      [ "$(< "$dev/bDeviceClass")" = 09 ] && continue
      disks=("$dev"/*:*/host*/target*)
      if [ -e "''${disks[0]}" ]; then
        echo "Leaving $name ($id) awake: it has a disk"
        continue
      fi

      devices+=("$dev")
    done

    deadline=$((SECONDS + ${toString timeout}))
    while :; do
      awake=()
      for dev in "''${devices[@]}"; do
        [ "$(< "$dev/power/runtime_status")" = suspended ] || awake+=("''${dev##*/}")
      done

      if [ "''${#awake[@]}" -eq 0 ]; then
        echo "Suspended ''${#devices[@]} USB devices"
        exit 0
      fi
      if [ "$SECONDS" -ge "$deadline" ]; then
        break
      fi
      sleep 0.2
    done

    echo "Still awake after ${toString timeout}s: ''${awake[*]}" >&2
  '';
in
{
  assertions = [
    {
      assertion = lib.isList exclude && lib.all isUsbId exclude;
      message = ''system.useSuspendUsbOnShutdown: exclude must be a list of lowercase "vendor:product" IDs such as "046d:c52b".'';
    }
    {
      assertion = lib.isInt timeout && timeout > 0;
      message = "system.useSuspendUsbOnShutdown: timeout must be a positive number of seconds.";
    }
  ];

  systemd.services.suspend-usb-on-shutdown = {
    description = "Suspend USB devices before powering off";
    wantedBy = [ "multi-user.target" ];
    # Units stop in reverse start order. user.slice holds every user manager
    # (PipeWire) and session scope (the compositor); display managers come
    # after systemd-user-sessions. user.slice is ordered before basic.target,
    # so the default dependencies (After=basic.target) would form a cycle.
    unitConfig.DefaultDependencies = false;
    conflicts = [ "shutdown.target" ];
    # Stopping journal-flush makes journald leave /var/log, so stop before it:
    # otherwise the result logged below never reaches the persistent journal.
    after = [ "systemd-journal-flush.service" ];
    before = [
      "shutdown.target"
      "user.slice"
      "systemd-user-sessions.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = lib.getExe' pkgs.coreutils "true";
      ExecStop = "${stopScript}";
      TimeoutStopSec = timeout + 10;
    };
  };
}
