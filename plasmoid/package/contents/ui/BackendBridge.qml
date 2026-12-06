pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support
import "../code/SnapshotModel.mjs" as SnapshotModel

Item {
    id: root

    property string executable: "codexbar-linux"
    property int pollIntervalMs: 5000
    property bool includeSpending: false
    property bool launchNoTray: true
    property bool popupOpen: false

    property bool available: false
    property bool stale: false
    property bool busy: false
    property string error: ""
    property string updated: ""
    property string quotaDisplay: "remaining"
    property string summary: "CodexBar —"
    property bool hasBarEntries: false
    property var barEntries: []
    property int overflowCount: 0
    property var entries: []
    property var spending: []
    property var providerDetails: ({})
    property bool costBusy: false
    property string costError: ""

    property bool _pollInFlight: false
    property string _activePollCommand: ""
    property var _detailsFetchedAt: ({})
    property var _detailsCommandToProvider: ({})
    property var _detailsInFlight: ({})

    function applyModel(model) {
        available = model.available;
        stale = model.stale;
        busy = model.busy;
        error = model.error;
        updated = model.updated;
        quotaDisplay = model.quotaDisplay;
        summary = model.summary;
        hasBarEntries = model.hasBarEntries;
        barEntries = model.barEntries;
        overflowCount = model.overflowCount;
        entries = model.entries;
        spending = model.spending;
        costBusy = model.costBusy;
        costError = model.costError;
        if (popupOpen && model.available) {
            refreshProviderDetails(false);
        }
    }

    function refreshProviderDetails(force) {
        if (!available || !entries || typeof entries.length !== "number") {
            return;
        }
        const now = Date.now();
        for (let i = 0; i < entries.length; i += 1) {
            const entry = entries[i];
            if (!entry || !entry.provider) {
                continue;
            }
            const provider = entry.provider;
            const windowless = !entry.windows || typeof entry.windows.length !== "number" || entry.windows.length === 0;
            if (!windowless && provider !== "openrouter") {
                continue;
            }
            if (_detailsInFlight[provider]) {
                continue;
            }
            const lastFetched = Number(_detailsFetchedAt[provider] || 0);
            if (!force && lastFetched > 0 && (now - lastFetched) < 60000) {
                continue;
            }
            let cmd = "";
            try {
                cmd = SnapshotModel.buildCliDetailsCommand(provider);
            } catch (_err) {
                continue;
            }
            _detailsInFlight[provider] = true;
            _detailsCommandToProvider[cmd] = provider;
            detailsSource.connectSource(cmd);
        }
    }

    function poll(withSpending) {
        if (_pollInFlight) {
            return;
        }
        const action = withSpending ? "snapshot-spending" : "snapshot";
        const cmd = SnapshotModel.buildCommand(executable, action);
        _pollInFlight = true;
        _activePollCommand = cmd;
        watchdog.restart();
        snapshotSource.connectSource(cmd);
    }

    function refresh() {
        const cmd = SnapshotModel.buildCommand(executable, "refresh");
        actionSource.connectSource(cmd);
        _detailsFetchedAt = ({});
        delayedPollTimer.restart();
        if (popupOpen) {
            refreshProviderDetails(true);
        }
    }

    function launch(page) {
        const cmd = SnapshotModel.buildCommand(executable, page);
        actionSource.connectSource(cmd);
    }

    function startBackend() {
        const cmd = SnapshotModel.buildCommand(executable, "background", { launchNoTray: launchNoTray });
        actionSource.connectSource(cmd);
        delayedPollTimer.restart();
    }

    onExecutableChanged: Qt.callLater(() => poll(false))
    onPopupOpenChanged: {
        if (popupOpen) {
            refreshProviderDetails(false);
        }
    }

    Component.onCompleted: Qt.callLater(() => poll(false))

    Timer {
        id: pollTimer
        interval: Math.max(2000, root.pollIntervalMs)
        repeat: true
        running: true
        onTriggered: root.poll(false)
    }

    Timer {
        id: delayedPollTimer
        interval: 600
        repeat: false
        onTriggered: root.poll(false)
    }

    Timer {
        id: watchdog
        interval: 10000
        repeat: false
        onTriggered: {
            if (root._pollInFlight && root._activePollCommand !== "") {
                snapshotSource.disconnectSource(root._activePollCommand);
                root._pollInFlight = false;
                root._activePollCommand = "";
            }
        }
    }

    Plasma5Support.DataSource {
        id: snapshotSource
        engine: "executable"

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            if (sourceName === root._activePollCommand) {
                watchdog.stop();
                root._pollInFlight = false;
                root._activePollCommand = "";
            }
            const exitCode = data["exit code"] !== undefined ? Number(data["exit code"]) : 1;
            const stdout = data["stdout"] !== undefined ? String(data["stdout"]) : "";
            const model = SnapshotModel.parseSnapshot(stdout, exitCode);
            root.applyModel(model);
        }
    }

    Plasma5Support.DataSource {
        id: actionSource
        engine: "executable"

        onNewData: (sourceName, _data) => {
            disconnectSource(sourceName);
        }
    }

    Plasma5Support.DataSource {
        id: detailsSource
        engine: "executable"

        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            const provider = root._detailsCommandToProvider[sourceName] || "";
            if (sourceName in root._detailsCommandToProvider) {
                delete root._detailsCommandToProvider[sourceName];
            }
            if (provider !== "") {
                root._detailsInFlight[provider] = false;
                root._detailsFetchedAt[provider] = Date.now();
            }
            const exitCode = data["exit code"] !== undefined ? Number(data["exit code"]) : 1;
            const stdout = data["stdout"] !== undefined ? String(data["stdout"]) : "";
            const parsed = SnapshotModel.parseProviderDetails(stdout, exitCode, provider);
            if (parsed.ok && parsed.provider !== "") {
                const next = Object.assign({}, root.providerDetails || {});
                next[parsed.provider] = parsed.sections;
                root.providerDetails = next;
            }
        }
    }
}
