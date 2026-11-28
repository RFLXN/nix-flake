# GNOME Keyring: the Secret Service (org.freedesktop.secrets) that browsers,
# Electron apps, git credential helpers, and IDEs use to store passwords.
#
# The NixOS module already unlocks the keyring from the `login` PAM service.
# List every other PAM service that authenticates the user with their password
# in `unlockPamServices`, so the login keyring is opened by that password:
# a display manager session (starts the daemon), a lock screen (unlocks the
# running daemon), or sshd. A session that starts without a password, such as
# an autologin, leaves the keyring locked until one of those services sees it.
#
# `unencryptedLoginKeyring` is for unattended autologin sessions instead: when
# no login keyring exists yet, it creates one without a password, so it is
# always unlocked. Its secrets are then stored in plain text, protected only by
# file permissions. An existing login keyring is never touched.
#
# Keyrings live in ~/.local/share/keyrings under the persisted /home, so no
# extra impermanence entries are needed.
{
  unlockPamServices ? [ ],
  enableSeahorse ? false,
  enableSshAgent ? true,
  unencryptedLoginKeyring ? false,
}:
{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  # gnome-keyring's plain-text keyring format, with no items yet.
  loginKeyringFile = pkgs.writeText "login.keyring" ''
    [keyring]
    display-name=Login
    ctime=0
    mtime=0
    lock-on-idle=false
    lock-after=false
  '';
  # Names the keyring that new secrets go to.
  defaultKeyringFile = pkgs.writeText "default" "login";
in
{
  assertions = [
    {
      assertion = lib.isList unlockPamServices && lib.all lib.isString unlockPamServices;
      message = "useKeyring: unlockPamServices must be a list of PAM service names.";
    }
    {
      assertion = lib.isBool unencryptedLoginKeyring;
      message = "useKeyring: unencryptedLoginKeyring must be a boolean.";
    }
  ];

  services.gnome.gnome-keyring.enable = true;

  # The GCR SSH agent comes with gnome-keyring by default and exports
  # SSH_AUTH_SOCK to the user's systemd environment.
  services.gnome.gcr-ssh-agent.enable = enableSshAgent;

  programs.seahorse.enable = enableSeahorse;

  security.pam.services = lib.genAttrs unlockPamServices (_: {
    enableGnomeKeyring = true;
  });

  home-manager.users.${username} = lib.mkIf unencryptedLoginKeyring {
    home.activation.createUnencryptedLoginKeyring =
      config.home-manager.users.${username}.lib.dag.entryAfter [ "writeBoundary" ] ''
        keyrings="${config.home-manager.users.${username}.xdg.dataHome}/keyrings"
        if [ ! -e "$keyrings/login.keyring" ]; then
          run mkdir -p "$keyrings"
          run chmod 700 "$keyrings"
          run install -m 600 ${loginKeyringFile} "$keyrings/login.keyring"
          # Store new secrets in it rather than prompting for a new keyring.
          if [ ! -e "$keyrings/default" ]; then
            run install -m 600 ${defaultKeyringFile} "$keyrings/default"
          fi
        fi
      '';
  };
}
