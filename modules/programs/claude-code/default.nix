# `oauthTokenFile` holds a token made by `claude setup-token` (one line). The
# installed `claude` reads it on every start and sets CLAUDE_CODE_OAUTH_TOKEN for
# itself, so only Claude Code and the programs it runs have the token in their
# environment, not the whole session. It is never copied to the Nix store. For
# users who cannot read the file, `claude` simply starts without the variable, so
# keep it owned by the primary user with mode 0400.
#
# The variable takes precedence over the `/login` account. Such a token only allows
# model use, so `claude` in a terminal then has no Remote Control and no claude.ai
# connectors; run it as `CLAUDE_CODE_OAUTH_TOKEN= claude` to use the login.
{
  oauthTokenFile ? null,
}:
{
  lib,
  pkgs,
  claude-code,
  username,
  ...
}:
let
  # A value that is already set wins, also an empty one.
  setToken = ''
    if [ -z "''${CLAUDE_CODE_OAUTH_TOKEN+set}" ] && [ -r ${lib.escapeShellArg oauthTokenFile} ]; then
      export CLAUDE_CODE_OAUTH_TOKEN="$(< ${lib.escapeShellArg oauthTokenFile})"
    fi
  '';

  package =
    if oauthTokenFile == null then
      pkgs.claude-code
    else
      pkgs.symlinkJoin {
        inherit (pkgs.claude-code) pname version meta;
        paths = [ pkgs.claude-code ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram "$out/bin/claude" --run ${lib.escapeShellArg setToken}
        '';
      };

  # Fetched at build time: the status line command runs on every render, so it
  # should not go through npx, which is slower and may download the package.
  # It is a single bundled file without dependencies.
  claudePowerlineVersion = "1.16.1";
  claude-powerline = pkgs.fetchzip {
    url = "https://registry.npmjs.org/@owloops/claude-powerline/-/claude-powerline-${claudePowerlineVersion}.tgz";
    hash = "sha256-Gh0xuxPKAggGlQJwO+JrFsWM8nX+jXMQ6zu8qGzbDJY=";
  };
  claude-powerline-wrapper = pkgs.writeShellScript "claude-powerline" ''
    exec ${lib.getExe pkgs.nodejs_22} ${claude-powerline}/dist/index.js --style=powerline --theme=tokyo-night
  '';
in {
  assertions = [
    {
      assertion =
        oauthTokenFile == null || (lib.isString oauthTokenFile && lib.hasPrefix "/" oauthTokenFile);
      message = "programs.useClaudeCode: oauthTokenFile must be null or an absolute path given as a string.";
    }
  ];

  nixpkgs.overlays = [ claude-code.overlays.default ];
  environment.systemPackages = [ package ];

  home-manager.users.${username} = {
    programs.claude-code = {
      enable = true;
      inherit package;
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
