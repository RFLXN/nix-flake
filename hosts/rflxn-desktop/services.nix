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
        };
        "data" = {
          id = "data";
          path = "/mnt/shared/Data";
          devices = [ "rflxn-server" ];
        };
      };
    })
    (useTailscale {})
    (useTossConnector { settings.strict = false; })
  ];
}
