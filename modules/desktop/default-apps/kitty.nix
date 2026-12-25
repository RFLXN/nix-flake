{  }:
{ pkgs, username, ... }:
let
  inherit (import ./utils.nix) mkMimeDefaults mkMimeApps;
  kittyMimeTypes = [
    "application/x-sh"
    "application/x-shellscript"
    "text/x-shellscript"
  ];

  # Browsers and file managers hand downloaded scripts to this entry as well, so
  # opening one must not be enough to run it.
  confirmAndRun = pkgs.writeShellScript "confirm-and-run-shellscript" ''
    printf 'Run this script?\n\n  %q\n\n[y/N] ' "$1"
    read -r answer
    if [[ $answer == [yY] ]]; then
      exec sh "$1"
    fi
  '';
in {
  home-manager.users.${username} = {
    xdg.desktopEntries.kitty-shellscript = {
      name = "Kitty (Shell Script)";
      exec = "kitty ${confirmAndRun} %f";
      type = "Application";
      terminal = false;
      noDisplay = true;
      mimeType = kittyMimeTypes;
    };

    xdg.mimeApps = mkMimeApps (mkMimeDefaults "kitty-shellscript.desktop" kittyMimeTypes);
  };
}
