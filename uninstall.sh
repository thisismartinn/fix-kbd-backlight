#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$HOME/Library/Application Support/FixKeyboardBacklight"
PLIST_PATH="$HOME/Library/LaunchAgents/com.local.fix-kbd-backlight.plist"
UID_NUM="$(id -u)"

launchctl bootout "gui/$UID_NUM" "$PLIST_PATH" 2>/dev/null || true
rm -f "$PLIST_PATH"
rm -rf "$APP_DIR"

echo "Uninstalled fix-kbd-backlight."
