{ enableWindowsAlias ? false }:
{ lib, pkgs, ... }: lib.mkMerge [
  {
    environment.systemPackages = [ pkgs.kdePackages.kcalc ];
  }
  (lib.mkIf enableWindowsAlias {
    environment.systemPackages = [
      (pkgs.makeDesktopItem {
        # File name only: LibreOffice Calc already installs calc.desktop, and the
        # spreadsheet MIME defaults point to it.
        name = "kcalc-alias";
        desktopName = "calc";
        exec = "${pkgs.kdePackages.kcalc}/bin/kcalc";
        icon = "kcalc";
        categories = [ "Utility" "Calculator" ];
      })
    ];
  })
]
