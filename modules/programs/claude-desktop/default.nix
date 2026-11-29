# Claude Desktop for Linux, repackaged by aaddrick/claude-desktop-debian
# from Anthropic's official .deb.
#
# `withFhs` installs the FHS-wrapped variant (upstream's default package),
# which provides node, uv, docker, and similar tools so MCP servers can run.
# `autostart` starts it in every XDG desktop session (via /etc/xdg/autostart),
# for machines where it must be running without anyone opening it.
# `passwordStore` names the Chromium password store (`--password-store`) that
# keeps the sign-in tokens encrypted. Chromium only picks a keyring by itself
# on desktops it knows (GNOME, KDE, Xfce, ...); anywhere else, such as
# Hyprland, it falls back to `basic_text`, where the app refuses to save its
# tokens and asks to sign in again about once a day. Set it to
# "gnome-libsecret" on such a desktop, together with `services.useKeyring`.
# App state lives in ~/.config/Claude under the persisted /home.
{
  withFhs ? true,
  enableWayland ? false,
  autostart ? false,
  passwordStore ? null,
}:
{ lib, pkgs, claude-desktop, ... }:
let
  package = if withFhs then pkgs.claude-desktop-fhs else pkgs.claude-desktop;
  passwordStores = [ "basic" "gnome-libsecret" "kwallet" "kwallet5" "kwallet6" ];
in
{
  assertions = [
    {
      assertion = lib.isBool withFhs;
      message = "programs.useClaudeDesktop: withFhs must be a boolean.";
    }
    {
      assertion = lib.isBool enableWayland;
      message = "programs.useClaudeDesktop: enableWayland must be a boolean.";
    }
    {
      assertion = lib.isBool autostart;
      message = "programs.useClaudeDesktop: autostart must be a boolean.";
    }
    {
      assertion = passwordStore == null || lib.elem passwordStore passwordStores;
      message = "programs.useClaudeDesktop: passwordStore must be null or one of ${lib.concatStringsSep ", " passwordStores}.";
    }
  ];

  nixpkgs.overlays = [ claude-desktop.overlays.default ];

  environment.systemPackages = [ package ];

  environment.etc."xdg/autostart/claude-desktop.desktop" = lib.mkIf autostart {
    text = ''
      [Desktop Entry]
      Type=Application
      Name=Claude
      Exec=${lib.getExe package}
      Icon=claude-desktop
      X-GNOME-Autostart-enabled=true
    '';
  };

  environment.sessionVariables = lib.mkMerge [
    # Opt-in native Wayland, read by the upstream launcher.
    (lib.mkIf enableWayland {
      CLAUDE_USE_WAYLAND = "1";
    })
    # The upstream launcher turns this into `--password-store=<value>`.
    (lib.mkIf (passwordStore != null) {
      CLAUDE_PASSWORD_STORE = passwordStore;
    })
  ];
}
