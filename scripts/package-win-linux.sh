#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
WIN_SRC="$ROOT/windows"
LINUX_SRC="$ROOT/linux"

mkdir -p "$DIST"

python3 - "$WIN_SRC" <<'PY'
import sys
from pathlib import Path

win_dir = Path(sys.argv[1])
for p in list(win_dir.glob("*.ps1")) + list(win_dir.glob("*.txt")):
    text = p.read_text(encoding="utf-8")
    text = text.replace("\r\n", "\n").replace("\n", "\r\n")
    p.write_bytes(b"\xef\xbb\xbf" + text.encode("utf-8"))

for p in win_dir.glob("*.bat"):
    text = p.read_text(encoding="utf-8")
    text = text.replace("\r\n", "\n").replace("\n", "\r\n")
    p.write_bytes(text.encode("ascii"))
PY

rm -f "$DIST/ClaudeVPNGuard-Windows.zip" "$DIST/ClaudeVPNGuard-Linux.tar.gz"
(cd "$WIN_SRC" && zip -q -r "$DIST/ClaudeVPNGuard-Windows.zip" .)

chmod +x "$LINUX_SRC/install.sh" "$LINUX_SRC/uninstall.sh"
cp "$LINUX_SRC/install.sh" "$DIST/ClaudeVPNGuard-Linux-Setup.sh"
chmod +x "$DIST/ClaudeVPNGuard-Linux-Setup.sh"
tar -czf "$DIST/ClaudeVPNGuard-Linux.tar.gz" -C "$LINUX_SRC" .

ls -lh "$DIST"
