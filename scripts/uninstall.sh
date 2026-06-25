#!/usr/bin/env bash
set -euo pipefail

LABEL="com.maido.logid"
BIN_PATH="$HOME/.local/bin/logid"
PLIST_DST="$HOME/Library/LaunchAgents/$LABEL.plist"

echo "Stopping and removing LaunchAgent..."
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$PLIST_DST"
rm -f "$BIN_PATH"

echo "Uninstalled. You may also remove the 'logid' entry under"
echo "System Settings -> Privacy & Security -> Accessibility."
