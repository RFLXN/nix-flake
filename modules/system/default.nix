{
  boot = import ./boot;
  nix = import ./nix;
  useCjkFonts = import ./fonts;
  useFcitx5 = import ./ime;
  useFirewall = import ./firewall;
  useImpermanence = import ./impermanence;
  useMe = import ./me;
  useNetworkManager = import ./network-manager;
  useSuspendUsbOnShutdown = import ./suspend-usb-on-shutdown;
  useZram = import ./zram;
  useNtSync = import ./ntsync;
}
