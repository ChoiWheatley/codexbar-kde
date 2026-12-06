pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

Item {
    id: badge

    property string provider: ""
    property string tag: ""
    property color tintColor: Kirigami.Theme.textColor
    property int iconSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.35)
    property int labelPixelSize: Kirigami.Theme.defaultFont.pixelSize

    readonly property url iconUrl: provider !== ""
        ? Qt.resolvedUrl("../icons/providers/ProviderIcon-" + provider + ".svg")
        : ""
    readonly property bool loaded: probeImage.status === Image.Ready

    implicitWidth: loaded ? iconSize : fallbackLabel.implicitWidth
    implicitHeight: Math.max(iconSize, fallbackLabel.implicitHeight)

    Image {
        id: probeImage
        source: badge.iconUrl
        sourceSize: Qt.size(badge.iconSize, badge.iconSize)
        visible: false
    }

    Kirigami.Icon {
        anchors.centerIn: parent
        width: badge.iconSize
        height: badge.iconSize
        visible: badge.loaded
        source: badge.iconUrl
        isMask: true
        color: badge.tintColor
    }

    PlasmaComponents3.Label {
        id: fallbackLabel
        anchors.centerIn: parent
        visible: !badge.loaded
        text: badge.tag !== "" ? badge.tag : badge.provider
        textFormat: Text.PlainText
        color: badge.tintColor
        font.pixelSize: badge.labelPixelSize
        font.bold: true
    }
}
