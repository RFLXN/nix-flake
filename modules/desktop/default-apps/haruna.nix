{  }:
{ username, ... }:
let
  inherit (import ./utils.nix) mkMimeDefaults mkMimeApps;
  harunaMimeTypes = [
    "audio/aac"
    "audio/ac3"
    "audio/flac"
    "audio/matroska"
    "audio/mp4"
    "audio/mpeg"
    "audio/ogg"
    "audio/vnd.wave"
    "audio/webm"
    "audio/x-matroska"
    "audio/x-mpegurl"
    "video/matroska"
    "video/mp2t"
    "video/mp4"
    "video/mpeg"
    "video/ogg"
    "video/quicktime"
    "video/vnd.avi"
    "video/webm"
    "video/x-matroska"
    "video/x-ms-wmv"
  ];
in {
  home-manager.users.${username}.xdg.mimeApps = mkMimeApps (mkMimeDefaults "org.kde.haruna.desktop" harunaMimeTypes);
}
