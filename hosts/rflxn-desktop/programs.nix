{ modules, shared, username, ... }: {
  imports = with modules.programs; [
    (gaming.useHeroicLauncher {})
    (gaming.useLsfgVk {})
    (gaming.useLutris {})
    (gaming.useMangoHud {
      settings = {
        fps = true;
        frametime = false;
        gpu_stats = false;
        cpu_stats = false;
        ram = false;
        vram = false;
      };
    })
    (gaming.useProtonplus {})
    (gaming.useR2modman {})
    (gaming.useSteam { enableGamescope = true; enableProtontricks = true; })
    (gaming.useWine { isWayland = true; })
    (gaming.ffxiv.useCactbot {})
    (gaming.ffxiv.useFFXIV { enableFileSecret = true; enableDotNetIPv6 = false; })
    (gaming.ffxiv.useMopiMopi {})
    (gaming.ffxiv.useXivMitmClientRoutes {
      gateway = "192.168.100.100";
      interface = "eno1";
    })
    (shell.useShell {})
    (shell.useZsh {})
    (useAlsaUtils {})
    (useAyugram {})
    (useClaudeCode { oauthTokenFile = "/persist/secrets/claude-token.key"; })
    # Hyprland is not a desktop Chromium picks a keyring for, so name it here;
    # otherwise the sign-in tokens are never saved (see `useKeyring`).
    (useClaudeDesktop { passwordStore = "gnome-libsecret"; })
    (useCodex {})
    (useCodexAuth {})
    (useCodexDesktop {
      quitOnClose = true;
      enableComputerUse = true;
    })
    (useAntigravity {})
    (useCommonTools {})
    (useChromium {})
    (useDirenv {})
    (useDiscord {})
    (useDolphin { withSilentKdeDeps = true; })
    (useFastfetch {
      beforeModules = [
        { type = "custom"; format = "RFLXN's Desktop"; outputColor = "light_green"; }
        { type = "custom"; format = "https://github.com/RFLXN/nix-flake"; outputColor = "dim_white"; }
      ];
    })
    (useFirefox {})
    (useGit shared.git)
    (useHaruna {})
    (useHyprshot {})
    (useK3b {})
    (useKcalc { enableWindowsAlias = true; })
    (useKitty {})
    (useKolourpaint { enableWindowsAlias = true; })
    (useLact {})
    (useLibreOffice {})
    (useMoonlight {})
    (useNixIndex {})
    (useObsidian {})
    (useObsStudio {})
    (usePeaZip {})
    (usePlayerctl {})
    (useShotcut {})
    (useSshClient {
      settings.rflxn-server = {
        HostName = "rflxn-server";
        User = username;
        IdentityFile = "~/.ssh/id_ed25519_rflxn_server";
        IdentitiesOnly = true;
      };
    })
    (useSpotify {})
    (useTauon {})
    (useThunderbird {})
    (useVim {})
    (useVscode {})
    (useWaylandUtils {})
    (useGptOauthServer {})
  ];
}
