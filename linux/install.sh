#!/usr/bin/env bash
set -euo pipefail

CONFIG_DIR="$HOME/.config/claude-vpn-guard"
CONFIG_FILE="$CONFIG_DIR/config.env"
DATA_DIR="$HOME/.local/share/ClaudeVPNGuard"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
SYSTEMD_DIR="$HOME/.config/systemd/user"

echo "=========================================="
echo "   Claude VPN Guard Installer (Linux)     "
echo "=========================================="
echo ""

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

has_gui_zenity() {
  { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; } && command -v zenity >/dev/null 2>&1
}

prompt_ip() {
  local val=""
  while true; do
    if has_gui_zenity; then
      set +e
      val="$(zenity --entry \
        --title="Claude VPN Guard Installer" \
        --text="آی‌پی ثابت سرور VPN خود را وارد کنید (مثال: 203.0.113.10):" \
        --entry-text="" 2>/dev/null)"
      local rc=$?
      set -e
      if [ "$rc" -ne 0 ]; then
        echo "Installation cancelled."
        exit 0
      fi
    else
      read -r -p "Enter required VPN IPv4 (e.g. 203.0.113.10): " val || true
    fi
    val="$(echo "$val" | tr -d '[:space:]')"
    if is_valid_ipv4 "$val"; then
      echo "$val"
      return 0
    fi
    echo "❌ Invalid IPv4 address: '$val'"
    if has_gui_zenity; then
      zenity --error --title="خطا" --text="آی‌پی واردشده معتبر نیست. مثال: 203.0.113.10" 2>/dev/null || true
    fi
  done
}

detect_claude_bin() {
  local candidates=(
    "/usr/bin/claude-desktop"
    "/opt/Claude/claude-desktop"
    "/opt/claude-desktop/claude-desktop"
    "$HOME/.local/bin/claude-desktop"
  )
  for c in "${candidates[@]}"; do
    if [ -x "$c" ]; then
      echo "$c"
      return 0
    fi
  done
  local found
  found="$(find "$HOME/Applications" "$HOME/.local" /opt -maxdepth 3 -iname "*claude*.AppImage" -type f 2>/dev/null | head -n 1 || true)"
  if [ -n "$found" ]; then
    echo "$found"
    return 0
  fi
  echo "/usr/bin/claude-desktop"
}

if ! command -v curl >/dev/null 2>&1; then
  echo "⚠️  'curl' is required. Please install it first: sudo apt install -y curl"
fi

TARGET_IP="$(prompt_ip)"
CLAUDE_BIN="$(detect_claude_bin)"
if [ ! -x "$CLAUDE_BIN" ]; then
  echo "⚠️  Could not auto-detect an executable Claude binary at $CLAUDE_BIN."
  read -r -p "Path to Claude executable or AppImage [default: $CLAUDE_BIN]: " CUSTOM_BIN || true
  CLAUDE_BIN="${CUSTOM_BIN:-$CLAUDE_BIN}"
fi

mkdir -p "$CONFIG_DIR" "$DATA_DIR" "$BIN_DIR" "$APP_DIR" "$SYSTEMD_DIR"

cat <<EOF > "$CONFIG_FILE"
TARGET_IP="$TARGET_IP"
CLAUDE_BIN="$CLAUDE_BIN"
EOF

cat <<'EOF' > "$DATA_DIR/check-ip.sh"
ENDPOINTS=(
  "https://api.ipify.org"
  "https://checkip.amazonaws.com"
  "https://icanhazip.com"
  "https://ifconfig.me/ip"
)

gnome_proxy_url() {
  local mode host port kind scheme
  command -v gsettings >/dev/null 2>&1 || return 1
  mode="$(gsettings get org.gnome.system.proxy mode 2>/dev/null)" || return 1
  [[ "$mode" == "'manual'" ]] || return 1

  for kind in socks https; do
    host="$(gsettings get "org.gnome.system.proxy.$kind" host 2>/dev/null)" || continue
    host="$(printf '%s' "$host" | sed "s/^'//; s/'$//")"
    port="$(gsettings get "org.gnome.system.proxy.$kind" port 2>/dev/null)" || continue
    [[ -n "$host" && "$port" =~ ^[1-9][0-9]{0,4}$ ]] || continue
    if [[ "$host" == *:* && "$host" != \[*\] ]]; then
      host="[$host]"
    fi
    scheme=http
    if [[ "$kind" == socks ]]; then
      scheme=socks5h
    fi
    printf '%s://%s:%s\n' "$scheme" "$host" "$port"
    return 0
  done
  return 1
}

check_ip() {
  local start="$1" offset url ip proxy
  local curl_args=(-fsS --max-time 3 -H 'Cache-Control: no-cache')
  if proxy="$(gnome_proxy_url)"; then
    # Keep every endpoint on the configured proxy, even if NO_PROXY is set.
    curl_args+=(--proxy "$proxy" --noproxy "")
  fi

  for offset in "${!ENDPOINTS[@]}"; do
    url="${ENDPOINTS[$(( (start + offset) % ${#ENDPOINTS[@]} ))]}"
    if ip="$(curl "${curl_args[@]}" "$url" 2>/dev/null)"; then
      ip="${ip//[[:space:]]/}"
      if [[ "$ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
        printf '%s\n' "$ip"
        return 0
      fi
    fi
  done
  printf '%s\n' unavailable
  return 1
}
EOF

cat <<'EOF' > "$BIN_DIR/claude-vpn-guard"
#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="$HOME/.config/claude-vpn-guard/config.env"
LOG_FILE="$HOME/.local/share/ClaudeVPNGuard/guard.log"
TARGET_IP=""
CLAUDE_BIN="/usr/bin/claude-desktop"

if [ -f "$CONFIG_FILE" ]; then
  # shellcheck disable=SC1090
  source "$CONFIG_FILE"
fi

source "$HOME/.local/share/ClaudeVPNGuard/check-ip.sh"

log_msg() {
  mkdir -p "$(dirname "$LOG_FILE")"
  printf '[%s] %s\n' "$(date -Iseconds)" "$1" >> "$LOG_FILE"
}

show_error() {
  local title="$1"
  local msg="$2"
  if { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; } && command -v zenity >/dev/null 2>&1; then
    zenity --error --width=400 --title="$title" --text="$msg" 2>/dev/null || true
  elif command -v notify-send >/dev/null 2>&1; then
    notify-send -u critical "$title" "$msg" || true
  else
    echo "$title: $msg" >&2
  fi
}

if [ -z "$TARGET_IP" ]; then
  show_error "Claude VPN Guard" "آی‌پی مجاز VPN تنظیم نشده است. دستور claude-vpn-set-ip را اجرا کنید."
  exit 1
fi

if [ ! -x "$CLAUDE_BIN" ]; then
  show_error "Claude VPN Guard" "فایل اجرایی کلاد پیدا نشد:\n$CLAUDE_BIN\n\nمسیر را در $CONFIG_FILE اصلاح کنید."
  exit 1
fi

CURRENT_IP="$(check_ip 0 || true)"

if [ "$CURRENT_IP" != "$TARGET_IP" ]; then
  log_msg "BLOCKED launch (current IP: $CURRENT_IP, required: $TARGET_IP)"
  show_error "Claude Desktop مسدود است" "آی‌پی فعلی شما ($CURRENT_IP) با آی‌پی مجاز ($TARGET_IP) مطابقت ندارد.\nابتدا VPN صحیح را وصل کنید."
  exit 1
fi

log_msg "ALLOWED launch (verified IP: $CURRENT_IP)"
exec "$CLAUDE_BIN" "$@"
EOF

cat <<'EOF' > "$BIN_DIR/claude-vpn-watchdog"
#!/usr/bin/env bash
CONFIG_FILE="$HOME/.config/claude-vpn-guard/config.env"
LOG_FILE="$HOME/.local/share/ClaudeVPNGuard/guard.log"
source "$HOME/.local/share/ClaudeVPNGuard/check-ip.sh" || exit 1
IDX=0

load_cfg() {
  TARGET_IP=""
  CLAUDE_BIN="/usr/bin/claude-desktop"
  if [ -f "$CONFIG_FILE" ]; then
    # shellcheck disable=SC1090
    source "$CONFIG_FILE"
  fi
}

is_claude_running() {
  local base
  base="$(basename "$CLAUDE_BIN")"
  pgrep -f "$base|/opt/Claude/" >/dev/null 2>&1
}

kill_claude() {
  local reason="$1"
  local base
  base="$(basename "$CLAUDE_BIN")"
  pkill -9 -f "$base|/opt/Claude/" 2>/dev/null || true
  mkdir -p "$(dirname "$LOG_FILE")"
  printf '[%s] KILLED running Claude (%s != %s)\n' "$(date -Iseconds)" "$reason" "${TARGET_IP:-unset}" >> "$LOG_FILE"
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u critical "Claude Desktop بسته شد" "اتصال VPN با آی‌پی ${TARGET_IP:-موردنظر} برقرار نیست ($reason)." || true
  fi
}

while true; do
  load_cfg
  if is_claude_running; then
    if [ -z "$TARGET_IP" ]; then
      kill_claude "unset"
      sleep 3
      continue
    fi
    CURRENT_IP="$(check_ip "$IDX" || true)"
    IDX=$(( (IDX + 1) % ${#ENDPOINTS[@]} ))

    if [ "$CURRENT_IP" != "$TARGET_IP" ]; then
      kill_claude "$CURRENT_IP"
    fi
  fi
  sleep 3
done
EOF

cat <<'EOF' > "$BIN_DIR/claude-vpn-set-ip"
#!/usr/bin/env bash
set -euo pipefail

CONFIG_FILE="$HOME/.config/claude-vpn-guard/config.env"
LOG_FILE="$HOME/.local/share/ClaudeVPNGuard/guard.log"
TARGET_IP=""
CLAUDE_BIN="/usr/bin/claude-desktop"

if [ -f "$CONFIG_FILE" ]; then
  # shellcheck disable=SC1090
  source "$CONFIG_FILE"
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

NEW_IP="${1:-}"
if [ -z "$NEW_IP" ]; then
  if { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; } && command -v zenity >/dev/null 2>&1; then
    NEW_IP="$(zenity --entry \
      --title="Change Claude VPN IP" \
      --text="آی‌پی ثابت جدید VPN را وارد کنید (IPv4):" \
      --entry-text="$TARGET_IP" 2>/dev/null || true)"
    [ -z "$NEW_IP" ] && exit 0
  else
    read -r -p "New target VPN IPv4 [current: ${TARGET_IP:-unset}]: " NEW_IP
  fi
fi

NEW_IP="$(echo "$NEW_IP" | tr -d '[:space:]')"
if ! is_valid_ipv4 "$NEW_IP"; then
  echo "❌ Invalid IPv4: $NEW_IP" >&2
  exit 1
fi

mkdir -p "$(dirname "$CONFIG_FILE")" "$(dirname "$LOG_FILE")"
cat <<CFG > "$CONFIG_FILE"
TARGET_IP="$NEW_IP"
CLAUDE_BIN="$CLAUDE_BIN"
CFG

printf '[%s] Target IP changed to %s\n' "$(date -Iseconds)" "$NEW_IP" >> "$LOG_FILE"
systemctl --user restart claude-vpn-guard.service >/dev/null 2>&1 || true
echo "✅ Target IP updated to: $NEW_IP"
if command -v notify-send >/dev/null 2>&1; then
  notify-send "Claude VPN Guard" "آی‌پی مجاز به $NEW_IP تغییر یافت." || true
fi
EOF

chmod +x "$BIN_DIR/claude-vpn-guard" "$BIN_DIR/claude-vpn-watchdog" "$BIN_DIR/claude-vpn-set-ip"

for src in /usr/share/applications/claude-desktop.desktop /usr/share/applications/Claude.desktop; do
  if [ -f "$src" ]; then
    dst="$APP_DIR/$(basename "$src")"
    cp "$src" "$dst"
    sed -i "s|^Exec=.*|Exec=$BIN_DIR/claude-vpn-guard %U|" "$dst"
  fi
done

cat <<EOF > "$APP_DIR/claude-vpn-set-ip.desktop"
[Desktop Entry]
Type=Application
Name=Change Claude VPN IP
Comment=تغییر آی‌پی مجاز VPN برای Claude Desktop
Exec=$BIN_DIR/claude-vpn-set-ip
Icon=network-vpn
Terminal=false
Categories=Utility;Network;
EOF

update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true

cat <<EOF > "$SYSTEMD_DIR/claude-vpn-guard.service"
[Unit]
Description=Claude Desktop VPN IP Watchdog
After=graphical-session.target network-online.target

[Service]
Type=simple
ExecStart=$BIN_DIR/claude-vpn-watchdog
Restart=always
RestartSec=2

[Install]
WantedBy=default.target
EOF

if command -v systemctl >/dev/null 2>&1; then
  systemctl --user daemon-reload || true
  systemctl --user enable claude-vpn-guard.service || true
  systemctl --user restart claude-vpn-guard.service || true
fi

echo ""
echo "=========================================="
echo "   ✅ Installation complete!"
echo "=========================================="
echo "• Target VPN IP : $TARGET_IP"
echo "• Claude Binary : $CLAUDE_BIN"
echo "• Change IP     : Run 'claude-vpn-set-ip' or open 'Change Claude VPN IP' from app menu"
echo "• Guard Log     : $DATA_DIR/guard.log"
