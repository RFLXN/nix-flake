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
      # The root disk is NVMe, so the initrd needs no USB. With the USB host
      # controllers loaded there, the initrd's udevd cannot stop until the
      # chipset controller has enumerated all of its devices, which holds the
      # switch to the real root back by about 4 s. The default module list is
      # what brings those drivers in; hardware-configuration.nix names the
      # ones this machine boots from. The cost: no USB keyboard in the initrd
      # emergency shell (pick an older generation in GRUB instead).
      {
        boot.initrd.includeDefaultModules = false;
      }
      # The onboard USB audio codec (0b05:1a52) takes about 6.4 s to probe.
      # When udev loads snd-usb-audio during coldplug, the devices behind the
      # same chipset bridge (second NVMe, LAN, Wi-Fi, keyboard) are not handled
      # until that probe returns. Keep udev from loading the driver and load it
      # once the coldplug events are through.
      ({ pkgs, ... }: {
        boot.blacklistedKernelModules = [ "snd-usb-audio" ];

        systemd.services.load-snd-usb-audio = {
          description = "Load the USB audio driver after udev coldplug";
          wantedBy = [ "multi-user.target" ];
          # OpenRGB lists the USB devices when it starts and would sit on the
          # codec's device lock for the whole probe, so let it finish first.
          after = [ "openrgb-apply.service" ];
          path = [ pkgs.kmod ];
          # usbhid has to be bound before the probe starts: it would otherwise
          # wait for the codec's device lock inside a udev event of its own.
          script = ''
            udevadm settle --timeout=30 || true
            exec modprobe snd-usb-audio
          '';
          serviceConfig = {
            # Not oneshot: the probe must not count as a pending boot job.
            Type = "simple";
            RemainAfterExit = true;
          };
        };
      })
      (boot.grub.useGrub {
        timeout = 1;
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
