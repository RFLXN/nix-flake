{ }:
{ pkgs, ... }:
/*
for wayland ime bug fixing

let
  discord-ime = pkgs.discord.overrideAttrs (_old: {
    desktopItem = pkgs.makeDesktopItem {
      name = "discord";
      desktopName = "Discord";
      exec = "env NIXOS_OZONE_WL= GTK_IM_MODULE=fcitx Discord --ozone-platform=x11 %U";
      icon = "discord";
      startupWMClass = "discord";
      genericName = pkgs.discord.meta.description or "Internet Messenger";
      categories = [ "Network" "InstantMessaging" ];
      mimeTypes = [ "x-scheme-handler/discord" ];
    };
  });
in
*/
let
  # Discord 1.0.171 dropped its legacy module updater, so it no longer looks
  # in ~/.config/discord/<version>/modules, where nixpkgs stages the modules,
  # and dies with "Cannot find module 'discord_desktop_core'". Point it at the
  # modules in the store instead, exactly as NixOS/nixpkgs#596428 does. Drop
  # this override once that change has reached nixos-unstable.
  discord = pkgs.discord.override {
    unwrappedDiscord = pkgs.discord.unwrappedDiscord.overrideAttrs (old: {
      nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.jq ];
      postInstall = (old.postInstall or "") + ''
        for app in $out/opt/*/; do
          jq --arg root "''${app}modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
            "$app/resources/build_info.json" > build_info.json
          install -m444 build_info.json "$app/resources/build_info.json"
        done
      '';
    });
  };
in
{
  environment.systemPackages = [ discord ];
}
