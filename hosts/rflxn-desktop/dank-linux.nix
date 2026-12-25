{ username }:
{
  # Lock-screen clock: AM/PM on the same line as hh:mm.
  clockAmPmBesideTime = true;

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
    # Global: also pads the bar clock's 12-hour hours ("03:04").
    padHours12Hour = true;
    showSeconds = true;
    clockDateFormat = "yyyy-MM-dd";
    # Shown above the lock-screen clock (lock_clock's showDate below).
    lockDateFormat = "yyyy年 MM月 dd日";
    weatherEnabled = false;

    screenPreferences.wallpaper = [ ];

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
        # Digital face: date line, then large hh:mm with AM/PM beside it.
        (entry "lock_clock" "desktopClock" true (tint // {
          style = "digital";
          transparency = 0;
          weight = 0;
          twoTone = true;
          showDate = true;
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
        screenPreferences = [
          {
            name = "DP-3";
            model = "TFG27F20P";
          }
        ];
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
          "controlCenterButton"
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
      {
        id = "bar1788104656727";
        name = "Bar 2";
        enabled = true;
        position = 0;
        screenPreferences = [
          {
            name = "HDMI-A-1";
            model = "VG275";
          }
        ];
        showOnLastDisplay = false;
        leftWidgets = [
          {
            id = "runningApps";
            enabled = true;
            runningAppsCompactMode = true;
            runningAppsGroupByApp = false;
            runningAppsCurrentWorkspace = true;
            runningAppsCurrentMonitor = false;
          }
        ];
        centerWidgets = [ ];
        rightWidgets = [
          {
            id = "sysmon";
            enabled = true;
            popout = "processes";
            metrics = [ { device = "cpu"; vals = [ "usage" ]; } ];
          }
          {
            id = "sysmon";
            enabled = true;
            popout = "processes";
            metrics = [ { device = "cpu"; vals = [ "temp" ]; } ];
          }
          {
            id = "sysmon";
            enabled = true;
            popout = "processes";
            metrics = [ { device = "memory"; vals = [ "used" ]; percent = false; } ];
          }
          {
            id = "sysmon";
            enabled = true;
            popout = "processes";
            # RX 9070; the integrated Radeon 610M is 1002:13c0.
            metrics = [ { device = "gpu:1002:7550"; vals = [ "temp" ]; } ];
          }
          {
            id = "sysmon";
            enabled = true;
            popout = "processes";
            metrics = [ { device = "net"; vals = [ "down" "up" ]; } ];
          }
        ];
        spacing = 0;
        innerPadding = 12;
        barLengthPadding = 0;
        bottomGap = 0;
        attachToScreenEdge = true;
        transparency = 1;
        widgetTransparency = 1;
        squareCorners = false;
        noBackground = false;
        gothCornersEnabled = true;
        gothCornerRadiusOverride = true;
        gothCornerRadiusValue = 23;
        borderEnabled = false;
        borderColor = "surfaceText";
        borderOpacity = 1;
        borderThickness = 1;
        widgetOutlineEnabled = false;
        widgetOutlineColor = "primary";
        widgetOutlineOpacity = 1;
        widgetOutlineThickness = 1;
        widgetPadding = 7;
        maximizeWidgetIcons = false;
        maximizeWidgetText = false;
        fontScale = 1;
        iconScale = 1;
        autoHide = false;
        autoHideStrict = false;
        autoHideDelay = 250;
        showOnWindowsOpen = false;
        openOnOverview = false;
        visible = true;
        popupGapsAuto = true;
        popupGapsManual = 4;
        maximizeDetection = true;
        useOverlayLayer = false;
        scrollEnabled = true;
        scrollXBehavior = "focusWindow";
        scrollYBehavior = "workspace";
        hoverPopouts = false;
        hoverPopoutDelay = 150;
        shadowIntensity = 0;
        shadowOpacity = 60;
        shadowDirectionMode = "inherit";
        shadowDirection = "top";
        shadowColorMode = "default";
        shadowCustomColor = "#000000";
        barInsetPadding = 16;
      }
    ];
  };

  theme = builtins.fromJSON (builtins.readFile ./dank-linux-theme.json);
}
