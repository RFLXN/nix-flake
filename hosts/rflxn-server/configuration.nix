{ lib, pkgs, username, shared, modules, ... }: {
  imports = (with modules.services; [
    (useDocker { isBtrfs = true; })
    (useHomeManager { backupCommand = "${pkgs.trash-cli}/bin/trash"; })
    # Xfce desktop on the GPU through the dummy HDMI plug, for Claude Desktop.
    # RDP shares that session on 127.0.0.1:3389, reached through SSH.
    (useHeadlessGui {
      output = "HDMI-A-2";
      rdp.samFile = "/persist/secrets/rdp.sam";
    })
    # The GUI session logs in automatically, so Claude Desktop needs a keyring
    # that is open without a password. The GCR SSH agent is of no use here.
    (useKeyring {
      unencryptedLoginKeyring = true;
      enableSshAgent = false;
    })
    (useSsh { allowPasswordLogin = true; })
    (useSamba {
      directories = {
        data = "/home/${username}/data";
      };
    })
    # Metrics, logs and alerts of this machine and its containers, at
    # http://rflxn-server/monitor. Without a `discordWebhookFile`, alerts are only shown
    # there.
    (monitoring.useAlloy {
      # The health checks of this bot are nine in ten of its requests, and most of
      # what the machine logs. The line that ends a request does not name its path,
      # so those of other successful requests go too.
      dropContainerLogs = [
        { container = "discordlfgbot-be-1"; expression = ''"url":"/health"''; }
        { container = "discordlfgbot-be-1"; expression = ''"statusCode":200\}.*"msg":"request completed"''; }
      ];
    })
    (monitoring.useGrafana {
      adminPasswordFile = "/persist/secrets/grafana-admin.password";
      secretKeyFile = "/persist/secrets/grafana-secret.key";
      dashboards = ./monitoring/dashboards;
      homeDashboard = ./monitoring/dashboards/server.json;
      alertRules = import ./monitoring/alerts.nix { inherit lib; };
      basePath = "/monitor";
    })
    (monitoring.useLoki {})
    (monitoring.usePrometheus {})
    (nginx.useNginX {})
    (nginx.vhosts.useDcbot {})
    (nginx.vhosts.useDeluge {})
    (nginx.vhosts.useGrafana {})
    (nginx.vhosts.useSyncthing {})
    (useDeluge {
      authFile = "/persist/secrets/deluge.auth";
      downloadDir = "/home/${username}/data/torrents";
      # Outside `data`, so that Syncthing only sees finished downloads. Moving them
      # is a rename, because both directories are in /home.
      incompleteDir = "/home/${username}/torrents-incomplete";
      webAuthFile = "/persist/secrets/deluge-web.auth";
      webHost = "127.0.0.1";
    })
    # pwm1 is the top case fan (CHA_FAN1) and pwm2 the CPU cooler (CPU_FAN1), both
    # following the CPU temperature. The BIOS never goes below 50%. The bottom fan
    # (CHA_FAN2) is not here: its header has no speed control.
    (useFanCurves {
      tempSource = "SMBUSMASTER 0";
      curves = {
        pwm1 = [ { temp = 55; speed = 30; } { temp = 65; speed = 40; } { temp = 75; speed = 60; } { temp = 85; speed = 100; } ];
        pwm2 = [ { temp = 55; speed = 30; } { temp = 65; speed = 50; } { temp = 75; speed = 75; } { temp = 85; speed = 100; } ];
      };
    })
    (useSyncthing {
      serviceLevel = "system";
      webHost = "127.0.0.1";
      devices = { inherit (shared.syncthing-devices) rflxn-desktop rflxn-asahi; };
      # When another device overwrites or deletes a file, keep the old copy in the
      # folder's .stversions: the last five per file, for 30 days. Changes made on
      # this host are not covered. Parameter values have to be strings.
      folders = {
        "development" = {
          id = "development";
          path = "/home/${username}/development";
          devices = [ "rflxn-asahi" "rflxn-desktop" ];
          versioning = { type = "simple"; params = { keep = "5"; cleanoutDays = "30"; }; };
        };
        "data" = {
          id = "data";
          path = "/home/${username}/data";
          devices = [ "rflxn-desktop" ];
          versioning = { type = "simple"; params = { keep = "5"; cleanoutDays = "30"; }; };
        };
      };
    })
    # Claude Code and Antigravity behind one UI. Sign in with `t3 connect link` to
    # reach it through a T3 account, or over the tailnet
    # (http://rflxn-server:3773) pair a device with `t3-pair-tailnet`.
    (useT3Code { enableConnect = true; })
    (useTailscale {})
    # Face tracking and chat for the TOSS deck. The chat runs Claude Code and
    # agy under this user's own logins.
    (useTossAssistant {
      tokenFile = "/persist/secrets/toss-assistant.token";
      enableAgy = true;
      voiceModelPath = "/var/lib/toss-assistant/voice-models";
    })
    (useVscodeServer {})

  ]) ++ (with modules.programs; [
    (gaming.ffxiv.useXivMitmGateway {
      incomingInterface = "enp5s0";
      clientCidr = "192.168.100.101/32";
      manageDocker = false;
      runContainer = false;
    })
    (shell.useShell {})
    (shell.useZsh {})
    (useAntigravity {})
    (useClaudeCode {})
    # Xfce already makes Chromium pick the keyring; naming it keeps the sign-in
    # tokens in the `useKeyring` keyring even if the session type changes.
    (useClaudeDesktop {
      autostart = true;
      passwordStore = "gnome-libsecret";
    })
    (useCodex {})
    (useCommonTools {})
    (useDirenv {})
    (useFastfetch {
      beforeModules = [
        { type = "custom"; format = "RFLXN's Home Server"; outputColor = "light_green"; }
        { type = "custom"; format = "https://github.com/RFLXN/nix-flake"; outputColor = "dim_white"; }
      ];
    })
    (useFirefox {})
    (useGit shared.git)
    (useNixIndex {})

  ]) ++ (with modules.hardware; [
    (useSensorDriver { driver = "nct6775"; })

  ]) ++ (with modules.desktop; [
    (defaultApps.useDefaultApps {})
    (defaultApps.useFirefox {})

  ]) ++ (with modules.system; [
    (boot.useEfiBoot { canTouchEfiVariables = true; })
    (boot.useSystemdBoot {})
    (nix.useExperimentalFeatures {})
    (nix.useGc { dates = "Wed 05:00"; })
    (nix.useOptimise { dates = [ "Wed 05:00" ]; })
    (nix.useUnfreePackage {})
    (useCjkFonts {})
    (useImpermanence { rootUuid = "e5d418a8-3c68-48ff-aecd-e94874b879c8"; })
    (useMe { hashedPasswordFile = "/persist/secrets/rflxn.hashedPassword"; })
    # The only swap on this host. A large evaluation (nix-index, nix-env -qa)
    # otherwise runs the machine out of memory with nothing to fall back on.
    (useZram { memoryPercent = 75; })

  ]) ++ [
    ./hardware-configuration.nix
  ];

  # Host-specific configuration
  networking.hostName = "rflxn-server";
  # Only the wired uplink takes a lease. With the global switch dhcpcd also
  # ran on every Docker veth and gave each one a link-local address and route.
  networking.useDHCP = false;
  networking.interfaces.enp5s0.useDHCP = true;

  networking.nameservers = [
    "1.0.0.1"
    "1.1.1.1"
  ];

  # Reads both filesystems (/ and /persist) once a month and checks them against
  # their checksums. Damage that cannot be repaired makes the unit fail; the login
  # line below is where that gets noticed on a machine without a screen. The kernel
  # log names the damaged files: journalctl -k -g 'checksum error'
  services.btrfs.autoScrub.enable = true;
  environment.loginShellInit = ''
    if [ -t 1 ]; then systemctl --failed --no-legend --no-pager; fi
  '';

  # IP forwarding for Docker
  boot.kernel.sysctl."net.ipv4.ip_forward" = 1;

  networking.firewall.enable = false;

  # Points the A record of this name at the uplink's public IPv4 address.
  services.cloudflare-ddns = {
    enable = true;
    credentialsFile = "/persist/secrets/ddns.env";
    domains = [ "home.rflxn-with-doujin-music.work" ];
    provider.ipv6 = "none";
  };

  time.timeZone = shared.timezone;
  i18n.defaultLocale = shared.locale;

  # Shared by Samba, Syncthing and Deluge. On a new installation, the rule for the
  # download directory would otherwise create it as a missing parent, owned by root.
  # With ":" the owner and mode only apply to a new directory, never to an existing one.
  systemd.tmpfiles.settings."10-home"."/home/${username}/data".d = {
    user = ":${username}";
    group = ":users";
    mode = ":0755";
  };

  system.stateVersion = "25.11";
}
