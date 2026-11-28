# Claude Desktop for Linux, repackaged by aaddrick/claude-desktop-debian
# from Anthropic's official .deb.
#
# `withFhs` installs the FHS-wrapped variant (upstream's default package),
# which provides node, uv, docker, and similar tools so MCP servers can run.
# `autostart` starts it in every XDG desktop session (via /etc/xdg/autostart),
# for machines where it must be running without anyone opening it.
# App state lives in ~/.config/Claude under the persisted /home.
{
  withFhs ? true,
  enableWayland ? false,
  autostart ? false,
}:
{ lib, pkgs, claude-desktop, ... }:
let
  package = if withFhs then pkgs.claude-desktop-fhs else pkgs.claude-desktop;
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

  # Opt-in native Wayland, read by the upstream launcher.
  environment.sessionVariables = lib.mkIf enableWayland {
    CLAUDE_USE_WAYLAND = "1";
  };
}
