{
  mkSystem = { inputs, modules, shared }:
    inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";

      specialArgs = {
        inherit shared modules;
        inherit (inputs)
          impermanence
          home-manager
          lanzaboote
          distro-grub-themes
          claude-code
          claude-desktop
          codex-cli-nix
          codex-desktop
          antigravity-nix
          dank-material-shell
          xivlauncher-rb
          nixpkgs-t3code
          xivmitm-nix
          toss-connector;
        inherit (shared) username;
        defaultPersistPath = "/persist";
      };

      modules = [
        ./configuration.nix
      ];
    };
}
