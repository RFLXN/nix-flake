{
  batteryChargeLimit ? null,
  clockAmPmBesideTime ? false,
  lockScreenPasswordField ? null,
  package ? null,
  session ? { },
  settings ? { },
  systemdTarget ? null,
  theme ? null,
}:
{
  dank-material-shell,
  lib,
  pkgs,
  username,
  ...
}:
let
  baseDmsPackage =
    if package != null then
      package
    else
      dank-material-shell.packages.${pkgs.stdenv.hostPlatform.system}.default;

  isNumber = value: builtins.isInt value || builtins.isFloat value;

  passwordField =
    if lockScreenPasswordField == null then
      null
    else
      {
        width = 380;
        height = 60;
        radius = 18;
        backgroundColor = "#181818";
        backgroundOpacity = 0.9;
        borderColor = "#ffffff";
        focusBorderColor = "#ffffff";
        showLockIcon = true;
      }
      // (if builtins.isAttrs lockScreenPasswordField then lockScreenPasswordField else { });

  passwordFieldAssertions =
    if passwordField == null then
      true
    else
      lib.assertMsg (builtins.isAttrs lockScreenPasswordField)
        "hyprland.useDankLinux: lockScreenPasswordField must be an attribute set"
      && lib.assertMsg (isNumber passwordField.width && passwordField.width > 0)
        "hyprland.useDankLinux: lockScreenPasswordField.width must be a positive number"
      && lib.assertMsg (isNumber passwordField.height && passwordField.height > 0)
        "hyprland.useDankLinux: lockScreenPasswordField.height must be a positive number"
      && lib.assertMsg (isNumber passwordField.radius && passwordField.radius >= 0)
        "hyprland.useDankLinux: lockScreenPasswordField.radius must be a non-negative number"
      && lib.assertMsg (
        isNumber passwordField.backgroundOpacity
        && passwordField.backgroundOpacity >= 0
        && passwordField.backgroundOpacity <= 1
      ) "hyprland.useDankLinux: lockScreenPasswordField.backgroundOpacity must be between 0 and 1"
      && lib.assertMsg (builtins.isString passwordField.backgroundColor)
        "hyprland.useDankLinux: lockScreenPasswordField.backgroundColor must be a string"
      && lib.assertMsg (builtins.isString passwordField.borderColor)
        "hyprland.useDankLinux: lockScreenPasswordField.borderColor must be a string"
      && lib.assertMsg (builtins.isString passwordField.focusBorderColor)
        "hyprland.useDankLinux: lockScreenPasswordField.focusBorderColor must be a string"
      && lib.assertMsg (builtins.isBool passwordField.showLockIcon)
        "hyprland.useDankLinux: lockScreenPasswordField.showLockIcon must be a boolean";

  batteryChargeHelper = pkgs.writeScript "dms-battery-charge-limit" (
    "#!${pkgs.python3}/bin/python3\n" + builtins.readFile ./battery-charge-limit.py
  );

  # ERE for the password field's background colour line in LockAuthWidget.qml.
  passwordFieldBackgroundPattern =
    "return root\\.style === \"expressive\" \\? Theme\\.[A-Za-z]+ : Theme\\.cardSurface;";
  # sed replacement text: escape the characters sed treats specially.
  passwordFieldBackgroundReplacement = lib.escape [ "\\" "/" "&" ] (
    "return Theme.withAlpha(${builtins.toJSON passwordField.backgroundColor}, "
    + "${toString passwordField.backgroundOpacity});"
  );

  # Digital clock face (DCommon/Widgets/DClockWidget.qml, also used by the lock
  # screen clock): show AM/PM to the right of hh:mm instead of on its own line
  # below. With seconds shown the original layout is kept, since "hh:mm AM:ss"
  # would read wrong. The edits match upstream text exactly and fail the build
  # if it changes.
  sp = n: lib.strings.replicate n " ";
  clockAmPmEdits = [
    {
      # Name the hh:mm colon so the AM/PM text can share its baseline.
      from = "DigitText {\n${sp 24}text: \":\"";
      to = "DigitText {\n${sp 24}id: digitalColon\n${sp 24}text: \":\"";
    }
    {
      # Insert AM/PM right after the minutes (before the seconds colon).
      from = "${sp 20}DigitText {\n${sp 24}visible: root.showDigitalSeconds\n";
      to = lib.concatStrings [
        "${sp 20}DigitText {\n"
        "${sp 24}visible: digitalRoot.hasAmPm && !root.showDigitalSeconds\n"
        "${sp 24}anchors.baseline: digitalColon.baseline\n"
        "${sp 24}leftPadding: digitalRoot.smallSize * 0.3\n"
        "${sp 24}text: root.meridiem\n"
        "${sp 24}font.pixelSize: digitalRoot.smallSize\n"
        "${sp 24}color: root.dimColor\n"
        "${sp 20}}\n\n"
        "${sp 20}DigitText {\n${sp 24}visible: root.showDigitalSeconds\n"
      ];
    }
    {
      # The line below the time is then only used together with seconds.
      from = "visible: digitalRoot.hasAmPm\n";
      to = "visible: digitalRoot.hasAmPm && root.showDigitalSeconds\n";
    }
    {
      # Size the digits for the lines actually stacked.
      from = "readonly property real verticalScale: root.showDate && hasAmPm ? 0.55 : (root.showDate || hasAmPm ? 0.65 : 0.8)";
      to = "readonly property real verticalScale: root.showDate && hasAmPm && root.showDigitalSeconds ? 0.55 : (root.showDate || (hasAmPm && root.showDigitalSeconds) ? 0.65 : 0.8)";
    }
  ];

  clockAmPmPatch = ''
    clockWidget="$out/share/quickshell/dms/DCommon/Widgets/DClockWidget.qml"
    chmod u+w "$clockWidget"
    substituteInPlace "$clockWidget" \
      ${lib.concatMapStringsSep " \\\n  " (
        edit: "--replace-fail ${lib.escapeShellArg edit.from} ${lib.escapeShellArg edit.to}"
      ) clockAmPmEdits}
  '';

  dmsPackage =
    assert passwordFieldAssertions;
    assert lib.assertMsg (lib.isBool clockAmPmBesideTime)
      "hyprland.useDankLinux: clockAmPmBesideTime must be a boolean";
    if passwordField == null && !clockAmPmBesideTime then
      baseDmsPackage
    else
      baseDmsPackage.overrideAttrs (oldAttrs: {
        postInstall = (oldAttrs.postInstall or "")
          + lib.optionalString clockAmPmBesideTime clockAmPmPatch
          + lib.optionalString (passwordField != null) ''
          # DMS 1.7 split authentication out of LockScreenContent.qml.
          lockAuthWidget="$out/share/quickshell/dms/Modules/Lock/Widgets/LockAuthWidget.qml"
          chmod u+w "$lockAuthWidget"

          substituteInPlace "$lockAuthWidget" \
            --replace-fail 'Math.min(LockMetrics.passwordRowWidth, (lockHost?.width ?? LockMetrics.passwordRowWidth) - Theme.spacingXL * 2)' \
              ${lib.escapeShellArg "Math.min(${toString passwordField.width}, (lockHost?.width ?? ${toString passwordField.width}) - Theme.spacingXL * 2)"} \
            --replace-fail 'Layout.preferredHeight: root.ring ? 0 : LockMetrics.fieldHeight' \
              ${lib.escapeShellArg "Layout.preferredHeight: root.ring ? 0 : ${toString passwordField.height}"} \
            --replace-fail 'radius: root.style === "expressive" ? Theme.cornerRadiusXL : Theme.fullRadius(width, height)' \
              ${lib.escapeShellArg "radius: ${toString passwordField.radius}"} \
            --replace-fail 'border.color: focusRingShown ? Theme.focusRingColor : Theme.outlineMedium' \
              ${lib.escapeShellArg "border.color: passwordField.activeFocus ? ${builtins.toJSON passwordField.focusBorderColor} : ${builtins.toJSON passwordField.borderColor}"} \
            --replace-fail 'visible: !root.dots && !root.ring && !root.minimal' \
              ${lib.escapeShellArg "visible: ${lib.boolToString passwordField.showLockIcon} && !root.dots && !root.ring && !root.minimal"}

          # Upstream keeps renaming the expressive-style fill colour of the
          # field (surfaceContainerHigh, then chipSurface), so match that line
          # by shape and still fail loudly unless exactly one line matches.
          backgroundHits="$(grep -cE ${lib.escapeShellArg passwordFieldBackgroundPattern} "$lockAuthWidget" || true)"
          if [ "$backgroundHits" != 1 ]; then
            echo "hyprland.useDankLinux: expected 1 password field background expression in LockAuthWidget.qml, found $backgroundHits" >&2
            exit 1
          fi
          sed -i -E ${lib.escapeShellArg "s/${passwordFieldBackgroundPattern}/${passwordFieldBackgroundReplacement}/"} "$lockAuthWidget"
        '';
      });

  themeId =
    if theme == null then
      null
    else
      theme.id or (throw "hyprland.useDankLinux: theme.id is required when theme is set");

  themeConfigPath = "dms/themes/${themeId}/theme.json";
in
{
  assertions = [
    {
      assertion = batteryChargeLimit == null || (
        lib.isInt batteryChargeLimit && batteryChargeLimit >= 50 && batteryChargeLimit <= 100
      );
      message = "hyprland.useDankLinux: batteryChargeLimit must be null or an integer between 50 and 100.";
    }
  ];

  # One Nix value configures both the DMS UI and the hardware. A changed
  # ExecStart restarts this oneshot during nixos-rebuild switch.
  systemd.services.dms-battery-charge-limit = lib.mkIf (batteryChargeLimit != null) {
    description = "Apply and verify the declarative DMS battery charge limit";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-udev-trigger.service" ];
    # The battery driver may not have probed yet when udev-trigger finishes, so
    # retry a few times instead of staying failed until the next boot.
    startLimitIntervalSec = 120;
    startLimitBurst = 6;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${batteryChargeHelper} --limit ${toString batteryChargeLimit}";
      Restart = "on-failure";
      RestartSec = 10;
    };
  };

  home-manager.users.${username} = {
    imports = [ dank-material-shell.homeModules.dank-material-shell ];

    programs.dank-material-shell = {
      enable = true;
      package = dmsPackage;
      inherit session;
      settings = settings // lib.optionalAttrs (batteryChargeLimit != null) {
        inherit batteryChargeLimit;
      } // lib.optionalAttrs (theme != null) {
        currentThemeName = "custom";
        customThemeFile = "/home/${username}/.config/${themeConfigPath}";
      };
      systemd = {
        enable = true;
      }
      // lib.optionalAttrs (systemdTarget != null) {
        target = systemdTarget;
      };
    };

    xdg.configFile =
      lib.optionalAttrs (settings != { } || batteryChargeLimit != null) {
        "dms/settings.json".force = true;
      }
      // lib.optionalAttrs (theme != null) {
        ${themeConfigPath} = {
          force = true;
          text = builtins.toJSON theme;
        };
      };

    xdg.stateFile = lib.optionalAttrs (session != { }) {
      "dms/session.json".force = true;
    };

    systemd.user.services.dms.Service.Environment = [ "DMS_DISABLE_POLKIT=1" ];
  };
}
