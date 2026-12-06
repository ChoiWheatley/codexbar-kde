pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import "../code/SnapshotModel.mjs" as SnapshotModel

Item {
    id: root

    required property var bridge
    property bool vertical: false

    signal toggleRequested()
    signal refreshRequested()

    readonly property bool useStructuredBar: bridge && bridge.available && bridge.hasBarEntries

    implicitWidth: vertical
        ? verticalLayout.implicitWidth + Kirigami.Units.smallSpacing * 2
        : horizontalLayout.implicitWidth + Kirigami.Units.smallSpacing * 2
    implicitHeight: vertical
        ? verticalLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
        : Math.max(horizontalLayout.implicitHeight, Kirigami.Units.iconSizes.small)

    Layout.minimumWidth: implicitWidth
    Layout.preferredWidth: implicitWidth
    Layout.minimumHeight: implicitHeight
    Layout.preferredHeight: implicitHeight

    RowLayout {
        id: horizontalLayout
        anchors.centerIn: parent
        visible: !root.vertical
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents3.Label {
            id: staleMarker
            visible: root.useStructuredBar && root.bridge.stale === true
            text: "!"
            textFormat: Text.PlainText
            font.bold: true
            color: Kirigami.Theme.neutralTextColor
        }

        Repeater {
            model: root.useStructuredBar ? root.bridge.barEntries : []

            delegate: RowLayout {
                id: segment
                required property var modelData
                required property int index

                spacing: Kirigami.Units.smallSpacing / 2

                PlasmaComponents3.Label {
                    visible: segment.index > 0
                    text: "·"
                    textFormat: Text.PlainText
                    opacity: 0.55
                }

                ProviderBadge {
                    provider: segment.modelData && segment.modelData.provider ? segment.modelData.provider : ""
                    tag: segment.modelData && segment.modelData.tag ? segment.modelData.tag : ""
                    tintColor: Kirigami.Theme.textColor
                }

                PlasmaComponents3.Label {
                    text: segment.modelData && segment.modelData.text ? segment.modelData.text : ""
                    textFormat: Text.PlainText
                }
            }
        }

        PlasmaComponents3.Label {
            id: overflowLabel
            visible: root.useStructuredBar && root.bridge.overflowCount > 0
            text: "+" + (root.bridge ? root.bridge.overflowCount : 0)
            textFormat: Text.PlainText
            opacity: 0.75
        }

        PlasmaComponents3.Label {
            id: fallbackText
            visible: !root.useStructuredBar
            text: SnapshotModel.formatCompactFallback(root.bridge)
            textFormat: Text.PlainText
        }
    }

    ColumnLayout {
        id: verticalLayout
        anchors.centerIn: parent
        visible: root.vertical
        spacing: 2

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            source: Qt.resolvedUrl("../icons/codexbar.svg")
            isMask: true
            color: root.bridge && root.bridge.stale
                ? Kirigami.Theme.neutralTextColor
                : Kirigami.Theme.textColor
        }

        PlasmaComponents3.Label {
            id: verticalText
            Layout.alignment: Qt.AlignHCenter
            font.pixelSize: Kirigami.Theme.smallFont.pixelSize
            textFormat: Text.PlainText
            text: {
                if (!root.bridge || !root.bridge.available) {
                    return "—";
                }
                if (root.bridge.entries && root.bridge.entries.length > 0 && root.bridge.entries[0].windows && root.bridge.entries[0].windows.length > 0) {
                    return Math.round(root.bridge.entries[0].windows[0].displayValue) + "%";
                }
                return "OK";
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        hoverEnabled: true
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                root.refreshRequested();
            } else {
                root.toggleRequested();
            }
        }
    }
}
