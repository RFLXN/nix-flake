import QtQuick
import qs.Common
import qs.Services
import qs.Widgets

// The right-click menu of a window, with the same entries as in Running Apps.
DContextMenu {
    id: root

    property var parentScreen: null
    property var toplevel: null
    readonly property string scratchpad: CompositorService.windowScratchpadName(toplevel)

    function openFor(window, cell, pill) {
        toplevel = window;
        const anchor = pill.contextMenuAnchor();
        // In the overflow popup the menu belongs to the overflow button.
        if (!BarWidgetService.registrationForItem(pill)?.context?.owner?.overflowAnchor) {
            const center = pill.screenPoint(cell, cell.width / 2, cell.height / 2);
            if (anchor.isVertical)
                anchor.y = center.y;
            else
                anchor.x = center.x;
        }
        openFromBar(anchor);
    }

    layerNamespace: "dms:workspace-apps-context-menu"
    menuItems: {
        const items = [];
        if (CompositorService.canMinimize(toplevel))
            items.push({
                type: "item",
                icon: toplevel.minimized ? "open_in_full" : "minimize",
                text: toplevel.minimized ? I18n.tr("Restore") : I18n.tr("Minimize"),
                action: () => {
                    if (root.toplevel?.minimized)
                        CompositorService.activateToplevel(root.toplevel);
                    else if (root.toplevel)
                        root.toplevel.minimized = true;
                }
            });
        if (scratchpad)
            items.push({
                type: "item",
                icon: "outbox",
                text: I18n.tr("Move out of scratchpad", "window context menu action, brings the window back from the special workspace"),
                action: () => CompositorService.moveWindowOutOfSpecial(root.toplevel)
            });
        for (const name of scratchpad ? [] : CompositorService.specialWorkspaceNames)
            items.push({
                type: "item",
                icon: "inbox",
                text: name === "special" ? I18n.tr("Move to scratchpad", "window context menu action, sends the window to the unnamed special workspace") : I18n.tr("Move to scratchpad: %1", "%1 is the named special workspace").arg(name),
                action: () => CompositorService.moveWindowToSpecial(root.toplevel, name)
            });
        items.push({
            type: "item",
            icon: "close",
            text: I18n.tr("Close"),
            isDestructive: true,
            action: () => root.toplevel?.close()
        });
        return items;
    }

    onOpenStateChanged: {
        const screenName = parentScreen?.name;
        if (!screenName)
            return;
        if (openState)
            TrayMenuManager.registerMenu(screenName, contextWindow);
        else
            TrayMenuManager.unregisterMenu(screenName);
    }
    Component.onDestruction: {
        if (openState && parentScreen?.name)
            TrayMenuManager.unregisterMenu(parentScreen.name);
    }
}
