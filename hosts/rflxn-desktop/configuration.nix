{ shared, ... }:
let
  # Boot-time tuning for this machine's hardware. None of it is reusable, so
  # it stays out of the shared modules; remove `bootTuning` from `imports` to
  # switch all of it off at once.
  #
  # Two related settings are arguments of the modules that implement them:
  # `waitForBootJobs` of useGreetd (desktop.nix) and `waitForHidDevices` of
  # useOpenRgb (systems.nix).
  bootTuning = { lib, pkgs, ... }: {
    # Show the GRUB menu for 1 s instead of the default 5 s.
    boot.loader.timeout = 1;

    # The root disk is NVMe, so the initrd needs no USB. With the USB host
    # controllers loaded there, the initrd's udevd cannot stop until the
    # chipset controller has enumerated all of its devices, which holds the
    # switch to the real root back by about 4 s. Leave out the default module
    # list and the USB entries of the hardware scan; they are loaded once the
    # real root is up. The cost: no USB keyboard in the initrd emergency shell
    # (pick an older generation in GRUB instead).
    boot.initrd.includeDefaultModules = false;
    boot.initrd.availableKernelModules = {
      xhci_pci = lib.mkForce false;
      usbhid = lib.mkForce false;
      usb_storage = lib.mkForce false;
    };

    # The onboard USB audio codec (0b05:1a52) takes about 6.4 s to probe.
    # When udev loads snd-usb-audio during coldplug, the devices behind the
    # same chipset bridge (second NVMe, LAN, Wi-Fi, keyboard) are not handled
    # until that probe returns. Keep udev from loading the driver and load it
    # once the coldplug events are through.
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

    # /mnt/shared is a data disk: the boot must not depend on it. It is
    # mounted on first access, and a missing or broken disk does not end in
    # emergency mode.
    fileSystems."/mnt/shared".options = [ "nofail" "x-systemd.automount" ];
  };
in
{
  imports = [
    ./desktop.nix
    ./services.nix
    ./programs.nix
    ./systems.nix
    ./hardware-configuration.nix
    bootTuning
  ];

  # Host-specific configuration
  networking.hostName = "rflxn-desktop";

  networking.nameservers = [
    "1.0.0.1"
    "1.1.1.1"
    "8.8.4.4"
    "8.8.8.8"
  ];

  time.timeZone = shared.timezone;
  i18n.defaultLocale = shared.locale;

  networking.firewall.enable = false;

  system.stateVersion = "25.11";
}
