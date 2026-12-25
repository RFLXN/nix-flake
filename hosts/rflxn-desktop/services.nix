{ modules, pkgs, shared, username, ... }: {
  imports = with modules.services; [
    (pipewire.useDenoisedMic {})
    (pipewire.useLowLatency {})
    (pipewire.usePipewire {})
    (pipewire.useAudioModes {
      hifiStopUserServices = [
        "easyeffects.service"
        "gpu-screen-recorder.service"
      ];
    })
    (useDocker { isBtrfs = true; isRootless = true; })
    (useEasyEffects {})
    (useFlatpak {})
    (useGpuScreenRecorder { window = "DP-3"; })
    (useHomeManager { backupCommand = "${pkgs.trash-cli}/bin/trash"; })
    (useKeyd { settings = import ./keyd-configs.nix; })
    (useKeyring {
      # greetd runs the `login` PAM stack, which starts the daemon at autologin;
      # the DMS lock screen (dankshell) unlocks it with the login password.
      unlockPamServices = [ "dankshell" ];
      enableSeahorse = true;
    })
    (useRemovableStorageAutoMount {})
    (useRtkit {})
    (useSpotifySoloist { keyFile = "/persist/secrets/spotify-soloist.key"; })
    (useSyncthing {
      serviceLevel = "user";
      devices = { inherit (shared.syncthing-devices) rflxn-server; };
      folders = {
        "development" = {
          id = "development";
          path = "/home/${username}/development";
          devices = [ "rflxn-server" ];
          # Keeps files that the server's agents overwrite or delete; the server
          # does the same for changes made here (see its configuration.nix).
          versioning = { type = "simple"; params = { keep = "5"; cleanoutDays = "30"; }; };
        };
        "data" = {
          id = "data";
          path = "/mnt/shared/Data";
          devices = [ "rflxn-server" ];
        };
      };
    })
    # Runs all the time, so the desktop app is a client of it like any other
    # device. Sign in with `t3 connect link` to reach it through a T3 account, or
    # pair a device over the tailnet with `t3-pair-tailnet`.
    (useT3Code {
      enableConnect = true;
      enableDesktopApp = true;
    })
    (useTailscale {})
    (useTossConnector { settings.strict = false; })
  ];
}
