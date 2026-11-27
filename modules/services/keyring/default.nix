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
# Keyrings live in ~/.local/share/keyrings under the persisted /home, so no
# extra impermanence entries are needed.
{
  unlockPamServices ? [ ],
  enableSeahorse ? false,
  enableSshAgent ? true,
}:
{ lib, ... }:
{
  assertions = [
    {
      assertion = lib.isList unlockPamServices && lib.all lib.isString unlockPamServices;
      message = "useKeyring: unlockPamServices must be a list of PAM service names.";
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
}
