import QtQuick
import QtTest

import "../../plasmoid/package/contents/ui"

Item {
    id: harness
    width: 520
    height: 600

    function makePopulatedBridge() {
        return {
            available: true,
            stale: true,
            busy: false,
            error: "",
            updated: "just now",
            quotaDisplay: "remaining",
            summary: "codex 63% · claude 8%",
            hasBarEntries: true,
            barEntries: [
                { provider: "codex", tag: "Codex", text: "5H 63% · 7D 80% · -4%" },
                { provider: "claude", tag: "Claude", text: "5H 8% · +10%" }
            ],
            overflowCount: 1,
            entries: [
                {
                    provider: "codex",
                    plan: "Pro",
                    status: "Operational",
                    statusLevel: "ok",
                    updatedAt: "2026-12-06T07:55:00Z",
                    error: "",
                    windows: [
                        {
                            key: "session",
                            label: "5h session",
                            remaining: 63,
                            displayValue: 63,
                            displaySuffix: "left",
                            warning: false,
                            resetText: "Resets in 2h",
                            paceExpected: null
                        },
                        {
                            key: "weekly",
                            label: "7d weekly",
                            remaining: 80,
                            displayValue: 80,
                            displaySuffix: "left",
                            warning: false,
                            resetText: "Resets in 4d",
                            paceExpected: 24
                        }
                    ],
                    resetCredits: { available: 1, soonestExpiry: "in 2d" }
                },
                {
                    provider: "claude",
                    plan: "Max",
                    status: "",
                    statusLevel: "",
                    updatedAt: "2026-12-06T07:55:00Z",
                    error: "",
                    windows: [
                        {
                            key: "session",
                            label: "5h session",
                            remaining: 8,
                            displayValue: 8,
                            displaySuffix: "left",
                            warning: true,
                            resetText: "Resets in 42m",
                            paceExpected: 82
                        }
                    ],
                    resetCredits: null
                },
                {
                    provider: "openrouter",
                    plan: "Balance: $42.50",
                    status: "",
                    statusLevel: "",
                    updatedAt: "2026-12-06T10:41:36Z",
                    error: "No quota windows reported.",
                    windows: [],
                    extraUsage: null,
                    credits: null,
                    resetCredits: null
                }
            ],
            providerDetails: {
                openrouter: [
                    {
                        title: "Credits",
                        rows: [
                            { label: "Remaining", value: "$42.50", secondaryValue: "" }
                        ]
                    },
                    {
                        title: "API key",
                        rows: [
                            { label: "Today", value: "$1.23", secondaryValue: "" }
                        ]
                    }
                ]
            },
            spending: [
                { provider: "codex", today: 1.25, month: 34.5, provenance: "local scan", error: "" }
            ],
            costBusy: false,
            costError: "",
            refreshCalls: 0,
            startCalls: 0,
            launchedPages: [],
            refresh: function() { this.refreshCalls += 1; },
            startBackend: function() { this.startCalls += 1; },
            launch: function(page) { this.launchedPages.push(page); }
        };
    }

    function makeUnavailableBridge() {
        return {
            available: false,
            stale: false,
            busy: false,
            error: "",
            updated: "",
            quotaDisplay: "remaining",
            summary: "CodexBar —",
            hasBarEntries: false,
            barEntries: [],
            overflowCount: 0,
            entries: [],
            providerDetails: ({}),
            spending: [],
            costBusy: false,
            costError: "",
            refreshCalls: 0,
            startCalls: 0,
            launchedPages: [],
            refresh: function() { this.refreshCalls += 1; },
            startBackend: function() { this.startCalls += 1; },
            launch: function(page) { this.launchedPages.push(page); }
        };
    }

    Component {
        id: compactComponent
        CompactView {}
    }

    Component {
        id: fullComponent
        FullView {}
    }

    SignalSpy {
        id: toggleSpy
        signalName: "toggleRequested"
    }

    SignalSpy {
        id: refreshSpy
        signalName: "refreshRequested"
    }

    TestCase {
        name: "CodexBarViews"
        when: windowShown

        function collectTexts(item, out) {
            if (!item) {
                return;
            }
            if (item.visible !== false && typeof item.text === "string" && item.text.length > 0) {
                out.push(item.text);
            }
            if (item.children) {
                for (let i = 0; i < item.children.length; i += 1) {
                    collectTexts(item.children[i], out);
                }
            }
        }

        function test_compact_structured_and_clicks() {
            const bridge = harness.makePopulatedBridge();
            const compact = createTemporaryObject(compactComponent, harness, {
                bridge: bridge,
                vertical: false
            });
            verify(compact !== null);
            waitForRendering(compact);

            verify(compact.implicitWidth > 40);
            verify(compact.implicitHeight >= 16);

            const texts = [];
            collectTexts(compact, texts);
            verify(texts.includes("!"));
            verify(texts.includes("+1"));
            verify(texts.some(t => t.indexOf("5H 63%") !== -1));

            toggleSpy.target = compact;
            refreshSpy.target = compact;
            toggleSpy.clear();
            refreshSpy.clear();

            mouseClick(compact, compact.width / 2, compact.height / 2, Qt.LeftButton);
            compare(toggleSpy.count, 1);

            mouseClick(compact, compact.width / 2, compact.height / 2, Qt.MiddleButton);
            compare(refreshSpy.count, 1);
        }

        function test_compact_unavailable_fallback() {
            const compact = createTemporaryObject(compactComponent, harness, {
                bridge: harness.makeUnavailableBridge(),
                vertical: false
            });
            verify(compact !== null);
            waitForRendering(compact);

            const texts = [];
            collectTexts(compact, texts);
            verify(texts.includes("CodexBar —"));
        }

        function test_full_unavailable_and_populated() {
            const unavailableBridge = harness.makeUnavailableBridge();
            const unavailableView = createTemporaryObject(fullComponent, harness, {
                bridge: unavailableBridge,
                width: 360,
                height: 440
            });
            verify(unavailableView !== null);
            waitForRendering(unavailableView);

            const emptyTexts = [];
            collectTexts(unavailableView, emptyTexts);
            verify(emptyTexts.some(t => t.indexOf("CodexBar backend is not running") !== -1));

            const populatedBridge = harness.makePopulatedBridge();
            const populatedView = createTemporaryObject(fullComponent, harness, {
                bridge: populatedBridge,
                width: 360,
                height: 520
            });
            verify(populatedView !== null);
            waitForRendering(populatedView);

            const fullTexts = [];
            collectTexts(populatedView, fullTexts);
            verify(fullTexts.includes("CODEX"));
            verify(fullTexts.includes("CLAUDE"));
            verify(fullTexts.includes("OPENROUTER"));
            verify(fullTexts.includes("Today"));
            verify(fullTexts.includes("$1.23"));
            verify(!fullTexts.includes("No quota windows reported."));
            verify(fullTexts.some(t => t.indexOf("8% left") !== -1));
            verify(fullTexts.some(t => t.indexOf("Today $1.25") !== -1));
        }
    }
}
