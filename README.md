# RFLXN's NixOS Configuration

## Overview

This repository contains RFLXN's multi-host NixOS configuration. A single flake manages three machines, backed by a shared module library that keeps reusable behavior separate from host-specific composition.

| Host | Platform | Role |
| --- | --- | --- |
| `rflxn-desktop` | `x86_64-linux` | Hyprland workstation and gaming desktop |
| `rflxn-asahi` | `aarch64-linux` | Apple Silicon laptop running NixOS with Asahi support |
| `rflxn-server` | `x86_64-linux` | Headless server for storage, sync, remote development, and network services |

[`flake.nix`](./flake.nix) is the entry point. Host definitions live under [`hosts/`](./hosts), and the reusable module library is exported from [`modules/default.nix`](./modules/default.nix).

## Module–Host Composition

### Two-stage curried modules

Most modules are written as two-stage curried functions:

```nix
{ optionA ? defaultA, ... }:
{ config, lib, pkgs, username, ... }:
{
  # NixOS or Home Manager configuration
}
```

Each stage has a distinct role:

1. **Repository-local API (first stage):** Accepts host-supplied parameters such as ports, devices, feature toggles, or persistence paths, with sensible defaults where appropriate.
2. **NixOS module (second stage):** Receives standard `nixosSystem` arguments (`config`, `lib`, `pkgs`) along with values injected via `specialArgs`.

Applying the first stage returns a standard NixOS module, allowing hosts to configure and compose modules directly in `imports`:

```nix
{ modules, ... }:
{
  imports = with modules.services; [
    (useDocker {
      isBtrfs = true;
      isRootless = true;
    })
    (useTailscale {})
  ];
}
```

`flake.nix` imports the module tree once and passes it to every host as `specialArgs.modules`, alongside shared values such as `username`, locale, timezone, Git identity, Syncthing device IDs, and `defaultPersistPath`.

### Why this structure

![Three-host module composition](./vdg.jpg)

In the diagram above, Host A corresponds to `rflxn-desktop`, Host B to `rflxn-asahi`, and Host C to `rflxn-server`:

- **Center (all three hosts):** Core modules shared across every machine, including user creation, Nix settings, impermanence, and common CLI tools.
- **Pairwise overlaps (two hosts):** Features shared by a subset of machines, such as the Hyprland desktop stack or specific network services.
- **Outer regions (single host):** Machine-specific configuration such as AMD gaming tuning, Apple Silicon hardware and firmware support, or headless server workloads.

This design keeps reusable modules agnostic of host names, makes per-machine differences immediately visible in each host's `imports`, and avoids monolithic modules tangled with per-host conditionals.

```text
.
├── flake.nix
├── hosts/
│   ├── rflxn-desktop/
│   ├── rflxn-asahi/
│   └── rflxn-server/
└── modules/
    ├── desktop/
    ├── hardware/
    ├── programs/
    ├── services/
    └── system/
```

## Hosts

### `rflxn-desktop`

- AMD `x86_64-linux` workstation and gaming desktop running Hyprland, UWSM, `greetd` autologin, DankMaterialShell, and a dual-monitor workspace layout.
- Boots via EFI GRUB with Plymouth (without Secure Boot) on the latest `nixpkgs` kernel, configured with the `ntsync` kernel module, Btrfs impermanence, NetworkManager, zram, and AMD GPU overdrive.
- Bundles desktop applications, coding agents (Claude Code, Claude Desktop, Codex, and Antigravity), Steam and Wine gaming utilities, FFXIV tooling, EasyEffects, GPU Screen Recorder, and Spotify Soloist.
- Runs rootless Docker, Syncthing, Tailscale, the TOSS connector, and T3 Code (server and desktop app).
- Split across `desktop.nix`, `programs.nix`, `services.nix`, and `systems.nix` under [`hosts/rflxn-desktop`](./hosts/rflxn-desktop). `configuration.nix` imports them and holds the boot-time tuning for this machine's hardware.

### `rflxn-asahi`

- Apple Silicon (`aarch64-linux`) laptop built on `nixos-apple-silicon`.
- Runs Hyprland with DankMaterialShell on the built-in `eDP-1` display, complete with touchpad gestures, a `60 Hz`/`120 Hz` refresh-rate toggle, and a 90% battery charge limit.
- Boots with `systemd-boot` (retaining up to five generations) and uses Btrfs impermanence, NetworkManager Wi-Fi, zram, and a stateful firewall.
- Loads Apple peripheral firmware from the EFI system partition at boot, and includes `aarch64` Widevine support, Claude Code, Codex (CLI and desktop app), Spotify Soloist, rootless Docker, Syncthing, and Tailscale.
- Defined primarily in [`hosts/rflxn-asahi/configuration.nix`](./hosts/rflxn-asahi/configuration.nix).

### `rflxn-server`

- Headless `x86_64-linux` server booting with `systemd-boot` and Btrfs impermanence.
- Runs Docker, Cloudflare DDNS, OpenSSH, Samba, Deluge, Syncthing, Tailscale, Nginx reverse proxies (Deluge, Syncthing, Grafana, and the dcbot dashboard), VS Code Server, the TOSS assistant server, and T3 Code (remote access to Claude Code, Codex, and Antigravity).
- Keeps an autologin Xfce session on its AMD iGPU through a dummy HDMI plug, where Claude Desktop runs for remote access and computer use. The session is shared over RDP on `127.0.0.1:3389` for SSH tunnels, and Firefox handles web links.
- Serves as the XivMitm gateway for the desktop and the central Syncthing peer for all hosts. It keeps files that another host overwrote or deleted in each folder's `.stversions` for 30 days; this is not a backup.
- Monitors itself and its containers with Grafana, Prometheus, Loki and Alloy, at `http://rflxn-server/monitor` (behind the Nginx reverse proxy). The alert rules, which name the containers that have to run, and the dashboards are in [`hosts/rflxn-server/monitoring`](./hosts/rflxn-server/monitoring).
- Defined in [`hosts/rflxn-server/configuration.nix`](./hosts/rflxn-server/configuration.nix).

## Build Requirements

### Common requirements

- Nix must have the `nix-command` and `flakes` experimental features enabled.
- The tracked `hardware-configuration.nix` files and filesystem UUIDs are tied to the existing machines; regenerate or update them before deploying to different hardware.
- Impermanence expects Btrfs subvolumes named `@root`, `@root-blank`, `@nix`, and `@persist` (the server mounts its persistent storage from a separate filesystem).
- Every host reads the main user's password hash from `/persist/secrets/rflxn.hashedPassword`; `rflxn-desktop` also reuses this hash for `root`.

To create the shared password hash file (untracked by Git):

```bash
sudo install -d -m 0755 /persist/secrets
mkpasswd -m sha-512 | sudo install -m 0600 /dev/stdin /persist/secrets/rflxn.hashedPassword
```

The directory has to stay accessible because some services read their secret as the user, so each file is protected by its own mode. Unless noted otherwise below, a secret is owned by `root` with mode `0600`.

### `rflxn-desktop`

Requires the common password secret and the host's storage layout. Its XivMitm client routing also expects gateway `192.168.100.100` on interface `eno1`.

At runtime, it also reads the following secrets. Neither is required at build time, but both must be readable by the user:

| Path | Purpose |
| --- | --- |
| `/persist/secrets/claude-token.key` | Claude Code token from `claude setup-token` (one line), owned by `rflxn` with mode `0400`; without it, Claude Code uses its `/login` account |
| `/persist/secrets/spotify-soloist.key` | Developer API key for the Spotify Soloist user service, owned by `rflxn` with mode `0400` |

```bash
# Build only
nix build .#nixosConfigurations.rflxn-desktop.config.system.build.toplevel

# Build and activate
sudo nixos-rebuild switch --flake .#rflxn-desktop
```

### `rflxn-asahi`

Apple's peripheral firmware (Wi-Fi, Bluetooth, camera) is specific to the machine and may not be redistributed, so it is not part of the build. The initrd loads it on every boot from `vendorfw/firmware.cpio` on the EFI system partition, where the Asahi installer puts it. Check that the file is there before the first boot; without it, the system starts without Wi-Fi:

```bash
ls -l /boot/vendorfw/firmware.cpio
```

To update the firmware, run the Asahi installer from macOS, choose "Rebuild vendor firmware package", and boot NixOS again. No rebuild is needed.

```bash
# Build only
nix build .#nixosConfigurations.rflxn-asahi.config.system.build.toplevel

# Build and activate
sudo nixos-rebuild switch --flake .#rflxn-asahi
```

Like the desktop, this host runs Spotify Soloist and expects `/persist/secrets/spotify-soloist.key` at runtime.

Soloist has to be paired once: while it runs, select `rflxn-asahi` in the Spotify app on a phone or computer in the same network. The firewall blocks that connection, and Soloist picks its TCP port itself, so open the ports by hand for the pairing only:

```bash
ss -ltnp | grep soloist   # shows the TCP port
sudo nixos-firewall-tool open udp 5353
sudo nixos-firewall-tool open tcp <port>

# Once the device is selected, close the ports again
sudo nixos-firewall-tool reset
```

The login is kept in `~/.local/share/soloist`, and later starts need no open port. `journalctl --user -u spotify-soloist` shows `logged in as` when it worked.

### `rflxn-server`

Alongside the common password hash, the server requires the following runtime secrets:

| Path | Purpose |
| --- | --- |
| `/persist/secrets/ddns.env` | Cloudflare DDNS environment file containing `CLOUDFLARE_API_TOKEN=...` (an API token with the Zone - DNS - Edit permission) |
| `/persist/secrets/deluge.auth` | Deluge daemon authentication file |
| `/persist/secrets/deluge-web.auth` | JSON object containing `pwd_salt` and `pwd_sha1` |
| `/persist/secrets/toss-assistant.token` | Shared token of the TOSS assistant server (one line, the same value as `token` in the deck's `assistant.json`) |
| `/persist/secrets/rdp.sam` | RDP login (NTLM SAM lines from `winpr-hash -u rflxn -p <password> -f sam`), owned by `rflxn` with mode `0600` |
| `/persist/secrets/grafana-admin.password` | First password of the Grafana user `admin` (one line) |
| `/persist/secrets/grafana-secret.key` | Random string that encrypts the secrets in the Grafana database; keep it as long as the database |

Grafana does not start until both of its files exist. To create them:

```bash
sudo sh -c 'umask 077; head -c 32 /dev/urandom | base64 > /persist/secrets/grafana-secret.key'
sudo sh -c 'umask 077; systemd-ask-password "Grafana admin password:" > /persist/secrets/grafana-admin.password'
```

The TOSS assistant's voice models are also provided by hand, one folder per model under `/var/lib/toss-assistant/voice-models` (see `useTossAssistant` in [`API.md`](./API.md)).

The XivMitm gateway configuration assumes network interface `enp5s0` and desktop client `192.168.100.101/32`, with IP assignment managed externally.

```bash
# Build only
nix build .#nixosConfigurations.rflxn-server.config.system.build.toplevel

# Build and activate
sudo nixos-rebuild switch --flake .#rflxn-server
```

## Module API

See [`API.md`](./API.md) for the full reference covering `modules.system`, `modules.hardware`, `modules.desktop`, `modules.programs`, and `modules.services`, including function signatures, defaults, required `specialArgs`, and known constraints.
