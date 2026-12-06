# KDE Plasma (Wayland) Compatibility & Verification Log

Target environment:
- **OS**: Arch Linux (Kernel `7.3.6-arch1-2`, x86_64)
- **Desktop**: KDE Plasma `6.8.3` · KDE Frameworks `6.32.0` · Qt `6.12.1` · Graphics Platform `Wayland` (KWin)
- **Upstream CodexBar**: `CodexBarCLI v0.84.0` + `CodexBarDesktop v0.85.0` (`codexbar-linux`)

## Automated & CLI/IPC Verification

| Check | Status | Notes |
| --- | --- | --- |
| `node --test tests/*.test.mjs` | Passed (9/9) | Unit tests for `SnapshotModel.mjs` and `scripts/patch-openrouter-keys.py` (`parseSnapshot`, `parseProviderDetails`, `buildCliDetailsCommand`, `shouldHideEmptyQuotaError`, `/api/v1/keys` multi-key spend aggregation, quoting, `setsid -f` detach) |
| `qmltestrunner -input tests/qml` (offscreen) | Passed (5/5) | Verified under isolated temp `XDG_CONFIG_HOME` (prevents `KConfig::isConfigWritable(true)` from spawning `kdialog` in read-only sandboxes), including OpenRouter `details` rendering & empty-quota error suppression |
| Upstream `CodexBarCLI` & `CodexBarDesktop` SHA256 install | Passed (`CLI 0.84.0` / `Desktop 0.85.0`) | `CodexBarCLI v0.85.0` (both glibc and static musl) crashed with `SIGSEGV` (`swift_task_localValuePush` in `ProviderPluginHTTPResponse.fetch`) on OpenRouter; pinned `CodexBarCLI` to `v0.84.0` while keeping `codexbar-linux 0.85.0` and 111 synced `ProviderIcon-*.svg` files |
| `kpackagetool6 -t Plasma/Applet` registration | Passed | `io.github.choiwheatley.codexbar` upgraded in `~/.local/share/plasma/plasmoids/io.github.choiwheatley.codexbar/` |
| `codexbar-linux --background --no-tray` live socket | Passed | Live Wayland daemon listening at `$XDG_RUNTIME_DIR/codexbar-linux/desktop.sock` (`0700`) |
| `codexbar-linux --snapshot` schema v1 + CLI `details` fallback | Passed | `stale: false`, global `error: ""`; `codex` (1 window + `extraUsage`), `claude` (2 windows), `antigravity` (4 windows via `agy 1.5.25`), and `openrouter` (`scripts/patch-openrouter-keys.py` aggregates all API keys via `/api/v1/keys?include_disabled=true` into `All API keys (N)` with `Today`, `This week`, `This month`, and `BYOK today`) |

## Hands-on KWin Wayland GUI Checklist (User Verification)

- [ ] **Panel Inline Bar (`CompactView`)**: Add **CodexBar** to a Plasma panel; verify provider SVG logos tint cleanly in Breeze Light & Dark themes and `barEntries` + `+N` render without clipping.
- [ ] **Middle-Click Refresh**: Middle-click the panel widget and confirm refresh triggers without opening the popup.
- [ ] **Plasma Popup (`FullView`)**: Left-click to open popup; verify provider cards, warning colors, reset countdowns, and cached Local Spending display properly.
- [ ] **Usage & Spend / Settings Launch**: Click `Usage & Spend…` and `Settings…` from popup; confirm KWin Wayland opens native `codexbar-linux` windows without blocking Plasma shell.
- [ ] **Quick View Pinning (`codexbar-linux --quick-view`)**: Test native move/pin behavior on KWin Wayland.
- [ ] **Tray Behavior**: Confirm `--no-tray` suppresses duplicate SNI tray icon when using the Plasmoid.
- [ ] **D-Bus Notifications**: Confirm `org.freedesktop.Notifications` alerts arrive natively in Plasma notifications.
- [ ] **Terminal Login (`xdg-terminal-exec`)**: Verify Codex/Claude sign-in action from Settings launches the configured terminal cleanly.
