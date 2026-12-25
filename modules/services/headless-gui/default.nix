# A lightweight graphical session on a machine without a monitor: Xorg with
# Xfce, logged in automatically on the real GPU, for apps that must run in a
# desktop session and be driven remotely (e.g. Claude Desktop computer use,
# which injects input through X11 XTEST).
#
# Plug a dummy HDMI/DP adapter into `output` to get GPU acceleration. Cheap
# adapters often fail to report an EDID, so the kernel is given one generated
# from `modeline` and the connector is forced on.
#
# Blanking, DPMS, the screensaver, the power manager, and system sleep are
# disabled: nobody is in front of the screen to wake it, and an automated
# session must not be able to suspend the machine.
#
# `rdp` shares this same session (display :0, not a new one) over RDP with
# FreeRDP's shadow server, bound to 127.0.0.1 only: reach it through an SSH
# tunnel, e.g. `ssh -L 3389:localhost:3389 <host>`. FreeRDP is built without
# PAM, so clients authenticate with NLA against `rdp.samFile`, a file readable
# by the user holding lines from `winpr-hash -u <user> -p <password> -f sam`.
{
  output ? null,
  # 1920x1080 @ 60 Hz (CEA-861 timing).
  modeline ? "148.50 1920 2008 2052 2200 1080 1084 1089 1125 +hsync +vsync",
  # null, or { samFile; port ? 3389; }
  rdp ? null,
}:
{
  lib,
  pkgs,
  utils,
  username,
  ...
}:
let
  edidName = "headless";
  rdpPort = if lib.isAttrs rdp then rdp.port or 3389 else null;
in
{
  assertions = [
    {
      assertion = output == null || (lib.isString output && output != "");
      message = "services.useHeadlessGui: output must be null or a DRM connector name such as \"HDMI-A-1\".";
    }
    {
      assertion = lib.isString modeline && builtins.length (lib.splitString " " (lib.trim modeline)) >= 9;
      message = "services.useHeadlessGui: modeline must be an XFree86 modeline without its name, e.g. \"148.50 1920 2008 2052 2200 1080 1084 1089 1125 +hsync +vsync\".";
    }
    {
      assertion = rdp == null || (lib.isAttrs rdp && lib.isString (rdp.samFile or null) && lib.hasPrefix "/" rdp.samFile);
      message = "services.useHeadlessGui: rdp must be null or an attribute set with an absolute samFile path.";
    }
    {
      assertion = rdp == null || (lib.isInt rdpPort && rdpPort > 0 && rdpPort < 65536);
      message = "services.useHeadlessGui: rdp.port must be a TCP port number.";
    }
  ];

  hardware.display = lib.mkIf (output != null) {
    edid.modelines.${edidName} = modeline;
    outputs.${output} = {
      edid = "${edidName}.bin";
      # Force the connector on even when the adapter's hot-plug detect is flaky.
      mode = "e";
    };
  };

  services.xserver = {
    enable = true;
    desktopManager.xfce = {
      enable = true;
      enableScreensaver = false;
    };
    displayManager.lightdm = {
      enable = true;
      # LightDM logs in automatically only when it starts; when a session ends
      # it shows the greeter, which nobody here can see. Without a greeter it
      # exits instead, and systemd starts it again with a new session.
      greeter.enable = false;
    };
    # 0 disables screen blanking and every DPMS stage.
    serverFlagsSection = ''
      Option "BlankTime" "0"
      Option "StandbyTime" "0"
      Option "SuspendTime" "0"
      Option "OffTime" "0"
    '';
  };

  # The power manager would re-enable DPMS and offer suspend on idle.
  environment.xfce.excludePackages = [ pkgs.xfce4-power-manager ];

  services.displayManager = {
    defaultSession = "xfce";
    autoLogin = {
      enable = true;
      user = username;
    };
  };

  systemd.targets = lib.genAttrs [ "sleep" "suspend" "hibernate" "hybrid-sleep" "suspend-then-hibernate" ] (_: {
    enable = false;
  });

  # The session imports DISPLAY and XAUTHORITY into the user manager before it
  # starts graphical-session.target, so the shadow server finds display :0.
  systemd.user.services.headless-gui-rdp = lib.mkIf (rdp != null) {
    description = "RDP access to the headless X session";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    # Without credentials every login would fail; start it once the file exists.
    unitConfig.ConditionPathExists = rdp.samFile;
    serviceConfig = {
      # systemd parses this line itself (no shell), so use its own escaping.
      ExecStart = utils.escapeSystemdExecArgs [
        "${pkgs.freerdp}/bin/freerdp-shadow-cli"
        "/bind-address:127.0.0.1"
        "/port:${toString rdpPort}"
        "/sec:nla"
        "/sam-file:${rdp.samFile}"
      ];
      Restart = "on-failure";
      RestartSec = 5;
    };
  };
}
