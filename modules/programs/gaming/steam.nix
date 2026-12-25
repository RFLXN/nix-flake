{ enableGamescope ? false, enableProtontricks ? false }:
{ pkgs, lib, ... }:
{
  programs.gamescope = {
    enable = enableGamescope;
    package = pkgs.gamescope;
    # Must stay off: Steam's container sets no_new_privs, where the setcap
    # wrapper exits with an error, and it comes first in PATH there. gamescope
    # runs at normal priority instead. Do not renice it from outside either:
    # the game inherits the priority and competes with the desktop.
    capSysNice = false;
  };

  programs.steam = {
    enable = true;
    # Steam launch options execute inside Steam's FHS environment.
    # Include gamescope there so `gamescope -- %command%` resolves.
    extraPackages = lib.optionals enableGamescope [ pkgs.gamescope ];
    package = pkgs.steam.override {
      extraPkgs = pkgs: with pkgs; [
        libxcursor
        libxi
        libxinerama
        libxscrnsaver
        libpng
        libpulseaudio
        libvorbis
        stdenv.cc.cc.lib
        libkrb5
        keyutils
      ];
    };
    protontricks = lib.mkIf enableProtontricks {
      enable = true;
      package = pkgs.protontricks;
    };
  };
}
