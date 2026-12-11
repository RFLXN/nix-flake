{ modifier ? "alt" }:
{ config, hyprLua, lib, pkgs, username, ... }:
let
  # Started through uwsm so that it gets a scope of its own instead of living
  # in the compositor's unit.
  uwsm = lib.getExe config.programs.uwsm.package;
in
{
  home-manager.users.${username} = {
    wayland.windowManager.hyprland.settings.on = [
      (hyprLua.onStart [ "${uwsm} app -s b -- hyprshell run" ])
    ];

    services.hyprshell = {
      enable = true;
      package = pkgs.hyprshell;
      systemd.enable = false;
      style = builtins.readFile ./styles.css;
      settings = {
        version = 3;
        windows = {
          scale = 3.5;
          items_per_row = 10;
          overview = null;
          switch = {
            inherit modifier;
            filter_by = [];
            switch_workspaces = false;
          };
        };
      };
    };
  };
}
