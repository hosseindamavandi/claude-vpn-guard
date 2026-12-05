🌐 [🇬🇧 English](macos.en.md) | [🇮🇷 فارسی](macos.md) | [🇷🇺 Русский](macos.ru.md) | **🇨🇳 简体中文**

# 🍎 macOS 安装和使用指南

## 使用 Homebrew 安装

```bash
brew tap hosseindamavandi/tap
brew install claude-vpn-guard
claude-vpn-guard install
```

## 使用发布包安装（DMG 或脚本）

1. 从[发布页面](https://github.com/hosseindamavandi/claude-vpn-guard/releases)下载并打开 `ClaudeVPNGuard-Installer.dmg`，或在终端运行 `ClaudeVPNGuard-Setup.sh`。
2. 右键单击 `Install Claude VPN Guard.command`，然后选择 **Open（打开）**。
   - 如果 macOS 提示文件未签名，请在**系统设置 → 隐私与安全性**中选择 **Open Anyway（仍要打开）**，或在终端运行：

     ```bash
     bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"
     ```
3. 输入 VPN 服务器的固定 IP 地址，例如 `203.0.113.10`。
4. 安装程序会打开系统设置中的 **App Management（应用管理）**，并在 Finder 中显示 `ClaudeVPNGuard.app`。将应用添加到**应用管理**并开启权限，以便 Guard 使用 `chmod 000` 锁定 Claude。

## 从源码构建

```bash
git clone https://github.com/hosseindamavandi/claude-vpn-guard.git
cd claude-vpn-guard
bash macos/build.sh
bash dist/ClaudeVPNGuard-Setup.sh
```

## 菜单栏功能

- **Change Target IP...** 更改要求的 IP 地址。
- **Open Claude Desktop** 检查 IP 并打开 Claude。
- **Strict Mode** 在 VPN 已连接时仍锁定 Claude，允许从菜单栏打开。
- **View Guard Log** 打开 `~/Library/Application Support/ClaudeVPNGuard/guard.log`。

## 卸载

右键单击 `Uninstall Claude VPN Guard.command`，然后选择 **Open（打开）**，或运行：

```bash
launchctl unload "$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
rm -f "$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
chmod 755 /Applications/Claude.app/Contents/MacOS/Claude
rm -rf "$HOME/Library/Application Support/ClaudeVPNGuard"
```
