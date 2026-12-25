{
  devices,
  folders,
  webHost ? "127.0.0.1",
  webPort ? 8384
}:
{ username, ... }: {
  home-manager.users.${username}.services.syncthing = {
    enable = true;
    guiAddress = "${webHost}:${toString webPort}";

    settings = {
      inherit devices folders;

      # No port mappings on the router (UPnP, NAT-PMP). Away from the LAN, devices
      # connect over Tailscale, whose IPv6 address Syncthing announces, or a relay.
      # Home Manager resets every option not listed here to its default, so the
      # answer to the usage report question (no) has to be repeated.
      options = {
        natEnabled = false;
        urAccepted = -1;
      };
    };
  };
}
