# T3 Code: one server that drives the coding agents installed on this machine
# (Claude Code, Antigravity, Codex, ...) from a browser, desktop, or phone.
#
# The server only listens on 127.0.0.1. `tailnetAccess` publishes it to the
# tailnet through Tailscale Serve, which opens the port to neither the LAN nor the
# internet. "http" works as is; "https" (needed by app.t3.codes) requires
# HTTPS certificates to be enabled for the tailnet first.
#
# It runs as a systemd user service of the primary user, like the unit that
# upstream's `t3 service install` writes, because T3 Code puts each agent in a
# scope of the user's own systemd manager. The agents use that user's logins
# and repositories, and act with that user's permissions.
#
# `enableConnect` allows T3 Connect, which reaches this server through a T3
# account and a Cloudflare tunnel instead of the tailnet. Nothing is exposed
# until `t3 connect link` has signed in and the service has been restarted. Any
# device signed in to that account can then control this machine. Do not run
# `t3 connect` or `t3 up` on their own: they install a service of their own.
#
# `enableDesktopApp` installs the desktop app next to the server. By default the
# app starts a server of its own on ~/.t3 and refuses to open while this one
# holds that directory, so its "Local environment" setting is kept off: the app
# is then only a client, to be paired with this server and any other.
#
# /etc/t3code/policy.json (upstream's "managed policy") holds the settings that
# belong to the host: the permission mode new threads start with, T3 Connect,
# telemetry, and self-updates. T3 Code refuses to start on a policy it does not
# understand.
#
# State lives in ~/.t3 under the persisted /home, so no extra impermanence
# entries are needed.
{
  port ? 3773,
  tailnetAccess ? "http",
  defaultPermissionMode ? "auto",
  enableConnect ? false,
  enableDesktopApp ? false,
}:
{
  config,
  lib,
  pkgs,
  username,
  nixpkgs-t3code,
  ...
}:
let
  # The user's own gh, which `programs.useGit` keeps from opening a keyring window
  # when the server calls it before the first unlock.
  userGh = config.home-manager.users.${username}.programs.gh or { enable = false; };
  gh = if userGh.enable then userGh.package else pkgs.gh;

  # From its own nixpkgs input, because the shared one still has 0.1.8. The
  # tools it wraps come from the host's nixpkgs; Codex is left out so that the
  # one from `programs.useCodex` is found on PATH instead.
  upstream = nixpkgs-t3code.legacyPackages.${pkgs.stdenv.hostPlatform.system}.t3code;
  package = upstream.override (
    {
      inherit gh;
      inherit (pkgs) cloudflared git;
      browser = pkgs.chromium;
      enableCodex = false;
    }
    # nixpkgs builds without the public identifiers of the T3 account service, so
    # T3 Connect is missing from it. Upstream ships them in .env.example for
    # source builds. This rebuilds T3 Code locally instead of using the cache.
    // lib.optionalAttrs enableConnect {
      t3code-unwrapped = upstream.unwrapped.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + "\ncp .env.example .env\n";
      });
    }
  );

  # The app would not start on a host without `enableDesktopApp`, so install only
  # the command there.
  cli = pkgs.linkFarm "t3code-cli" { "bin/t3" = lib.getExe' package "t3"; };

  # The app's own "Local environment" switch would leave it unable to open again,
  # so turn that off on every start. The app keeps other settings in this file.
  desktopLauncher = pkgs.writeShellApplication {
    name = "t3code-desktop";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      settings="$HOME/.t3/userdata/desktop-settings.json"
      if ! jq -e '.localEnvironmentEnabled == false' "$settings" > /dev/null 2>&1; then
        install -d -m 700 "$HOME/.t3" "$HOME/.t3/userdata"
        # A missing, empty, or broken file is replaced.
        if ! jq '.localEnvironmentEnabled = false' "$settings" > "$settings.new" 2> /dev/null \
          || [ ! -s "$settings.new" ]; then
          echo '{"localEnvironmentEnabled":false}' > "$settings.new"
        fi
        mv "$settings.new" "$settings"
      fi

      # The app registers this path as the handler of t3code:// links.
      export T3CODE_DESKTOP_LAUNCHER_PATH=/run/current-system/sw/bin/t3code-desktop
      exec ${lib.getExe' package "t3code-desktop"} "$@"
    '';
  };

  localUrl = "http://127.0.0.1:${toString port}";
  servePort = if tailnetAccess == "https" then 443 else port;
  serveFlag = "--${toString tailnetAccess}=${toString servePort}";
  tailscale = lib.getExe config.services.tailscale.package;

  policy = {
    schemaVersion = 1;
    organization = "NixOS (${config.networking.hostName})";
    settings.defaultRuntimeMode = {
      value = defaultPermissionMode;
      locked = false;
    };
    limits = {
      telemetry = false;
      updates.mode = "off";
    }
    // lib.optionalAttrs (!enableConnect) { connect = false; };
  };

  # `t3 pair` only knows loopback and HTTPS addresses, so build the link for
  # the address that Tailscale Serve publishes.
  pairTailnet = pkgs.writeShellApplication {
    name = "t3-pair-tailnet";
    runtimeInputs = [
      config.services.tailscale.package
      package
      pkgs.jq
    ];
    text = ''
      name="$(tailscale status --json | jq -r '.Self.DNSName | rtrimstr(".")')"
      if [ -z "$name" ]; then
        echo "t3-pair-tailnet: this machine has no MagicDNS name" >&2
        exit 1
      fi
      exec t3 auth pairing create \
        --base-url "${toString tailnetAccess}://$name${lib.optionalString (tailnetAccess == "http") ":${toString servePort}"}" "$@"
    '';
  };
in
{
  assertions = [
    {
      assertion = lib.isInt port && port > 0 && port < 65536;
      message = "services.useT3Code: port must be a TCP port number.";
    }
    {
      assertion = builtins.elem tailnetAccess [ null "http" "https" ];
      message = "services.useT3Code: tailnetAccess must be null, \"http\", or \"https\".";
    }
    {
      assertion = tailnetAccess == null || config.services.tailscale.enable;
      message = "services.useT3Code: tailnetAccess requires services.useTailscale on the same host.";
    }
    {
      assertion = builtins.elem defaultPermissionMode [
        "approval-required"
        "auto-accept-edits"
        "auto"
        "full-access"
      ];
      message = "services.useT3Code: defaultPermissionMode must be \"approval-required\", \"auto-accept-edits\", \"auto\", or \"full-access\".";
    }
    {
      assertion = lib.isBool enableConnect;
      message = "services.useT3Code: enableConnect must be a boolean.";
    }
    {
      assertion = lib.isBool enableDesktopApp;
      message = "services.useT3Code: enableDesktopApp must be a boolean.";
    }
  ];

  environment.systemPackages =
    (if enableDesktopApp then [ package (lib.hiPrio desktopLauncher) ] else [ cli ])
    ++ lib.optional (tailnetAccess != null) pairTailnet;

  environment.etc."t3code/policy.json".text = builtins.toJSON policy;

  # Start the user's systemd manager at boot instead of at the first login.
  users.users.${username}.linger = true;

  # A login waits for Home Manager to link its units, but lingering does not.
  # Without this the manager can start on the units of the previous boot, and
  # Home Manager skips its own reload while the manager is still starting. It is
  # only an ordering: T3 Code also starts when the activation fails or Home
  # Manager is not used. It needs the root wipe, because logind itself starts
  # the users it still finds in /var/lib/systemd/linger.
  systemd.services.linger-users.after = [ "home-manager-${username}.service" ];

  systemd.user.services.t3code = {
    description = "T3 Code server";
    documentation = [ "https://github.com/pingdotgg/t3code/tree/main/docs/user" ];
    wantedBy = [ "default.target" ];
    # A restart cuts off the agents at work, so a rebuild leaves the running
    # server alone and lists it as "NOT restarting". The change applies after
    # `systemctl --user restart t3code`. The trigger makes a change that only
    # touches the policy, which T3 Code reads at startup, show up there too.
    restartIfChanged = false;
    restartTriggers = [ config.environment.etc."t3code/policy.json".source ];
    unitConfig.ConditionUser = username;
    startLimitIntervalSec = 300;
    startLimitBurst = 5;

    # The agent CLIs and the tools the agents call come from the profiles, not
    # from the short default PATH of a NixOS unit.
    environment.PATH = lib.mkForce (
      lib.concatStringsSep ":" [
        "/run/wrappers/bin"
        "/home/${username}/.nix-profile/bin"
        "/etc/profiles/per-user/${username}/bin"
        "/run/current-system/sw/bin"
      ]
    );

    # Kill, OOM and weight settings are those of upstream's unit: an agent that
    # runs out of memory must not take the server down with it.
    serviceConfig = {
      WorkingDirectory = "~";
      ExecStart = "${lib.getExe' package "t3"} serve --host 127.0.0.1 --port ${toString port}";
      KillMode = "mixed";
      OOMPolicy = "continue";
      CPUWeight = 1000;
      IOWeight = 1000;
      Restart = "always";
      RestartSec = 5;
    };
  };

  # tailscaled keeps the Serve config in its own state, so take it down again
  # when this unit stops or is removed.
  systemd.services.t3code-tailnet = lib.mkIf (tailnetAccess != null) {
    description = "Publish T3 Code on the tailnet";
    wantedBy = [ "multi-user.target" ];
    after = [ "tailscaled.service" ];
    requires = [ "tailscaled.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${tailscale} serve --bg ${serveFlag} ${localUrl}";
      ExecStop = "-${tailscale} serve ${serveFlag} off";
      # Fails until tailscaled is connected. Without HTTPS certificates on the
      # tailnet, "https" waits for them to be enabled instead of failing.
      TimeoutStartSec = 60;
      Restart = "on-failure";
      RestartSec = 10;
    };
  };
}
