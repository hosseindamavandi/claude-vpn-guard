#!/usr/bin/env bash
set -euo pipefail

SUPPORT_DIR="$HOME/Library/Application Support/ClaudeVPNGuard"
PLIST_PATH="$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
LABEL="com.claudevpnguard.agent"
CLAUDE_EXEC="/Applications/Claude.app/Contents/MacOS/Claude"

echo "Stopping Claude VPN Guard..."
launchctl unload "$PLIST_PATH" >/dev/null 2>&1 || true
pkill -x ClaudeVPNGuard >/dev/null 2>&1 || true
rm -f "$PLIST_PATH"

if [ -f "$CLAUDE_EXEC" ]; then
  chmod 755 "$CLAUDE_EXEC" >/dev/null 2>&1 || echo "Note: If Claude remains locked, grant Terminal App Management permission or run: chmod 755 \"$CLAUDE_EXEC\""
fi

defaults delete "$LABEL" >/dev/null 2>&1 || true
rm -rf "$SUPPORT_DIR"

echo "✅ Claude VPN Guard has been uninstalled."
osascript -e 'display alert "حذف کامل انجام شد" message "سرویس Claude VPN Guard با موفقیت حذف شد."' >/dev/null 2>&1 || true
