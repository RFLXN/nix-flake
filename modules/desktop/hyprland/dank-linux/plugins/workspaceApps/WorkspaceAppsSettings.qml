pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "workspaceApps"

    // DMS adds to its list in place, which does not notify `variants`, but it always
    // fills the model again.
    readonly property var widgets: {
        variantsModel.count;
        return (pluginService?.getPluginVariants(pluginId) ?? []).slice();
    }

    // "" follows the bar. A monitor that is unplugged stays listed while it has a widget.
    readonly property var monitors: {
        const names = Quickshell.screens.map(screen => screen.name);
        for (const widget of widgets) {
            if (widget.monitor && !names.includes(widget.monitor))
                names.push(widget.monitor);
        }
        return ["", ...names.sort()];
    }

    StyledText {
        width: parent.width
        text: "Each widget shows the workspaces of one monitor. The bar editor offers one that follows the monitor of its bar. Add a monitor here for a widget that always shows that monitor instead, whichever bar it is on. To keep the one that follows, add it as well."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    Column {
        width: parent.width
        spacing: Theme.spacingS

        Repeater {
            model: root.monitors

            Item {
                id: row

                required property string modelData
                readonly property var widget: root.widgets.find(entry => (entry.monitor ?? "") === modelData) ?? null
                readonly property string label: modelData || "Monitor of the bar"

                width: parent.width
                height: button.height

                StyledText {
                    anchors.left: parent.left
                    anchors.right: button.left
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.label
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceText
                    elide: Text.ElideRight
                }

                DButton {
                    id: button
                    anchors.right: parent.right
                    text: row.widget ? "Remove widget" : "Add widget"
                    iconName: row.widget ? "remove" : "add"
                    onClicked: {
                        if (row.widget)
                            root.removeVariant(row.widget.id);
                        else
                            root.createVariant(row.label, {
                                monitor: row.modelData
                            });
                    }
                }
            }
        }
    }
}
