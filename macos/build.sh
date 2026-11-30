#!/usr/bin/env bash
set -euo pipefail

MACOS_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$MACOS_DIR/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build/macos"
STAGE_DIR="$MACOS_DIR/stage"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$BUILD_DIR/ClaudeVPNGuard.app"

rm -rf "$BUILD_DIR" "$STAGE_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$STAGE_DIR/.payload" "$DIST_DIR"

cp "$MACOS_DIR/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

echo "-> Compiling arm64..."
swiftc -O -target arm64-apple-macos13.0 -framework Cocoa -framework Network -framework SystemConfiguration \
  "$MACOS_DIR/src/main.swift" -o "$BUILD_DIR/ClaudeVPNGuard-arm64"

echo "-> Compiling x86_64..."
swiftc -O -target x86_64-apple-macos13.0 -framework Cocoa -framework Network -framework SystemConfiguration \
  "$MACOS_DIR/src/main.swift" -o "$BUILD_DIR/ClaudeVPNGuard-x86_64"

echo "-> Creating Universal Binary..."
lipo -create "$BUILD_DIR/ClaudeVPNGuard-arm64" "$BUILD_DIR/ClaudeVPNGuard-x86_64" \
  -output "$APP_BUNDLE/Contents/MacOS/ClaudeVPNGuard"

codesign --force --sign - "$APP_BUNDLE"

echo "-> Building DMG..."
cp -R "$APP_BUNDLE" "$STAGE_DIR/.payload/ClaudeVPNGuard.app"
cp "$MACOS_DIR/Install Claude VPN Guard.command" "$STAGE_DIR/"
cp "$MACOS_DIR/Uninstall Claude VPN Guard.command" "$STAGE_DIR/"
cp "$MACOS_DIR/README.txt" "$STAGE_DIR/"
chmod +x "$STAGE_DIR/Install Claude VPN Guard.command" "$STAGE_DIR/Uninstall Claude VPN Guard.command"

hdiutil create -volname "Claude VPN Guard" -srcfolder "$STAGE_DIR" -ov -format UDZO "$DIST_DIR/ClaudeVPNGuard-Installer.dmg"

echo "-> Building self-extracting ClaudeVPNGuard-Setup.sh..."
tar -czf - -C "$BUILD_DIR" "ClaudeVPNGuard.app" | base64 > "$BUILD_DIR/payload.tar.gz.b64"

cat <<'HEADER' > "$DIST_DIR/ClaudeVPNGuard-Setup.sh"
#!/usr/bin/env bash
set -euo pipefail

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

ARCHIVE_LINE="$(awk '/^__ARCHIVE_BELOW__$/{print NR + 1; exit 0;}' "$0")"
tail -n +"$ARCHIVE_LINE" "$0" | base64 -d | tar -xzf - -C "$TMP_DIR"

SUPPORT_DIR="$HOME/Library/Application Support/ClaudeVPNGuard"
DEST_APP="$SUPPORT_DIR/ClaudeVPNGuard.app"
PLIST_PATH="$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
LABEL="com.claudevpnguard.agent"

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
    USER_INPUT="$(osascript 2>"$TMP_DIR/osa.err" <<'EOF'
set dlg to display dialog "آی‌پی ثابت سرور VPN خود را وارد کنید (مثال: 203.0.113.10):" default answer "" with title "Claude VPN Guard Installer" buttons {"انصراف", "نصب و ادامه"} default button "نصب و ادامه"
return text returned of dlg
EOF
)"
    OSA_RC=$?
    set -e
    OSASCRIPT_ERR="$(cat "$TMP_DIR/osa.err" 2>/dev/null || true)"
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
  fi
  echo "❌ Invalid IPv4 address: '$USER_INPUT'"
done

launchctl unload "$PLIST_PATH" >/dev/null 2>&1 || true
pkill -x ClaudeVPNGuard >/dev/null 2>&1 || true

mkdir -p "$SUPPORT_DIR" "$HOME/Library/LaunchAgents"
rm -rf "$DEST_APP"
cp -R "$TMP_DIR/ClaudeVPNGuard.app" "$DEST_APP"
xattr -dr com.apple.quarantine "$DEST_APP" >/dev/null 2>&1 || true
codesign --force --sign - "$DEST_APP" >/dev/null 2>&1 || true

defaults write "$LABEL" TargetVPNIP -string "$TARGET_IP"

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
echo "✅ Installed Claude VPN Guard (Target IP: $TARGET_IP)"
echo "⚠️  Please enable ClaudeVPNGuard.app in System Settings -> Privacy & Security -> App Management"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_AppManagement" >/dev/null 2>&1 || true
open -R "$DEST_APP" >/dev/null 2>&1 || true
exit 0
__ARCHIVE_BELOW__
HEADER

cat "$BUILD_DIR/payload.tar.gz.b64" >> "$DIST_DIR/ClaudeVPNGuard-Setup.sh"
chmod +x "$DIST_DIR/ClaudeVPNGuard-Setup.sh"
rm -rf "$STAGE_DIR"
ls -lh "$DIST_DIR"
