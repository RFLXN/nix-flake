{ wallpapers, fps ? 60 }:
{ hyprLua, pkgs, lib, username, utils, ... }:
let
  unit = "linux-wallpaperengine.service";
  systemctl = lib.getExe' pkgs.systemd "systemctl";

  restart-wallpaper = pkgs.writeShellScriptBin "restart-wallpaper" ''
    exec ${systemctl} --user restart ${unit}
  '';
  restart-wallpaper-desktop = pkgs.makeDesktopItem {
    name = "restart-wallpaper";
    desktopName = "Restart Wallpaper";
    exec = "${restart-wallpaper}/bin/restart-wallpaper";
    icon = "preferences-desktop-wallpaper";
    terminal = false;
    type = "Application";
    categories = [ "Utility" ];
  };
in
{
  assertions = [
    {
      assertion = wallpapers != [];
      message = "hyprland.wallpaper.useLinuxWallpaperEngine: wallpapers must not be empty.";
    }
  ];

  home-manager.users.${username} = {
    home.packages = [ restart-wallpaper restart-wallpaper-desktop ];

    systemd.user.services.linux-wallpaperengine = {
      Unit = {
        Description = "Linux Wallpaper Engine";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        # A display that is switched on can appear several times in a few seconds.
        # Those restarts must not use up a start limit.
        StartLimitIntervalSec = 0;
      };
      Service = {
        # A silent wallpaper should not occupy a PipeWire sink.
        Environment = [ "SDL_AUDIODRIVER=dummy" "SDL_AUDIO_DRIVER=dummy" ];
        ExecStart = utils.escapeSystemdExecArgs (
          [ (lib.getExe pkgs.linux-wallpaperengine) "--fps" (toString fps) "--silent" ]
          ++ lib.concatMap (w: [ "--screen-root" w.screen "--bg" w.wallpaper ]) wallpapers
        );
        Restart = "on-failure";
        # Also the retry interval while none of the displays is connected.
        RestartSec = "5s";
        TimeoutStopSec = "5s";
        Slice = "background-graphical.slice";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    # The engine sets up its displays only when it starts, so one that is switched
    # off and on again stays without a wallpaper until the engine is restarted.
    # try-restart does nothing while the session is still starting, when Hyprland
    # reports every display for the first time.
    wayland.windowManager.hyprland.settings.on = [
      {
        _args = [
          "monitor.added"
          (hyprLua.lua ''
            function(monitor)
              for _, screen in ipairs(${hyprLua.toLua (map (w: w.screen) wallpapers)}) do
                if monitor.name == screen then
                  hl.exec_cmd("${systemctl} --user try-restart ${unit}")
                  return
                end
              end
            end
          '')
        ];
      }
    ];
  };
}
