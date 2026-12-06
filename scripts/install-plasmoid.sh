#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PACKAGE_DIR="$REPO_ROOT/plasmoid/package"
PLUGIN_ID="io.github.choiwheatley.codexbar"

if kpackagetool6 -t Plasma/Applet --list 2>/dev/null | grep -qx "$PLUGIN_ID"; then
    kpackagetool6 -t Plasma/Applet --upgrade "$PACKAGE_DIR"
    echo "Upgraded $PLUGIN_ID"
else
    kpackagetool6 -t Plasma/Applet --install "$PACKAGE_DIR"
    echo "Installed $PLUGIN_ID"
fi
