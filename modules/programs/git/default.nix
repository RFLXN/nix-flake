{ name, email }:
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # gh asks the keyring for a token before it reads its own config file. While
  # the login keyring is still locked, as it is between an autologin and the
  # first unlock of the lock screen, that opens a password window. T3 Code runs
  # gh right after boot, so the window came up on every start.
  #
  # Reading `Locked` never prompts. Unless the answer is an open keyring, gh gets
  # a bus address that leads nowhere: it then goes straight to its config file,
  # and reports that nobody is signed in when the token is only in the keyring.
  # A `gh auth login` in that state would save the token in plain text.
  ghLauncher = pkgs.writeShellScript "gh" ''
    locked="$(${lib.getExe' pkgs.systemd "busctl"} --user --timeout=2 get-property \
      org.freedesktop.secrets /org/freedesktop/secrets/collection/login \
      org.freedesktop.Secret.Collection Locked 2> /dev/null)"
    if [ "$locked" != "b false" ]; then
      export DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null
    fi
    exec ${lib.getExe pkgs.gh} "$@"
  '';

  ghWithoutPrompt = pkgs.symlinkJoin {
    name = "gh-without-keyring-prompt-${pkgs.gh.version}";
    paths = [ pkgs.gh ];
    postBuild = ''
      ln -sf ${ghLauncher} "$out/bin/gh"
    '';
    inherit (pkgs.gh) meta;
  };
in
{
  home-manager.users.${username} = {
    programs.git = {
      enable = true;
      lfs.enable = true;

      ignores = [
        ".idea"
        ".DS_Store"
      ];

      settings = {
        user = {
          inherit name email;
        };

        init.defaultBranch = "main";
      };
    };

    programs.gh = {
      enable = true;
      # `services.useT3Code` takes its gh from here as well.
      package = if config.services.gnome.gnome-keyring.enable then ghWithoutPrompt else pkgs.gh;
      gitCredentialHelper.enable = true;
    };
  };
}
