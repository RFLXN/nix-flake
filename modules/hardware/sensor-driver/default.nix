# Loads the driver of the mainboard's monitoring chip (Super I/O), which reports fan
# speeds, voltages and board temperatures in /sys/class/hwmon. The kernel does not load
# these drivers by itself. `sensors-detect` names the one a board needs, for example
# "nct6775" (Nuvoton) or "it87" (ITE).
{ driver }:
{ lib, ... }: {
  assertions = [
    {
      assertion = lib.isString driver && builtins.match "[A-Za-z0-9_-]+" driver != null;
      message = ''hardware.useSensorDriver: driver must be the name of a kernel module, for example "nct6775".'';
    }
  ];

  boot.kernelModules = [ driver ];
}
