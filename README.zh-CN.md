🌐 [🇬🇧 English](README.md) | [🇮🇷 فارسی](README.fa.md) | [🇷🇺 Русский](README.ru.md) | **🇨🇳 简体中文**

# Claude VPN Guard

如果你依靠专用 VPN 或固定 IP 的 VPN 使用 Claude Desktop，在 VPN 断开时误启动应用，或在使用中遇到隧道意外断开，都可能使流量从其他 IP 地址发出。

**Claude VPN Guard** 是一款适用于 **macOS**、**Windows** 和 **Linux** 的轻量级监控工具。只有当公网出口 IP 与配置的 IPv4 地址完全一致时，它才允许启动 Claude Desktop。如果 Claude 运行时 VPN 断开或 IP 地址发生变化，工具会立即关闭应用。

## 工作原理

Claude VPN Guard 通过操作系统控制应用的启动权限，保留 Claude Desktop 的原始程序文件和代码签名。

- **macOS。** IP 不匹配时，使用 `chmod 000` 锁定 `/Applications/Claude.app/Contents/MacOS/Claude`。通过 `NWPathMonitor` 和 `SCDynamicStore` 监测网络和代理变化，通过 `NSWorkspace` 响应应用启动事件，并在菜单栏显示状态。
- **Windows。** 通过 NTFS 访问控制列表（`icacls`）禁止执行 `claude.exe`。工具由任务计划程序启动，在 Claude 正在运行或已解锁时定期检查 IP。
- **Linux（Ubuntu / systemd）。** 启动器 `~/.local/bin/claude-vpn-guard` 在打开 Claude 前检查 IP。`systemd --user` 监控服务在隧道断开或 IP 不匹配时关闭正在运行的 Claude。

IP 检查使用 `api.ipify.org`、`checkip.amazonaws.com`、`icanhazip.com` 和 `ifconfig.me/ip`，并禁用缓存（`ephemeral` / `no-cache`）。IP 不匹配、请求超时或网络出错时，工具会阻止 Claude 运行。

---

## 安装

### 方法一：使用 `pipx` / `pip` 安装（所有平台）

```bash
pipx install claude-vpn-guard   # 或运行 pip install claude-vpn-guard
claude-vpn-guard install
```

以下命令可查看状态、更改要求的 VPN IP，或卸载工具：

```bash
claude-vpn-guard status                  # 显示配置的 IP、当前 IP 和防护状态
claude-vpn-guard set-ip 203.0.113.10     # 更改要求的 VPN IP
claude-vpn-guard uninstall               # 停止并卸载工具
```

### 方法二：使用 Homebrew 安装（macOS）

```bash
brew tap hosseindamavandi/tap
brew install claude-vpn-guard
claude-vpn-guard install
```

### 方法三：下载预构建安装包

从[发布页面](https://github.com/hosseindamavandi/claude-vpn-guard/releases)下载适合你操作系统的安装包，也可以按下文说明从源码构建。

#### macOS（Apple 芯片和 Intel）

1. 下载并打开 **`ClaudeVPNGuard-Installer.dmg`**，或运行 `bash ClaudeVPNGuard-Setup.sh`。
2. 右键单击 **`Install Claude VPN Guard.command`**，选择**打开**。如果 Gatekeeper 阻止运行，可在**系统设置 → 隐私与安全性**中选择**仍要打开**，或在终端运行 `bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"`。
3. 按提示输入 VPN 的固定 IPv4 地址。
4. 安装结束后，系统设置会打开**隐私与安全性 → 应用管理**。添加并启用 `ClaudeVPNGuard.app`，授予它使用 `chmod 000` 调整 `/Applications/Claude.app` 权限所需的访问权限。

[macOS 详细说明和卸载步骤](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/macos.md)

#### Windows 10 / 11

1. 下载并解压 **`ClaudeVPNGuard-Windows.zip`**。
2. 双击 **`Install-Claude-VPN-Guard.bat`**，输入 VPN 的 IPv4 地址。
3. 系统托盘会显示盾牌图标。绿色表示 IP 匹配，红色表示已锁定。任务计划程序会在登录时自动启动工具。

[Windows 详细说明和卸载步骤](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/windows.md)

#### Ubuntu / Linux

```bash
sudo apt update && sudo apt install -y curl zenity
bash ClaudeVPNGuard-Linux-Setup.sh
```

按提示输入 VPN 的 IPv4 地址。此后，从应用菜单启动 Claude 时，启动器会先检查 IP。Claude 运行期间，`claude-vpn-guard.service`（`systemd --user`）会继续监控。

[Linux 详细说明和卸载步骤](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/ubuntu.md)

---

## 功能

- **随时更改目标 IP。** 在 macOS 菜单栏或 Windows 系统托盘中选择 **Change Target IP...**。在 Ubuntu 上，可以运行 `claude-vpn-set-ip` 或使用应用菜单中的对应入口。
- **严格模式（macOS 和 Windows）。** 即使 VPN 已连接，Claude 也会保持锁定，直到你在菜单栏或系统托盘中选择 **Open Claude Desktop**。如果你经常在保持隧道连接的情况下切换 VPN 服务器，此模式会更方便。
- **本地日志。** 锁定、解锁、IP 不匹配和进程终止事件都记录在 `guard.log` 中。

---

## 从源码构建

```bash
# macOS（构建 arm64/x86_64 通用二进制文件、.dmg 和安装脚本）
bash macos/build.sh

# Windows ZIP 和 Linux 安装包
bash scripts/package-win-linux.sh
```

---

## 隐私

工具不收集数据，只向公共 IP 查询服务（`api.ipify.org`、`checkip.amazonaws.com`、`icanhazip.com` 和 `ifconfig.me/ip`）发送请求。各平台的完整实现均在本仓库中，可以在运行前查阅。

## 许可证

[MIT](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/LICENSE)
