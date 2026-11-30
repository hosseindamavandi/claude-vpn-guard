#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PAYLOAD_APP="$SCRIPT_DIR/.payload/ClaudeVPNGuard.app"
SUPPORT_DIR="$HOME/Library/Application Support/ClaudeVPNGuard"
DEST_APP="$SUPPORT_DIR/ClaudeVPNGuard.app"
PLIST_PATH="$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
LABEL="com.claudevpnguard.agent"

echo "=========================================="
echo "   Claude VPN Guard Installer (macOS)     "
echo "=========================================="
echo ""

if [ ! -d "$PAYLOAD_APP" ]; then
  echo "❌ Error: Payload not found at $PAYLOAD_APP"
  exit 1
fi

if [ ! -d "/Applications/Claude.app" ]; then
  echo "⚠️  Warning: /Applications/Claude.app was not found."
  echo "    Please install Claude Desktop in /Applications first (continuing setup anyway)."
fi

is_valid_ipv4() {
  local ip="$1"
  [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
  local IFS='.'
  read -r a b c d <<< "$ip"
  for oct in "$a" "$b" "$c" "$d"; do
    if (( 10#$oct < 0 || 10#$oct > 255 )); then
      return 1
    fi
  done
  return 0
}

TARGET_IP=""
while true; do
  if command -v osascript >/dev/null 2>&1; then
    set +e
    USER_INPUT="$(osascript 2>"/tmp/cvg_osa_err.$$" <<'EOF'
set dlg to display dialog "آی‌پی ثابت سرور VPN خود را وارد کنید (مثال: 203.0.113.10):" default answer "" with title "Claude VPN Guard Installer" buttons {"انصراف", "نصب و ادامه"} default button "نصب و ادامه"
return text returned of dlg
EOF
)"
    OSA_RC=$?
    set -e
    OSASCRIPT_ERR="$(cat "/tmp/cvg_osa_err.$$" 2>/dev/null || true)"
    rm -f "/tmp/cvg_osa_err.$$"
    if [ "$OSA_RC" -ne 0 ]; then
      if [[ "$OSASCRIPT_ERR" == *"-128"* ]]; then
        echo "Installation cancelled."
        exit 0
      fi
      read -r -p "Enter required VPN IPv4 (e.g. 203.0.113.10): " USER_INPUT || true
    fi
  else
    read -r -p "Enter required VPN IPv4 (e.g. 203.0.113.10): " USER_INPUT || true
  fi

  USER_INPUT="$(echo "$USER_INPUT" | tr -d '[:space:]')"
  if is_valid_ipv4 "$USER_INPUT"; then
    TARGET_IP="$USER_INPUT"
    break
  else
    echo "❌ Invalid IPv4 address: '$USER_INPUT'. Example: 203.0.113.10"
    osascript -e 'display alert "آی‌پی نامعتبر" message "لطفاً یک آی‌پی IPv4 معتبر وارد کنید (مثلاً 203.0.113.10)." as warning' >/dev/null 2>&1 || true
  fi
done

echo "✅ Target VPN IP set to: $TARGET_IP"

echo "-> Stopping any existing ClaudeVPNGuard service..."
launchctl unload "$PLIST_PATH" >/dev/null 2>&1 || true
pkill -x ClaudeVPNGuard >/dev/null 2>&1 || true

echo "-> Installing ClaudeVPNGuard.app..."
mkdir -p "$SUPPORT_DIR" "$HOME/Library/LaunchAgents"
rm -rf "$DEST_APP"
cp -R "$PAYLOAD_APP" "$DEST_APP"
xattr -dr com.apple.quarantine "$DEST_APP" >/dev/null 2>&1 || true
codesign --force --sign - "$DEST_APP" >/dev/null 2>&1 || true

echo "-> Saving target IP configuration..."
defaults write "$LABEL" TargetVPNIP -string "$TARGET_IP"

echo "-> Installing LaunchAgent..."
cat <<EOF > "$PLIST_PATH"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>$DEST_APP/Contents/MacOS/ClaudeVPNGuard</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>StandardOutPath</key>
    <string>$SUPPORT_DIR/launchd.log</string>
    <key>StandardErrorPath</key>
    <string>$SUPPORT_DIR/launchd.log</string>
</dict>
</plist>
EOF

launchctl load -w "$PLIST_PATH"
sleep 1

echo ""
echo "=========================================="
echo "   ✅ Installation complete!"
echo "=========================================="
echo "• Target VPN IP: $TARGET_IP (changeable anytime from Menu Bar -> Change Target IP...)"
echo "• Service installed: $PLIST_PATH"
echo "• Logs: $SUPPORT_DIR/guard.log"
echo ""
echo "⚠️  ONE FINAL STEP FOR FULL OS-LEVEL LOCK (chmod 000):"
echo "   1. System Settings -> Privacy & Security -> App Management will open now."
echo "   2. Add and enable 'ClaudeVPNGuard.app' (highlighted in Finder)."
echo ""

open "x-apple.systempreferences:com.apple.preference.security?Privacy_AppManagement" >/dev/null 2>&1 || true
open -R "$DEST_APP" >/dev/null 2>&1 || true

osascript -e "display alert \"نصب کامل شد!\" message \"محافظ Claude Desktop با آی‌پی $TARGET_IP نصب شد.\\n\\nبرای قفل کامل در سطح سیستم‌عامل، در پنجره بازشده (App Management) دسترسی برنامه ClaudeVPNGuard.app را اضافه و فعال کنید.\\n\\nهر زمان خواستید آی‌پی را عوض کنید، از آیکون سپر در نوار منوی بالا گزینه Change Target IP را بزنید.\" buttons {\"باشه\"}" >/dev/null 2>&1 || true
