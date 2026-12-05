🌐 **🇬🇧 English** | [🇮🇷 فارسی](windows.md) | [🇷🇺 Русский](windows.ru.md) | [🇨🇳 简体中文](windows.zh-CN.md)

# 🪟 Windows installation and usage

## Install from a release

1. Download `ClaudeVPNGuard-Windows.zip` from [Releases](https://github.com/hosseindamavandi/claude-vpn-guard/releases) and extract it.
2. Double-click `Install-Claude-VPN-Guard.bat`.
3. Enter your VPN server's static IP address and select the install button.
4. A shield icon appears in the Windows system tray. Task Scheduler starts the guard each time you sign in.

## How it works

- If the outbound IP differs from the configured address, the guard denies execute permission on `claude.exe` with `icacls /deny` and immediately stops any running Claude processes.
- Right-click the shield in the system tray to:
  - Change the IP with **Change Target IP...**.
  - Enable **Strict Mode**.
  - View the log at `%LocalAppData%\ClaudeVPNGuard\guard.log`.

## Uninstall

Double-click `Uninstall-Claude-VPN-Guard.bat`.
