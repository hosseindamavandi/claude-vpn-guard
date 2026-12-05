🌐 [🇬🇧 English](macos.en.md) | [🇮🇷 فارسی](macos.md) | **🇷🇺 Русский** | [🇨🇳 简体中文](macos.zh-CN.md)

# 🍎 Установка и использование в macOS

## Установка через Homebrew

```bash
brew tap hosseindamavandi/tap
brew install claude-vpn-guard
claude-vpn-guard install
```

## Установка из релиза (DMG или скрипт)

1. Скачайте и откройте `ClaudeVPNGuard-Installer.dmg` со страницы [релизов](https://github.com/hosseindamavandi/claude-vpn-guard/releases) или запустите `ClaudeVPNGuard-Setup.sh` в Терминале.
2. Щёлкните правой кнопкой мыши по `Install Claude VPN Guard.command` и выберите **Open**.
   - Если macOS предупреждает об отсутствии подписи, выберите **Open Anyway** в разделе **System Settings → Privacy & Security** или выполните в Терминале:

     ```bash
     bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"
     ```
3. Введите статический IP-адрес VPN-сервера, например `203.0.113.10`.
4. Установщик откроет **App Management** в системных настройках и покажет `ClaudeVPNGuard.app` в Finder. Добавьте приложение в **App Management** и включите разрешение, чтобы утилита могла блокировать Claude командой `chmod 000`.

## Сборка из исходного кода

```bash
git clone https://github.com/hosseindamavandi/claude-vpn-guard.git
cd claude-vpn-guard
bash macos/build.sh
bash dist/ClaudeVPNGuard-Setup.sh
```

## Элементы управления в строке меню

- **Change Target IP...** меняет заданный IP-адрес.
- **Open Claude Desktop** проверяет IP и открывает Claude.
- **Strict Mode** оставляет Claude заблокированным даже при подключённом VPN и разрешает запуск из строки меню.
- **View Guard Log** открывает `~/Library/Application Support/ClaudeVPNGuard/guard.log`.

## Удаление

Щёлкните правой кнопкой мыши по `Uninstall Claude VPN Guard.command` и выберите **Open** или выполните:

```bash
launchctl unload "$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
rm -f "$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
chmod 755 /Applications/Claude.app/Contents/MacOS/Claude
rm -rf "$HOME/Library/Application Support/ClaudeVPNGuard"
```
