{ isBtrfs ? false, isRootless ? false, containersAsService ? {}, persistPath ? null }:
{ lib, username, defaultPersistPath, ... }:
let
  path = if persistPath != null then persistPath else defaultPersistPath;
in
{
  assertions = [
    {
      assertion = !(isRootless && containersAsService != {});
      message = "useDocker: containersAsService runs its containers through the system daemon, which isRootless = true does not start.";
    }
  ];

  users.users.${username}.extraGroups = lib.mkIf (!isRootless) [ "docker" ];

  # isRootless replaces the system daemon instead of running beside it: the
  # user's daemon keeps its state under ~/.local/share/docker and uses neither
  # the system service nor /var/lib/docker.
  virtualisation.docker = {
    enable = !isRootless;
    enableOnBoot = true;
    storageDriver = lib.mkIf (isBtrfs && !isRootless) "btrfs";
    rootless = lib.mkIf isRootless {
      enable = true;
      setSocketVariable = true;
    };
  };

  # NixOS loads these for the system daemon only, and a rootless daemon cannot
  # load kernel modules itself.
  boot.kernelModules = lib.mkIf isRootless [
    "bridge"
    "veth"
    "br_netfilter"
    "xt_nat"
  ];

  virtualisation.oci-containers = lib.mkIf (containersAsService != {}) {
    backend = "docker";
    containers = containersAsService;
  };

  environment.persistence.${path}.directories = lib.mkIf (!isRootless) [ "/var/lib/docker" ];
}
