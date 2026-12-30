pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Modules.DBar
import qs.Modules.DBar.Widgets
import qs.Modules.Plugins
import qs.Services
import qs.Widgets

// The workspaces of one monitor, each drawn as a Running Apps pill of its own.
//
// This is not a PluginComponent, because that wraps the whole widget in a single
// pill. The bar sets the properties below by name (SurfaceWidgetHost.qml).
Item {
    id: root

    property var axis: null
    property string section: "center"
    property var parentScreen: null
    property real widgetThickness: 30
    property real barThickness: 48
    property real barSpacing: 4
    property var barConfig: null
    property var blurBarWindow: null
    property bool isFirst: false
    property bool isLast: false
    property real sectionSpacing: 0
    property bool isLeftBarEdge: false
    property bool isRightBarEdge: false
    property bool isTopBarEdge: false
    property bool isBottomBarEdge: false
    property real crossEdgeExtension: 0
    property string segmentRole: "solo"
    property bool widgetBackground: !(barConfig?.noBackground ?? false)

    property string pluginId: "workspaceApps"
    property var variantId: null
    property var pluginService: null

    readonly property bool isVerticalOrientation: axis?.isVertical ?? false

    // A widget added for a particular monitor shows that one on every bar; the
    // plain widget shows the monitor its bar is on.
    property string chosenMonitor: ""
    readonly property string monitor: chosenMonitor || (parentScreen?.name ?? "")

    function loadMonitor() {
        chosenMonitor = (variantId && pluginService?.getPluginVariantData(pluginId, variantId)?.monitor) || "";
    }

    onPluginServiceChanged: loadMonitor()
    onVariantIdChanged: loadMonitor()

    Connections {
        target: root.pluginService
        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId)
                root.loadMonitor();
        }
    }

    WorkspaceSwitcherModel {
        id: workspaces
        screenName: root.monitor
        screen: Quickshell.screens.find(screen => screen.name === root.monitor) ?? null
    }

    property int windowsRevision: 0

    Connections {
        target: CompositorService
        function onToplevelsChanged() {
            root.windowsRevision++;
        }
    }

    readonly property bool segmented: BarMetrics.widgetStyle(barConfig) === "segments" && widgetBackground
    // Like the distance between two widgets; the overflow popup passes none.
    readonly property real pillGap: sectionSpacing > 0 ? sectionSpacing : BarMetrics.pillGap

    // For a bar whose widgets are joined, a pill also joins the pills next to it.
    function roleAt(index) {
        const joinedBefore = index > 0 ? segmented : (segmentRole === "middle" || segmentRole === "last");
        const joinedAfter = index < pills.count - 1 ? segmented : (segmentRole === "middle" || segmentRole === "first");
        if (joinedBefore && joinedAfter)
            return "middle";
        return joinedBefore ? "last" : (joinedAfter ? "first" : "solo");
    }

    readonly property bool surfaceHidden: pills.count === 0
    visible: !surfaceHidden
    width: isVerticalOrientation ? barThickness : layout.implicitWidth
    height: isVerticalOrientation ? layout.implicitHeight : barThickness

    Grid {
        id: layout
        rows: root.isVerticalOrientation ? -1 : 1
        columns: root.isVerticalOrientation ? 1 : -1
        spacing: root.pillGap

        Repeater {
            id: pills

            // Hyprland recreates workspaces all the time; this keeps the pills.
            model: ScriptModel {
                values: workspaces.workspaceList
            }

            BasePill {
                id: workspacePill

                required property var modelData
                required property int index
                readonly property var record: workspaces.recordOf(modelData)
                readonly property bool isCurrent: workspaces.isActive(modelData)
                readonly property bool isUrgent: !isCurrent && CompositorService.workspaceUrgent(record, false)
                readonly property var windows: {
                    root.windowsRevision;
                    return CompositorService.windowsOnWorkspace(record);
                }
                readonly property string workspaceLabel: record?.name || String(record?.idx ?? record?.id ?? "")
                // One window, or the dot of an empty workspace: drawn as a circle.
                readonly property bool isSingle: windows.length <= 1
                property var hoveredCell: null

                function open() {
                    workspaces.switchTo(modelData);
                }

                axis: root.axis
                section: root.section
                parentScreen: root.parentScreen
                widgetThickness: root.widgetThickness
                barThickness: root.barThickness
                barSpacing: root.barSpacing
                barConfig: root.barConfig
                blurBarWindow: root.blurBarWindow
                widgetBackground: root.widgetBackground
                sectionSpacing: root.pillGap
                crossEdgeExtension: root.crossEdgeExtension
                segmentRole: root.roleAt(index)
                isFirst: root.isFirst && index === 0
                isLast: root.isLast && index === pills.count - 1
                isLeftBarEdge: root.isLeftBarEdge && index === 0
                isRightBarEdge: root.isRightBarEdge && index === pills.count - 1
                isTopBarEdge: root.isTopBarEdge && index === 0
                isBottomBarEdge: root.isBottomBarEdge && index === pills.count - 1
                enableBackgroundHover: false

                // The current workspace is lifted a little, and the highlight of the
                // focused window with it (AppCell.qml), so that it still stands out.
                function lift(color) {
                    return isCurrent ? Qt.tint(color, Theme.withAlpha(Theme.onSurface, 0.1)) : color;
                }

                fillColor: isUrgent ? Qt.tint(defaultFillColor, Theme.withAlpha(Theme.error, 0.35)) : lift(defaultFillColor)

                onClicked: open()
                onWheel: wheel => {
                    wheel.accepted = true;
                    workspaces.handleWheel(wheel);
                }

                content: Component {
                    Item {
                        // The pill adds its padding to this. A single entry gives that padding up,
                        // which makes the pill as long as it is thick.
                        readonly property real single: workspacePill.widgetThickness - workspacePill.horizontalPadding * 2
                        implicitWidth: workspacePill.isSingle && !root.isVerticalOrientation ? single : cells.implicitWidth
                        implicitHeight: workspacePill.isSingle && root.isVerticalOrientation ? single : cells.implicitHeight

                        Grid {
                            id: cells
                            anchors.centerIn: parent
                            rows: root.isVerticalOrientation ? -1 : 1
                            columns: root.isVerticalOrientation ? 1 : -1
                            spacing: Theme.spacingXS

                            Repeater {
                                model: ScriptModel {
                                    values: workspacePill.windows
                                }

                                AppCell {
                                    id: windowCell
                                    required property var modelData
                                    pill: workspacePill
                                    toplevel: modelData
                                    onMenuRequested: windowMenu.openFor(toplevel, windowCell, workspacePill)
                                }
                            }

                            // An empty workspace keeps the size of one with a single app.
                            AppCell {
                                pill: workspacePill
                                visible: workspacePill.windows.length === 0
                                onOpened: workspacePill.open()
                            }
                        }
                    }
                }

                PillTooltip {
                    id: tooltip
                    pill: workspacePill
                    anchorItem: workspacePill.hoveredCell
                    hovered: workspacePill.hoveredCell !== null && !windowMenu.openState
                    text: workspacePill.hoveredCell?.tooltipText ?? ""
                }
            }
        }
    }

    WindowMenu {
        id: windowMenu
        parentScreen: root.parentScreen
    }
}
