import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Common as DCommon
import qs.DCommon.Widgets
import qs.Modules.DBar
import qs.Services
import qs.Widgets

// One window, drawn like an entry of Running Apps in compact mode. Without a
// window it is the dot of an empty workspace.
Item {
    id: root

    required property var pill
    property var toplevel: null

    signal opened
    signal menuRequested

    readonly property bool isEmpty: toplevel === null
    readonly property bool isFocused: toplevel?.activated ?? false
    readonly property bool isMinimized: CompositorService.supportsMinimize && toplevel?.minimized === true
    // The pill can be gone for a moment while the bar rebuilds its widgets.
    readonly property bool vertical: pill?.isVerticalOrientation ?? false
    readonly property real barThickness: pill?.barThickness ?? 0
    readonly property var barConfig: pill?.barConfig ?? null
    readonly property real iconSize: Theme.barIconSize(barThickness, undefined, barConfig?.maximizeWidgetIcons, barConfig?.iconScale)
    readonly property real cellSize: iconSize + 6
    readonly property color contentColor: isFocused ? Theme.onSelectedContainer : Theme.widgetIconColor

    // Raised when desktop entries or the icon overrides of DMS change.
    property int appDataRevision: 0
    readonly property string appId: toplevel?.appId ?? ""
    readonly property string effectiveAppId: {
        appDataRevision;
        return Paths.moddedAppId(appId);
    }
    readonly property var desktopEntry: {
        appDataRevision;
        return effectiveAppId ? DesktopEntries.heuristicLookup(effectiveAppId) : null;
    }
    readonly property string appName: effectiveAppId ? Paths.getAppName(effectiveAppId, desktopEntry) : ""
    readonly property string windowIcon: isEmpty ? "" : AppSearchService.windowIcon(appId, toplevel)
    readonly property bool isSteamGame: Paths.isSteamApp(effectiveAppId)
    readonly property string tooltipText: {
        if (isEmpty)
            return "Workspace " + (pill?.workspaceLabel ?? "");
        const title = toplevel.title || "";
        return appName && title ? appName + " • " + title : (appName || title);
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root.appDataRevision++;
        }
    }

    Connections {
        target: SettingsData
        function onAppIdSubstitutionsChanged() {
            root.appDataRevision++;
        }
    }

    width: vertical ? barThickness : cellSize
    height: vertical ? cellSize : barThickness

    Component.onDestruction: {
        if (pill?.hoveredCell === root)
            pill.hoveredCell = null;
    }

    BarPillSurface {
        id: surface

        width: root.cellSize
        height: root.cellSize
        anchors.centerIn: parent
        style: BarMetrics.widgetStyle(root.barConfig)
        pressed: mouseArea.pressed
        color: root.isFocused ? (root.pill?.lift(Theme.selectedContainer) ?? "transparent") : "transparent"

        Rectangle {
            anchors.fill: parent
            radius: surface.radius
            color: Theme.withAlpha(root.isFocused ? Theme.onSelectedContainer : Theme.onSurface, mouseArea.pressed ? Theme.stateLayerPressed : (mouseArea.containsMouse ? Theme.stateLayerHover : 0))
        }

        Rectangle {
            anchors.centerIn: parent
            visible: root.isEmpty
            width: BarMetrics.indicatorDot
            height: width
            radius: width / 2
            color: root.pill?.isCurrent ? Theme.widgetIconColor : Theme.withAlpha(Theme.widgetIconColor, 0.5)
        }

        Item {
            anchors.fill: parent
            visible: !root.isEmpty
            opacity: root.isMinimized ? 0.4 : 1

            IconImage {
                id: icon

                anchors.centerIn: parent
                width: root.iconSize
                height: root.iconSize
                source: {
                    root.appDataRevision;
                    if (root.isEmpty)
                        return "";
                    if (root.windowIcon)
                        return IconThemeService.bareIcon(root.windowIcon);
                    return root.effectiveAppId ? IconThemeService.bareIcon(Paths.getAppIcon(root.effectiveAppId, root.desktopEntry)) : "";
                }
                backer.sourceSize: {
                    const size = DCommon.Paths.iconLoadSize(icon.source, root.iconSize, Screen.devicePixelRatio);
                    return Qt.size(size, size);
                }
                smooth: true
                mipmap: true
                asynchronous: true
                visible: status === Image.Ready
                layer.enabled: !root.windowIcon && Paths.isDmsAppId(root.appId)
                layer.smooth: true
                layer.mipmap: true
                layer.effect: MultiEffect {
                    saturation: 0
                    colorization: 1
                    colorizationColor: Theme.primary
                }
            }

            DIcon {
                anchors.centerIn: parent
                visible: !icon.visible && root.isSteamGame
                name: "sports_esports"
                size: root.iconSize
                color: root.contentColor
            }

            StyledText {
                anchors.centerIn: parent
                visible: !icon.visible && !root.isSteamGame
                text: root.appName.charAt(0).toUpperCase() || "?"
                font.pixelSize: 10
                color: root.contentColor
            }
        }

        DRipple {
            id: ripple
            rippleColor: root.isFocused ? Theme.onSelectedContainer : Theme.onSurface
            cornerRadius: surface.radius
        }
    }

    // Reaches to the edge of the screen, like the bar's own widgets.
    MouseArea {
        id: mouseArea

        x: root.vertical ? -(root.pill?.leftMargin ?? 0) : 0
        y: root.vertical ? 0 : -(root.pill?.topMargin ?? 0)
        width: parent.width - x + (root.vertical ? (root.pill?.rightMargin ?? 0) : 0)
        height: parent.height - y + (root.vertical ? 0 : (root.pill?.bottomMargin ?? 0))
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: root.isEmpty ? Qt.LeftButton : Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onEntered: root.pill.hoveredCell = root
        onExited: {
            if (root.pill.hoveredCell === root)
                root.pill.hoveredCell = null;
        }
        onPressed: mouse => {
            const point = mapToItem(surface, mouse.x, mouse.y);
            ripple.trigger(point.x, point.y);
        }
        onClicked: mouse => {
            if (root.isEmpty) {
                root.opened();
                return;
            }
            switch (mouse.button) {
            case Qt.LeftButton:
                CompositorService.toggleToplevel(root.toplevel);
                break;
            case Qt.RightButton:
                root.menuRequested();
                break;
            case Qt.MiddleButton:
                root.toplevel.close();
                break;
            }
        }
    }
}
