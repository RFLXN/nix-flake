{ }:
{ pkgs, ... }: {
  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.addons = with pkgs; [
      fcitx5-gtk
      fcitx5-hangul
      fcitx5-mozc
    ];
  };

  # For clients that do not take their input method from the compositor: SDL,
  # Qt, and XIM. Session variables also reach sessions that never run a login
  # shell.
  environment.sessionVariables = {
    SDL_IM_MODULE = "fcitx";
    QT_IM_MODULE = "fcitx";
  };

  environment.variables.XMODIFIERS = "@im=fcitx";
}
