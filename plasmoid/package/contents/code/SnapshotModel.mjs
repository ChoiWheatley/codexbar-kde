const ALLOWED_ACTIONS = new Set([
    "snapshot",
    "snapshot-spending",
    "refresh",
    "usage",
    "settings",
    "spending",
    "background",
    "quit",
]);

const DETACHED_ACTIONS = new Set(["usage", "settings", "spending", "background"]);

export function shellQuote(value) {
    const str = String(value === undefined || value === null ? "" : value);
    return "'" + str.replace(/'/g, "'\\''") + "'";
}

export function resolveExecutableAssignment(configuredExecutable) {
    const trimmed = String(configuredExecutable === undefined || configuredExecutable === null ? "" : configuredExecutable).trim();
    if (!trimmed || trimmed === "codexbar-linux") {
        return 'CB_BIN=$(command -v codexbar-linux 2>/dev/null || printf \'%s\' "$HOME/.local/bin/codexbar-linux")';
    }
    return "CB_BIN=" + shellQuote(trimmed);
}

export function buildCommand(configuredExecutable, action, options = {}) {
    if (!ALLOWED_ACTIONS.has(action)) {
        throw new Error("Unsupported CodexBar action: " + String(action));
    }

    const assign = resolveExecutableAssignment(configuredExecutable);
    const args = [];

    if (action === "snapshot") {
        args.push("--snapshot");
    } else if (action === "snapshot-spending") {
        args.push("--snapshot", "--with-spending");
    } else if (action === "background") {
        args.push("--background");
        if (options.launchNoTray !== false) {
            args.push("--no-tray");
        }
    } else {
        args.push("--" + action);
    }

    const invocation = '"$CB_BIN" ' + args.join(" ");
    if (DETACHED_ACTIONS.has(action)) {
        const prefix = action === "background" ? 'PATH="$HOME/.local/bin:$PATH" ' : "";
        return assign + "; " + prefix + "setsid -f " + invocation + " >/dev/null 2>&1 </dev/null";
    }
    return assign + "; " + invocation;
}

const PROVIDER_ID_RE = /^[a-z0-9][a-z0-9-]{0,48}$/;

export function buildCliDetailsCommand(providerId) {
    const id = String(providerId === undefined || providerId === null ? "" : providerId).trim();
    if (!PROVIDER_ID_RE.test(id)) {
        throw new Error("Invalid provider ID: " + String(providerId));
    }
    const assignCli = 'CB_CLI=$(command -v codexbar 2>/dev/null || printf \'%s\' "$HOME/.local/bin/codexbar")';
    return assignCli + '; "$CB_CLI" usage --format json --json-only --provider ' + shellQuote(id);
}

function clampPercent(value) {
    const num = Number(value);
    if (!Number.isFinite(num)) {
        return 0;
    }
    return Math.max(0, Math.min(100, num));
}

function normalizeWindow(raw) {
    const item = raw && typeof raw === "object" ? raw : {};
    const remaining = Number.isFinite(Number(item.remaining)) ? clampPercent(item.remaining) : 0;
    const rawDisplay = item.displayValue !== undefined ? item.displayValue : remaining;
    const displayValue = clampPercent(rawDisplay);
    const paceExpected = Number.isFinite(Number(item.paceExpected)) ? Number(item.paceExpected) : null;

    return {
        key: typeof item.key === "string" ? item.key : "",
        label: typeof item.label === "string" && item.label ? item.label : (typeof item.key === "string" ? item.key : "Quota"),
        remaining,
        displayValue,
        displaySuffix: typeof item.displaySuffix === "string" && item.displaySuffix ? item.displaySuffix : "left",
        warning: Boolean(item.warning),
        resetText: typeof item.resetText === "string" ? item.resetText : "",
        resetsAt: typeof item.resetsAt === "string" ? item.resetsAt : "",
        paceExpected,
    };
}

function normalizeBarEntry(raw) {
    const item = raw && typeof raw === "object" ? raw : {};
    const provider = typeof item.provider === "string" ? item.provider : "";
    const tag = typeof item.tag === "string" && item.tag ? item.tag : provider;
    const text = typeof item.text === "string" ? item.text : "";
    return { provider, tag, text };
}

function normalizeEntry(raw) {
    const item = raw && typeof raw === "object" ? raw : {};
    const windows = Array.isArray(item.windows) ? item.windows.map(normalizeWindow) : [];
    return {
        provider: typeof item.provider === "string" ? item.provider : "",
        windows,
        error: typeof item.error === "string" ? item.error : "",
        plan: typeof item.plan === "string" ? item.plan : "",
        status: typeof item.status === "string" ? item.status : "",
        statusLevel: typeof item.statusLevel === "string" ? item.statusLevel : "",
        updatedAt: typeof item.updatedAt === "string" ? item.updatedAt : "",
        credits: item.credits !== undefined ? item.credits : null,
        extraUsage: item.extraUsage && typeof item.extraUsage === "object" ? item.extraUsage : null,
        resetCredits: item.resetCredits && typeof item.resetCredits === "object" ? item.resetCredits : null,
    };
}

function normalizeSpendingItem(raw) {
    const item = raw && typeof raw === "object" ? raw : {};
    return {
        provider: typeof item.provider === "string" ? item.provider : "",
        today: item.today !== undefined ? item.today : null,
        month: item.month !== undefined ? item.month : null,
        tokens: item.tokens !== undefined ? item.tokens : null,
        provenance: typeof item.provenance === "string" ? item.provenance : "",
        error: typeof item.error === "string" ? item.error : "",
    };
}

export function unavailableModel(errorMessage = "") {
    return {
        available: false,
        schemaVersion: 0,
        pid: 0,
        stale: false,
        busy: false,
        error: errorMessage,
        updated: "",
        quotaDisplay: "remaining",
        summary: "CodexBar —",
        hasBarEntries: false,
        barEntries: [],
        overflowCount: 0,
        entries: [],
        spending: [],
        costBusy: false,
        costProviders: 0,
        costError: "",
    };
}

export function parseSnapshot(rawStdout, exitCode = 0) {
    if (exitCode !== 0) {
        return unavailableModel("");
    }
    const text = typeof rawStdout === "string" ? rawStdout.trim() : "";
    if (!text) {
        return unavailableModel("");
    }

    let data;
    try {
        data = JSON.parse(text);
    } catch (_err) {
        return unavailableModel("Invalid snapshot JSON");
    }

    if (!data || typeof data !== "object" || data.schemaVersion !== 1 || !Array.isArray(data.entries)) {
        return unavailableModel("Unsupported snapshot schema");
    }

    const entries = data.entries.map(normalizeEntry);
    const barEntries = Array.isArray(data.barEntries)
        ? data.barEntries.map(normalizeBarEntry).filter((b) => b.provider || b.tag || b.text)
        : [];
    const hasBarEntries = barEntries.length > 0;
    const overflowCount = hasBarEntries ? Math.max(0, entries.length - barEntries.length) : 0;
    const spending = Array.isArray(data.spending) ? data.spending.map(normalizeSpendingItem) : [];

    return {
        available: true,
        schemaVersion: 1,
        pid: Number.isFinite(Number(data.pid)) ? Number(data.pid) : 0,
        stale: Boolean(data.stale),
        busy: Boolean(data.busy),
        error: typeof data.error === "string" ? data.error : "",
        updated: typeof data.updated === "string" ? data.updated : "",
        quotaDisplay: typeof data.quotaDisplay === "string" && data.quotaDisplay ? data.quotaDisplay : "remaining",
        summary: typeof data.summary === "string" && data.summary ? data.summary : "CodexBar —",
        hasBarEntries,
        barEntries,
        overflowCount,
        entries,
        spending,
        costBusy: Boolean(data.costBusy),
        costProviders: Number.isFinite(Number(data.costProviders)) ? Number(data.costProviders) : spending.length,
        costError: typeof data.costError === "string" ? data.costError : "",
    };
}

function formatMoneyValue(value) {
    if (value === null || value === undefined) {
        return "";
    }
    if (typeof value === "number" && Number.isFinite(value)) {
        return "$" + value.toFixed(2);
    }
    if (typeof value === "object") {
        if (typeof value.formatted === "string" && value.formatted) {
            return value.formatted;
        }
        const numeric = value.costUSD ?? value.cost ?? value.usd ?? value.amount ?? value.total;
        if (typeof numeric === "number" && Number.isFinite(numeric)) {
            return "$" + numeric.toFixed(2);
        }
    }
    if (typeof value === "string" && value.trim()) {
        return value.trim();
    }
    return "";
}

export function formatSpendingLine(item) {
    if (!item || typeof item !== "object") {
        return "";
    }
    if (item.error) {
        return item.error;
    }
    const parts = [];
    const todayText = formatMoneyValue(item.today);
    const monthText = formatMoneyValue(item.month);
    if (todayText) {
        parts.push("Today " + todayText);
    }
    if (monthText) {
        parts.push("30d " + monthText);
    }
    if (item.provenance) {
        parts.push(item.provenance);
    }
    return parts.join(" · ");
}

export function formatPaceText(windowItem) {
    if (!windowItem || windowItem.paceExpected === null || windowItem.paceExpected === undefined) {
        return "";
    }
    const used = windowItem.displaySuffix === "used"
        ? windowItem.displayValue
        : 100 - windowItem.remaining;
    const delta = Math.round(used - windowItem.paceExpected);
    if (!Number.isFinite(delta)) {
        return "";
    }
    return (delta >= 0 ? "+" : "") + String(delta) + "% pace";
}

export function formatCompactFallback(model) {
    if (!model || !model.available) {
        return "CodexBar —";
    }
    const prefix = model.stale ? "! " : "";
    return prefix + (model.summary || "CodexBar —");
}

function formatCurrencyAmount(amount, currency) {
    const num = Number(amount);
    if (!Number.isFinite(num)) {
        return "";
    }
    const cur = typeof currency === "string" ? currency.trim() : "";
    if (!cur || cur.toUpperCase() === "USD") {
        return "$" + num.toFixed(2);
    }
    const rounded = Math.abs(num - Math.round(num)) < 0.005 ? String(Math.round(num)) : num.toFixed(2);
    return rounded + " " + cur;
}

export function formatExtraUsage(extraUsage) {
    if (!extraUsage || typeof extraUsage !== "object") {
        return "";
    }
    const currency = typeof extraUsage.currency === "string" ? extraUsage.currency : "";
    const parts = [];
    if (typeof extraUsage.period === "string" && extraUsage.period.trim()) {
        parts.push(extraUsage.period.trim());
    }
    const usedText = extraUsage.used !== null && extraUsage.used !== undefined
        ? formatCurrencyAmount(extraUsage.used, currency)
        : "";
    const limitNum = Number(extraUsage.limit);
    const limitText = Number.isFinite(limitNum) && limitNum > 0
        ? formatCurrencyAmount(limitNum, currency)
        : "";
    if (usedText && limitText) {
        parts.push(usedText + " / " + limitText);
    } else if (usedText) {
        parts.push("Used " + usedText);
    }
    if (extraUsage.balance !== null && extraUsage.balance !== undefined) {
        const balanceText = formatCurrencyAmount(extraUsage.balance, currency);
        if (balanceText) {
            parts.push("Balance " + balanceText);
        }
    }
    return parts.join(" · ");
}

export function formatCredits(credits) {
    if (credits === null || credits === undefined) {
        return "";
    }
    if (typeof credits === "number" && Number.isFinite(credits)) {
        const rounded = Math.abs(credits - Math.round(credits)) < 0.005
            ? String(Math.round(credits))
            : credits.toFixed(2);
        return "Credits: " + rounded;
    }
    if (typeof credits === "object") {
        const val = credits.remaining ?? credits.balance ?? credits.available;
        if (typeof val === "number" && Number.isFinite(val)) {
            return "Credits: " + val.toFixed(2);
        }
    }
    return "";
}

function normalizeDetailRows(rows) {
    if (!Array.isArray(rows)) {
        return [];
    }
    const normalized = [];
    for (const row of rows) {
        if (!row || typeof row !== "object") {
            continue;
        }
        const label = typeof row.label === "string" ? row.label.trim() : "";
        const value = typeof row.value === "string"
            ? row.value.trim()
            : (typeof row.value === "number" && Number.isFinite(row.value) ? String(row.value) : "");
        const secondaryValue = typeof row.secondaryValue === "string" ? row.secondaryValue.trim() : "";
        if (!label && !value) {
            continue;
        }
        normalized.push({ label, value, secondaryValue });
    }
    return normalized;
}

export function parseProviderDetails(rawStdout, exitCode = 0, expectedProvider = "") {
    if (exitCode !== 0) {
        return { ok: false, provider: expectedProvider, sections: [] };
    }
    const text = typeof rawStdout === "string" ? rawStdout.trim() : "";
    if (!text) {
        return { ok: false, provider: expectedProvider, sections: [] };
    }
    let parsed;
    try {
        parsed = JSON.parse(text);
    } catch (_err) {
        return { ok: false, provider: expectedProvider, sections: [] };
    }
    const list = Array.isArray(parsed) ? parsed : [parsed];
    let matched = null;
    if (expectedProvider) {
        matched = list.find((item) => item && typeof item === "object" && item.provider === expectedProvider) || null;
    }
    if (!matched) {
        matched = list.find((item) => item && typeof item === "object") || null;
    }
    if (!matched) {
        return { ok: false, provider: expectedProvider, sections: [] };
    }
    const provider = typeof matched.provider === "string" && matched.provider ? matched.provider : expectedProvider;
    const rawDetails = matched.usage && Array.isArray(matched.usage.details)
        ? matched.usage.details
        : (Array.isArray(matched.details) ? matched.details : []);
    const sections = [];
    for (const sec of rawDetails) {
        if (!sec || typeof sec !== "object") {
            continue;
        }
        const title = typeof sec.title === "string" ? sec.title.trim() : "";
        const rows = normalizeDetailRows(sec.rows);
        if (rows.length === 0) {
            continue;
        }
        sections.push({ title, rows });
    }
    return { ok: sections.length > 0, provider, sections };
}

function isListLike(value) {
    return Array.isArray(value) || Boolean(value && typeof value === "object" && typeof value.length === "number");
}

export function shouldHideEmptyQuotaError(entry, detailSections) {
    if (!entry || entry.error !== "No quota windows reported.") {
        return false;
    }
    const hasDetails = isListLike(detailSections) && detailSections.length > 0;
    const hasExtra = Boolean(entry.extraUsage);
    const hasCredits = entry.credits !== null && entry.credits !== undefined;
    return hasDetails || hasExtra || hasCredits;
}
