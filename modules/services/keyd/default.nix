{ settings ? {} }:
{ ... }: {
  services.keyd = {
    enable = true;
    keyboards = settings;
  };

  # libinput pauses a built-in touchpad only while a built-in keyboard is typing, and
  # keyd re-emits every key from a virtual device that libinput does not know.
  environment.etc."libinput/local-overrides.quirks".text = ''
    [keyd virtual keyboard]
    MatchUdevType=keyboard
    MatchName=keyd virtual keyboard
    AttrKeyboardIntegration=internal
  '';
}
