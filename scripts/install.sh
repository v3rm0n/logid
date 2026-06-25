#!/usr/bin/env bash
set -euo pipefail

LABEL="com.maido.logid"
BIN_DIR="$HOME/.local/bin"
BIN_PATH="$BIN_DIR/logid"
LOG_PATH="$HOME/Library/Logs/logid.log"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PLIST_SRC="$SCRIPT_DIR/$LABEL.plist"
PLIST_DST="$HOME/Library/LaunchAgents/$LABEL.plist"

echo "Building (release)..."
cd "$REPO_ROOT"
swift build -c release

echo "Installing binary to ${BIN_PATH} ..."
mkdir -p "$BIN_DIR"
cp -f "$REPO_ROOT/.build/release/logid" "$BIN_PATH"

# Sign with a stable identity so the Accessibility grant survives rebuilds.
# Without it, each build gets a new code hash and macOS re-asks for permission.
# Note: no -v. A self-signed cert is usable for signing even though it shows as
# "not trusted" (CSSMERR_TP_NOT_TRUSTED), which -v would filter out.
CERT_NAME="${LOGID_CERT:-logid-codesign}"
if security find-identity -p codesigning | grep -q "\"$CERT_NAME\""; then
    echo "Signing with '$CERT_NAME' (stable identity -> grant persists across rebuilds)..."
    codesign --force --sign "$CERT_NAME" --identifier com.maido.logid "$BIN_PATH"
else
    cat <<EOF
NOTE: no code-signing identity named '$CERT_NAME' found, so the binary is
unsigned and macOS will re-ask for Accessibility after each rebuild.
To stop that, create a self-signed Code Signing certificate once (see the
README section "Persist the Accessibility grant across rebuilds"), then
re-run this script.
EOF
fi

echo "Writing LaunchAgent to ${PLIST_DST} ..."
mkdir -p "$HOME/Library/LaunchAgents"
sed -e "s|__BINARY__|$BIN_PATH|g" -e "s|__LOG__|$LOG_PATH|g" "$PLIST_SRC" > "$PLIST_DST"

echo "Loading LaunchAgent..."
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST_DST"

cat <<EOF

Installed.

If the side buttons don't switch Desktops yet, grant Accessibility to:
  $BIN_PATH
in System Settings -> Privacy & Security -> Accessibility, then run:
  launchctl kickstart -k gui/$(id -u)/$LABEL

Log: $LOG_PATH
EOF
