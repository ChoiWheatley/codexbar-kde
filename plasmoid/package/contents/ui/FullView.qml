pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import "../code/SnapshotModel.mjs" as SnapshotModel

PlasmaExtras.Representation {
    id: root

    required property var bridge

    implicitWidth: Kirigami.Units.gridUnit * 22
    implicitHeight: Kirigami.Units.gridUnit * 26
    Layout.minimumWidth: Kirigami.Units.gridUnit * 18
    Layout.minimumHeight: Kirigami.Units.gridUnit * 16
    Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    Layout.preferredHeight: Kirigami.Units.gridUnit * 26

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PlasmaExtras.Heading {
                    level: 3
                    text: i18n("CodexBar")
                    textFormat: Text.PlainText
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                    opacity: 0.7
                    textFormat: Text.PlainText
                    text: {
                        if (!root.bridge || !root.bridge.available) {
                            return i18n("Backend disconnected");
                        }
                        if (root.bridge.busy) {
                            return i18n("Refreshing…");
                        }
                        const suffix = root.bridge.stale ? i18n(" · stale") : "";
                        return (root.bridge.updated ? i18n("Updated %1", root.bridge.updated) : i18n("Connected")) + suffix;
                    }
                }
            }

            PlasmaComponents3.BusyIndicator {
                visible: Boolean(root.bridge && root.bridge.busy)
                running: visible
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            }

            PlasmaComponents3.ToolButton {
                id: headerRefreshButton
                icon.name: "view-refresh"
                enabled: Boolean(root.bridge && root.bridge.available && !root.bridge.busy)
                onClicked: root.bridge.refresh()
                PlasmaComponents3.ToolTip.visible: hovered
                PlasmaComponents3.ToolTip.text: i18n("Refresh quotas")
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        Kirigami.InlineMessage {
            id: globalErrorBanner
            Layout.fillWidth: true
            visible: Boolean(root.bridge && root.bridge.available && (root.bridge.error !== "" || root.bridge.stale))
            type: root.bridge && root.bridge.error !== "" ? Kirigami.MessageType.Error : Kirigami.MessageType.Warning
            text: root.bridge && root.bridge.error !== ""
                ? root.bridge.error
                : i18n("Showing retained quota values after a failed refresh.")
        }

        PlasmaExtras.PlaceholderMessage {
            id: unavailablePlaceholder
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.bridge || !root.bridge.available
            iconName: "codexbar"
            text: i18n("CodexBar backend is not running")
            explanation: i18n("Start codexbar-linux in the background to poll provider quotas and local spending.")
            helpfulAction: Kirigami.Action {
                text: i18n("Start CodexBar Backend")
                icon.name: "system-run"
                onTriggered: {
                    if (root.bridge) {
                        root.bridge.startBackend();
                    }
                }
            }
        }

        QQC2.ScrollView {
            id: contentScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: Boolean(root.bridge && root.bridge.available)
            contentWidth: availableWidth

            ColumnLayout {
                id: cardsColumn
                width: contentScroll.availableWidth
                spacing: Kirigami.Units.mediumSpacing

                PlasmaExtras.PlaceholderMessage {
                    Layout.fillWidth: true
                    visible: Boolean(root.bridge && root.bridge.available && root.bridge.entries.length === 0)
                    text: i18n("No providers enabled")
                    explanation: i18n("Open Settings to enable Codex, Claude, Antigravity, or API-key providers.")
                }

                Repeater {
                    model: root.bridge && root.bridge.available ? root.bridge.entries : []

                    delegate: Rectangle {
                        id: providerCard
                        required property var modelData

                        readonly property var detailSections: {
                            const map = root.bridge && root.bridge.providerDetails ? root.bridge.providerDetails : null;
                            const id = providerCard.modelData && providerCard.modelData.provider ? providerCard.modelData.provider : "";
                            const sec = map && id ? map[id] : null;
                            return sec && typeof sec !== "string" && typeof sec.length === "number" ? sec : [];
                        }
                        readonly property bool hideEmptyQuotaError: SnapshotModel.shouldHideEmptyQuotaError(
                            providerCard.modelData,
                            providerCard.detailSections
                        )
                        readonly property string extraUsageText: SnapshotModel.formatExtraUsage(providerCard.modelData.extraUsage)
                        readonly property string creditsText: extraUsageText === ""
                            ? SnapshotModel.formatCredits(providerCard.modelData.credits)
                            : ""

                        Layout.fillWidth: true
                        implicitHeight: cardBody.implicitHeight + Kirigami.Units.mediumSpacing * 2
                        radius: Kirigami.Units.cornerRadius
                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.04)
                        border.width: 1
                        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.12)

                        ColumnLayout {
                            id: cardBody
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                margins: Kirigami.Units.mediumSpacing
                            }
                            spacing: Kirigami.Units.smallSpacing

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Kirigami.Units.smallSpacing

                                ProviderBadge {
                                    provider: providerCard.modelData.provider || ""
                                    tag: (providerCard.modelData.provider || "").toUpperCase()
                                    tintColor: Kirigami.Theme.textColor
                                    iconSize: Kirigami.Units.iconSizes.small
                                }

                                PlasmaComponents3.Label {
                                    text: (providerCard.modelData.provider || "").toUpperCase()
                                    textFormat: Text.PlainText
                                    font.bold: true
                                }

                                PlasmaComponents3.Label {
                                    visible: Boolean(providerCard.modelData.plan)
                                    text: providerCard.modelData.plan || ""
                                    textFormat: Text.PlainText
                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                    opacity: 0.75
                                }

                                Item { Layout.fillWidth: true }

                                PlasmaComponents3.Label {
                                    visible: Boolean(providerCard.modelData.status)
                                    text: providerCard.modelData.status || ""
                                    textFormat: Text.PlainText
                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                    color: {
                                        const lvl = String(providerCard.modelData.statusLevel || "").toLowerCase();
                                        if (lvl === "critical" || lvl === "major" || lvl === "outage") {
                                            return Kirigami.Theme.negativeTextColor;
                                        }
                                        if (lvl === "warning" || lvl === "degraded" || lvl === "minor") {
                                            return Kirigami.Theme.neutralTextColor;
                                        }
                                        return Kirigami.Theme.positiveTextColor;
                                    }
                                }
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                visible: Boolean(providerCard.modelData.error) && !providerCard.hideEmptyQuotaError
                                text: providerCard.modelData.error || ""
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                color: Kirigami.Theme.negativeTextColor
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                            }

                            Repeater {
                                model: providerCard.modelData.windows || []

                                delegate: ColumnLayout {
                                    id: windowRow
                                    required property var modelData

                                    Layout.fillWidth: true
                                    spacing: 3

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Kirigami.Units.smallSpacing

                                        PlasmaComponents3.Label {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: windowRow.modelData.label || "Quota"
                                            textFormat: Text.PlainText
                                        }

                                        PlasmaComponents3.Label {
                                            text: Math.round(windowRow.modelData.displayValue) + "% " + (windowRow.modelData.displaySuffix || "left")
                                            textFormat: Text.PlainText
                                            font.bold: true
                                            color: windowRow.modelData.warning ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 6
                                        radius: 3
                                        color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.14)

                                        Rectangle {
                                            width: parent.width * Math.max(0, Math.min(100, windowRow.modelData.displayValue)) / 100
                                            height: parent.height
                                            radius: parent.radius
                                            color: windowRow.modelData.warning ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.highlightColor
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Kirigami.Units.smallSpacing

                                        PlasmaComponents3.Label {
                                            Layout.fillWidth: true
                                            visible: Boolean(windowRow.modelData.resetText)
                                            text: windowRow.modelData.resetText || ""
                                            textFormat: Text.PlainText
                                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                            opacity: 0.7
                                        }

                                        PlasmaComponents3.Label {
                                            readonly property string paceText: SnapshotModel.formatPaceText(windowRow.modelData)
                                            visible: paceText !== ""
                                            text: paceText
                                            textFormat: Text.PlainText
                                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                            opacity: 0.75
                                        }
                                    }
                                }
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                visible: Boolean(providerCard.modelData.resetCredits && providerCard.modelData.resetCredits.available)
                                text: {
                                    const rc = providerCard.modelData.resetCredits;
                                    if (!rc || !rc.available) {
                                        return "";
                                    }
                                    const exp = rc.soonestExpiry ? (" (" + rc.soonestExpiry + ")") : "";
                                    return i18n("Reset credits: %1%2", rc.available, exp);
                                }
                                textFormat: Text.PlainText
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                opacity: 0.75
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                visible: providerCard.extraUsageText !== ""
                                text: providerCard.extraUsageText
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                opacity: 0.8
                            }

                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                visible: providerCard.creditsText !== ""
                                text: providerCard.creditsText
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                opacity: 0.8
                            }

                            Repeater {
                                model: providerCard.detailSections

                                delegate: ColumnLayout {
                                    id: detailSection
                                    required property var modelData

                                    Layout.fillWidth: true
                                    spacing: 2

                                    PlasmaComponents3.Label {
                                        Layout.fillWidth: true
                                        visible: Boolean(detailSection.modelData.title)
                                        text: detailSection.modelData.title || ""
                                        textFormat: Text.PlainText
                                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                        font.bold: true
                                        opacity: 0.85
                                    }

                                    Repeater {
                                        model: detailSection.modelData.rows || []

                                        delegate: RowLayout {
                                            id: detailRow
                                            required property var modelData

                                            Layout.fillWidth: true
                                            spacing: Kirigami.Units.smallSpacing

                                            PlasmaComponents3.Label {
                                                text: detailRow.modelData.label || ""
                                                textFormat: Text.PlainText
                                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                                opacity: 0.75
                                            }

                                            Item { Layout.fillWidth: true }

                                            PlasmaComponents3.Label {
                                                text: {
                                                    const val = detailRow.modelData.value || "";
                                                    const sec = detailRow.modelData.secondaryValue || "";
                                                    return sec ? (val + " (" + sec + ")") : val;
                                                }
                                                textFormat: Text.PlainText
                                                font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                                horizontalAlignment: Text.AlignRight
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: spendingCard
                    Layout.fillWidth: true
                    visible: Boolean(root.bridge && root.bridge.available && (root.bridge.spending.length > 0 || root.bridge.costError !== ""))
                    implicitHeight: spendingCol.implicitHeight + Kirigami.Units.mediumSpacing * 2
                    radius: Kirigami.Units.cornerRadius
                    color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.04)
                    border.width: 1
                    border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.12)

                    ColumnLayout {
                        id: spendingCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: Kirigami.Units.mediumSpacing
                        }
                        spacing: Kirigami.Units.smallSpacing / 2

                        PlasmaComponents3.Label {
                            text: i18n("Local Spending (Cached)")
                            textFormat: Text.PlainText
                            font.bold: true
                        }

                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            visible: Boolean(root.bridge && root.bridge.costError)
                            text: root.bridge ? root.bridge.costError : ""
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            color: Kirigami.Theme.negativeTextColor
                            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                        }

                        Repeater {
                            model: root.bridge ? root.bridge.spending : []

                            delegate: RowLayout {
                                id: spendRow
                                required property var modelData
                                Layout.fillWidth: true

                                PlasmaComponents3.Label {
                                    text: (spendRow.modelData.provider || "").toUpperCase()
                                    textFormat: Text.PlainText
                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                    font.bold: true
                                }

                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    text: SnapshotModel.formatSpendingLine(spendRow.modelData)
                                    textFormat: Text.PlainText
                                    font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                    opacity: 0.85
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    footer: PlasmaExtras.PlasmoidHeading {
        position: PlasmaExtras.PlasmoidHeading.Footer

        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Button {
                id: usageButton
                text: i18n("Usage & Spend…")
                icon.name: "view-statistics"
                onClicked: root.bridge.launch("usage")
            }

            PlasmaComponents3.Button {
                id: settingsButton
                text: i18n("Settings…")
                icon.name: "configure"
                onClicked: root.bridge.launch("settings")
            }

            Item { Layout.fillWidth: true }

            PlasmaComponents3.Button {
                id: footerRefreshButton
                text: i18n("Refresh")
                icon.name: "view-refresh"
                enabled: Boolean(root.bridge && root.bridge.available && !root.bridge.busy)
                onClicked: root.bridge.refresh()
            }
        }
    }
}
