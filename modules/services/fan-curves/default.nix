# Fan curves for mainboards with a Nuvoton chip of the `nct6775` driver.
#
# The `fan-curves` oneshot writes them to the chip, which then controls the fans by
# itself, also when the system hangs. The BIOS puts its own curves back at every boot,
# and they apply until the oneshot runs. Fans that are not listed keep them.
#
#   tempSource = "SMBUSMASTER 0";
#   curves.pwm2 = [ { temp = 55; speed = 30; } { temp = 85; speed = 100; } ];
#
# `tempSource` is the temperature all listed fans follow, by its label in `sensors`.
# `temp` is in °C and `speed` in percent. The speed rises evenly between two points and
# stays at the first one below it. The last point also is the critical temperature of
# the chip, so it has to be 100%. Which `pwm` belongs to which header differs by board.
{ tempSource, curves }:
{ config, lib, pkgs, ... }:
let
  isBetween = min: max: value: lib.isInt value && value >= min && value <= max;

  validPoint =
    point:
    lib.isAttrs point
    && lib.attrNames point == [ "speed" "temp" ]
    && isBetween 0 100 point.temp
    && isBetween 0 100 point.speed;

  validCurve =
    points:
    lib.isList points
    && isBetween 2 4 (lib.length points)
    && lib.all validPoint points
    && lib.all (pair: pair.fst.temp < pair.snd.temp && pair.fst.speed <= pair.snd.speed) (
      lib.zipLists points (lib.tail points)
    )
    && (lib.last points).speed == 100;

  # The chip counts in thousandths of a degree and in 255ths of the full speed.
  pointArg = point: "${toString (point.temp * 1000)}:${toString ((point.speed * 255 + 50) / 100)}";
in
{
  assertions = [
    {
      assertion = lib.elem "nct6775" config.boot.kernelModules;
      message = ''services.useFanCurves requires hardware.useSensorDriver { driver = "nct6775"; }.'';
    }
    {
      assertion = lib.isString tempSource && tempSource != "";
      message = "services.useFanCurves: tempSource must be the label of a temperature.";
    }
    {
      assertion =
        lib.isAttrs curves
        && curves != { }
        && lib.all (name: builtins.match "pwm[1-7]" name != null) (lib.attrNames curves)
        && lib.all validCurve (lib.attrValues curves);
      message = ''
        services.useFanCurves: curves must map "pwm1" to "pwm7" to two to four points of
        the form { temp = 55; speed = 30; }, both integers from 0 to 100. `temp` has to
        rise, `speed` must not fall, and the last point has to be 100%.
      '';
    }
  ];

  systemd.services.fan-curves = {
    description = "Set the fan curves of the mainboard";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      cd /sys/devices/platform/nct6775.*/hwmon/hwmon*

      # A fan selects its temperature by number: 7 for temp7.
      source=$(grep -lxF -e ${lib.escapeShellArg tempSource} temp*_label | tr -dc 0-9)

      set_curve() {
        pwm=$1
        shift
        echo "$source" > "$pwm"_temp_sel
        n=1
        while [ -e "$pwm"_auto_point"$n"_temp ]; do
          echo "''${1%:*}" > "$pwm"_auto_point"$n"_temp
          echo "''${1#*:}" > "$pwm"_auto_point"$n"_pwm
          # The last point fills the rest, up to the critical temperature.
          if [ $# -gt 1 ]; then shift; fi
          n=$((n + 1))
        done
        # Mode 5 makes the chip follow the curve.
        echo 5 > "$pwm"_enable
      }

    ''
    + lib.concatStrings (
      lib.mapAttrsToList (pwm: points: ''
        set_curve ${pwm} ${lib.concatMapStringsSep " " pointArg points}
      '') curves
    );
  };

  # The chip can lose the curves while the machine sleeps.
  powerManagement.resumeCommands = ''
    ${lib.getExe' pkgs.systemd "systemctl"} restart --no-block fan-curves.service
  '';
}
