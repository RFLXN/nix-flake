{
  enableRegreet ? false,
  regreetCompositor ? "hyprland",
  regreetPrimaryMonitor ? null,
  enableAutoLogin ? false,
  autoLoginSession ? "uwsm-hyprland",
  enableSilentSession ? enableAutoLogin,
  waitForBootJobs ? true,
}:
{ pkgs, lib, username, ... }:
let
  regreetPkg = pkgs.regreet;
  toLua = lib.generators.toLua { };
  clearTerminal = lib.optionalString enableSilentSession ''
    printf '\033[2J\033[3J\033[H'
  '';
  journalRedirect = lib.optionalString enableSilentSession ''
    exec > >(${lib.getExe' pkgs.systemd "systemd-cat"} --identifier=greetd-session --priority=info)
    exec 2> >(${lib.getExe' pkgs.systemd "systemd-cat"} --identifier=greetd-session --priority=warning)
  '';
  sessionCommand = name: command: pkgs.writeShellScript name ''
    ${clearTerminal}
    ${journalRedirect}
    ${command}
  '';
  hyprlandSessionCommand = sessionCommand "greetd-hyprland-session" ''
    if [ -x /run/current-system/sw/bin/start-hyprland ]; then
      exec /run/current-system/sw/bin/start-hyprland
    else
      exec /run/current-system/sw/bin/Hyprland
    fi
  '';
  # uwsm holds the compositor back until the system has reached
  # graphical.target (for 60 s at most); `-g -1` turns that wait off.
  uwsmStartFlags = lib.concatStringsSep " " (
    lib.optionals (!waitForBootJobs) [ "-g" "-1" ] ++ [ "-F" ]
  );
  # Hyprland itself, not start-hyprland: that watchdog answers a crash with a
  # new Hyprland in safe mode inside the same uwsm session, without the user's
  # config and with the session's services still tied to the dead one. Without
  # it a crash ends the session, and greetd starts a fresh one.
  uwsmHyprlandSessionCommand = sessionCommand "greetd-uwsm-hyprland-session" ''
    exec ${lib.getExe pkgs.uwsm} start ${uwsmStartFlags} -- /run/current-system/sw/bin/Hyprland
  '';
  resolvedAutoLoginCommand = {
    "uwsm-hyprland" = uwsmHyprlandSessionCommand;
    "hyprland" = hyprlandSessionCommand;
  }.${autoLoginSession} or autoLoginSession;

  regreetSessionCommand =
    if regreetCompositor == "hyprland" then "Hyprland -c /etc/greetd/hyprland.lua"
    else if regreetCompositor == "cage" then "${lib.getExe pkgs.cage} -s -- ${lib.getExe regreetPkg}"
    else regreetCompositor;

  autoLoginSessionConfig = {
    command = resolvedAutoLoginCommand;
    user = username;
  };

  regreetExitCommand = "${lib.getExe regreetPkg}; hyprctl dispatch 'hl.dsp.exit()'";
  greeterHyprlandConfig = ''
    ${lib.optionalString (regreetPrimaryMonitor != null) ''
      hl.monitor(${toLua {
        output = regreetPrimaryMonitor.name;
        mode = regreetPrimaryMonitor.res;
        position = "0x0";
        scale = 1;
      }})
      hl.monitor(${toLua {
        output = "";
        disabled = true;
      }})
    ''}

    hl.config({
      misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
      },
    })

    hl.on("hyprland.start", function()
      hl.exec_cmd(${toLua regreetExitCommand})
    end)
  '';
in {
  assertions = [
    {
      assertion = enableRegreet || enableAutoLogin;
      message = "useGreetd requires enableRegreet=true or enableAutoLogin=true.";
    }
  ];

  environment.etc = lib.mkMerge [
    (lib.mkIf (enableRegreet && regreetCompositor == "hyprland") {
      "greetd/hyprland.lua".text = greeterHyprlandConfig;
    })
    (lib.mkIf enableRegreet {
      "greetd/regreet.toml".text = ''
        [commands]
        reboot = ["systemctl", "reboot"]
        poweroff = ["systemctl", "poweroff"]
      '';
    })
  ];

  services.greetd = {
    enable = true;
    # NixOS turns this off when initial_session is set, because a restarted
    # greetd logs in again. That is exactly what autologin wants here.
    restart = lib.mkIf enableAutoLogin true;
    settings = {
      # With autologin there is no greeter on purpose: the session logs
      # straight back in after a logout or a crash, and the desktop shell's own
      # lock screen (for example DMS with lockAtStartup) acts as the login
      # prompt. greetd would run the session as default_session then, which
      # gets the logind class "greeter" and cannot be locked by logind
      # (loginctl lock-session, lid switch, shell lock integration). So
      # default_session does nothing: greetd exits when it ends, and systemd
      # starts it again with initial_session, a regular user session.
      default_session = if enableAutoLogin then {
        command = lib.getExe' pkgs.coreutils "true";
        user = username;
      } else {
        command = regreetSessionCommand;
        user = "greeter";
      };
    }
    // lib.optionalAttrs enableAutoLogin {
      initial_session = autoLoginSessionConfig;
    };
  };

  # The NixOS unit is Type=idle, as upstream: systemd holds greetd back until
  # every other boot job has been dispatched (for 5 s at most), so that boot
  # messages do not run into a greeter drawn on the console. A host whose
  # session needs nothing from those jobs can start it without that wait; the
  # built-in uwsm session then skips its own wait as well (uwsmStartFlags).
  systemd.services.greetd = lib.mkMerge [
    (lib.mkIf (!waitForBootJobs) {
      serviceConfig.Type = lib.mkForce "simple";
    })
    (lib.mkIf enableAutoLogin {
      # greetd runs initial_session only while this file does not exist.
      serviceConfig.ExecStartPre = "${lib.getExe' pkgs.coreutils "rm"} -f /run/greetd.run";
      # A session that keeps crashing at startup must not log in forever: each
      # login switches back to tty1, which makes another TTY unusable.
      startLimitIntervalSec = 60;
      startLimitBurst = 5;
    })
  ];

  # Hyprland warns at every start that it runs without start-hyprland.
  home-manager.users.${username}.wayland.windowManager.hyprland.settings.config.misc.disable_watchdog_warning =
    lib.mkIf (enableAutoLogin && autoLoginSession == "uwsm-hyprland") true;

  environment.systemPackages = lib.optionals enableRegreet [ regreetPkg ];
}
