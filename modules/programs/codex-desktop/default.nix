{ quitOnClose ? false, enableComputerUse ? false }:
{ config, lib, pkgs, username, codex-desktop, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;
  basePackage = codex-desktop.packages.${system}.codex-desktop.override {
    enableComputerUseUi = enableComputerUse;
  };
  withQuitOnClose =
    package:
    package.overrideAttrs (old: {
      pname = "${old.pname}-quit-on-close";

      nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
        pkgs.gnugrep
      ];

      postInstall = (old.postInstall or "") + ''
        resources_dir="$out/opt/codex-desktop/resources"
        app_dir="$TMPDIR/codex-desktop-quit-on-close"
        ordering_file="$TMPDIR/codex-desktop-quit-on-close.ordering"

        ${pkgs.asar}/bin/asar extract "$resources_dir/app.asar" "$app_dir"

        # Closing the last window runs, in minified form:
        #   if(isWindowsOrLinux&&this.options.canHideLastWindowToTray?.()===!0){event.preventDefault(),window.hide();return}
        # Quit there instead of hiding, whether or not there is a tray. An update of
        # the application can change this code; the build then stops here.
        close_pattern='if\([A-Za-z_$][A-Za-z0-9_$]*&&this\.options\.canHideLastWindowToTray\?\.\(\)===!0\)\{[A-Za-z_$][A-Za-z0-9_$]*\.preventDefault\(\),[A-Za-z_$][A-Za-z0-9_$]*\.hide\(\);return\}'
        close_matches="$TMPDIR/codex-desktop-quit-on-close.matches"
        ${pkgs.gnugrep}/bin/grep -roE --include='*.js' \
          -- "$close_pattern" "$app_dir" > "$close_matches" || true
        close_implementation_count="$(${pkgs.coreutils}/bin/wc -l < "$close_matches")"
        if [ "$close_implementation_count" -ne 1 ]; then
          echo "useCodexDesktop: quitOnClose expected one final-window close implementation, found $close_implementation_count" >&2
          exit 1
        fi

        target="$(${pkgs.coreutils}/bin/cut -d: -f1 "$close_matches")"
        close_implementation="$(${pkgs.coreutils}/bin/cut -d: -f2- "$close_matches")"
        quit_implementation="$(
          printf '%s\n' "$close_implementation" \
            | ${pkgs.gnused}/bin/sed -E \
                -e 's/&&this\.options\.canHideLastWindowToTray\?\.\(\)===!0//' \
                -e 's/[A-Za-z_$][A-Za-z0-9_$]*\.hide\(\)/setImmediate(()=>require(`electron`).app.quit())/'
        )"
        substituteInPlace "$target" \
          --replace-fail "$close_implementation" "$quit_implementation"

        rm -f "$resources_dir/app.asar"
        rm -rf "$resources_dir/app.asar.unpacked"
        (
          cd "$app_dir"
          find . -type f | LC_ALL=C sort | sed 's#^\./##' > "$ordering_file"
        )
        ${pkgs.asar}/bin/asar pack "$app_dir" "$resources_dir/app.asar" \
          --ordering "$ordering_file" \
          --unpack "{*.node,*.so,*.dylib}"
      '';
    });
  codexDesktopPackage =
    if quitOnClose then
      withQuitOnClose basePackage
    else
      null;
in
{
  hardware.uinput.enable = lib.mkIf enableComputerUse true;
  programs.ydotool.enable = lib.mkIf enableComputerUse true;
  services.gnome.at-spi2-core.enable = lib.mkIf enableComputerUse true;
  users.users.${username}.extraGroups = lib.optionals enableComputerUse [
    config.programs.ydotool.group
    config.users.groups.uinput.name
  ];

  home-manager.users.${username} = {
    imports = [
      codex-desktop.homeManagerModules.default
    ];

    programs.codexDesktopLinux = {
      enable = true;
      package = codexDesktopPackage;
      computerUseUi.enable = enableComputerUse;
    };
  };
}
