{ }:
{ pkgs, ... }:
let
  libreofficeQt = pkgs.symlinkJoin {
    name = "libreoffice-qt-interface";
    paths = [ pkgs.libreoffice-qt ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      # Outside Plasma, LibreOffice picks its GTK interface unless told otherwise.
      # The Qt interface follows the global Qt theme (qt6ct, Kvantum).
      wrapProgram $out/bin/libreoffice \
        --set SAL_USE_VCLPLUGIN qt6
    '';
  };
in
{
  environment.systemPackages = [ libreofficeQt ];
}
