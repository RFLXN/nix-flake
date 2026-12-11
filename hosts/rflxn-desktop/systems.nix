{ modules, ... }: {
  imports =
    (with modules.hardware; [
      (useAmdGpu { enableOverdrive = true; })
      (useBluetooth {})
      (useGraphics {})
      (useOpenRgb {
        # The board's AURA controller is on the chipset USB bus, behind the
        # slow onboard audio codec, and is enumerated about 3 s after the
        # system is otherwise ready for OpenRGB.
        waitForHidDevices = [ "0b05:19af" ];
        # Everything is off by default; turn LEDs on by hand with `openrgb`
        # when wanted.
        devices = [
          # The memory modules light up by themselves unless told not to.
          { name = "ENE DRAM"; mode = "off"; }
          # Zone 0: onboard LEDs and the 12V RGB header.
          { name = "ROG STRIX B650-A"; mode = "off"; }
          # Zones 1-3: addressable headers 1-3 (the ARGB hubs). OpenRGB only
          # sends a mode to zones with a non-zero LED count; the count itself
          # does not matter for "off", which applies to the whole header.
          { name = "ROG STRIX B650-A"; zone = 1; size = 1; mode = "off"; }
          { name = "ROG STRIX B650-A"; zone = 2; size = 1; mode = "off"; }
          { name = "ROG STRIX B650-A"; zone = 3; size = 1; mode = "off"; }
        ];
      })
    ])
    ++ (with modules.system; [
      (boot.useEfiBoot { canTouchEfiVariables = true; })
      # (boot.useLanzaboote {})
      (boot.usePlymouth {})
      ({ pkgs, ... }: {
        boot.kernelPackages = pkgs.linuxPackages_latest;
      })
      # The menu timeout is set with the rest of the boot tuning in
      # configuration.nix.
      (boot.grub.useGrub {
        configurationLimit = 10;
        gfxmodeEfi = "1920x1080,auto";
      })
      (boot.grub.theme.useDistroTheme { name = "nixos"; })
      (nix.useCache {})
      (nix.useExperimentalFeatures {})
      (nix.useGc { dates = "Wed 05:00"; })
      (nix.useOptimise { dates = [ "Wed 05:00" ]; })
      (nix.useUnfreePackage {})
      (useCjkFonts {})
      (useFcitx5 {})
      (useImpermanence {
        rootUuid = "78b6199d-0161-42e2-9dbd-34c69d72d54e";
      })
      (useMe {
        hashedPasswordFile = "/persist/secrets/rflxn.hashedPassword";
        rootHashedPasswordFile = "/persist/secrets/rflxn.hashedPassword";
      })
      (useNetworkManager { useWifi = true; })
      (useSuspendUsbOnShutdown {})
      (useZram {})
      (useNtSync {})
    ]);
}
