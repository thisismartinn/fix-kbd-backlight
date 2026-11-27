#!/usr/bin/env bash
set -euo pipefail

APP_DIR="$HOME/Library/Application Support/FixKeyboardBacklight"
PLIST_PATH="$HOME/Library/LaunchAgents/com.local.fix-kbd-backlight.plist"
LOG_PATH="$HOME/Library/Logs/fix-kbd-backlight.log"
UID_NUM="$(id -u)"

mkdir -p "$APP_DIR" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"

echo "Compiling fix-kbd-backlight..."
swiftc -O "$(dirname "$0")/main.swift" -o "$APP_DIR/fix-kbd-backlight"

echo "Testing single check..."
"$APP_DIR/fix-kbd-backlight" --once

cat > "$PLIST_PATH" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.local.fix-kbd-backlight</string>
    <key>ProgramArguments</key>
    <array>
        <string>$APP_DIR/fix-kbd-backlight</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>$LOG_PATH</string>
    <key>StandardErrorPath</key>
    <string>$LOG_PATH</string>
    <key>ProcessType</key>
    <string>Background</string>
</dict>
</plist>
EOF

echo "Loading LaunchAgent..."
launchctl bootout "gui/$UID_NUM" "$PLIST_PATH" 2>/dev/null || true
launchctl bootstrap "gui/$UID_NUM" "$PLIST_PATH"

echo "Done! Installed and running."
echo "Log file: $LOG_PATH"
