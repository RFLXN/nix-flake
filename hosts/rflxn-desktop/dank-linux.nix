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

  settings = {
    configVersion = 16;

    currentThemeCategory = "registry";
    registryThemeVariants.deepmono.dark = {
      flavor = "mono";
      accent = "fog";
    };
    cornerRadius = 18;
    fontFamily = "Pretendard";
    fontWeight = 300;
    fontScale = 1.5;
    textRenderQuality = 4;
    animationSpeed = 2;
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

    lockAtStartup = true;
    loginctlLockIntegration = true;
    # DMS 2.x lays the lock screen out as widgets. Declaring the list replaces
    # the old lockScreenShow* / lockScreenNotificationMode keys, which DMS only
    # reads to migrate when this list is absent.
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
            focusedWindowCompactMode = true;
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
        removeWidgetPadding = false;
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
            id = "cpuUsage";
            enabled = true;
            minimumWidth = true;
          }
          {
            id = "cpuTemp";
            enabled = true;
            minimumWidth = true;
          }
          {
            id = "memUsage";
            enabled = true;
            minimumWidth = true;
            showInGb = true;
            showSwap = false;
          }
          {
            id = "gpuTemp";
            enabled = true;
            selectedGpuIndex = 1;
            pciId = "1002:13c0";
            minimumWidth = true;
          }
          {
            id = "network_speed_monitor";
            enabled = true;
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
        removeWidgetPadding = false;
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
        scrollXBehavior = "column";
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
