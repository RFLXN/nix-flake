{ enableWidevine ? false }:
{ pkgs, lib, ... }: {
  programs.firefox = {
    enable = true;

    # Mozilla offers no Widevine download for aarch64-linux, so point Firefox at
    # the copy from nixpkgs and keep it from looking for updates.
    autoConfig = lib.mkIf enableWidevine ''
      pref("media.gmp-widevinecdm.version", "system-installed");
      pref("media.gmp-widevinecdm.visible", true);
      pref("media.gmp-widevinecdm.enabled", true);
      pref("media.gmp-widevinecdm.autoupdate", false);
      pref("media.eme.enabled", true);
    '';
  };

  environment.variables = lib.mkIf enableWidevine {
    MOZ_GMP_PATH = "${pkgs.widevine-cdm}/gmp-widevinecdm/system-installed";
  };
}
