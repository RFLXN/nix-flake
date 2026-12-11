# Pieces shared by the Kvantum theme modules in this directory.
{ lib }:
{
  # Shell fragment for an installPhase: sets the window effect keys in every
  # .kvconfig under $out/share/Kvantum.
  patchKvconfigs =
    {
      translucentWindows,
      blurring,
      popupBlurring,
      reduceWindowOpacity,
    }:
    ''
      find "$out/share/Kvantum" -type f -name '*.kvconfig' | while read -r cfg; do
        sed -i -E \
          -e "s/^translucent_windows=.*/translucent_windows=${lib.boolToString translucentWindows}/" \
          -e "s/^blurring=.*/blurring=${lib.boolToString blurring}/" \
          -e "s/^popup_blurring=.*/popup_blurring=${lib.boolToString popupBlurring}/" \
          -e "s/^reduce_window_opacity=.*/reduce_window_opacity=${toString reduceWindowOpacity}/" \
          "$cfg"
      done
    '';

  # home.file entries that select `theme` and link its files from `source`.
  themeFiles = theme: source: {
    ".config/Kvantum/kvantum.kvconfig".text = ''
      [General]
      theme=${theme}
    '';

    ".config/Kvantum/${theme}" = {
      inherit source;
      recursive = true;
    };
  };

  opacityAssertion = moduleName: value: {
    assertion = value >= 0 && value <= 100;
    message = "${moduleName}: kvantumReduceWindowOpacity must be between 0 and 100.";
  };
}
