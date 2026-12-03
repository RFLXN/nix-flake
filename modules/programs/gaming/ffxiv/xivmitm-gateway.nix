{
  listenPort ? 10514,
  incomingInterface ? null,
  outgoingInterface ? incomingInterface,
  clientCidr ? null,
  portRange ? "1024:65535",
  ranges ? null,
  manageDocker ? false,
  runContainer ? false,
  ffxivDx11Exe ? null,
  dataDir ? null,
  listenAddress ? null,
  measurePing ? null,
  webStatistics ? null,
  extraMitmArgs ? null,
}:
{ lib, xivmitm-nix, ... }:
{
  imports = [
    xivmitm-nix.nixosModules.server
  ];

  services.xivMitmLatencyMitigator.server =
    {
      enable = true;
      inherit
        listenPort
        incomingInterface
        outgoingInterface
        clientCidr
        portRange
        manageDocker
        runContainer
        ;
    }
    # null leaves the upstream module's own default in place.
    // lib.filterAttrs (_: value: value != null) {
      inherit
        ranges
        ffxivDx11Exe
        dataDir
        listenAddress
        measurePing
        webStatistics
        extraMitmArgs
        ;
    };
}
