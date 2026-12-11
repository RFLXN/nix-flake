{
  color ? "dark",
  kvantumTranslucentWindows ? true,
  kvantumBlurring ? true,
  kvantumPopupBlurring ? true,
  kvantumReduceWindowOpacity ? 12,
}:
{ lib, pkgs, username, ... }:
let
  kvantum = import ./kvantum.nix { inherit lib; };

  kvantumThemes = {
    light = "Matcha-sea";
    dark = "Matcha-sea-dark";
  };
  colorSchemeFiles = {
    light = "MatchaSea.colors";
    dark = "MatchaSeaDark.colors";
  };
  kdeglobalsColorSchemes = import ./matcha-kdeglobals.nix;
  # The theme name becomes a home.file attribute name, which is forced before
  # module assertions are reported, so an invalid color has to throw here.
  kvantumTheme =
    kvantumThemes.${color}
      or (throw "qt.theme.useMatcha: color must be one of \"light\" or \"dark\".");
  colorSchemeFile = colorSchemeFiles.${color};

  # The same variables are needed by PAM logins, Home Manager shells, and
  # systemd user services (for apps started by the shell or launcher).
  qtSessionVariables = {
    QT_QPA_PLATFORMTHEME = "qt6ct";
    QT_STYLE_OVERRIDE = "kvantum";
  };

  matchaKde = pkgs.stdenvNoCC.mkDerivation {
    pname = "matcha-kde";
    version = "0-unstable-2020-08-14";

    src = pkgs.fetchFromGitHub {
      owner = "vinceliuice";
      repo = "Matcha-kde";
      rev = "a3b247bcd6a4892d6b56716ecd495bb6c542fd4f";
      hash = "sha256-f4dlZWjo76U0u0nEbdDnFzlprTi1HgVeoo8Mxi9VsCA=";
    };

    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p \
        "$out/share/Kvantum" \
        "$out/share/aurorae/themes" \
        "$out/share/color-schemes" \
        "$out/share/plasma/desktoptheme" \
        "$out/share/plasma/look-and-feel" \
        "$out/share/sddm/themes" \
        "$out/share/wallpapers/Matcha"

      cp -R Kvantum/* "$out/share/Kvantum/"
      cp -R aurorae/* "$out/share/aurorae/themes/"
      cp -R color-schemes/*.colors "$out/share/color-schemes/"
      cp -R plasma/desktoptheme/* "$out/share/plasma/desktoptheme/"
      cp -R plasma/look-and-feel/* "$out/share/plasma/look-and-feel/"
      cp -R sddm/Matcha "$out/share/sddm/themes/"
      cp -R wallpaper/*.jpg "$out/share/wallpapers/Matcha/"

      ${kvantum.patchKvconfigs {
        translucentWindows = kvantumTranslucentWindows;
        blurring = kvantumBlurring;
        popupBlurring = kvantumPopupBlurring;
        reduceWindowOpacity = kvantumReduceWindowOpacity;
      }}
      runHook postInstall
    '';

    meta = with lib; {
      description = "Matcha theme for KDE Plasma and Kvantum";
      homepage = "https://github.com/vinceliuice/Matcha-kde";
      license = licenses.gpl3Only;
      platforms = platforms.linux;
    };
  };

  # matchaKde itself is only referenced by store path below; nothing reads it
  # from a profile.
  qtThemePackages = with pkgs; [
    qt6Packages.qt6ct
    qt6Packages.qtstyleplugin-kvantum
  ];
in
{
  assertions = [
    (kvantum.opacityAssertion "qt.theme.useMatcha" kvantumReduceWindowOpacity)
  ];

  environment.sessionVariables = qtSessionVariables;

  environment.systemPackages = qtThemePackages;

  home-manager.users.${username} = {
    home.sessionVariables = qtSessionVariables;
    systemd.user.sessionVariables = qtSessionVariables;

    qt = {
      enable = true;

      qt6ctSettings = {
        Appearance = {
          style = "kvantum";
          color_scheme_path = "${matchaKde}/share/color-schemes/${colorSchemeFile}";
        };
      };

      kde.settings.kdeglobals = kdeglobalsColorSchemes.${color};
    };

    home.file = kvantum.themeFiles kvantumTheme "${matchaKde}/share/Kvantum/${kvantumTheme}";
  };
}
