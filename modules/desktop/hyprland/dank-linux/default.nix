# DMS keeps its settings in ~/.config/dms/settings.json, which stays a normal file
# that its settings window can change. `settings` only fills it when it does not
# exist yet. `fixedSettings` are the exception: they go into a read-only file in
# ~/.config/dms/config.d, which DMS reads after settings.json, so they win at every
# start. For the lock settings DMS also has an administrator policy
# (/etc/dms/cli-policy.json), which makes it refuse a change right away.
#
# `enableDisplaySettings` lets the display page of DMS manage the monitors: it writes
# ~/.config/hypr/dms/outputs.lua, and Hyprland then loads that file after the
# `monitors` of useHyprland, which remain the starting point.
#
# `enableWorkspaceApps` installs our own bar widget (./plugins/workspaceApps): the
# workspaces of one monitor, each drawn like a Running Apps widget of its own. Put
# it on a bar in the DMS settings.
{
  batteryChargeLimit ? null,
  clockAmPmBesideTime ? false,
  enableDisplaySettings ? false,
  enableWorkspaceApps ? false,
  fixedSettings ? { },
  lockScreenPasswordField ? null,
  package ? null,
  session ? { },
  settings ? { },
  systemdTarget ? null,
  theme ? null,
}:
{
  config,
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

  userConfig = config.home-manager.users.${username};
  jsonFormat = pkgs.formats.json { };

  initialSettings = jsonFormat.generate "dms-settings.json" (
    settings
    // lib.optionalAttrs (theme != null) {
      currentThemeName = "custom";
      customThemeFile = "/home/${username}/.config/${themeConfigPath}";
    }
  );

  allFixedSettings =
    fixedSettings // lib.optionalAttrs (batteryChargeLimit != null) { inherit batteryChargeLimit; };

  # DMS ignores a key it does not know without a message, for example after an
  # update renamed it. A setting that is meant to be fixed must not get lost that
  # way, so fail the build instead.
  fixedSettingsFile =
    pkgs.runCommand "dms-fixed-settings.json" { source = jsonFormat.generate "fixed.json" allFixedSettings; }
      ''
        dms=${dmsPackage}/share/quickshell/dms
        for key in ${lib.escapeShellArgs (lib.attrNames allFixedSettings)}; do
          if ! grep -q "^    $key: {" \
            "$dms/Common/settings/SettingsSpec.js" \
            "$dms/DCommon/Common/settings/SharedSettingsSpec.js"
          then
            echo "hyprland.useDankLinux: DMS has no setting named $key (fixedSettings)" >&2
            exit 1
          fi
        done
        cp "$source" "$out"
      '';

  # DMS keeps the switch and the settings of every plugin in one file of its own,
  # which stays writable. Turn our widget on when it is new there; whether it stays
  # on is then up to DMS.
  turnOnWorkspaceApps = pkgs.writeShellScript "dms-turn-on-workspace-apps" ''
    file="$1"
    mkdir -p "$(dirname "$file")"
    [ -s "$file" ] || echo '{}' > "$file"
    if ${lib.getExe pkgs.jq} -e 'type == "object" and (has("workspaceApps") | not)' "$file" > /dev/null; then
      ${lib.getExe pkgs.jq} '.workspaceApps.enabled = true' "$file" > "$file.new"
      mv "$file.new" "$file"
    fi
  '';

  # The settings that DMS lets a policy manage (lockSettingKeys in its
  # core/internal/clipolicy/clipolicy.go).
  policySettings = lib.getAttrs (lib.intersectLists (lib.attrNames allFixedSettings) [
    "acLockTimeout"
    "batteryLockTimeout"
    "customPowerActionLock"
    "enableFprint"
    "enableU2f"
    "fadeToLockEnabled"
    "fadeToLockGracePeriod"
    "lockAtStartup"
    "lockBeforeSuspend"
    "loginctlLockIntegration"
    "maxFprintTries"
    "u2fMode"
  ]) allFixedSettings;

  policyFile = jsonFormat.generate "dms-cli-policy.json" {
    policy_version = 1;
    lock_settings = policySettings;
  };
in
{
  assertions = [
    {
      assertion = batteryChargeLimit == null || (
        lib.isInt batteryChargeLimit && batteryChargeLimit >= 50 && batteryChargeLimit <= 100
      );
      message = "hyprland.useDankLinux: batteryChargeLimit must be null or an integer between 50 and 100.";
    }
    {
      # DMS would take it for the version of all settings and convert those that
      # settings.json already holds in the current form once more.
      assertion = !(fixedSettings ? configVersion);
      message = "hyprland.useDankLinux: configVersion belongs in settings, not in fixedSettings.";
    }
  ];

  environment.etc."dms/cli-policy.json" = lib.mkIf (policySettings != { }) { source = policyFile; };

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
      plugins = lib.optionalAttrs enableWorkspaceApps {
        workspaceApps.src = ./plugins/workspaceApps;
      };
      systemd = {
        enable = true;
      }
      // lib.optionalAttrs (systemdTarget != null) {
        target = systemdTarget;
      };
    };

    # The logind session of the compositor, as saved by uwsm. DMS otherwise asks
    # logind for the user's main session, which after a new login can be one
    # left open on another TTY; DMS would then wait for that session to become
    # active instead of locking the screen at startup.
    systemd.user.services.dms.Service.EnvironmentFile = "-%t/uwsm/env_session.conf";

    xdg.configFile =
      lib.optionalAttrs (allFixedSettings != { }) {
        "dms/config.d/90-nix.json".source = fixedSettingsFile;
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

    # DMS reads the policy only when it starts.
    systemd.user.services.dms.Unit.X-Restart-Triggers = lib.mkIf (policySettings != { }) [ "${policyFile}" ];

    home.activation.dmsSettings = userConfig.lib.dag.entryAfter [ "linkGeneration" ] ''
      dmsSettings="${userConfig.xdg.configHome}/dms/settings.json"
      if [ ! -e "$dmsSettings" ] || [ -L "$dmsSettings" ]; then
        run install -D -m 644 ${initialSettings} "$dmsSettings"
      fi
    '';

    home.activation.dmsWorkspaceApps = lib.mkIf enableWorkspaceApps (
      userConfig.lib.dag.entryAfter [ "linkGeneration" ] ''
        run ${turnOnWorkspaceApps} "${userConfig.xdg.configHome}/dms/plugin_settings.json"
      ''
    );

    home.activation.dmsOutputs = lib.mkIf enableDisplaySettings (
      userConfig.lib.dag.entryAfter [ "linkGeneration" ] ''
        dmsOutputs="${userConfig.xdg.configHome}/hypr/dms/outputs.lua"
        # DMS writes this file also while Hyprland does not load it. Do not start
        # with such a leftover when the option has just been turned on.
        if [ -s "$dmsOutputs" ] \
          && ! grep -qs 'dms.outputs' "''${oldGenPath:-}/home-files/.config/hypr/hyprland.lua"; then
          run mv "$dmsOutputs" "$dmsOutputs.unused"
        fi
        # Hyprland reports an error if the file is missing.
        run mkdir -p "$(dirname "$dmsOutputs")"
        run touch "$dmsOutputs"
      ''
    );

    # Last, so that DMS wins over the monitors from Nix. DMS looks for exactly this
    # statement before it offers to change displays.
    wayland.windowManager.hyprland.extraConfig = lib.mkIf enableDisplaySettings (
      lib.mkAfter ''
        require("dms.outputs")
      ''
    );

    # systemd restarts DMS after a crash, and DMS then locks again. Without this
    # Hyprland refuses a new lock client while the session is still locked, and
    # only a login on another TTY gets the session back.
    wayland.windowManager.hyprland.settings.config.misc.allow_session_lock_restore = true;
  };
}
