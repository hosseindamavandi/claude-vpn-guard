🌐 **🇬🇧 English** | [🇮🇷 فارسی](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/README.fa.md) | [🇷🇺 Русский](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/README.ru.md) | [🇨🇳 简体中文](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/README.zh-CN.md)

# <img src="https://raw.githubusercontent.com/hosseindamavandi/claude-vpn-guard/main/assets/claude-vpn-guard.svg" width="36" height="36" alt=""> Claude VPN Guard

If you rely on a dedicated or static-IP VPN for Claude Desktop, one accidental click while disconnected—or a silent tunnel drop in the middle of a session—is enough to send traffic from the wrong IP.

**Claude VPN Guard** is a lightweight fail-closed watchdog for **macOS**, **Windows**, and **Linux** that keeps Claude Desktop locked until your outbound public IP matches the exact IPv4 address you configured. If the VPN disconnects or switches to a different IP while Claude is running, it kills the app immediately.

## How it stays safe without breaking Claude

Instead of patching or re-signing the Claude Desktop binary (which breaks code signatures, Keychain sessions, browser extension bridges, and auto-updates), Claude VPN Guard leaves the application untouched and locks execution at the OS level:

- **macOS:** Locks `/Applications/Claude.app/Contents/MacOS/Claude` with `chmod 000` whenever your IP doesn't match, monitors network/proxy changes in real time via `NWPathMonitor` and `SCDynamicStore`, intercepts launch events via `NSWorkspace`, and exposes a menu bar status icon.
- **Windows:** Denies execute permission on `claude.exe` via NTFS ACLs (`icacls`), runs silently in the System Tray via Task Scheduler, and polls while active or unlocked.
- **Linux (Ubuntu / systemd):** Wraps the desktop launcher (`~/.local/bin/claude-vpn-guard`) to verify your IP before spawning Claude, paired with a `systemd --user` watchdog service that terminates running instances if the tunnel drops.

IP checks rotate across `api.ipify.org`, `checkip.amazonaws.com`, `icanhazip.com`, and `ifconfig.me/ip` with caching disabled (`ephemeral` / `no-cache`). Any mismatch, timeout, or network error fails closed.

---

## Installation

### Option 1: Install via `pipx` / `pip` (all platforms)

```bash
pipx install claude-vpn-guard   # or: pip install claude-vpn-guard
claude-vpn-guard install
```

Useful CLI commands:

```bash
claude-vpn-guard status                  # show configured IP, current IP, and guard state
claude-vpn-guard set-ip 203.0.113.10     # change the required VPN IP anytime
claude-vpn-guard uninstall               # stop and remove the guard
```

### Option 2: Install via Homebrew (macOS)

```bash
brew tap hosseindamavandi/tap
brew install claude-vpn-guard
claude-vpn-guard install
```

### Option 3: Prebuilt packages

Grab the package for your OS from the [Releases](https://github.com/hosseindamavandi/claude-vpn-guard/releases) page (or build locally from source below).

#### 🍎 macOS (Apple Silicon & Intel)

1. Download and open **`ClaudeVPNGuard-Installer.dmg`** (or run `bash ClaudeVPNGuard-Setup.sh`).
2. Right-click **`Install Claude VPN Guard.command`** and choose **Open** (if Gatekeeper blocks it because the binary isn't notarized, allow it under *System Settings → Privacy & Security → Open Anyway*, or run `bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"` in Terminal).
3. Enter your VPN's static IPv4 address when prompted.
4. At the end of setup, System Settings opens to **Privacy & Security → App Management**—add and enable `ClaudeVPNGuard.app` there. macOS requires this permission so the guard can toggle `chmod 000` on `/Applications/Claude.app`.

Full macOS notes & uninstall steps: [docs/macos.en.md](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/macos.en.md)

#### 🪟 Windows 10 / 11

1. Download and extract **`ClaudeVPNGuard-Windows.zip`**.
2. Double-click **`Install-Claude-VPN-Guard.bat`** and enter your VPN IPv4 address.
3. A shield icon appears in your System Tray (green when your IP matches, red when locked) and starts automatically at logon via Task Scheduler.

Full Windows notes & uninstall steps: [docs/windows.en.md](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/windows.en.md)

#### 🐧 Ubuntu / Linux

```bash
sudo apt update && sudo apt install -y curl zenity
bash ClaudeVPNGuard-Linux-Setup.sh
```

Enter your VPN IPv4 address when prompted. Launching Claude from your app menu will now verify your IP first, and `claude-vpn-guard.service` (`systemd --user`) will keep watching while Claude is open.

Full Linux notes & uninstall steps: [docs/ubuntu.en.md](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/ubuntu.en.md)

---

## Features

- **Change target IP anytime:** Use **Change Target IP...** from the macOS menu bar or Windows tray menu, or run `claude-vpn-set-ip` (also added to the Ubuntu app menu).
- **Strict Mode (macOS & Windows):** Keeps Claude locked even while your VPN is connected, unlocking it only when you click **Open Claude Desktop** from the tray/menu bar. Useful if you frequently switch servers inside your VPN client without dropping the tunnel interface.
- **Local audit log:** All locks, unlocks, IP mismatches, and terminated processes are logged locally (`guard.log`).

---

## Building from source

```bash
# macOS (builds Universal arm64/x86_64 binary, .dmg, and setup script)
bash macos/build.sh

# Windows ZIP and Linux bundles
bash scripts/package-win-linux.sh
```

---

## Privacy

Nothing is phoned home or collected. The only outbound requests are plain-text IP lookups to standard public echo endpoints (`api.ipify.org`, `checkip.amazonaws.com`, `icanhazip.com`, `ifconfig.me/ip`), and every platform implementation is included in full in this repo so you can audit it before running.

## License

[MIT](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/LICENSE)
