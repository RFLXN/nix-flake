{
  gateway,
  interface,
  ranges ? null,
}:
{ lib, pkgs, xivmitm-nix, ... }:
let
  # The routes go through a gateway on the interface's own subnet, so they
  # can only be added once the interface has an address. network-online.target
  # does not promise that: NetworkManager stops waiting for a carrier after
  # 6 s and reports startup as complete. Wait for the address here, for 30 s
  # at most, rather than fail; with no link at all the unit fails as before
  # and the module's NetworkManager dispatcher adds the routes later.
  waitForAddress = pkgs.writeShellScript "xivmitm-wait-for-address" ''
    for _ in $(${lib.getExe' pkgs.coreutils "seq"} 300); do
      if ${lib.getExe' pkgs.iproute2 "ip"} -4 -o addr show dev ${lib.escapeShellArg interface} scope global \
        | ${lib.getExe pkgs.gnugrep} -q inet; then
        exit 0
      fi
      ${lib.getExe' pkgs.coreutils "sleep"} 0.1
    done
    exit 0
  '';
in
{
  imports = [
    xivmitm-nix.nixosModules.client
  ];

  services.xivMitmLatencyMitigator.client =
    {
      enable = true;
      inherit gateway interface;
    }
    // lib.optionalAttrs (ranges != null) {
      inherit ranges;
    };

  systemd.services.xivmitm-latency-mitigator-client-routes.serviceConfig.ExecStartPre =
    "${waitForAddress}";
}
