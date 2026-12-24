# `oauthTokenFile` holds a token made by `claude setup-token` (one line) and is
# exported as CLAUDE_CODE_OAUTH_TOKEN to shells, the desktop session, and the
# systemd user services. It is read when those start and never copied to the Nix
# store. Users who cannot read the file simply do not get the variable, so keep
# it owned by the primary user with mode 0400.
#
# The variable takes precedence over the `/login` account. Such a token only allows
# model use, so `claude` in a terminal then has no Remote Control and no claude.ai
# connectors; run it with `env -u CLAUDE_CODE_OAUTH_TOKEN` to use the login.
{
  oauthTokenFile ? null,
}:
{
  lib,ㅈ
  pkgs,
  claude-code,
  username,
  ...
}:
let
  # Pinned: the status line command runs on every render, and "@latest" would
  # re-resolve against the npm registry and run whatever was published last.
  claudePowerlineVersion = "1.16.1";
  claude-powerline-wrapper = pkgs.writeShellScript "claude-powerline" ''
    export PATH="${pkgs.nodejs_22}/bin:$PATH"
    exec ${pkgs.nodejs_22}/bin/npx -y @owloops/claude-powerline@${claudePowerlineVersion} --style=powerline --theme=tokyo-night
  '';
in {
  assertions = [
    {
      assertion =
        oauthTokenFile == null || (lib.isString oauthTokenFile && lib.hasPrefix "/" oauthTokenFile);
      message = "programs.useClaudeCode: oauthTokenFile must be null or an absolute path given as a string.";
    }
  ];

  # Login shells and the desktop session, through /etc/set-environment.
  environment.extraInit = lib.mkIf (oauthTokenFile != null) ''
    if [ -r ${lib.escapeShellArg oauthTokenFile} ]; then
      export CLAUDE_CODE_OAUTH_TOKEN="$(${lib.getExe' pkgs.coreutils "cat"} ${lib.escapeShellArg oauthTokenFile})"
    fi
  '';

  # User services that start at boot, before any login shell or session.
  environment.etc."systemd/user-environment-generators/60-claude-code-token" =
    lib.mkIf (oauthTokenFile != null)
      {
        source = pkgs.writeShellScript "claude-code-token-environment" ''
          if [ -r ${lib.escapeShellArg oauthTokenFile} ]; then
            printf 'CLAUDE_CODE_OAUTH_TOKEN=%s\n' "$(< ${lib.escapeShellArg oauthTokenFile})"
          fi
        '';
      };

  nixpkgs.overlays = [ claude-code.overlays.default ];
  environment.systemPackages = [ pkgs.claude-code ];

  home-manager.users.${username} = {
    programs.claude-code = {
      enable = true;
      # Keep ~/.claude/settings.json a writable file that the declared settings
      # are merged into, so Claude Code can save its own user-scope settings.
      mutableSettings = true;
      settings = {
        statusLine = {
          type = "command";
          padding = 0;
          command = "${claude-powerline-wrapper}";
        };
      };
    };

    home.file.".claude/claude-powerline.json".source = ./claude-powerline.json;
  };
}
