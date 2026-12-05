🌐 [🇬🇧 English](ubuntu.en.md) | [🇮🇷 فارسی](ubuntu.md) | [🇷🇺 Русский](ubuntu.ru.md) | **🇨🇳 简体中文**

# 🐧 Ubuntu / Linux 安装和使用指南

## 前置依赖

```bash
sudo apt update && sudo apt install -y curl zenity
```

## 快速安装

```bash
bash ClaudeVPNGuard-Linux-Setup.sh
```

也可以从仓库安装：

```bash
git clone https://github.com/hosseindamavandi/claude-vpn-guard.git
cd claude-vpn-guard
bash linux/install.sh
```

## 工作原理

- 从应用菜单启动时，`~/.local/bin/claude-vpn-guard` 会先检查出口 IP。如果它与配置的地址不一致，Claude 将无法启动。
- Claude 运行时，`systemd --user` 服务（`claude-vpn-guard.service`）每 3 秒检查一次 IP。如果 VPN 断开或切换服务器，服务会关闭 Claude。
- 在 GNOME 手动代理模式下，两处检查都会使用配置的 SOCKS 或 HTTPS 代理。如果代理没有响应，检查不会改用直连。Guard 不控制 Claude 自身流量的路由。

## 更改 IP 地址

在应用菜单中选择 **Change Claude VPN IP**，或在终端运行：

```bash
~/.local/bin/claude-vpn-set-ip 203.0.113.10
```

## 卸载

```bash
bash linux/uninstall.sh
```
