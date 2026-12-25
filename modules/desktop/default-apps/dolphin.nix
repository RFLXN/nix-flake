{  }:
{ username, ... }:
let
  inherit (import ./utils.nix) mkMimeDefaults mkMimeApps;
in {
  home-manager.users.${username}.xdg.mimeApps =
    mkMimeApps (mkMimeDefaults "org.kde.dolphin.desktop" [ "inode/directory" ]);
}
