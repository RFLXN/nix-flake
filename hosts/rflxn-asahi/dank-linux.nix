{ username }:
{
  batteryChargeLimit = 90;

  lockScreenPasswordField = {
    width = 420;
    height = 56;
    radius = 28;
    backgroundColor = "#181818";
    backgroundOpacity = 0.85;
    borderColor = "#5e5e5e";
    focusBorderColor = "#f4f4f4";
    showLockIcon = false;
  };

  # Always applied and not changeable in DMS. Everything in `settings` below is only
  # the starting point for a new installation; change it in DMS afterwards.
  fixedSettings = {
    # Login is automatic, so the lock screen is the only password prompt.
    lockAtStartup = true;
    loginctlLockIntegration = true;
    lockBeforeSuspend = true;
  };

  # Monitors can be changed in DMS; `monitors` of useHyprland is the starting point.
  enableDisplaySettings = true;

  settings = {
    # The DMS settings schema these keys belong to (settingsConfigVersion in its
    # SettingsData.qml). DMS converts older settings when it first reads them.
    configVersion = 50;

    currentThemeCategory = "registry";
    registryThemeVariants.deepmono.dark = {
      flavor = "mono";
      accent = "fog";
    };
    radiusStrength = 56;
    fontFamily = "Pretendard";
    fontWeight = 300;
    fontScale = 1.5;
    textRenderQuality = 4;
    motionDuration = 2;
    springBounce = 0;

    clockFormat = "12h";
    showSeconds = true;
    clockDateFormat = "yyyy-MM-dd";
    lockDateFormat = "yyyy-MM-dd";
    weatherEnabled = false;

    wallpaperFillMode = "Fill";
    screenPreferences.wallpaper = [ "eDP-1" ];

    # DMS lays the lock screen out as widgets.
    lockScreenWidgetInstances =
      let
        common = {
          displayPreferences = [ "all" ];
          syncPositionAcrossScreens = true;
        };
        tint = {
          colorMode = "default";
          customColor = "#ffffff";
        };
        entry = id: widgetType: enabled: config: {
          inherit id widgetType enabled;
          config = common // config;
        };
      in
      [
        (entry "lock_clock" "desktopClock" true (tint // {
          style = "expressive";
          transparency = 0;
          weight = 0;
          twoTone = true;
          showDate = false;
          showDigitalSeconds = false;
          showAnalogNumbers = false;
          showAnalogSeconds = true;
          autoPosition = true;
        }))
        (entry "lock_date" "lockDate" false (tint // { format = "short"; }))
        (entry "lock_auth" "lockAuth" true {
          style = "expressive";
          profileVisibility = "never";
          passwordVisibility = "always";
        })
        (entry "lock_notifications" "lockNotifications" true { mode = 2; })
        (entry "lock_status" "lockStatus" false {
          showMediaPlayer = false;
          showWeather = true;
          background = false;
        })
        (entry "lock_power" "lockPower" false { shape = "round"; })
      ];
    lockScreenWallpaperPath = "/home/${username}/Pictures/main-wallpaper.jpg";
    lockScreenFontFamily = "Pretendard Light";

    # Idle timers in seconds. The suspend timer starts over when the screen
    # locks, so an idle laptop suspends 45 minutes after the last input, and one
    # with the lid closed (which locks it) 30 minutes after closing.
    acMonitorTimeout = 600;
    acLockTimeout = 900;
    acSuspendTimeout = 1800;
    batteryMonitorTimeout = 600;
    batteryLockTimeout = 900;
    batterySuspendTimeout = 1800;

    dankLauncherV2Size = "large";
    dankLauncherV2ShowSourceBadges = false;
    dankLauncherV2ShowFooter = false;

    # Without an entry DMS shows its default dock.
    dockConfigs = [
      {
        id = "dock";
        enabled = false;
      }
    ];

    barConfigs = [
      {
        id = "default";
        name = "Main Bar";
        enabled = true;
        position = 0;
        screenPreferences = [ "eDP-1" ];
        showOnLastDisplay = true;
        leftWidgets = [
          "launcherButton"
          {
            id = "focusedWindow";
            enabled = true;
            focusedWindowSize = 0;
            focusedWindowShowIcon = true;
            focusedWindowShowAppName = false;
          }
        ];
        centerWidgets = [
          {
            id = "workspaceSwitcher";
            enabled = true;
          }
          {
            id = "clock";
            enabled = true;
            clockCompactMode = false;
            clockDateOrder = "dateFirst";
          }
        ];
        rightWidgets = [
          {
            id = "notificationButton";
            enabled = true;
          }
          "systemTray"
          {
            id = "controlCenterButton";
            enabled = true;
            showBatteryIcon = true;
          }
        ];
        spacing = 0;
        transparency = 1;
        widgetTransparency = 1;
        bottomGap = 0;
        innerPadding = 12;
        widgetPadding = 8;
        barInsetPadding = 16;
        barLengthPadding = 0;
        popupGapsAuto = true;
        popupGapsManual = 50;
        iconScale = 1;
        noBackground = false;
        maximizeWidgetIcons = false;
        maximizeWidgetText = false;
        squareCorners = false;
        borderEnabled = false;
        widgetOutlineEnabled = false;
        widgetOutlineColor = "primary";
        widgetOutlineThickness = 10;
        shadowIntensity = 0;
        attachToScreenEdge = true;
        gothCornersEnabled = true;
        gothCornerRadiusOverride = true;
        gothCornerRadiusValue = 23;
      }
    ];
  };

  theme = builtins.fromJSON (builtins.readFile ./dank-linux-theme.json);
}
