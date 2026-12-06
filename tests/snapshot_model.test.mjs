import test from "node:test";
import assert from "node:assert/strict";
import {
    buildCliDetailsCommand,
    buildCommand,
    formatCompactFallback,
    formatCredits,
    formatExtraUsage,
    formatPaceText,
    formatSpendingLine,
    parseProviderDetails,
    parseSnapshot,
    shellQuote,
    shouldHideEmptyQuotaError,
} from "../plasmoid/package/contents/code/SnapshotModel.mjs";

const SAMPLE_SNAPSHOT = {
    schemaVersion: 1,
    pid: 12345,
    summary: "codex 63% · claude 88%",
    barEntries: [
        { provider: "codex", tag: "Codex", text: "5H 63% · 7D 80% · -4%" },
        { provider: "claude", tag: "Claude", text: "5H 88% · 7D 72% · +10%" },
    ],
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
                    resetText: "Resets in 2h 14m",
                    paceExpected: null,
                },
                {
                    key: "weekly",
                    label: "7d weekly",
                    remaining: 80,
                    displayValue: 80,
                    displaySuffix: "left",
                    warning: false,
                    resetText: "Resets in 4d",
                    paceExpected: 24,
                },
            ],
            credits: null,
            extraUsage: null,
            resetCredits: { available: 1, soonestExpiry: "in 2d" },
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
                    paceExpected: 82,
                },
            ],
        },
        {
            provider: "antigravity",
            plan: "",
            status: "",
            statusLevel: "",
            updatedAt: "2026-12-06T07:55:00Z",
            error: "",
            windows: [
                {
                    key: "extra:abc123",
                    label: "Claude / GPT",
                    remaining: 95,
                    displayValue: 95,
                    displaySuffix: "left",
                    warning: false,
                    resetText: "Resets in 4h",
                },
            ],
        },
    ],
    quotaDisplay: "remaining",
    busy: false,
    stale: false,
    error: "",
    updated: "just now",
    costBusy: false,
    costProviders: 1,
    costError: "",
    spending: [
        {
            provider: "codex",
            today: 1.25,
            month: 34.5,
            tokens: 1200000,
            provenance: "local scan",
            error: "",
        },
    ],
};

test("parseSnapshot parses valid schemaVersion 1 with overflow +N", () => {
    const model = parseSnapshot(JSON.stringify(SAMPLE_SNAPSHOT), 0);
    assert.equal(model.available, true);
    assert.equal(model.schemaVersion, 1);
    assert.equal(model.hasBarEntries, true);
    assert.equal(model.barEntries.length, 2);
    assert.equal(model.entries.length, 3);
    assert.equal(model.overflowCount, 1);
    assert.equal(model.entries[1].windows[0].warning, true);
    assert.equal(model.spending.length, 1);
    assert.equal(formatSpendingLine(model.spending[0]), "Today $1.25 · 30d $34.50 · local scan");
    assert.equal(formatPaceText(model.entries[0].windows[1]), "-4% pace");
    assert.equal(formatPaceText(model.entries[1].windows[0]), "+10% pace");
});

test("parseSnapshot falls back to summary when barEntries is absent or empty", () => {
    const legacy = { ...SAMPLE_SNAPSHOT, barEntries: [], stale: true };
    const model = parseSnapshot(JSON.stringify(legacy), 0);
    assert.equal(model.available, true);
    assert.equal(model.hasBarEntries, false);
    assert.equal(model.overflowCount, 0);
    assert.equal(formatCompactFallback(model), "! codex 63% · claude 88%");
});

test("parseSnapshot marks non-zero exit, invalid JSON, and bad schemaVersion unavailable", () => {
    assert.equal(parseSnapshot(JSON.stringify(SAMPLE_SNAPSHOT), 1).available, false);
    assert.equal(parseSnapshot("", 0).available, false);
    assert.equal(parseSnapshot("{not-json", 0).available, false);
    assert.equal(parseSnapshot(JSON.stringify({ schemaVersion: 2, entries: [] }), 0).available, false);
    assert.equal(parseSnapshot(JSON.stringify({ schemaVersion: 1 }), 0).available, false);
    assert.equal(formatCompactFallback(unavailableFallback()), "CodexBar —");
});

function unavailableFallback() {
    return parseSnapshot("", 1);
}

test("parseSnapshot clamps out-of-range percentage values", () => {
    const edge = {
        ...SAMPLE_SNAPSHOT,
        entries: [
            {
                provider: "codex",
                windows: [{ key: "s", label: "5h", remaining: 140, displayValue: -12 }],
            },
        ],
    };
    const model = parseSnapshot(JSON.stringify(edge), 0);
    assert.equal(model.entries[0].windows[0].remaining, 100);
    assert.equal(model.entries[0].windows[0].displayValue, 0);
});

test("shellQuote and buildCommand safely escape metacharacters and detach GUI commands", () => {
    assert.equal(shellQuote("/opt/my 'dir'/codexbar"), "'/opt/my '\\''dir'\\''/codexbar'");

    const defaultSnap = buildCommand("codexbar-linux", "snapshot");
    assert.match(defaultSnap, /command -v codexbar-linux/);
    assert.match(defaultSnap, /"\$HOME\/\.local\/bin\/codexbar-linux"/);
    assert.match(defaultSnap, /"\$CB_BIN" --snapshot$/);
    assert.doesNotMatch(defaultSnap, /setsid/);

    const spendSnap = buildCommand("", "snapshot-spending");
    assert.match(spendSnap, /--snapshot --with-spending$/);

    const guiCmd = buildCommand("/tmp/evil $(id) `uname`; rm -rf /", "usage");
    assert.match(guiCmd, /^CB_BIN='\/tmp\/evil \$\(id\) `uname`; rm -rf \/'; setsid -f "\$CB_BIN" --usage >\/dev\/null 2>&1 <\/dev\/null$/);

    const bgNoTray = buildCommand("codexbar-linux", "background", { launchNoTray: true });
    assert.match(bgNoTray, /PATH="\$HOME\/\.local\/bin:\$PATH" setsid -f "\$CB_BIN" --background --no-tray >\/dev\/null 2>&1 <\/dev\/null$/);

    const bgWithTray = buildCommand("codexbar-linux", "background", { launchNoTray: false });
    assert.match(bgWithTray, /PATH="\$HOME\/\.local\/bin:\$PATH" setsid -f/);
    assert.doesNotMatch(bgWithTray, /--no-tray/);

    assert.throws(() => buildCommand("codexbar-linux", "arbitrary;id"), /Unsupported CodexBar action/);
});

test("buildCliDetailsCommand validates provider IDs and builds safe CLI command", () => {
    const cmd = buildCliDetailsCommand("openrouter");
    assert.match(cmd, /command -v codexbar/);
    assert.match(cmd, /usage --format json --json-only --provider 'openrouter'$/);
    assert.throws(() => buildCliDetailsCommand("openrouter; rm -rf /"), /Invalid provider ID/);
    assert.throws(() => buildCliDetailsCommand(""), /Invalid provider ID/);
});

test("parseProviderDetails parses OpenRouter details and shouldHideEmptyQuotaError works", () => {
    const raw = JSON.stringify([
        {
            provider: "openrouter",
            source: "api",
            usage: {
                primary: null,
                details: [
                    {
                        title: "Credits",
                        rows: [
                            { label: "Remaining", value: "$42.50" },
                            { label: "Used", value: "$57.50" },
                        ],
                    },
                    {
                        title: "API key",
                        rows: [
                            { label: "Today", value: "$1.23" },
                            { label: "API key limit", value: "No limit configured" },
                        ],
                    },
                    { title: "Empty", rows: [] },
                ],
            },
        },
    ]);
    const parsed = parseProviderDetails(raw, 0, "openrouter");
    assert.equal(parsed.ok, true);
    assert.equal(parsed.provider, "openrouter");
    assert.equal(parsed.sections.length, 2);
    assert.equal(parsed.sections[1].rows[0].label, "Today");
    assert.equal(parsed.sections[1].rows[0].value, "$1.23");

    assert.equal(parseProviderDetails(raw, 1, "openrouter").ok, false);
    assert.equal(parseProviderDetails("{bad", 0, "openrouter").ok, false);

    assert.equal(
        shouldHideEmptyQuotaError({ error: "No quota windows reported." }, parsed.sections),
        true
    );
    assert.equal(
        shouldHideEmptyQuotaError({ error: "No quota windows reported." }, []),
        false
    );
    assert.equal(
        shouldHideEmptyQuotaError({ error: "Real auth failure" }, parsed.sections),
        false
    );
});

test("formatExtraUsage and formatCredits handle USD and non-USD balances", () => {
    assert.equal(
        formatExtraUsage({ period: "Extra usage", currency: "Credits", used: 0, limit: 0, balance: 1250.547 }),
        "Extra usage · Used 0 Credits · Balance 1250.55 Credits"
    );
    assert.equal(
        formatExtraUsage({ period: "This month", currency: "USD", used: 4.5, limit: 20, balance: 15.5 }),
        "This month · $4.50 / $20.00 · Balance $15.50"
    );
    assert.equal(formatExtraUsage(null), "");
    assert.equal(formatCredits(1250.547), "Credits: 1250.55");
    assert.equal(formatCredits(null), "");
});
