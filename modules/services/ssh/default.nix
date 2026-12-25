{ persistPath ? null, allowPasswordLogin ? false }:
{ config, lib, defaultPersistPath, ... }:
let
  path = if persistPath != null then persistPath else defaultPersistPath;
in
{
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = allowPasswordLogin;
      # Keyboard-interactive goes through PAM and would still accept passwords.
      KbdInteractiveAuthentication = allowPasswordLogin;
      PermitRootLogin = "no";
    };
  };

  # Every key that sshd uses, so that a type nixpkgs adds later is not
  # generated anew on each boot.
  environment.persistence.${path}.files = lib.concatMap
    (key: [ key.path "${key.path}.pub" ])
    config.services.openssh.hostKeys;
}
