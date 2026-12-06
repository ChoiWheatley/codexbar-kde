#!/usr/bin/env bash
set -euo pipefail

# CodexBarCLI v0.85.0 on Linux segfaults (SIGSEGV in ProviderPluginHTTPResponse.fetch)
# for JS-plugin providers such as OpenRouter; pin CLI to v0.84.0 until fixed upstream.
CLI_VERSION="v0.84.0"
DESKTOP_VERSION="v0.85.0"
SKIP_DESKTOP_INSTALL=0
ICONS_ONLY=0
NO_ICONS=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        --version)
            CLI_VERSION="${2:?--version requires a tag like v0.85.0}"
            DESKTOP_VERSION="$CLI_VERSION"
            shift 2
            ;;
        --cli-version)
            CLI_VERSION="${2:?--cli-version requires a tag like v0.84.0}"
            shift 2
            ;;
        --desktop-version)
            DESKTOP_VERSION="${2:?--desktop-version requires a tag like v0.85.0}"
            shift 2
            ;;
        --skip-desktop-install)
            SKIP_DESKTOP_INSTALL=1
            shift
            ;;
        --icons-only)
            ICONS_ONLY=1
            shift
            ;;
        --no-icons)
            NO_ICONS=1
            shift
            ;;
        -h|--help)
            cat <<'EOF'
Usage: install-upstream.sh [--version TAG] [--cli-version TAG] [--desktop-version TAG] [--skip-desktop-install] [--icons-only] [--no-icons]

Downloads and SHA256-verifies official CodexBarCLI and CodexBarDesktop Linux archives
from steipete/CodexBar GitHub Releases, installs them into ~/.local, applies the
OpenRouter multi-key spend patch, and optionally syncs provider SVG logos into a local checkout.
EOF
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 2
            ;;
    esac
done

ARCH="$(uname -m)"
case "$ARCH" in
    x86_64|aarch64) ;;
    *)
        echo "Unsupported architecture: $ARCH" >&2
        exit 1
        ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ICON_ROOT="$REPO_ROOT/plasmoid/package/contents/icons"
PROVIDERS_DIR="$ICON_ROOT/providers"

PATCH_SCRIPT=""
for candidate in \
    "$SCRIPT_DIR/patch-openrouter-keys.py" \
    "/usr/share/codexbar-kde/patch-openrouter-keys.py"; do
    if [ -f "$candidate" ]; then
        PATCH_SCRIPT="$candidate"
        break
    fi
done

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

CLI_BASE_URL="https://github.com/steipete/CodexBar/releases/download/$CLI_VERSION"
DESKTOP_BASE_URL="https://github.com/steipete/CodexBar/releases/download/$DESKTOP_VERSION"
CLI_ARCHIVE="CodexBarCLI-$CLI_VERSION-linux-$ARCH.tar.gz"
DESKTOP_ARCHIVE="CodexBarDesktop-$DESKTOP_VERSION-linux-$ARCH.tar.gz"

cd "$WORK_DIR"

echo "Downloading CodexBarCLI $CLI_VERSION and CodexBarDesktop $DESKTOP_VERSION ($ARCH)..."
if [ "$ICONS_ONLY" -eq 0 ]; then
    curl -fSL "$CLI_BASE_URL/$CLI_ARCHIVE" -o "$CLI_ARCHIVE"
    curl -fSL "$CLI_BASE_URL/$CLI_ARCHIVE.sha256" -o "$CLI_ARCHIVE.sha256"
    sha256sum -c "$CLI_ARCHIVE.sha256"
fi

NEED_DESKTOP=1
if [ "$ICONS_ONLY" -eq 0 ] && [ "$SKIP_DESKTOP_INSTALL" -eq 1 ] && [ "$NO_ICONS" -eq 1 ]; then
    NEED_DESKTOP=0
fi

if [ "$NEED_DESKTOP" -eq 1 ]; then
    curl -fSL "$DESKTOP_BASE_URL/$DESKTOP_ARCHIVE" -o "$DESKTOP_ARCHIVE"
    curl -fSL "$DESKTOP_BASE_URL/$DESKTOP_ARCHIVE.sha256" -o "$DESKTOP_ARCHIVE.sha256"
    sha256sum -c "$DESKTOP_ARCHIVE.sha256"
fi

if [ "$ICONS_ONLY" -eq 0 ]; then
    CLI_DIR="$HOME/.local/lib/codexbar-cli"
    CLI_STAGE="$HOME/.local/lib/codexbar-cli.staging.$$"
    rm -rf "$CLI_STAGE"
    mkdir -p "$CLI_STAGE" "$HOME/.local/bin"
    tar -xzf "$CLI_ARCHIVE" -C "$CLI_STAGE"
    rm -rf "$CLI_DIR"
    mv "$CLI_STAGE" "$CLI_DIR"
    ln -sfn "$CLI_DIR/codexbar" "$HOME/.local/bin/codexbar"
    if [ -n "$PATCH_SCRIPT" ] && [ -f "$CLI_DIR/CodexBar_CodexBarCore.bundle/openrouter.js" ]; then
        python3 "$PATCH_SCRIPT" "$CLI_DIR/CodexBar_CodexBarCore.bundle/openrouter.js"
    fi
    echo "Installed CodexBarCLI: $("$HOME/.local/bin/codexbar" --version)"
fi

if [ "$NEED_DESKTOP" -eq 1 ]; then
    tar -xzf "$DESKTOP_ARCHIVE"
    DESKTOP_DIR="${DESKTOP_ARCHIVE%.tar.gz}"

    if [ "$ICONS_ONLY" -eq 0 ] && [ "$SKIP_DESKTOP_INSTALL" -eq 0 ]; then
        python3 "$DESKTOP_DIR/Integrations/Linux/install.py" --cli "$HOME/.local/bin/codexbar" --no-autostart
        echo "Installed CodexBarDesktop: $("$HOME/.local/bin/codexbar-linux" --version)"
    fi

    if [ "$NO_ICONS" -eq 0 ] && [ -d "$ICON_ROOT" ] && [ -w "$ICON_ROOT" ]; then
        mkdir -p "$PROVIDERS_DIR"
        rm -f "$PROVIDERS_DIR"/*.svg
        if [ -f "$DESKTOP_DIR/THIRD_PARTY_NOTICES" ]; then
            cp "$DESKTOP_DIR/THIRD_PARTY_NOTICES" "$ICON_ROOT/THIRD_PARTY_NOTICES"
        fi

        SVG_COUNT=0
        if [ -d "$DESKTOP_DIR/Integrations/Omarchy/icons" ]; then
            for svg in "$DESKTOP_DIR"/Integrations/Omarchy/icons/ProviderIcon-*.svg; do
                [ -f "$svg" ] || continue
                cp "$svg" "$PROVIDERS_DIR/"
                SVG_COUNT=$((SVG_COUNT + 1))
            done
        fi
        echo "Synced $SVG_COUNT provider SVG icon(s) into $PROVIDERS_DIR"
    fi
fi
