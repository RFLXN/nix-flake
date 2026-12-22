{
  mkSystem = { inputs, modules, shared }:
    inputs.nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";

      specialArgs = {
        inherit shared modules;
        inherit (inputs)
          impermanence
          home-manager
          vscode-server
          codex-cli-nix
          claude-code
          claude-desktop
          antigravity-nix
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
