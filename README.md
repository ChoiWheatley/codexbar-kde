# CodexBar for KDE Plasma 6 (Wayland)

Pure QML KDE Plasma 6 panel widget (`io.github.choiwheatley.codexbar`) for [steipete/CodexBar](https://github.com/steipete/CodexBar).
It consumes the official `codexbar-linux` daemon's redacted `schemaVersion: 1` local snapshot without reimplementing provider polling, credentials, or local cost scans.

## Architecture

- **Provider CLI (`codexbar`)**: Owns provider authentication (OAuth / existing CLI sessions for Codex, Claude, Antigravity, Copilot; API keys via `codexbar config set-api-key`) and usage fetching.
- **Backend Daemon (`codexbar-linux`)**: Owns polling, settings (`~/.config/codexbar/linux.json`), D-Bus notifications, Usage & Spend / Settings windows, and `$XDG_RUNTIME_DIR/codexbar-linux/desktop.sock`.
- **Plasma 6 Plasmoid (`plasmoid/package`)**: Renders inline bar segments (`CompactView.qml`) and popup quota cards, CLI `details` fallback for windowless providers (such as OpenRouter), and cached Local Spending (`FullView.qml`) over `BackendBridge.qml` and `SnapshotModel.mjs`.

See [GLOSSARY.md](GLOSSARY.md) and [ADR-0001](docs/adr/0001-pure-qml-cli-ipc-transport.md) for domain definitions and transport design rationale.

## Prerequisites (Arch Linux / KDE Plasma 6)

```sh
sudo pacman -S --needed curl python qt6-base qt6-declarative qt6-svg qt6-wayland plasma5support
```

## Install

### Arch Linux (AUR)

```sh
yay -S codexbar-kde        # latest tagged release (pure Plasma 6 widget + upstream helper)
# or: yay -S codexbar-kde-git
codexbar-kde-install-upstream
~/.local/bin/codexbar-linux --background --no-tray
```

The PKGBUILDs live in [`packaging/arch`](packaging/arch).

### From Source / Per-User

1. Install official `CodexBarCLI`, `CodexBarDesktop`, and sync provider SVG icons:
   ```sh
   make install-upstream
   ```
   > `scripts/install-upstream.sh` defaults to `CodexBarCLI v0.84.0` + `CodexBarDesktop v0.85.0` (avoiding a `v0.85.0` Linux CLI `SIGSEGV` regression on JS plugins such as OpenRouter; override with `--cli-version` / `--desktop-version`). It also runs `scripts/patch-openrouter-keys.py` so Management API Keys aggregate real-time `Today` / `This week` / `This month` spend across all OpenRouter API keys via `/api/v1/keys?include_disabled=true`.
2. Install the Plasma 6 widget:
   ```sh
   make install-plasmoid
   ```
   When upgrading an already-loaded widget, restart the Plasma shell so `QQmlEngine` picks up the updated QML/MJS files:
   ```sh
   systemctl --user restart plasma-plasmashell
   ```
3. Start the backend daemon without a duplicate system tray icon:
   ```sh
   ~/.local/bin/codexbar-linux --background --no-tray
   ```
4. Right-click your Plasma panel → **Add or Manage Widgets…** → add **CodexBar**.

## Authentication Quick Reference

- **OAuth / CLI providers** (`codex`, `claude`, `antigravity`): Sign in with each provider's CLI (`codex`, `claude`, `agy`), or open **Settings…** from the CodexBar popup.
- **API-key providers** (avoiding shell history):
  ```sh
  wl-paste -n | ~/.local/bin/codexbar config set-api-key --provider openrouter --stdin && wl-copy -c
  ```

## Test

```sh
make test
```

## License

This project is licensed under the [MIT License](LICENSE).

Upstream binaries, schemas, and synced provider SVG assets are from [steipete/CodexBar](https://github.com/steipete/CodexBar) (MIT License).
