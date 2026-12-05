🌐 [🇬🇧 English](windows.en.md) | [🇮🇷 فارسی](windows.md) | [🇷🇺 Русский](windows.ru.md) | **🇨🇳 简体中文**

# 🪟 Windows 安装和使用指南

## 使用预构建安装包

1. 从[发布页面](https://github.com/hosseindamavandi/claude-vpn-guard/releases)下载并解压 `ClaudeVPNGuard-Windows.zip`。
2. 双击 `Install-Claude-VPN-Guard.bat`。
3. 输入 VPN 服务器的固定 IP 地址，然后点击安装按钮。
4. Windows 系统托盘会显示盾牌图标。每次登录时，任务计划程序都会自动启动 Guard。

## 工作原理

- 如果出口 IP 与配置的地址不一致，Guard 会使用 `icacls /deny` 禁止执行 `claude.exe`，并立即结束正在运行的 Claude 进程。
- 右键单击系统托盘中的盾牌图标，即可：
  - 通过 **Change Target IP...** 更改 IP。
  - 启用 **Strict Mode**。
  - 查看日志 `%LocalAppData%\ClaudeVPNGuard\guard.log`。

## 卸载

双击 `Uninstall-Claude-VPN-Guard.bat`。
