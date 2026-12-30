# Module API

Reference for the module API exported under `./modules`.

This document covers the repository-local module surface rather than upstream NixOS or Home Manager options.

## Usage Model

Most reusable modules are two-stage curried functions:

```nix
{ optionA ? defaultA, ... }:
{ pkgs, lib, username, ... }:
{ ... }
```

Typical host usage:

```nix
{ modules, ... }: {
  imports = with modules.system; [
    (boot.useSystemdBoot {})
    (useMe { hashedPasswordFile = "/persist/secrets/rflxn.hashedPassword"; })
  ];
}
```

## Cross-Cutting Requirements

- Most desktop and program modules configure `home-manager.users.${username}` and assume `modules.services.useHomeManager {}` is imported by the host.
- Persistence-aware modules write state to `persistPath` when explicitly passed, or fall back to the `defaultPersistPath` special argument. Hosts must provide `defaultPersistPath` (currently `"/persist"`); because second-stage module arguments cannot use fallback defaults for `specialArgs`, referencing a missing special argument triggers an evaluation error.
- Many modules expect `username` to be provided via `specialArgs`.
- Several modules require specific flake inputs to be passed through host `specialArgs`.
- Hyprland modules that take the `hyprLua` helper require `modules.desktop.hyprland.useHyprland` in the same host, which injects `_module.args.hyprLua`. This applies to all `hyprland.keybinds.*` exports, `hyprland.useHyprlock`, `hyprland.wallpaper.useLinuxWallpaperEngine`, and `hyprland.windowRules.useHidden`.

Modules requiring flake inputs in `specialArgs`:

| Module | Required special arg |
| --- | --- |
| `modules.system.boot.useLanzaboote` | `lanzaboote` |
| `modules.system.boot.grub.theme.useDistroTheme` | `distro-grub-themes` |
| `modules.system.useImpermanence` | `impermanence` |
| `modules.desktop.hyprland.useDankLinux` | `dank-material-shell` |
| `modules.programs.useClaudeCode` | `claude-code` |
| `modules.programs.useClaudeDesktop` | `claude-desktop` |
| `modules.programs.useAntigravity` | `antigravity-nix` |
| `modules.programs.useCodex` | `codex-cli-nix` |
| `modules.programs.useCodexDesktop` | `codex-desktop` |
| `modules.programs.gaming.ffxiv.useFFXIV` | `xivlauncher-rb` |
| `modules.programs.gaming.ffxiv.useXivMitmClientRoutes` / `useXivMitmGateway` | `xivmitm-nix` |
| `modules.services.useHomeManager` | `home-manager` |
| `modules.services.useT3Code` | `nixpkgs-t3code` |
| `modules.services.useTossAssistant` / `useTossConnector` | `toss-connector` |
| `modules.services.useVscodeServer` | `vscode-server` |

## Export Tree

```nix
modules = {
  desktop = {
    defaultApps = { ... };
    gtk.theme = { ... };
    hyprland = {
      cursors = { ... };
      keybinds = { ... };
      touchpad = {
        gestures = { ... };
        ...
      };
      wallpaper = { ... };
      windowRules = { ... };
      ...
    };
    logind = { ... };
    qt = {
      theme = { ... };
      useDolphinQtTheme = ...;
    };
    xdgPortal = {
      useHyprlandPortal = ...;
      useXdgPortal = ...;
    };
    useGreetd = ...;
  };

  hardware = {
    useAmdGpu = ...;
    useBluetooth = ...;
    useGraphics = ...;
    useOpenRgb = ...;
    useSensorDriver = ...;
  };

  programs = {
    gaming = { ... };
    shell = { ... };
    ...
  };

  services = {
    monitoring = { ... };
    nginx = {
      useNginX = ...;
      vhosts = { ... };
    };
    pipewire = { ... };
    ...
  };

  system = {
    boot = { ... };
    nix = { ... };
    ...
  };
}
```

## `modules.system`

### `modules.system.boot`

- `boot.useEfiBoot { canTouchEfiVariables ? false }`
  Sets `boot.loader.efi.canTouchEfiVariables`.

- `boot.grub.useGrub { timeout ? null, configurationLimit ? 10, defaultEntry ? 0, gfxmodeEfi ? "auto", gfxpayloadEfi ? "keep", timeoutStyle ? "menu", useOSProber ? false }`
  Enables UEFI GRUB (`device = "nodev"`), disables OS prober by default, and configures the boot timeout, generation retention limit, default entry, EFI graphics mode and payload, and timeout style.

- `boot.grub.theme.useDistroTheme { name ? "nixos" }`
  Applies the `<name>-grub-theme` package from `distro-grub-themes` to GRUB and sets `boot.loader.grub.splashImage` to the theme's `splash_image.jpg`.
  Assertion: `distro-grub-themes` must provide `<name>-grub-theme` for the target system.

- `boot.useLanzaboote { persistPath ? null }`
  Enables Lanzaboote, disables direct `systemd-boot`, installs `sbctl`, and persists `/var/lib/sbctl`.
  Not currently imported by any host, as Secure Boot is not in use.

- `boot.usePlymouth { theme ? "breeze", enableQuietBoot ? true }`
  Enables Plymouth. When `enableQuietBoot` is enabled, sets `boot.consoleLogLevel = 0` and adds the `quiet`, `udev.log_level=0`, and `systemd.show_status=false` kernel parameters.

- `boot.useSystemdBoot { consoleMode ? null, configurationLimit ? 15 }`
  Enables `boot.loader.systemd-boot` and optionally configures the console mode and generation retention limit.

### `modules.system.nix`

- `nix.useCache {}`
  Adds the `claude-code.cachix.org` binary cache and its public key (`cache.nixos.org` remains enabled via the NixOS default).
  Not currently imported by any host: it lets a third party sign any store path and only saves a smaller download of `claude-code`, which takes seconds to build.

- `nix.useExperimentalFeatures {}`
  Enables the `nix-command` and `flakes` experimental features.

- `nix.useGc { dates, options ? "--delete-older-than 30d" }`
  Enables automatic garbage collection on the specified `dates` schedule. `options` is passed to `nix-collect-garbage`: the default removes profile generations older than 30 days, whereas `""` collects only unreferenced store paths. Each run is delayed by up to 10 minutes, so that one caught up after a boot rarely starts during the boot itself.

- `nix.useOptimise { dates }`
  Enables automatic Nix store optimization on the specified `dates` schedule.

- `nix.useUnfreePackage {}`
  Sets `nixpkgs.config.allowUnfree = true`.

### Other `modules.system` exports

- `useCjkFonts {}`
  Installs and configures the repository's default Latin, Korean, and Japanese fonts, including custom `fontconfig` language priority rules.

- `useFcitx5 {}`
  Enables `fcitx5` with the GTK, Hangul, and Mozc addons, and exports the input method variables for SDL, Qt, and XIM clients (`SDL_IM_MODULE` and `QT_IM_MODULE` as session variables, `XMODIFIERS`). `fcitx5` itself is started by its XDG autostart entry, which a UWSM-managed session runs.

- `useFirewall { trustedInterfaces ? [] }`
  Enables the NixOS stateful firewall and trusts all incoming traffic on the specified interfaces.

- `useImpermanence { rootUuid, persistPath ? null, directories ? [], files ? [], enableWipeRoot ? true }`
  Enables `impermanence` and persists `/home`, `/var/log`, `/var/lib/nixos`, `/var/lib/systemd/coredump`, `/var/lib/systemd/timers`, `/etc/machine-id`, plus any extra `directories` and `files`. On a new installation it also creates the home directory of `username` in the still empty `/home`; an existing one keeps its owner and mode.
  When `enableWipeRoot` is true, an initrd service resets `@root` from `@root-blank` on boot and logs diagnostics to `/persist/log/wipe-root.log` on the root filesystem's `@persist` subvolume (`rootUuid`), regardless of `persistPath`. Rather than deleting the previous `@root` immediately, it moves the subvolume to `old_roots/<timestamp>` at the Btrfs top level (normally the time that root was booted) and deletes it at the first boot more than 30 days after the move. If `@root-blank` is absent, the existing `@root` is left intact.
  Persisting `/var/lib/systemd/timers` preserves last-run timestamps for `Persistent=true` timers (such as `nix.gc` and `nix.optimise`) so missed schedules catch up after boot. The root-wipe unit is ordered after `systemd-hibernate-resume.service` so waking from hibernation resumes normally instead of wiping the root subvolume.

- `useMe { hashedPassword ? null, hashedPasswordFile ? null, rootHashedPassword ? null, rootHashedPasswordFile ? null, extraGroups ? [] }`
  Creates the primary user account (`username`) with `wheel` access, disables mutable users, accepts either an inline password hash or a hash file, and optionally configures the `root` password for emergency recovery.

- `useNetworkManager { useWifi ? false, persistPath ? null }`
  Enables NetworkManager with `dns = "none"`, adds the primary user to the `networkmanager` group, and persists `/var/lib/NetworkManager` and `/etc/NetworkManager/system-connections`. Because NetworkManager does not manage `resolv.conf` in this setup, the host must configure DNS separately (e.g., via `networking.nameservers`).
  When `useWifi = true`, enables `iwd` as the Wi-Fi backend, disables Wi-Fi power saving, and additionally persists `/var/lib/iwd`. `iwd` handles wireless association while NetworkManager continues to manage IP addressing and routing.

- `useNtSync {}`
  Loads the `ntsync` kernel module at boot (`boot.kernelModules`) for Wine/Proton NT synchronization primitives.

- `useSuspendUsbOnShutdown { exclude ? [], timeout ? 5 }`
  Puts every USB device into USB suspend when the machine powers off, as Windows does, so devices kept on 5 V standby power turn off their LEDs and USB DACs enter standby (charging over VBUS continues). Linux otherwise only halts the xHCI controllers, leaving devices in their working state through S5.
  Runs as the `ExecStop` of the `suspend-usb-on-shutdown` oneshot, ordered (without default dependencies) before `user.slice` and `systemd-user-sessions.service` so it stops after every user manager, session (compositor, PipeWire), and display manager has exited, and after `systemd-journal-flush.service` so its result still reaches the persistent journal. It acts only while `poweroff.target` or `halt.target` is queued, leaving devices alone on reboot. It sets each device's `power/autosuspend_delay_ms` to 0 and `power/control` to `auto`, then waits up to `timeout` seconds for them to report `suspended` and logs any that stay awake.
  Devices with a disk stay awake: the SCSI layer holds them active, and it may still be mounted at that point. They are not waited for, and neither are hubs, which suspend once everything below them has.
  `exclude` lists lowercase `"vendor:product"` IDs (as printed by `lsusb`) to leave awake.
  Assertions: `exclude` must contain only such IDs, and `timeout` must be a positive integer.

- `useZram { memoryPercent ? 25, priority ? 10 }`
  Enables zram swap with the specified memory percentage and swap priority.

## `modules.hardware`

- `useAmdGpu { enableOverdrive ? false }`
  Loads `amdgpu` in the initrd (`hardware.amdgpu.initrd.enable`), sets the X11 video driver to `amdgpu`, and optionally enables AMD overdrive. Does not enable `hardware.graphics` on its own; import `useGraphics` alongside it.

- `useBluetooth { persistPath ? null }`
  Enables Bluetooth (with `Experimental`, `FastConnectable`, and power-on-boot enabled), enables `upower`, and persists `/var/lib/bluetooth`.

- `useGraphics { enable32Bit ? null }`
  Enables `hardware.graphics`. Leaving `enable32Bit = null` enables 32-bit graphics support on `x86_64` only; pass an explicit boolean to override.

- `useOpenRgb { devices ? [], enableUserAccess ? true, reapplyOnResume ? true, package ? null, waitForHidDevices ? [] }`
  Declaratively sets RGB lighting through OpenRGB. `devices` is applied by the `openrgb-apply` system oneshot at boot and whenever the list changes during `nixos-rebuild switch`; no OpenRGB server keeps running. The oneshot starts OpenRGB, lets it detect the hardware, applies the entries, and exits. Devices that are not listed are left untouched.
  Each entry has the form:

```nix
{
  name = "ENE DRAM";      # required: substring of the device name, case-insensitive
  mode = "static";        # mode name; per device, not per zone
  colors = [ "FF0000" ];  # RRGGBB; one per mode colour, or per LED in per-LED modes
  brightness = 50;        # 0-100, for modes that support it
  speed = 50;             # 0-100, for modes that support it
  zone = 1;               # limits `colors` and `size` to one zone
  size = 30;              # LED count of a resizable zone; requires `zone`
}
```

  `name` matches every device whose name contains it (as printed by `openrgb --list-devices`), so one `"ENE DRAM"` entry covers all matching memory modules. At least one of `mode` or `colors` is required. Mode names come from `openrgb --list-detailed` (for example `"off"`, `"static"`, `"breathing"`, `"rainbow"`, `"direct"`). In per-LED modes such as `"direct"`, the last colour fills the remaining LEDs.
  The OpenRGB CLI exits successfully on most mistakes, so the oneshot also fails when OpenRGB prints an error (unknown device, mode, or zone). A run that hangs is stopped after 30 seconds. Failed runs are repeated after 10 seconds, up to six attempts in total, which covers controllers that probe late at boot. Check status via `journalctl -u openrgb-apply`.
  `waitForHidDevices` lists USB HID controllers as `"vvvv:pppp"` (lowercase hex, as printed by `lsusb`). The oneshot waits for up to 15 seconds until each of them has a `hidraw` node before it starts OpenRGB, which avoids a failed first run and the 10-second retry for a controller that the USB bus enumerates late. Entries in any other form are rejected by an assertion.
  `reapplyOnResume` restarts the oneshot after waking from suspend or hibernation (through `powerManagement.resumeCommands`), since controllers may fall back to their default effect and a resume from hibernation does not rerun boot-time units.
  `enableUserAccess` installs OpenRGB and its udev rules so the logged-in user can run the GUI or CLI without root to explore devices and modes; those rules grant that user access to every I2C/SMBus adapter. Changes made there last only until `openrgb-apply` runs again.
  Loads `i2c-dev`, which DRAM controllers on the chipset SMBus require; the chipset's own SMBus driver (`i2c-piix4` on AMD, `i2c-i801` on Intel) is loaded by the kernel on PCI match. OpenRGB's working files live in `/var/lib/openrgb` and are regenerated from `devices`, so the module adds no persistence entries.
  Assertions: `devices` must be a list of attribute sets using only the keys above; `name` must have at least two characters and not start with a digit; `colors` must be six-digit hex strings; `brightness` and `speed` must be integers from `0` to `100`; `zone` and `size` must be non-negative integers; and `size` requires `zone`.

- `useSensorDriver { driver }`
  Loads the kernel driver of the mainboard's monitoring chip (Super I/O), which reports fan speeds, voltages, and board temperatures in `/sys/class/hwmon`. The kernel does not load these drivers by itself. `sensors-detect` names the one a board needs, for example `"nct6775"` (Nuvoton) or `"it87"` (ITE).
  Assertion: `driver` must be a kernel module name.

## `modules.desktop`

### Top-level exports

- `useGreetd { enableRegreet ? false, regreetCompositor ? "hyprland", regreetPrimaryMonitor ? null, enableAutoLogin ? false, autoLoginSession ? "uwsm-hyprland", enableSilentSession ? enableAutoLogin, waitForBootJobs ? true }`
  Configures `greetd` for either Regreet or automatic login. If both are enabled, autologin takes precedence and Regreet is bypassed, leaving `regreetCompositor` and `regreetPrimaryMonitor` unused.
  Autologin intentionally skips a greeter so the desktop shell's own lock screen (such as DMS with `lockAtStartup`) serves as the initial authentication prompt. When the session ends, whether through a logout or a crash, a new one starts immediately: `default_session` only runs `true`, which makes `greetd` exit, and `services.greetd.restart` starts it again.
  Every login runs as `initial_session`, a standard `logind` user session that supports `logind` lock integration (`loginctl lock-session`, lid-close locking, and shell lock hooks). `greetd` uses it only once per boot, so the module removes `/run/greetd.run`, the file it remembers this by, before each start. After five starts within 60 seconds, for example because the compositor crashes at startup, systemd gives up and `greetd.service` stays failed; log in on another TTY (Ctrl+Alt+F2) and start it by hand (`sudo systemctl restart greetd`).
  The built-in `"uwsm-hyprland"` session runs `Hyprland` itself instead of `start-hyprland`, whose watchdog answers a crash with a new Hyprland in safe mode: without the user's configuration, inside the old session, and impossible to unlock if the screen was locked. The module therefore also sets Hyprland's `misc.disable_watchdog_warning`. To start safe mode by hand, run `Hyprland --safe-mode` on another TTY.
  `autoLoginSession` accepts `"uwsm-hyprland"`, `"hyprland"`, or a custom session command string. `enableSilentSession` wraps the built-in `"uwsm-hyprland"` and `"hyprland"` commands to clear the TTY and route output to the systemd journal via `systemd-cat`; custom session strings and Regreet are not wrapped.
  `waitForBootJobs = false` changes the `greetd` unit from `Type=idle` to `Type=simple`, so the session starts as soon as `greetd`'s own dependencies are ready instead of waiting (for up to 5 seconds) until every other boot job has been dispatched. The built-in `"uwsm-hyprland"` session then also passes `-g -1` to `uwsm start`, which otherwise holds the compositor back until the system reaches `graphical.target` (for up to 60 seconds); the `"hyprland"` session and custom session strings are not changed. Leave it enabled on hosts whose session depends on something that may still be coming up at that point, such as a GPU driver that is not loaded in the initrd.
  `regreetCompositor` accepts `"hyprland"`, `"cage"`, or a custom compositor command. The `"hyprland"` option launches `Hyprland -c /etc/greetd/hyprland.lua` (generated as Lua) and expects Hyprland to be installed by another module. `regreetPrimaryMonitor` (e.g., `{ name = "DP-3"; res = "1920x1080@200"; }`) applies only when `regreetCompositor = "hyprland"` and disables all other outputs while the greeter is active.
  Assertion: at least one of `enableRegreet` or `enableAutoLogin` must be true.

### `modules.desktop.xdgPortal`

- `xdgPortal.useXdgPortal {}`
  Enables `xdg-desktop-portal` without registering a backend. Because NixOS requires `xdg.portal.extraPortals` to be non-empty, pair this with a backend module such as `useHyprlandPortal`.

- `xdgPortal.useHyprlandPortal { useQtTheme ? false, enableGtkFallback ? true }`
  Configures Hyprland as the primary XDG desktop portal backend with an optional GTK fallback (`default = [ "hyprland" "gtk" ]`).
  This module only adds the Hyprland and GTK portal packages itself when `programs.hyprland.enable` is false, since the NixOS Hyprland module otherwise installs them automatically.
  When `useQtTheme = true`, installs the KDE portal and routes the file-chooser interface through KDE so file dialogs respect Qt/Kvantum theming.
  When GNOME Keyring is enabled (`services.useKeyring`), routes the Secret interface to it, which provides sandboxed apps with their encryption key.

### `modules.desktop.defaultApps`

- `defaultApps.useDefaultApps {}`
  Enables `xdg.mimeApps` in Home Manager.

- `defaultApps.useDolphin {}`
  Registers Dolphin as the default handler for folders, which VS Code would otherwise claim. Install Dolphin separately with `programs.useDolphin`.

- `defaultApps.useFirefox { mimeTypes ? [ "application/pdf" "application/xhtml+xml" "x-scheme-handler/http" "x-scheme-handler/https" ] }`
  Registers Firefox as the default handler for the specified MIME types.

- `defaultApps.useHaruna {}`
  Registers Haruna as the default player for the repository's built-in list of audio and video MIME types.

- `defaultApps.useKitty {}`
  Installs a hidden `kitty-shellscript.desktop` entry and registers it as the default handler for shell scripts. Opening a script shows its path in a Kitty terminal and runs it with `sh` after confirmation with `y`, rather than opening it in an editor. The confirmation is there because browsers and file managers also pass downloaded scripts to the default handler.

- `defaultApps.useLibreOffice {}`
  Registers LibreOffice applications as the default handlers for common office and document MIME types.

- `defaultApps.usePeaZip {}`
  Registers PeaZip (`peazip-extract.desktop`) as the default handler for common archive and package MIME types.

- `defaultApps.useVscode { mimeTypes ? [...] }`
  Registers VS Code as the default editor for the specified text, source code, and configuration MIME types.

### `modules.desktop.gtk.theme`

- `gtk.theme.useMatcha { color ? "dark", variant ? "azul", windowOpacity ? 0.85 }`
  Configures the Matcha GTK theme and optional window-transparency CSS.
  Allowed `color` values: `standard`, `light`, `dark`.
  Allowed `variant` values: `aliz`, `azul`, `pueril`, `sea`.
  Assertion: `windowOpacity` must be between `0.0` and `1.0` (transparency CSS is only generated when `< 1.0`).

- `gtk.theme.usePapirusIcon { theme ? "Papirus-Dark" }`
  Configures the Papirus icon theme in Home Manager GTK settings.
  Allowed values: `Papirus`, `Papirus-Dark`, `Papirus-Light`.

### `modules.desktop.qt`

- `qt.useDolphinQtTheme { colorScheme ? "*" }`
  Configures Dolphin's Qt/KDE color scheme via Home Manager. The default `"*"` wildcard defers to the active Qt theme's color scheme.

#### `modules.desktop.qt.theme`

- `qt.theme.useMatcha { color ? "dark", kvantumTranslucentWindows ? true, kvantumBlurring ? true, kvantumPopupBlurring ? true, kvantumReduceWindowOpacity ? 12 }`
  Packages `vinceliuice/Matcha-kde`, installs `qt6ct` and the Qt6 Kvantum style plugin, and configures Qt6 to use the Matcha `sea` Kvantum theme (`Matcha-sea` or `Matcha-sea-dark`; there is no `variant` option, and Qt5 is not configured).
  Sets `QT_QPA_PLATFORMTHEME=qt6ct` and `QT_STYLE_OVERRIDE=kvantum` across the system environment, Home Manager session variables, and systemd user manager, and writes the matching palette into `kdeglobals`. Because these environment variables are defined without priority overrides, combining this module with another module that sets them differently (such as `hyprland.useDarkMode` with its default `qtUseGtkPlatformTheme = true`) causes an evaluation conflict rather than a silent override.
  Allowed `color` values: `light`, `dark` (`standard` is not supported here, unlike `gtk.theme.useMatcha`; any other value fails evaluation).
  Assertion: `kvantumReduceWindowOpacity` must be between `0` and `100`.

- `qt.theme.usePapirusIcon { theme ? "Papirus-Dark" }`
  Installs the Papirus icon theme and configures it for both Qt5 and Qt6 via `qt5ct` and `qt6ct`.
  Allowed values: `Papirus`, `Papirus-Dark`, `Papirus-Light`.

- `qt.theme.useRosePine { variant ? "main", accent ? "rose", useOverlay ? true, kvantumTranslucentWindows ? true, kvantumBlurring ? true, kvantumPopupBlurring ? true, kvantumReduceWindowOpacity ? 12 }`
  Installs and configures the Rosé Pine Kvantum theme, optionally applying a system-wide `nixpkgs` overlay that patches `.kvconfig` files with the `kvantum*` settings (when `useOverlay = false`, the four `kvantum*` arguments have no effect).
  Allowed `variant` values: `main`, `moon`, `dawn`.
  Allowed `accent` values: `rose`, `pine`, `foam`, `gold`, `iris`, `love`.
  Assertion: `kvantumReduceWindowOpacity` must be between `0` and `100`, and invalid `variant` or `accent` values fail evaluation.

### `modules.desktop.logind`

- `logind.useLogind {}`
  Configures `logind` so pressing the power key suspends the system and closing the lid locks the session (on battery, on AC power, and while docked) without suspending.

### `modules.desktop.hyprland`

- `hyprland.appearance { gapSize ? 5, borderSize ? 2, rounding ? 5, activeBorderColor ? "rgb(89b4fa)", inactiveBorderColor ? "rgb(585b70)", enableAnimations ? true, enableBlur ? true, activeOpacity ? 0.94, inactiveOpacity ? 0.86, fullscreenOpacity ? 1.0, blurSize ? 8, blurPasses ? 2 }`
  Applies the repository's default Hyprland window decoration, animation, dwindle, and scrolling layout settings.

- `hyprland.useDankLinux { batteryChargeLimit ? null, clockAmPmBesideTime ? false, enableDisplaySettings ? false, enableWorkspaceApps ? false, fixedSettings ? {}, lockScreenPasswordField ? null, package ? null, session ? {}, settings ? {}, systemdTarget ? null, theme ? null }`
  Enables DankMaterialShell (DMS) via Home Manager. Its settings stay changeable in DMS, except for those fixed from Nix. The `dms` user service always runs with `DMS_DISABLE_POLKIT=1` so DMS does not act as a polkit agent (use `hyprland.useHyprpolkit` instead). Sets Hyprland's `misc.allow_session_lock_restore`, so that DMS can lock again when it is restarted while the session is locked.
  - `batteryChargeLimit`: Accepts an integer from `50` to `100` (or `null` to leave hardware limits unmanaged). Fixes DMS's `batteryChargeLimit` setting (see `fixedSettings`) and enables the `dms-battery-charge-limit` system oneshot service, which applies the threshold at boot and whenever the value changes during `nixos-rebuild switch`. The helper discovers batteries via sysfs (including `macsmc-battery`), writes to `charge_control_end_threshold` or `charge_stop_threshold`, and verifies the applied value. Drivers may round the threshold to one the hardware supports: a lower result is accepted and logged, a higher one is a failure. MacBooks with newer firmware only have a fixed 80% limit, so `90` becomes `80` there; DMS keeps showing the configured value, so set `80` to make both match. Batteries without either sysfs node are skipped; the service fails only if no supported battery is found or if a threshold cannot be verified (attempting to restore prior limits on failure). Failed runs retry every 10 seconds up to six times to accommodate late-probing drivers. Check status via `journalctl -u dms-battery-charge-limit`. This mechanism relies purely on native kernel/hardware thresholds without patching the DMS UI or running a userspace polling loop.
  - `clockAmPmBesideTime`: When `true`, patches DMS's `DClockWidget.qml` so the digital clock face (used by the lock-screen clock with `style = "digital"`, and by digital desktop clock widgets) shows AM/PM on the same line as `hh:mm`, baseline-aligned to its right, instead of on a separate line below. The digits are then sized for one line fewer. When the face also shows seconds, the original layout is kept. The edits match upstream QML exactly, so the build fails if that code changes.
  - `settings`: The starting point for `~/.config/dms/settings.json`. It is written only when that file does not exist yet (or is a link left by an older configuration); after that the file belongs to DMS, and later changes to `settings` have no effect on the machine. To start over, delete the file and activate the configuration again. Include `configVersion`, the DMS settings schema the keys belong to.
  - `fixedSettings`: Settings that always have the value given here. They go into the read-only `~/.config/dms/config.d/90-nix.json`, which DMS reads after `settings.json`. A change made in DMS then lasts at most until it restarts, and the settings window reports it as not saved. Lock settings (`lockAtStartup`, `lockBeforeSuspend`, `loginctlLockIntegration`, `acLockTimeout`, `batteryLockTimeout`, and the others DMS allows) are also written to `/etc/dms/cli-policy.json`, so DMS refuses to change them at all. Only whole top-level keys can be fixed, for example all of `barConfigs`. The build fails for a key that DMS does not know, such as one renamed by an update. Assertion: `configVersion` is not allowed here.
  - `enableDisplaySettings`: Lets the display page of DMS manage the monitors. DMS writes `~/.config/hypr/dms/outputs.lua`, and Hyprland loads it after the `monitors` of `useHyprland`, which stay in effect for everything DMS has not changed. To return to them, empty that file and run `hyprctl reload`. When the option is first turned on, an existing `outputs.lua` that Hyprland did not use before is renamed to `outputs.lua.unused`. Other compositor pages of DMS (layout, cursor, input) have no effect, because Nix manages those settings.
  - `enableWorkspaceApps`: Installs the repository's own DMS plugin "Workspace Apps" (`dank-linux/plugins/workspaceApps`) and turns it on. Add the widget to a bar in the DMS settings. It draws every workspace of one monitor as a Running Apps widget of its own: the icons of its windows, or a dot if it is empty, with the current workspace lifted. Clicking an icon focuses the window, middle-clicking closes it, and right-clicking opens its menu; clicking the rest of a workspace or its dot switches to it, and scrolling steps through the workspaces. The widget shows the monitor its bar is on. For a widget that always shows a particular monitor, add that monitor on the plugin's settings page; it is then offered as a widget of its own. DMS keeps these choices in `~/.config/dms/plugin_settings.json`, and a plugin turned off there stays off. Hyprland only.
  - `session`: Writes DMS session state (such as `wallpaperPath`) to `~/.local/state/dms/session.json`. DMS keeps all of its runtime state in that file (wallpaper, do-not-disturb, night mode, hidden tray icons, dock pins, and more), and declaring any of it makes the whole file a read-only store link, so nothing changed in the shell survives a restart. No host sets it; choose the wallpaper once in DMS instead (`dms ipc call wallpaper set <path>`).
  - `theme`: Writes the provided attribute set to `~/.config/dms/themes/<id>/theme.json` (where `<id>` is `theme.id`; missing `id` fails evaluation) and makes it the initial theme (`currentThemeName` and `customThemeFile` in `settings`). Another theme can be chosen in DMS.
  - `lockScreenPasswordField`: When non-null, patches DMS's `LockAuthWidget.qml` (split out from `LockScreenContent.qml` in DMS 1.7) to customize the password input row's `width`, `height`, `radius`, `backgroundColor`, `backgroundOpacity`, `borderColor`, `focusBorderColor`, and `showLockIcon`. Only the input field row itself is modified, leaving the surrounding ring, avatar, feedback row, screen-width constraints, and style-dependent visibility untouched. Any non-null attribute set patches all eight properties, filling omitted keys from module defaults (`width = 380`, `height = 60`, `radius = 18`, `backgroundColor = "#181818"`, `backgroundOpacity = 0.9`, `borderColor = "#ffffff"`, `focusBorderColor = "#ffffff"`, `showLockIcon = true`) rather than upstream defaults. `width` and `height` must be positive numbers, `radius` non-negative, `backgroundOpacity` between `0` and `1`, colors strings, and `showLockIcon` a boolean. The build fails loudly if upstream QML expressions change; the only exception is the colour name in the background expression, which upstream has renamed before (`surfaceContainerHigh`, then `chipSurface`), so that line is matched by its shape and must still match exactly once.

- `hyprland.useDarkMode { qtUseGtkPlatformTheme ? true }`
  Enables `dconf`, sets the GNOME dark color-scheme preference, and optionally exports `QT_QPA_PLATFORMTHEME=gtk3`.

- `hyprland.useHypridle { timeToScreenOff ? 600, timeToLock ? 900, timeToSuspend ? 1800 }`
  Enables Hypridle with listeners for turning off displays (DPMS), locking the session, and suspending the system.

- `hyprland.useHyprland { enableXWayland ? true, monitors ? null, workspaces ? null, followMouse ? 1, pointerSpeed ? 0, enableMouseAcceleration ? false, disableHardwareCursors ? false, noCursorWarps ? true }`
  Enables Hyprland and UWSM, generates `hyprland.lua` via Home Manager, exports Wayland session variables, and configures monitors, workspaces, input, and cursors. Input method setup is left to `system.useFcitx5`.
  `monitors` takes a list of `hl.monitor` attribute sets (e.g., `{ output = "DP-3"; mode = "1920x1080@200"; position = "0x0"; scale = 1; }`).
  `workspaces` takes a list of `hl.workspace_rule` attribute sets (e.g., `{ workspace = "1"; monitor = "DP-3"; default = true; persistent = true; layout = "master"; }`).
  Sets `services.xserver.enable = enableXWayland` (enabled by default).
  Injects the `hyprLua` helper (`modules/desktop/hyprland/lua-helpers.nix`) into `_module.args` for companion modules.

- `hyprland.useHyprlock {}`
  Enables Hyprlock with the repository's lock-screen theme, registers the `hyprlock` PAM service, and triggers `hyprlock` one second after Hyprland starts so new sessions begin locked.

- `hyprland.useHyprpolkit {}`
  Enables `hyprpolkitagent`.

- `hyprland.useTrayBridge {}`
  Enables `snixembed`.

- `hyprland.useXdgMenu { prefix ? "hyprland-" }`
  Sets `XDG_MENU_PREFIX` and generates an XDG applications menu so non-Plasma sessions can resolve desktop entries and "Open With" associations.

- `hyprland.useXdgUserDirs { createDirectories ? true }`
  Enables Home Manager XDG user directories, exports their session variables, and optionally creates the standard `Desktop`, `Documents`, `Downloads`, `Music`, `Pictures`, and `Videos` directories.

#### `modules.desktop.hyprland.cursors`

- `hyprland.cursors.useRosePineCursor { cursorSize ? 24 }`
  Configures Rosé Pine cursor themes and exports Hyprcursor environment variables.

#### `modules.desktop.hyprland.keybinds`

`key` arguments follow Hyprlang's `"MODS, key"` format (e.g., `"SUPER SHIFT, O"`); a string without a comma (e.g., `"F9"`) binds a bare key with no modifiers.
Helper scripts invoke `hyprctl` from `config.programs.hyprland.package` so they always match the active Hyprland build.

- `hyprland.keybinds.useDefaults { mod ? "SUPER", subMod ? "SUPER SHIFT", workspaceCount ? 7, moveWorkspaceCount ? workspaceCount }`
  Installs the default Hyprland keybind set, including workspace switching/movement and the `hypr-smart-step` helper for moving and resizing tiled or floating windows.
  `mod + 1..workspaceCount` switches to a workspace, and `subMod + 1..moveWorkspaceCount` moves the focused window to a workspace (both counts must be integers from `0` to `9`).
  `hypr-smart-step` steps window position or size by 5% of the focused monitor's effective dimensions (accounting for scale and rotation), falling back to `splitratio` adjustments only on `dwindle` workspaces when a resize is a no-op. `mod + mouse wheel` scrolls columns on `scrolling` workspaces and is ignored on other layouts.

- `hyprland.keybinds.useDankLinuxLauncher { key ? "SUPER, D", package ? null }`
  Binds the DankMaterialShell spotlight launcher (`spotlight toggle` IPC call). When `package = null`, reuses the package configured by `hyprland.useDankLinux` (including any lock-screen patch), requiring `useDankLinux` to be imported alongside it.

- `hyprland.keybinds.useKitty { key ? "SUPER, R" }`
  Binds `kitty`.

- `hyprland.keybinds.useGsrSaveReplay { key ? "ALT, F9" }`
  Binds `gsr-save-replay` (provided by `services.useGpuScreenRecorder`).

- `hyprland.keybinds.useAudioModeToggle { key ? "SUPER, A" }`
  Binds `audio-mode toggle` (provided by `services.pipewire.useAudioModes`).

- `hyprland.keybinds.useHyprshot { key ? "Print" }`
  Binds region screenshot capture to `<key>` and active-window capture to `Alt+<key>` (defaulting to `Print` and `Alt+Print`). Captures are copied directly to the clipboard without saving files to disk. Note that `key` takes a bare key name here; the module supplies the modifiers.

- `hyprland.keybinds.useMediaFunctions { enableMicMute ? true, enableStop ? true, maxVolume ? "1.0", playerctlPackage ? null, sink ? "@DEFAULT_AUDIO_SINK@", source ? "@DEFAULT_AUDIO_SOURCE@", volumeStep ? "5%", wireplumberPackage ? null }`
  Binds standard media and volume keys using `wpctl` and `playerctl`.

- `hyprland.keybinds.useToggleMonitorSetup { settings ? [] }`
  Generates a monitor-toggle helper script for each entry in `settings`, adds the scripts to `home.packages`, and binds each to its configured key (`"SUPER SHIFT, P"` by default).
  Each entry has the form:

```nix
{
  monitorName = "eDP-1";
  defaultSetup = { output = "eDP-1"; mode = "3456x2160@60"; position = "0x0"; scale = 1.6; };
  toggleSetup = { output = "eDP-1"; mode = "3456x2160@120"; position = "0x0"; scale = 1.6; };
  key = "SUPER SHIFT, P";
}
```

  `defaultSetup` and `toggleSetup` are `hl.monitor` attribute sets applied via `hyprctl eval`. The helper compares the monitor's current integer-rounded refresh rate against the `@<rate>` in `toggleSetup.mode`, switching to `defaultSetup` when already at the toggle rate and to `toggleSetup` otherwise.
  Assertion: both setups must specify an explicit `@<rate>` in `mode`, and their rounded refresh rates must differ.

#### `modules.desktop.hyprland.touchpad`

- `hyprland.touchpad.useDefaults {}`
  Applies the repository's default touchpad settings.

#### `modules.desktop.hyprland.touchpad.gestures`

- `hyprland.touchpad.gestures.useWorkspaces {}`
  Enables three-finger horizontal swipe gestures for switching workspaces.

#### `modules.desktop.hyprland.wallpaper`

- `hyprland.wallpaper.useHyprpaper { wallpaper ? null, monitors ? [], wallpapers ? [] }`
  Configures Hyprpaper using either a single `wallpaper` applied across `monitors` or a per-monitor `wallpapers` list (`{ monitor = "DP-3"; path = "/path/to/file"; }`).
  When `wallpapers` is non-empty, it takes precedence over `wallpaper` and `monitors`.
  Assertion: the provided arguments must resolve to at least one wallpaper assignment.

- `hyprland.wallpaper.useLinuxWallpaperEngine { wallpapers, fps ? 60 }`
  Runs Linux Wallpaper Engine as the `linux-wallpaperengine` systemd user service, tied to `graphical-session.target` and in `background-graphical.slice`. It is started again 5 seconds after a crash, and whenever one of the listed displays is connected or switched on again, because the engine sets up its displays only when it starts. `restart-wallpaper` (also a desktop entry) restarts it by hand. Uses SDL's dummy audio driver in silent mode so muted wallpapers do not occupy a PipeWire sink.
  `wallpapers` takes a non-empty list of `{ screen = "DP-3"; wallpaper = "2798192282"; }` entries.
  Assertion: `wallpapers` must not be empty.

#### `modules.desktop.hyprland.windowRules`

- `hyprland.windowRules.useDefaults {}`
  Initializes the Hyprland `window_rule` list as empty (currently adds no rules of its own).

- `hyprland.windowRules.useFixed { class, workspace }`
  Pins windows matching the regex `class` to `workspace`. The four `useFixed*` helpers below wrap this module with preset class patterns.

- `hyprland.windowRules.useFixedDiscord { workspace }`
  Pins Discord windows to `workspace`.

- `hyprland.windowRules.useFixedSpotify { workspace }`
  Pins Spotify windows to `workspace`.

- `hyprland.windowRules.useFixedMopiMopi { workspace }`
  Pins MopiMopi windows to `workspace`.

- `hyprland.windowRules.useFixedVesktop { workspace }`
  Pins Vesktop windows to `workspace`.

- `hyprland.windowRules.useHidden { initialClass, processArgv0, initialTitle ? "", xwayland ? true, workspace ? "hidden" }`
  Quarantines matching windows into an invisible special workspace (`special:<workspace>`) without terminating their process. A window matches only when its display backend (`xwayland`), `initialClass`, `initialTitle`, and `/proc/<pid>/cmdline` `argv[0]` (`processArgv0`) all match exactly; unreadable or missing `/proc` data leaves the window untouched. Set `xwayland = false` for native Wayland windows (including Wine's Wayland driver). `initialClass` and `processArgv0` must be non-empty strings, `initialTitle` may be empty, `xwayland` must be a boolean, and `workspace` (given without the `special:` prefix) may contain only letters, digits, underscores, or hyphens. Use a distinct `workspace` name per `useHidden` instance. Requires `useHyprland`'s `hyprLua` helper.
  Under the hood, a Lua `window.open_early` handler tags verified windows before initial focus or rendering, applying tag-scoped dynamic rules that strip focus, focus-on-activation, opacity, blur, shadows, decorations, and animations. A `window.open` handler then moves the window to `special:<workspace>` silently without relying on static rules that have already evaluated in Hyprland 0.57.
  On config reload, existing matching windows are reconciled immediately, and any tagged window moved out of its reserved workspace is returned to it. If the reserved special workspace is ever revealed (for example via a switcher), a deferred event handler closes it via Hyprland 0.57's Lua monitor API so the invisible overlay cannot intercept clicks on normal workspaces; other special workspaces are unaffected.
  Note: this hides windows visually within Hyprland, not from third-party task switchers, and is not a security boundary.

## `modules.programs`

### `modules.programs.gaming`

- `programs.gaming.useHeroicLauncher {}`
  Installs the Heroic Games Launcher (`pkgs.heroic`), a client for Epic Games, GOG, and Amazon Games libraries.

- `programs.gaming.useLsfgVk {}`
  Installs `lsfg-vk` and `lsfg-vk-ui`.

- `programs.gaming.useLutris {}`
  Installs Lutris.

- `programs.gaming.useMangoHud { enableSessionWide ? false, settings ? {}, settingsPerApplication ? {} }`
  Enables Home Manager's MangoHud module, writes `settings`, and injects MangoHud into Steam's FHS environment.

- `programs.gaming.useProtonplus {}`
  Installs ProtonPlus.

- `programs.gaming.useR2modman {}`
  Installs `r2modman`.

- `programs.gaming.useSteam { enableGamescope ? false, enableProtontricks ? false }`
  Enables Steam alongside optional Gamescope and Protontricks support. When `enableGamescope = true`, Gamescope is installed both system-wide and inside Steam's environment, so `gamescope ... -- %command%` works in launch options. It runs at normal priority: the `cap_sys_nice` wrapper of `programs.gamescope.capSysNice` does not work inside Steam's container.

- `programs.gaming.useWine { isWayland ? false }`
  Installs either the Wayland-enabled Wine build (`wineWow64Packages.waylandFull`) or the full X11 build (`wineWow64Packages.full`).

#### `modules.programs.gaming.ffxiv`

- `programs.gaming.ffxiv.useCactbot {}`
  Installs Chromium webapp launchers for `Cactbot - Raidboss` and `Cactbot - Configuration`.

- `programs.gaming.ffxiv.useFFXIV { enableFileSecret ? false, enableDotNetIPv6 ? true }`
  Installs `xivlauncher-rb`, patching its desktop entry when requested to set `XL_SECRET_PROVIDER=file` and/or `DOTNET_SYSTEM_NET_DISABLEIPV6=1`. By default the launcher saves passwords in the desktop's keyring (`services.useKeyring`), and does not save them if there is none. `enableFileSecret = true` is for sessions without a keyring: it saves them unencrypted in `~/.local/share/dev.goats.xivlauncher/secrets.json`.

- `programs.gaming.ffxiv.useMopiMopi {}`
  Installs a `mopimopi` launcher and desktop entry that opens the MopiMopi overlay in Chromium app mode.

- `programs.gaming.ffxiv.useXivMitmClientRoutes { gateway, interface, ranges ? null }`
  Wraps `xivmitm-nix.nixosModules.client` to route FFXIV client traffic through the specified `gateway` and network `interface`. The route unit first waits, for up to 30 seconds, until `interface` has an IPv4 address: `network-online.target` can be reached before the link is up, and the routes cannot be added without an address.

- `programs.gaming.ffxiv.useXivMitmGateway { listenPort ? 10514, incomingInterface ? null, outgoingInterface ? incomingInterface, clientCidr ? null, portRange ? "1024:65535", ranges ? null, manageDocker ? false, runContainer ? false, ffxivDx11Exe ? null, dataDir ? null, listenAddress ? null, measurePing ? null, webStatistics ? null, extraMitmArgs ? null }`
  Wraps `xivmitm-nix.nixosModules.server` to configure server-side sysctls and `iptables` routing for XivMitmLatencyMitigator. Non-null optional arguments are forwarded to the upstream module, while Docker container management remains disabled by default in favor of manual Compose deployments.

### `modules.programs.shell`

- `programs.shell.useShell {}`
  Adds Bash to `environment.shells` and sets `EDITOR=nano`.

- `programs.shell.useZsh {}`
  Enables Zsh system-wide and sets it as the primary user's login shell. Configures Home Manager Zsh with `oh-my-zsh`, autosuggestions, syntax highlighting, and a store-backed Powerlevel10k configuration, while disabling the redundant system-level `compinit` and prompt initialization.

### Other `modules.programs` exports

- `useAlsaUtils {}`
  Installs the ALSA command-line utilities (`alsa-utils`).

- `useAntigravity {}`
  Installs Google Antigravity (`default`, `google-antigravity-ide`, and `google-antigravity-cli`) from the `antigravity-nix` flake input via `environment.systemPackages`.

- `useAyugram {}`
  Installs AyuGram Desktop.

- `useClaudeCode { oauthTokenFile ? null }`
  Applies the `claude-code` overlay, installs Claude Code, and configures its Home Manager module with the `@owloops/claude-powerline` status line, which is fetched at a pinned version and hash and run with Node.js. Enables `mutableSettings` so `~/.claude/settings.json` remains writable at runtime with declared settings merged in on activation.
  `oauthTokenFile` is the path of a one-line token made by `claude setup-token`, for example `/persist/secrets/claude-token.key`. The installed `claude` is wrapped to read it on every start and set `CLAUDE_CODE_OAUTH_TOKEN` for itself, so only Claude Code and the programs it runs have the token in their environment. This covers every caller that starts the installed `claude` (terminals, T3 Code), but not programs that bring their own copy, such as Claude Desktop, which uses its own sign-in. The file never enters the Nix store; it should be owned by the primary user with mode `0400`, and for users who cannot read it `claude` starts without the variable. A changed token applies from the next start of `claude`. A value that is already set is kept. The variable takes precedence over the `/login` account, and such a token cannot start Remote Control or load claude.ai connectors; `CLAUDE_CODE_OAUTH_TOKEN= claude` uses the login instead.
  Assertion: `oauthTokenFile` must be `null` or an absolute path string.

- `useClaudeDesktop { withFhs ? true, enableWayland ? false, autostart ? false, passwordStore ? null }`
  Applies the `claude-desktop` flake overlay (`aaddrick/claude-desktop-debian`, repackaged from Anthropic's official Linux `.deb`) and installs Claude Desktop. `withFhs = true` selects `claude-desktop-fhs` (bundling `node`, `uv`, `docker`, and common utilities for MCP servers), whereas `false` installs the plain `claude-desktop` package. `enableWayland = true` exports `CLAUDE_USE_WAYLAND=1` so the client runs natively under Wayland. Application state is stored under `~/.config/Claude` (covered by `/home` persistence). `autostart = true` adds `/etc/xdg/autostart/claude-desktop.desktop`, so the app starts in every XDG desktop session (for example the `useHeadlessGui` autologin session). `passwordStore` exports `CLAUDE_PASSWORD_STORE`, which the launcher passes on as `--password-store=<value>` (`basic`, `gnome-libsecret`, `kwallet`, `kwallet5`, or `kwallet6`). Chromium only selects a keyring automatically on desktops it recognises; on others such as Hyprland it falls back to `basic_text`, where the app does not persist its sign-in tokens and asks to sign in again about once a day, so set `"gnome-libsecret"` there alongside `services.useKeyring`.

- `useCodex {}`
  Installs the Codex CLI from the `codex-cli-nix` flake input.

- `useCodexAuth {}`
  Installs a NixOS-compatible wrapper for `codex-auth` `0.2.10` that patches the upstream Linux native binary, supplies Node.js 24 for API token refreshes, and preserves the active `PATH` so it can invoke the Codex CLI.

- `useCodexDesktop { quitOnClose ? false, enableComputerUse ? false }`
  Enables the Codex Desktop Linux Home Manager module from the `codex-desktop` flake input.
  - `quitOnClose = true`: Patches the application so closing the last window exits Codex Desktop instead of hiding it to the system tray.
  - `enableComputerUse = true`: Bundles the local Linux Computer Use backend (applied prior to the optional `quitOnClose` patch), enables AT-SPI accessibility and the `ydotool` daemon with `uinput` support, and grants the primary user access to the daemon socket and `/dev/uinput` for pointer control. After rebuilding and logging back in, enable **Settings → Computer use → Any App** inside Codex Desktop. Does not enable remote control.

- `useCommonTools {}`
  Installs the repository's standard CLI utility set.

- `useChrome {}`
  Installs Google Chrome.

- `useChromium { commandLineArgs ? [], language ? "ko-KR", languageEnvironment ? null, enableWidevine ? false }`
  Enables `programs.chromium` and installs a localized Chromium wrapper. Defaults to exporting `LANGUAGE=ko_KR:ko` and passing `--lang=ko-KR`; setting `language = null` disables both, while `languageEnvironment` can override the `LANGUAGE` environment variable directly. `enableWidevine = true` bundles `pkgs.widevine-cdm` for DRM-protected playback.

- `useDirenv {}`
  Enables Direnv in Home Manager with Bash, Zsh, and `nix-direnv` integration.

- `useDiscord {}`
  Installs Discord with an override that points it at the modules in the Nix store (`localModulesRoot`) and disables its updater, because Discord 1.0.171 no longer finds the modules where nixpkgs stages them. The override is temporary: drop it once NixOS/nixpkgs#596428 has reached `nixos-unstable`. An XWayland/fcitx desktop-entry override for IME behavior is kept commented out in the module.

- `useDolphin { withSilentKdeDeps ? false }`
  Installs KDE Dolphin. When `withSilentKdeDeps = true`, wraps Dolphin with the KService, KDE CLI, and KIO dependencies required for working "Open With" associations outside Plasma while silencing cache-rebuild noise, and rewrites Dolphin's D-Bus (`org.freedesktop.FileManager1`) and systemd user service files so external activations (such as a browser's "Show in Folder") also use the wrapped binary.

- `useEquibop { package ? null }`
  Installs Equibop and registers it as the default handler for `x-scheme-handler/discord`.

- `useFastfetch { beforeModules ? [], afterModules ? [] }`
  Installs Fastfetch and generates its JSON configuration with `beforeModules` and `afterModules` prepended and appended around the repository's default module list.

- `useFirefox { enableWidevine ? false }`
  Enables Firefox. `enableWidevine = true` points Firefox at `pkgs.widevine-cdm` (`MOZ_GMP_PATH` plus the matching preferences) for DRM-protected playback. It is meant for `aarch64-linux`; on `x86_64-linux` Firefox downloads Widevine itself.

- `useGit { name, email }`
  Enables Git and Git LFS in Home Manager, configures the user's commit identity and default branch, and enables the GitHub CLI (`gh`) as the Git credential helper.
  When GNOME Keyring is enabled (`services.useKeyring`), `gh` only uses it while the login keyring is open. While it is locked, for example after an autologin until the lock screen is unlocked, `gh` skips the keyring instead of opening a password window: a token in `~/.config/gh/hosts.yml` still works, and one that is only in the keyring counts as not signed in. Run `gh auth login` with the keyring open, otherwise the token is saved in plain text.

- `useGptOauthServer { host ? "127.0.0.1", port ? 10531, version ? "1.0.1", authFile ? null, models ? null, codexVersion ? null, baseUrl ? null, oauthClientId ? null, oauthTokenUrl ? null, extraArgs ? [] }`
  Installs a `gpt-server` wrapper that runs `npx --yes openai-oauth@${version}` with the configured options and forwards any runtime arguments. Binds to loopback by default; pass `host = "0.0.0.0"` to expose it on the network.
  Assertions: `host` must be a non-empty string, `port` an integer from `1` to `65535`, `models` either `null` or a list of strings, and `extraArgs` a list of strings.

- `useHaruna {}`
  Installs Haruna.

- `useHyprshot {}`
  Installs Hyprshot.

- `useK3b {}`
  Installs K3b.

- `useKcalc { enableWindowsAlias ? false }`
  Installs KCalc and optionally adds a `calc` desktop entry alias (`kcalc-alias.desktop`, because LibreOffice Calc already installs `calc.desktop`).

- `useKitty {}`
  Installs Kitty and manages `kitty.conf` via Home Manager.

- `useKolourpaint { enableWindowsAlias ? false }`
  Installs KolourPaint and optionally adds a `pbrush` desktop entry alias.

- `useLact { enableDaemon ? true, persistPath ? null }`
  Installs LACT. When `enableDaemon = true`, enables `services.lact` (`lactd`) and persists `/etc/lact` to retain GPU fan curves and tuning profiles.

- `useLibreOffice {}`
  Installs a `libreoffice-qt` package whose `libreoffice` command, which its desktop entries start, always uses the Qt6 interface. Outside Plasma, LibreOffice would pick GTK. The look follows the global Qt theme.

- `useMoonlight {}`
  Installs Moonlight Qt.

- `useNixIndex {}`
  Enables `nix-index` in Home Manager with Bash and Zsh integration.

- `useObsidian {}`
  Installs Obsidian.

- `useObsStudio { enableVirtualCamera ? false, enableAmdVaapi ? true, extraPlugins ? [] }`
  Enables OBS Studio with the repository's default plugin bundle plus optional virtual camera, AMD VAAPI, and `extraPlugins` support.

- `usePlayerctl {}`
  Installs `playerctl`, the command-line controller for MPRIS media players. `hyprland.keybinds.useMediaFunctions` calls its own copy by store path and does not need this module; this one puts the command in the system path.

- `usePeaZip {}`
  Installs PeaZip.

- `useShotcut {}`
  Installs Shotcut.

- `useSshClient { settings ? {}, enableDefaultConfig ? false }`
  Enables the Home Manager OpenSSH client and writes host blocks to `programs.ssh.settings`. When `enableDefaultConfig = false`, explicitly populates the legacy Home Manager `Host *` defaults; providing a `"*"` key in `settings` replaces that entire default block rather than merging into it.

- `useSpotify {}`
  Installs the official Spotify client on `x86_64-linux`, or `spotify-qt` paired with `librespot` on `aarch64-linux` (updating `~/.config/kraxarn/spotify-qt.json` in place when present and valid JSON).

- `useTauon {}`
  Installs Tauon Music Box.

- `useThunderbird { package ? null }`
  Enables Thunderbird via the NixOS `programs.thunderbird` module.

- `useVscode {}`
  Installs VS Code.

- `useWaylandUtils {}`
  Installs `wl-clipboard` and `wayland-utils`.

## `modules.services`

### `modules.services.monitoring`

Metrics, logs and alerts of the machine and its Docker containers. All services listen on `127.0.0.1` only and persist their state. The modules are meant to be used together: Alloy collects, Prometheus and Loki store, Grafana shows and alerts.

- `services.monitoring.useAlloy { prometheusUrl ? "http://127.0.0.1:9090", lokiUrl ? "http://127.0.0.1:3100", enableDocker ? true, enableSmart ? true, dropContainerLogs ? [], persistPath ? null }`
  Runs Grafana Alloy, which pushes metrics to `prometheusUrl` and logs to `lokiUrl`, and persists `/var/lib/alloy` (how far each log was read).
  - **Metrics**, by their `job` label: `host` (CPU, memory, disks, network, sensors, systemd services), `containers` (labels `name` and `project`, the Compose project), and `smart` (from the `smartctl` exporter, which `enableSmart` enables).
  - **Logs**, by their `job` label: `journal` (labels `unit`, `scope`, `transport`, `level`; what systemd says about a unit is filed under that unit) and `containers` (labels `container` and `project`). Container output is read through Docker whatever the logging driver is, and stays in Loki when the container is replaced. Lines older than 24 hours are not sent.
  - `dropContainerLogs` is a list of `{ container, expression }`; lines of that container that match the RE2 expression are left out.
  Alloy runs as its own user. With `enableDocker`, that user is in the `docker` group and may read all files (`CAP_DAC_READ_SEARCH`), which the container metrics need for `/var/lib/docker`.
  Assertions: `enableDocker` requires the system Docker daemon (`useDocker` with `isRootless = false`), and `dropContainerLogs` requires `enableDocker`.

- `services.monitoring.useGrafana { adminPasswordFile, secretKeyFile, discordWebhookFile ? null, dashboards ? null, homeDashboard ? null, alertRules ? [], prometheusUrl ? "http://127.0.0.1:9090", lokiUrl ? "http://127.0.0.1:3100", port ? 3000, basePath ? "/", persistPath ? null }`
  Runs Grafana with both data sources and the Logs and Metrics Drilldown apps, and persists `/var/lib/grafana`.
  - The secret files are read through systemd `LoadCredential`, so `root` can own them; Grafana does not start when one is missing. `adminPasswordFile` (user `admin`) only counts when the database is created. `secretKeyFile` is a random string that encrypts the secrets in the database.
  - `dashboards` is a directory of dashboards as JSON. They cannot be saved in the web interface; to change one, export it there and replace the file.
  - `homeDashboard` is the dashboard file that Grafana opens with instead of its own start page.
  - `alertRules` is a list of `{ name, expr, summary, datasource ? "prometheus", for ? "0s" }`. A rule fires for every series that `expr` (PromQL, or LogQL with `datasource = "loki"`) returns with a value above 0. `summary` is a Grafana template, such as `{{ $labels.name }}` or `{{ $values.A.Value }}`. Rules are evaluated every minute.
  - `discordWebhookFile` holds the URL of a Discord webhook that gets a message when an alert fires (again once a day while it lasts) and when it ends. Without it, alerts are only listed in Grafana.
  - `basePath` is the path under which a reverse proxy publishes Grafana, such as `nginx.vhosts.useGrafana`. The proxy has to take it off before it passes a request on.
  Assertions: the secret files must be absolute paths, rule names must be unique and at most 40 letters, digits, spaces or hyphens, and `basePath` must start with a slash.

- `services.monitoring.useLoki { port ? 3100, grpcPort ? 9095, retentionDays ? 90, persistPath ? null }`
  Runs Loki as a single process with file storage, deletes logs older than `retentionDays`, and persists `/var/lib/loki`.

- `services.monitoring.usePrometheus { port ? 9090, retentionDays ? 90, maxSize ? "10GB", persistPath ? null }`
  Runs Prometheus as the receiver of pushed metrics (remote write; it scrapes nothing itself), deletes data older than `retentionDays` or beyond `maxSize`, and persists `/var/lib/prometheus2`.

### `modules.services.nginx`

- `services.nginx.useNginX { upstreams ? {} }`
  Enables Nginx with the repository's recommended gzip, optimization, and proxy defaults.

#### `modules.services.nginx.vhosts`

- `services.nginx.vhosts.useDcbot { path ? "/gal", port ? 28417 }`
  Proxies the dcbot web dashboard (listening on `127.0.0.1:port`) under `path`. The dashboard must be built for the same path (`DCBOT_WEB_BASE`).

- `services.nginx.vhosts.useDeluge { port ? 8112 }`
  Proxies the Deluge Web UI under `/torrent`.

- `services.nginx.vhosts.useGrafana { path ? "/monitor", port ? 3000 }`
  Proxies Grafana (listening on `127.0.0.1:port`) under `path`, which must also be the `basePath` of `monitoring.useGrafana`.

- `services.nginx.vhosts.useSyncthing { port ? 8384 }`
  Proxies the Syncthing Web GUI under `/syncthing` with Syncthing-specific proxy headers.

### `modules.services.pipewire`

- `services.pipewire.usePipewire {}`
  Enables PipeWire with ALSA and PulseAudio support (enabling 32-bit ALSA support on `x86_64` only).
  JACK is not enabled globally, because nixpkgs deprecated `services.pipewire.jack.enable` (it sets a global `LD_LIBRARY_PATH`). Instead the `pw-jack` wrapper is installed, so a JACK program runs on PipeWire when started as `pw-jack <program>`.

- `services.pipewire.useDenoisedMic {}`
  Registers an `rnnoise` filter-chain virtual source named `Noise Canceling Source`.

- `services.pipewire.useLowLatency { quantum ? 64, defaultRate ? 48000, allowedRates ? [ 44100 48000 88200 96000 176400 192000 352800 384000 705600 768000 ], resampleQuality ? 10 }`
  Pins the PipeWire graph to a fixed low-latency buffer size by setting `default.clock.quantum`, `min-quantum`, and `max-quantum` to `quantum` (expressed in frames at `defaultRate` and scaled proportionally at other sample rates). Pinning all three prevents a single client requesting a large buffer from raising latency for the rest of the graph.
  Also lowers the PulseAudio compatibility floor (`pulse.min.req`, `pulse.min.frag`, `pulse.min.quantum`) from the 256-frame default to `quantum` so PulseAudio clients (such as Wine/Proton and SDL titles) can request small buffers.
  `allowedRates` permits dynamic sample-rate switching when the output device is idle; if a persistent stream (such as an effects processor or replay recorder) holds the device open, the graph remains locked to its current rate and resamples other streams at `resampleQuality` (`0`–`14`, compared to PipeWire's default of `4`, applied across native streams, PulseAudio streams, and ALSA nodes).
  Assertions: `quantum` and `defaultRate` must be positive integers, `allowedRates` must be non-empty and contain `defaultRate`, and `resampleQuality` must be between `0` and `14`.

- `services.pipewire.useAudioModes { hifiQuantum ? 1024, hifiMinQuantum ? 256, hifiMaxQuantum ? 2048, hifiStopUserServices ? [] }`
  Installs the `audio-mode` CLI (`audio-mode [gaming|hifi|toggle|status]`) and desktop entries (`Audio Mode: Gaming` and `Audio Mode: Hi-Fi`), sending a desktop notification whenever the active mode changes.
  - **Gaming mode (default after boot):** Uses the baseline PipeWire clock settings configured on the daemon (e.g., from `useLowLatency`) and keeps all background audio user services running.
  - **Hi-Fi mode:** Stops the user units listed in `hifiStopUserServices` (which should include any service holding a persistent audio stream, such as EasyEffects or GPU Screen Recorder) and relaxes the PipeWire clock to `hifiMinQuantum`–`hifiMaxQuantum` (with default `hifiQuantum`). With no persistent streams keeping the sink active, the output device goes idle between tracks and switches natively to each stream's sample rate (for any rate in `allowedRates`) without resampling.
  Switching back to Gaming mode restores the baseline clock settings and restarts the stopped user services. Mode state is stored in `$XDG_RUNTIME_DIR`: a reboot returns to Gaming mode, while a logout keeps the mode as long as the user's systemd manager keeps running (with lingering, which `services.useT3Code` enables, or when the next login follows within seconds). While Hi-Fi mode is active, a systemd drop-in condition prevents the stopped services from auto-restarting, and the `audio-mode` user unit reapplies the Hi-Fi clock settings if PipeWire restarts.
  Assertions: PipeWire must be enabled, `hifiMinQuantum <= hifiQuantum <= hifiMaxQuantum` must all be positive integers, and every entry in `hifiStopUserServices` must end in `.service`.

### Other `modules.services` exports

- `useDocker { isBtrfs ? false, isRootless ? false, containersAsService ? {}, persistPath ? null }`
  With `isRootless = false`, enables the system Docker daemon on boot, optionally selects the `btrfs` storage driver, forwards `containersAsService` to `virtualisation.oci-containers.containers` (using the Docker backend), persists `/var/lib/docker`, and adds the primary user to the `docker` group.
  With `isRootless = true`, enables rootless Docker instead of the system daemon and exports `DOCKER_HOST` for the user. The system service is not started and `/var/lib/docker` is not persisted; rootless state lives under the user's home directory, and `isBtrfs` has no effect. The kernel modules that NixOS loads for the system daemon (`bridge`, `veth`, `br_netfilter`, `xt_nat`) are still loaded, because a rootless daemon cannot load them itself.
  Assertion: `containersAsService` needs the system daemon and cannot be combined with `isRootless = true`.

- `useDeluge { authFile ? null, downloadDir ? null, incompleteDir ? null, webAuthFile ? null, webHost ? "0.0.0.0", webPort ? 8112, allowRemote ? false, persistPath ? null }`
  Enables `deluged` and `delugeweb` in non-declarative mode under the primary user and group, leaves the firewall closed, and persists `/var/lib/deluge`. `downloadDir = null` defaults to `/home/${username}/data/torrents`. With `incompleteDir`, torrents download there and move to `downloadDir` once complete; torrents added before keep their directory.
  On every start, `deluged` sets `allow_remote = allowRemote` and the configured download directory in `core.conf`, resetting any manual changes to those two keys and keeping all other settings (`allowRemote = false` binds the daemon RPC port to loopback, which suffices for the local Web UI; set `true` for remote thin clients). If `authFile` is provided, it is copied to `/var/lib/deluge/.config/deluge/auth` on start.
  If `webAuthFile` (a JSON file containing `pwd_salt` and `pwd_sha1`) is provided, `delugeweb` sets `webHost`, `webPort`, and the password hashes in `web.conf` on every start and keeps its other settings; without `webAuthFile`, only `webPort` is configured.
  If either file is missing or damaged, its Deluge backup (`core.conf.bak`, `web.conf.bak`) is used instead, or else Deluge's defaults.
  Assertion: setting a non-default `webHost` requires `webAuthFile`, as the listen address is written as part of the `webAuthFile` block.
  `upnp` and `natpmp` are set to `false` in `core.conf`, so Deluge does not ask the router to open ports and depends on the peer connections it makes itself.

- `useEasyEffects { preset ? "", extraPresets ? {} }`
  Enables the Home Manager EasyEffects user service and required system `dconf` support. State and presets live under the user's XDG directories (covered by `/home` persistence).
  Assertion: PipeWire must be enabled.

- `useFanCurves { tempSource, curves }`
  Sets fan curves on mainboards with a Nuvoton chip of the `nct6775` driver. The `fan-curves` system oneshot writes them to the chip at boot, after waking from sleep, and whenever they change during `nixos-rebuild switch`. The chip then controls the fans by itself, also when the system hangs. The BIOS puts its own curves back at every boot, and they apply until the oneshot runs. Fans that are not listed keep them, and a fan removed from `curves` returns to its BIOS curve at the next boot.
  `tempSource` is the temperature all listed fans follow, by its label in `sensors` (for example `"SMBUSMASTER 0"`, the CPU temperature on an AMD board). `curves` maps `pwm1` to `pwm7` to a list of points:

```nix
{
  pwm2 = [
    { temp = 55; speed = 30; }   # °C and percent; the speed stays at 30% below 55 °C
    { temp = 85; speed = 100; }  # rises evenly from the point before
  ];
}
```

  Which `pwm` belongs to which header differs by board, and some headers have no speed control. The last point also is the critical temperature of the chip. Check status via `journalctl -u fan-curves`, and the result with `sensors`.
  Assertions: `hardware.useSensorDriver { driver = "nct6775"; }` must be imported; each curve needs two to four points with integers from `0` to `100`, where `temp` rises, `speed` does not fall, and the last `speed` is `100`.

- `useFlatpak { persistPath ? null }`
  Enables Flatpak and persists `/var/lib/flatpak`.

- `useHeadlessGui { output ? null, modeline ? "148.50 1920 2008 2052 2200 1080 1084 1089 1125 +hsync +vsync", rdp ? null }`
  Runs a lightweight X11 desktop on a machine with no monitor: Xorg with Xfce under LightDM, logged in automatically as `username`. It targets apps that must live in a desktop session and be driven remotely, such as Claude Desktop computer use, which injects input through X11 XTEST.
  `output` names the DRM connector holding a dummy HDMI/DP plug (for example `"HDMI-A-2"`). The module then generates an EDID from `modeline` (1920x1080 at 60 Hz by default) through `hardware.display`, passes it as `drm.edid_firmware`, and forces the connector on with `video=<output>:e`, so the session runs on the real GPU even when the plug reports no EDID or a flaky hot-plug signal. With `output = null` the kernel's own detection is used.
  Screen blanking and DPMS are disabled in the X server, the Xfce screensaver and power manager are left out, and the `sleep`, `suspend`, `hibernate`, `hybrid-sleep`, and `suspend-then-hibernate` targets are disabled so the unattended session cannot suspend the machine.
  LightDM runs without a greeter, so a session that ends (a logout, or a crash of the session or Xorg) is replaced by a new one within seconds. After three starts within 30 seconds systemd gives up and `display-manager.service` stays failed until it is started again by hand (`sudo systemctl restart display-manager`).
  `rdp = { samFile; port ? 3389; }` adds the `headless-gui-rdp` systemd user service, which runs FreeRDP's shadow server (`freerdp-shadow-cli`) on the existing display `:0` rather than starting a new session. It binds to `127.0.0.1` only, so clients reach it through an SSH tunnel such as `ssh -L 3389:localhost:3389 <host>`. FreeRDP is built without PAM, so clients authenticate with NLA against `samFile`, which must be readable by the user and hold lines produced by `winpr-hash -u <user> -p <password> -f sam`. The service is part of `graphical-session.target`, restarts on failure, and only starts when `samFile` exists.
  Assertions: `output` must be `null` or a non-empty string; `modeline` must be an XFree86 modeline without its name; `rdp` must be `null` or an attribute set with an absolute `samFile` path; `rdp.port` must be a valid TCP port.

- `useGpuScreenRecorder { window ? "screen", framerate ? 60, replaySeconds ? 300, replayStorage ? "ram", restartReplayOnSave ? false, bitrateMode ? "cbr", bitrate ? 40000, quality ? "high", container ? "mp4", audioSource ? "default_output", makeDateFolders ? false, postSaveScript ? null, outputDir ? null }`
  Enables the NixOS GPU Screen Recorder capability wrapper, configures a replay-buffer systemd user service, and installs the `gsr-save-replay` CLI helper and desktop entry (which signals only the service's main process). `outputDir = null` defaults to `/home/${username}/Videos/replays`. `bitrate` sets the target kbps in `cbr` mode, while `quality` applies to the other bitrate modes.
  Assertions: `framerate` and `bitrate` must be positive integers; `replaySeconds` must be between `2` and `86400`; `replayStorage` must be `"ram"` or `"disk"`; `bitrateMode` must be `"auto"`, `"qp"`, `"vbr"`, or `"cbr"`; and `quality` must be `"medium"`, `"high"`, `"very_high"`, or `"ultra"` whenever `bitrateMode != "cbr"`.

- `useHomeManager { stateVersion ? "25.11", backupCommand ? null }`
  Imports the Home Manager NixOS module, enables `useGlobalPkgs`, `useUserPackages`, and `programs.home-manager`, and configures file-backup handling.

- `useKeyd { settings ? {} }`
  Enables `keyd` and assigns `services.keyd.keyboards = settings`. Also tells libinput, in `/etc/libinput/local-overrides.quirks`, to treat the virtual keyboard of `keyd` as built in, so that disabling the touchpad while typing keeps working on laptops. libinput reads the file when the session starts.

- `useKeyring { unlockPamServices ? [], enableSeahorse ? false, enableSshAgent ? true, unencryptedLoginKeyring ? false }`
  Enables GNOME Keyring as the Secret Service (`org.freedesktop.secrets`) used by browsers, Electron apps, git credential helpers, and IDEs. The NixOS module already adds `pam_gnome_keyring` to the `login` PAM service, so any service that includes `login` (for example greetd) starts the daemon at login.
  `unlockPamServices` adds `pam_gnome_keyring` to further PAM services, so that authenticating there with the login password unlocks the login keyring. A service name that does not exist yet is created with the NixOS default rules; for example `"dankshell"` creates `/etc/pam.d/dankshell`, which the DMS lock screen then uses instead of its generated per-user PAM file. A session that starts without a password, such as greetd autologin, leaves the keyring locked until such a service sees the password. A service whose rules only include another service (greetd includes `login`) is not changed by this.
  `enableSeahorse` installs Seahorse to view and manage keyrings. `enableSshAgent` keeps the GCR SSH agent that comes with gnome-keyring, which sets `SSH_AUTH_SOCK` in the systemd user environment.
  `unencryptedLoginKeyring = true` is for unattended autologin sessions: when `~/.local/share/keyrings/login.keyring` does not exist, a Home Manager activation step creates an empty login keyring without a password (and a `default` alias pointing at it if none exists). The keyring is then always unlocked and its secrets are stored in plain text, protected only by file permissions. An existing login keyring is left untouched.
  Keyrings live in `~/.local/share/keyrings` under the persisted `/home`, so no persistence entries are added.
  Assertions: `unlockPamServices` must be a list of strings; `unencryptedLoginKeyring` must be a boolean.

- `useLibinput {}`
  Enables `libinput`.

- `useRemovableStorageAutoMount { mountOnMedia ? false, notify ? true, tray ? "auto" }`
  Enables `udisks2` and the Home Manager `udiskie` user service for automatic removable-media mounting. Mounts under `/run/media/$USER` by default, or under `/media` when `mountOnMedia = true`.

- `useRtkit {}`
  Enables `rtkit` (RealtimeKit).

- `useSamba { directories ? {}, persistPath ? null }`
  Enables Samba, exports one share per entry in `directories` (e.g., `{ data = "/home/rflxn/data"; }`) with ownership forced to the primary user and group, and persists `/var/lib/samba`.
  Assertion: `directories` must not be empty.

- `useSpotifySoloist { keyFile, deviceName ? null, initialVolume ? null, pipewireDevice ? null, cacheSize ? null, websocketAddress ? null, verbose ? false, extraArgs ? [] }`
  Runs Spotify Soloist (headless Spotify Connect receiver) as a `spotify-soloist` systemd user service bound to `graphical-session.target` so audio routes through the user's PipeWire session (bypassing the upstream `services.soloist` NixOS module, which requires system-wide PipeWire). Also installs the `soloist` CLI (`soloist ctl`).
  Reads the Soloist developer API key from `keyFile` at service startup (must be readable by the primary user) and defaults `deviceName` to `networking.hostName`. The client logs in only once, so the service first waits, without a time limit, until Spotify's servers resolve. Runtime state and cache live under `~/.local/share/soloist` and `~/.cache/soloist` (covered by `/home` persistence).
  Assertions: `keyFile` must be an absolute path string (Nix path literals are rejected), the resolved device name must be a non-empty string, `initialVolume` must be `0`–`100`, `pipewireDevice` must be `null` or a non-empty string, `cacheSize` must be `0` or `>= 100`, `websocketAddress` must match `ADDR:PORT`, `verbose` must be a boolean, `extraArgs` must be a list of strings, and PipeWire must be enabled.
  Spotify's builds stop working 90 days after their build date, so `nixpkgs` has to be updated before that. The journal shows the days left at every start (`journalctl --user -u spotify-soloist`); an expired build ends with exit status 10 and is not restarted.

- `useSsh { persistPath ? null, allowPasswordLogin ? false }`
  Enables OpenSSH, disables root login, and persists every key in `services.openssh.hostKeys`. `allowPasswordLogin` controls both `PasswordAuthentication` and `KbdInteractiveAuthentication` (`false` enforces key-only authentication).

- `useSyncthing { devices ? {}, folders ? {}, serviceLevel ? "user", webHost ? "127.0.0.1", webPort ? 8384, persistPath ? null }`
  Enables Syncthing either as a Home Manager user service (`serviceLevel = "user"`) or as a NixOS system service running under the primary user (`serviceLevel = "system"`, which creates and persists `/var/lib/syncthing`; any other `serviceLevel` fails evaluation).
  The Web GUI binds to loopback by default; configure GUI credentials inside Syncthing before exposing `webHost`, as this module does not declare GUI authentication.
  It does not ask the router to open ports (`natEnabled = false`, which also turns off STUN): devices find each other on the LAN, and elsewhere connect over Tailscale or a relay. With `serviceLevel = "user"`, Home Manager resets every other global Syncthing option changed in the Web GUI to its default on each start.
  `devices` and `folders` are forwarded to Syncthing's declarative settings, where `folders` entries have the form:

```nix
{
  development = {
    id = "development";
    path = "/home/rflxn/development";
    devices = [ "rflxn-server" ];
  };
}
```

  Note: `persistPath` applies only when `serviceLevel = "system"`.

- `useT3Code { port ? 3773, tailnetAccess ? "http", defaultPermissionMode ? "auto", enableConnect ? false, enableDesktopApp ? false }`
  Runs the T3 Code server, which drives the coding agents installed on the host (Claude Code, Antigravity, Codex) from a browser, the desktop app, or a phone. The package comes from the `nixpkgs-t3code` flake input, wrapped with the host's own `chromium`, `cloudflared`, `gh`, and `git`; `gh` is the one from `programs.useGit` if the host has it.
  The server is the `t3code` systemd user service of the primary user, who gets lingering enabled so that it starts at boot. It uses that user's logins and finds the agent CLIs on the system and user profiles (expects `programs.useClaudeCode`, `programs.useAntigravity`, or `programs.useCodex` on the host). Antigravity needs its own sign-in inside T3 Code. A rebuild does not restart it, because that would interrupt the agents: when `nixos-rebuild switch` lists `t3code.service` under "NOT restarting", run `systemctl --user restart t3code` once they are idle. Until then the old server keeps its version, port, and policy, so turning `enableConnect` off, for example, only takes effect with the restart.
  The server listens on `127.0.0.1:port` only. `tailnetAccess` publishes it through Tailscale Serve with the `t3code-tailnet` system service: `"http"` on `port`, `"https"` on 443 (needed by `app.t3.codes`, and requires HTTPS certificates to be enabled for the tailnet), or `null` for no remote access. `t3-pair-tailnet` prints a one-time link to pair a device over that address and passes its arguments on to `t3 auth pairing create`.
  `/etc/t3code/policy.json` sets the permission mode that new threads start with (`defaultPermissionMode`, which can still be changed per thread), turns off telemetry and self-updates, and blocks T3 Connect unless `enableConnect = true`.
  `enableConnect` allows T3 Connect, which reaches the server through a T3 account and a Cloudflare tunnel rather than the tailnet; phone push notifications only work through it. nixpkgs builds T3 Code without the public identifiers this needs, so the option rebuilds the package locally with the ones in upstream's `.env.example`. To turn it on, run `t3 connect link` on the host, then `systemctl --user restart t3code`, and check with `t3 connect status`. Do not run `t3 connect` or `t3 up` on their own, because they install a separate background service. Every device signed in to the account can control the host, unless "Require approval for new devices" is on.
  `enableDesktopApp` installs the desktop app (`t3code-desktop`) as well; otherwise only the `t3` command is installed. The app normally starts its own server on `~/.t3` and refuses to open while the `t3code` service holds it, so its launcher is wrapped to set `localEnvironmentEnabled = false` in `~/.t3/userdata/desktop-settings.json` (the "Local environment" switch) on every start, leaving the other keys alone. Turning that switch on in the app shows an error once; opening the app again recovers. Pair the app once with the local server (`t3 pair`) and with any other host.
  State lives in `~/.t3`, covered by the persisted `/home`, so the module adds no persistence entries.
  Assertions: `port` must be a valid TCP port; `tailnetAccess` must be `null`, `"http"`, or `"https"` and needs `services.useTailscale`; `defaultPermissionMode` must be `"approval-required"`, `"auto-accept-edits"`, `"auto"`, or `"full-access"`; `enableConnect` and `enableDesktopApp` must be booleans.

- `useTailscale { persistPath ? null, enableSystemTray ? false, openFirewall ? false }`
  Enables Tailscale, optionally opens its UDP port in the firewall, optionally starts a user system-tray service (`--operator=${username}`), and persists `/var/lib/tailscale`.

- `useTossAssistant { tokenFile, host ? "0.0.0.0", port ? 7881, openFirewall ? false, enableChat ? true, enableClaudeCode ? true, enableAgy ? false, defaultProvider ? "claude-code", defaultModel ? null, defaultEffort ? "low", voiceModelPath ? null, voiceThreads ? 4, voiceInt8Bert ? true, voiceLength ? 1.0, persistPath ? null }`
  Imports `nixosModules.toss-assistant` from the `toss-connector` flake input and enables `services.toss-assistant`, the server side of the TOSS deck's assistant: it finds the face in the deck's front camera frames and, with `enableChat`, relays the chat of the deck and the toss-connector web console to an LLM.
  The service runs as the primary user so the chat providers use that user's logins: Claude Code (`enableClaudeCode`, expects `programs.useClaudeCode` on the host) and the Antigravity CLI (`enableAgy`, expects `programs.useAntigravity`, which provides `/run/current-system/sw/bin/agy`). `defaultProvider` (`"claude-code"` or `"agy"`), `defaultModel` and `defaultEffort` (`"low"` to `"max"`) apply until a choice is made from the chat window.
  `tokenFile` is the shared token file (one line, the same value as `token` in the deck's `assistant.json`); it is read through systemd `LoadCredential` and never copied to the Nix store. Clients are checked against that token only and connect over plain `ws://`, so the port should stay inside a trusted network.
  `voiceModelPath` enables speech: the server synthesizes the replies and streams audio and per-character timestamps to the chat window. It is the absolute path of a folder that holds one folder per model: Style-Bert-VITS2 exports (upstream's `sbv2_export.py`), Qwen3-TTS ONNX folders (`qwen3_quantize.py`), and CTC alignment models (`ctc_export.py`). A single model folder also works. The backend and model are picked in the chat window. The models stay on the host rather than in the Nix store and must be readable by the primary user; `null` leaves speech off.
  `voiceThreads` sets the CPU threads of the speech and alignment models. Two options apply to Style-Bert-VITS2 only: `voiceInt8Bert` selects the int8-quantized BERT (faster on the CPU, slightly different intonation), and `voiceLength` scales the speaking length (larger is slower).
  Persists `/var/lib/toss-assistant` (chat history, memory, provider and voice choices, and any voice models placed under it), owned by the primary user.
  Assertions: `tokenFile` must be an absolute path; `voiceModelPath` must be null or an absolute path and needs `enableChat`. The upstream module adds its own: the default provider must be enabled, and chat needs at least one provider.

- `useTossConnector { autostart ? true, enableConsole ? true, path ? [], settings ? null }`
  Imports the NixOS module from the `toss-connector` flake input (the touch-oriented-stream-shell repository) and enables `programs.toss-connector`, the PC-side daemon and CLI that links this machine to a TOSS deck.
  Installs the `toss-connector` command (`toss-connector pair`, `toss-connector console`, and so on). With `autostart`, it also runs as a systemd user service started with `graphical-session.target`; without it, only the package is installed.
  `enableConsole` controls the web console, which listens on `127.0.0.1:7880` only. `path` adds packages to the service's `PATH` for registered commands, on top of the system and user profiles.
  `settings` is passed to `programs.toss-connector.config` (`{ strict ? true; permissions ? [ ]; commands ? [ ]; }`) and deployed as `/etc/toss-connector/managed.json`; the build fails on unknown permissions or malformed commands. `null` leaves permissions and commands to the user through the CLI or the web console.
  The connector opens the connection to the deck itself (TCP 7879), so no firewall port is needed. Keys, pairings, and console tokens live in `~/.config/toss-connector`, covered by the persisted `/home`, so the module adds no persistence entries.

- `useVscodeServer {}`
  Imports `nixos-vscode-server` and enables the VS Code Server service.

## Internal Helpers and Non-Exported Files

The following files are internal implementation details and are not exported under `modules`:

- `modules/desktop/default-apps/utils.nix`
  Provides the `mkMimeDefaults` and `mkMimeApps` helpers.

- `modules/services/nginx/vhosts/port-redirect-helper.nix`
  Shared reverse-proxy helper used by the dcbot, Deluge and Syncthing vhost modules.

- `modules/desktop/qt/theme/matcha-kdeglobals.nix`
  `kdeglobals` color-scheme data written by `qt.theme.useMatcha`.

- `modules/desktop/qt/theme/kvantum.nix`
  Pieces shared by `qt.theme.useMatcha` and `qt.theme.useRosePine`: the install-phase fragment that sets the Kvantum window effect keys, the `home.file` entries that select a theme, and the `kvantumReduceWindowOpacity` assertion.

- `modules/programs/gaming/ffxiv/chromium-webapp.nix`
  Helper that builds a Chromium `--app` launcher with an isolated profile directory and desktop entry (used by `useCactbot` and `useMopiMopi`).

- `modules/desktop/hyprland/lua-helpers.nix`
  Defines the `hyprLua` helper set (`bind`, `bindWith`, `execBind`, `execBindWith`, `onStart`, `toLua`, `lua`, `keyFromHyprlang`), imported by `hyprland.useHyprland` and exposed via `_module.args.hyprLua`.

- `modules/services/syncthing/system-service.nix` and `modules/services/syncthing/user-service.nix`
  Internal branches selected by `useSyncthing` based on `serviceLevel`.

Non-Nix assets read by their neighboring modules are also internal: `dank-linux/battery-charge-limit.py` and `window-rules/hidden.lua` under `modules/desktop/hyprland`; and `claude-code/claude-powerline.json`, `kitty/kitty.conf`, and `shell/zsh/p10k.zsh` under `modules/programs`.

## Current API Constraints

- `services.useSyncthing.persistPath` only takes effect when `serviceLevel = "system"`.
- `hyprland.useHyprlock`, all `hyprland.keybinds.*` modules, `hyprland.wallpaper.useLinuxWallpaperEngine`, and `hyprland.windowRules.useHidden` require `hyprland.useHyprland` in the same host.
- `hyprland.keybinds.useDankLinuxLauncher` with `package = null` requires `hyprland.useDankLinux`.
- `hyprland.keybinds.useAudioModeToggle` and `hyprland.keybinds.useGsrSaveReplay` bind commands installed by `services.pipewire.useAudioModes` and `services.useGpuScreenRecorder`; without those modules the keys do nothing.
- `services.useT3Code` requires `services.useTailscale` unless `tailnetAccess = null`.
- `services.useDeluge.webHost` only takes effect when `webAuthFile` is set.
- `services.useFanCurves` requires `hardware.useSensorDriver { driver = "nct6775"; }` and only supports chips of that driver.
- `hardware.useAmdGpu` does not enable `hardware.graphics`; import `hardware.useGraphics` alongside it.
- `qt.theme.useRosePine`'s `kvantum*` arguments only take effect when `useOverlay = true`.
