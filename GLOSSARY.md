# CodexBar KDE

KDE Plasma 6 panel and popup adapter for CodexBar, displaying AI coding-provider quotas, reset countdowns, and local spending without owning provider polling or credentials.

## Language

**Backend Daemon**:
The `codexbar-linux` process that owns provider polling intervals, display preferences, desktop notifications, and the local IPC snapshot socket.
_Avoid_: server, agent, helper

**Provider CLI**:
The `CodexBarCLI` (`codexbar`) binary that owns provider authentication, OAuth or API-key resolution, quota fetching, and local cost scans.
_Avoid_: fetcher, scraper, backend

**Snapshot**:
The redacted `schemaVersion: 1` status projection emitted by the Backend Daemon for panel adapters, containing display values and reset text without account identity or credentials.
_Avoid_: payload, response, dump

**Bar Entry**:
A single formatted provider segment rendered inline in the Plasma panel with an optional provider logo and concise quota metrics.
_Avoid_: badge, pill, chip

**Quota Window**:
A time-bounded provider allowance such as a five-hour session window or a seven-day weekly window, paired with a remaining or used percentage and reset timestamp.
_Avoid_: bucket, tier, slot

**Scoped Cap**:
A quota window bound to a specific model or family alongside a provider's general quota window.
_Avoid_: sub-quota, model limit

**Pace**:
The signed deviation between actual usage and an even sustainable consumption rate across the current quota window.
_Avoid_: burn rate, velocity

**Stale State**:
Retained last-known quota data displayed after a failed refresh until a subsequent poll succeeds.
_Avoid_: offline, expired, disconnected

**Local Spending**:
Estimated calendar-day and 30-day token usage and cost scanned from local transcripts on this machine, distinct from provider invoices.
_Avoid_: invoice, billing, charge
