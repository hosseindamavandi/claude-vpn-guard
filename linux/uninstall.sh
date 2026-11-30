#!/usr/bin/env bash
set -euo pipefail

CONFIG_DIR="$HOME/.config/claude-vpn-guard"
DATA_DIR="$HOME/.local/share/ClaudeVPNGuard"
BIN_DIR="$HOME/.local/bin"
APP_DIR="$HOME/.local/share/applications"
SYSTEMD_DIR="$HOME/.config/systemd/user"

echo "Stopping and removing Claude VPN Guard..."
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user disable --now claude-vpn-guard.service >/dev/null 2>&1 || true
fi
rm -f "$SYSTEMD_DIR/claude-vpn-guard.service"
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user daemon-reload >/dev/null 2>&1 || true
fi

rm -f "$BIN_DIR/claude-vpn-guard" "$BIN_DIR/claude-vpn-watchdog" "$BIN_DIR/claude-vpn-set-ip"
rm -f "$APP_DIR/claude-desktop.desktop" "$APP_DIR/Claude.desktop" "$APP_DIR/claude-vpn-set-ip.desktop"
update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true

rm -rf "$CONFIG_DIR" "$DATA_DIR"
echo "✅ Claude VPN Guard has been uninstalled."
