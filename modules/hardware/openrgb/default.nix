# OpenRGB: declarative RGB lighting for motherboards, DRAM, and other devices.
#
# `devices` is applied by the `openrgb-apply` system oneshot at boot, whenever
# the list changes during nixos-rebuild switch, and (with `reapplyOnResume`)
# after waking from sleep. No OpenRGB server keeps running: the oneshot starts
# OpenRGB, lets it detect the hardware, applies the entries, and exits.
#
# Each entry selects every device whose name contains `name` (case-insensitive,
# as printed by `openrgb --list-devices`), so one entry such as "ENE DRAM"
# covers all matching memory modules:
#
#   { name = "ENE DRAM"; mode = "off"; }
#   { name = "ROG STRIX"; mode = "static"; colors = [ "FF0000" ]; brightness = 50; }
#   { name = "ROG STRIX"; zone = 1; size = 30; mode = "direct"; colors = [ "00FF00" ]; }
#
# `mode` is a mode name from `openrgb --list-detailed` (for example "off",
# "static", "breathing", "rainbow", "direct"); modes are per device, not per
# zone. `colors` are RRGGBB hex strings: one per mode colour, or per LED in
# per-LED modes such as "direct" (the last colour fills the remaining LEDs).
# `zone` limits `colors` and `size` to one zone; `size` sets the LED count of a
# resizable zone such as an addressable header. Devices not listed are left
# untouched. An unknown device, mode, or zone fails the unit; a device that is
# slow to appear at boot is retried.
#
# `enableUserAccess` installs OpenRGB and its udev rules, so the logged-in user
# can run the GUI or CLI without root to explore devices and modes. Those rules
# grant that user access to every I2C/SMBus adapter. Settings made there are
# not persistent: the next run of `openrgb-apply` restores `devices`.
#
# DRAM controllers sit on the chipset SMBus, which needs `i2c-dev` (loaded
# here) and the chipset's SMBus driver (`i2c-piix4` on AMD, `i2c-i801` on
# Intel; the kernel loads it by itself on PCI match).
#
# The oneshot keeps OpenRGB's configuration and logs in /var/lib/openrgb. All
# of it is regenerated from `devices`, so nothing is persisted.
#
# `waitForHidDevices` lists USB HID controllers as "vvvv:pppp" (lowercase hex,
# as printed by `lsusb`). The oneshot then waits, for 15 s at most, until each
# of them has a hidraw node before it starts OpenRGB. Use it for a controller
# that the USB bus enumerates late; without it the first run fails and the unit
# is retried 10 s later.
{
  devices ? [ ],
  enableUserAccess ? true,
  reapplyOnResume ? true,
  package ? null,
  waitForHidDevices ? [ ],
}:
{
  lib,
  pkgs,
  ...
}:
let
  openrgbPackage = if package != null then package else pkgs.openrgb;

  knownKeys = [
    "name"
    "mode"
    "colors"
    "brightness"
    "speed"
    "zone"
    "size"
  ];

  isPercent = value: value == null || (lib.isInt value && value >= 0 && value <= 100);
  isIndex = value: value == null || (lib.isInt value && value >= 0);
  isHexColor = color: lib.isString color && builtins.match "[0-9A-Fa-f]{6}" color != null;

  # The CLI reads a name that starts with a digit as a device index, and
  # ignores one-character names.
  validName =
    name: lib.isString name && builtins.match "[^0-9+ \t-].+" name != null;

  validDevice =
    device:
    let
      mode = device.mode or null;
      colors = device.colors or [ ];
      zone = device.zone or null;
      size = device.size or null;
    in
    lib.isAttrs device
    && lib.all (key: lib.elem key knownKeys) (lib.attrNames device)
    && validName (device.name or null)
    && (mode == null || (lib.isString mode && mode != ""))
    && lib.isList colors
    && lib.all isHexColor colors
    && isPercent (device.brightness or null)
    && isPercent (device.speed or null)
    && isIndex zone
    && isIndex size
    # The CLI resizes one zone at a time and rejects an entry that sets
    # neither a mode nor a colour.
    && (size == null || zone != null)
    && (mode != null || colors != [ ]);

  validDevices = lib.isList devices && lib.all validDevice devices;

  optionalArg = flag: value: lib.optionals (value != null) [ flag (toString value) ];

  # The CLI wants --device first, then --zone before --size.
  deviceArgs =
    device:
    [ "--device" device.name ]
    ++ optionalArg "--zone" (device.zone or null)
    ++ optionalArg "--size" (device.size or null)
    ++ optionalArg "--mode" (device.mode or null)
    ++ lib.optionals ((device.colors or [ ]) != [ ]) [
      "--color"
      (lib.concatStringsSep "," device.colors)
    ]
    ++ optionalArg "--brightness" (device.brightness or null)
    ++ optionalArg "--speed" (device.speed or null);

  applyScript = pkgs.writeShellScript "openrgb-apply" ''
    set -uo pipefail

    # OpenRGB keeps its files in $XDG_CONFIG_HOME/OpenRGB. --config does not
    # replace this: OpenRGB sets up its default directory before it reads the
    # arguments, and without XDG_CONFIG_HOME and HOME that is the working
    # directory, which is / for a system unit.
    export XDG_CONFIG_HOME="$STATE_DIRECTORY"

    # --noautoconnect: talk to the hardware directly, even if the user has an
    # OpenRGB server running.
    output="$(${lib.getExe openrgbPackage} --noautoconnect \
      ${lib.escapeShellArgs (lib.concatMap deviceArgs devices)} 2>&1)"
    status=$?
    printf '%s\n' "$output"

    # The CLI exits with 0 on most mistakes (unknown device, mode, or zone) and
    # only prints an error, so check its output as well.
    if [ "$status" -ne 0 ] \
      || ${lib.getExe pkgs.gnugrep} -qE '^(Error:|Internal error:|Wrong number of colors)' <<< "$output"; then
      echo "openrgb-apply: OpenRGB did not apply every entry" >&2
      exit 1
    fi
  '';

  hasDevices = validDevices && devices != [ ];

  validUsbId = id: lib.isString id && builtins.match "[0-9a-f]{4}:[0-9a-f]{4}" id != null;
  validWaitList = lib.isList waitForHidDevices && lib.all validUsbId waitForHidDevices;

  # A USB HID device shows up in its hidraw node's uevent as
  # HID_ID=0003:0000VVVV:0000PPPP.
  hidIdLine =
    id:
    let
      parts = map lib.toUpper (lib.splitString ":" id);
    in
    "HID_ID=0003:0000${lib.elemAt parts 0}:0000${lib.elemAt parts 1}";

  waitScript = pkgs.writeShellScript "openrgb-wait-for-hid" ''
    # Give up after 15 s: OpenRGB then reports what is still missing, and the
    # unit's own retry takes over.
    for _ in $(${lib.getExe' pkgs.coreutils "seq"} 150); do
      missing=0
      for line in ${lib.escapeShellArgs (map hidIdLine waitForHidDevices)}; do
        ${lib.getExe pkgs.gnugrep} -qsF -- "$line" /sys/class/hidraw/*/device/uevent || missing=1
      done
      [ "$missing" -eq 0 ] && exit 0
      ${lib.getExe' pkgs.coreutils "sleep"} 0.1
    done
    exit 0
  '';
in
{
  assertions = [
    {
      assertion = validDevices;
      message = ''
        hardware.useOpenRgb: devices must be a list of attribute sets with
        `name` (a device name of at least two characters that does not start
        with a digit) and at least one of `mode` or `colors`. Optional keys:
        `colors` (RRGGBB hex strings), `brightness` and `speed` (0-100),
        `zone` (index), and `size` (LED count, requires `zone`).
      '';
    }
    {
      assertion = lib.isBool enableUserAccess && lib.isBool reapplyOnResume;
      message = "hardware.useOpenRgb: enableUserAccess and reapplyOnResume must be booleans.";
    }
    {
      assertion = validWaitList;
      message = ''
        hardware.useOpenRgb: waitForHidDevices must be a list of USB IDs of the
        form "vvvv:pppp" in lowercase hex, for example "0b05:19af".
      '';
    }
  ];

  boot.kernelModules = [ "i2c-dev" ];

  environment.systemPackages = lib.optionals enableUserAccess [ openrgbPackage ];
  services.udev.packages = lib.optionals enableUserAccess [ openrgbPackage ];

  # A changed ExecStart restarts this oneshot during nixos-rebuild switch.
  systemd.services.openrgb-apply = lib.mkIf hasDevices {
    description = "Apply the declarative OpenRGB lighting settings";
    wantedBy = [ "multi-user.target" ];
    after = [
      "systemd-modules-load.service"
      "systemd-udev-trigger.service"
    ];
    # USB and SMBus controllers may not have probed yet when udev-trigger
    # finishes, so retry a few times instead of staying failed until the next
    # boot. The interval has to cover six of the slowest attempts, or the limit
    # is never reached: 15 s of waiting, 30 s until the timeout, up to 60 s to
    # kill OpenRGB, and 10 s until the next one.
    startLimitIntervalSec = 600;
    startLimitBurst = 6;
    # OpenRGB is a Qt program; keep it from looking for a display.
    environment.QT_QPA_PLATFORM = "offscreen";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "openrgb";
      ExecStart = "${applyScript}";
      # A oneshot has no time limit by default, and multi-user.target waits for
      # this one. A run takes 4 s, or up to 10 s at boot. The limit applies to
      # ExecStartPre and ExecStart separately.
      TimeoutSec = 30;
      Restart = "on-failure";
      RestartSec = 10;
    }
    // lib.optionalAttrs (validWaitList && waitForHidDevices != [ ]) {
      ExecStartPre = "${waitScript}";
    };
  };

  # Controllers can fall back to their own default effect while the machine
  # sleeps, and a resume from hibernation never reruns boot-time units.
  powerManagement.resumeCommands = lib.mkIf (hasDevices && reapplyOnResume) ''
    ${lib.getExe' pkgs.systemd "systemctl"} restart --no-block openrgb-apply.service
  '';
}
