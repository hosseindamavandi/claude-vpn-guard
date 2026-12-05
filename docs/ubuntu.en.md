🌐 **🇬🇧 English** | [🇮🇷 فارسی](ubuntu.md) | [🇷🇺 Русский](ubuntu.ru.md) | [🇨🇳 简体中文](ubuntu.zh-CN.md)

# 🐧 Ubuntu / Linux installation and usage

## Prerequisites

```bash
sudo apt update && sudo apt install -y curl zenity
```

## Quick install

```bash
bash ClaudeVPNGuard-Linux-Setup.sh
```

To install from the repository:

```bash
git clone https://github.com/hosseindamavandi/claude-vpn-guard.git
cd claude-vpn-guard
bash linux/install.sh
```

## How it works

- The app menu launcher (`~/.local/bin/claude-vpn-guard`) checks the outbound IP before opening Claude and blocks the launch if the IP differs from the configured address.
- The `systemd --user` service (`claude-vpn-guard.service`) checks the IP every 3 seconds while Claude is running and closes the app if the VPN disconnects or changes servers.
- In GNOME manual proxy mode, both checks use the configured SOCKS or HTTPS proxy. If it does not respond, the checks do not retry over a direct connection. Guard does not control Claude's own traffic routing.

## Change the IP address

Select **Change Claude VPN IP** from the app menu or run:

```bash
~/.local/bin/claude-vpn-set-ip 203.0.113.10
```

## Uninstall

```bash
bash linux/uninstall.sh
```
