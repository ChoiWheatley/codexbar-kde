pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property bool inVerticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    Plasmoid.icon: Qt.resolvedUrl("../icons/codexbar.svg")
    Plasmoid.busy: bridge.busy
    Plasmoid.status: bridge.available ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus

    toolTipMainText: i18n("CodexBar · quota %1", bridge.quotaDisplay)
    toolTipSubText: bridge.available
        ? i18n("%1\nClick for usage · middle-click to refresh", bridge.summary)
        : i18n("Backend not running · click to start or open Usage")

    switchWidth: Kirigami.Units.gridUnit * 16
    switchHeight: Kirigami.Units.gridUnit * 14

    BackendBridge {
        id: bridge
        executable: Plasmoid.configuration.executable
        pollIntervalMs: Plasmoid.configuration.pollIntervalMs
        includeSpending: Plasmoid.configuration.includeSpending
        launchNoTray: Plasmoid.configuration.launchNoTray
        popupOpen: root.expanded
    }

    onExpandedChanged: {
        if (root.expanded) {
            bridge.poll(Plasmoid.configuration.includeSpending);
            bridge.refreshProviderDetails(false);
        }
    }

    compactRepresentation: CompactView {
        bridge: bridge
        vertical: root.inVerticalPanel
        onToggleRequested: root.expanded = !root.expanded
        onRefreshRequested: bridge.refresh()
    }

    fullRepresentation: FullView {
        bridge: bridge
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh Now")
            icon.name: "view-refresh"
            enabled: bridge.available && !bridge.busy
            onTriggered: bridge.refresh()
        },
        PlasmaCore.Action {
            text: i18n("Usage & Spend…")
            icon.name: "view-statistics"
            onTriggered: bridge.launch("usage")
        },
        PlasmaCore.Action {
            text: i18n("Settings…")
            icon.name: "configure"
            onTriggered: bridge.launch("settings")
        },
        PlasmaCore.Action {
            text: i18n("Start Backend")
            icon.name: "system-run"
            visible: !bridge.available
            onTriggered: bridge.startBackend()
        }
    ]
}
