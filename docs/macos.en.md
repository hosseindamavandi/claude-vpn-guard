🌐 **🇬🇧 English** | [🇮🇷 فارسی](macos.md) | [🇷🇺 Русский](macos.ru.md) | [🇨🇳 简体中文](macos.zh-CN.md)

# 🍎 macOS installation and usage

## Install with Homebrew

```bash
brew tap hosseindamavandi/tap
brew install claude-vpn-guard
claude-vpn-guard install
```

## Install from a release (DMG or script)

1. Download and open `ClaudeVPNGuard-Installer.dmg` from [Releases](https://github.com/hosseindamavandi/claude-vpn-guard/releases), or run `ClaudeVPNGuard-Setup.sh` in Terminal.
2. Right-click `Install Claude VPN Guard.command` and choose **Open**.
   - If macOS warns that the file is unsigned, choose **Open Anyway** under **System Settings → Privacy & Security**, or run this in Terminal:

     ```bash
     bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"
     ```
3. Enter your VPN server's static IP address, such as `203.0.113.10`.
4. The installer opens **App Management** in System Settings and shows `ClaudeVPNGuard.app` in Finder. Add the app to **App Management** and enable its permission so the guard can lock Claude with `chmod 000`.

## Build from source

```bash
git clone https://github.com/hosseindamavandi/claude-vpn-guard.git
cd claude-vpn-guard
bash macos/build.sh
bash dist/ClaudeVPNGuard-Setup.sh
```

## Menu bar controls

- **Change Target IP...** changes the required IP address.
- **Open Claude Desktop** checks the IP and opens Claude.
- **Strict Mode** keeps Claude locked even when the VPN is connected and allows opening it from the menu bar.
- **View Guard Log** opens `~/Library/Application Support/ClaudeVPNGuard/guard.log`.

## Uninstall

Right-click `Uninstall Claude VPN Guard.command` and choose **Open**, or run:

```bash
launchctl unload "$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
rm -f "$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
chmod 755 /Applications/Claude.app/Contents/MacOS/Claude
rm -rf "$HOME/Library/Application Support/ClaudeVPNGuard"
```
