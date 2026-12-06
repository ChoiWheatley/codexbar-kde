import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: configPage

    property alias cfg_executable: executableField.text
    property alias cfg_pollIntervalMs: pollSpin.value
    property alias cfg_includeSpending: includeSpendingCheck.checked
    property alias cfg_launchNoTray: launchNoTrayCheck.checked

    Kirigami.FormLayout {
        QQC2.TextField {
            id: executableField
            Kirigami.FormData.label: i18n("Backend executable:")
            placeholderText: "codexbar-linux"
        }

        QQC2.SpinBox {
            id: pollSpin
            Kirigami.FormData.label: i18n("Snapshot poll interval (ms):")
            from: 2000
            to: 60000
            stepSize: 1000
        }

        QQC2.CheckBox {
            id: includeSpendingCheck
            Kirigami.FormData.label: i18n("Local spending:")
            text: i18n("Refresh cached spending when opening popup (--with-spending)")
        }

        QQC2.CheckBox {
            id: launchNoTrayCheck
            Kirigami.FormData.label: i18n("Duplicate tray:")
            text: i18n("Start backend without system tray icon (--no-tray)")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: true
            type: Kirigami.MessageType.Information
            text: i18n("Provider selection, accounts, bar detail (showBarDetail / showScopedCaps / barProviders), and display preferences live in CodexBar Settings (codexbar-linux --settings).")
        }
    }
}
