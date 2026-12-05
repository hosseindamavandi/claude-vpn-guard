🌐 [🇬🇧 English](README.md) | [🇮🇷 فارسی](README.fa.md) | **🇷🇺 Русский** | [🇨🇳 简体中文](README.zh-CN.md)

# Claude VPN Guard

Если Claude Desktop должен работать через VPN с выделенным или статическим IP, случайный запуск без VPN или обрыв туннеля во время сеанса может привести к отправке трафика с другого IP-адреса.

**Claude VPN Guard** — лёгкая утилита для **macOS**, **Windows** и **Linux**. Она разрешает запуск Claude Desktop только при точном совпадении публичного исходящего IP с заданным IPv4-адресом. Если во время работы Claude VPN отключится или IP изменится, утилита завершит приложение.

## Как работает защита

Утилита управляет запуском Claude Desktop средствами операционной системы и сохраняет оригинальные файлы и цифровую подпись приложения.

- **macOS.** При несовпадении IP утилита блокирует `/Applications/Claude.app/Contents/MacOS/Claude` командой `chmod 000`. Она отслеживает изменения сети и прокси через `NWPathMonitor` и `SCDynamicStore`, реагирует на запуск приложения через `NSWorkspace` и показывает состояние в строке меню.
- **Windows.** Утилита запрещает запуск `claude.exe` с помощью списков доступа NTFS (`icacls`), запускается через планировщик задач и проверяет IP, пока Claude работает или доступен для запуска.
- **Linux (Ubuntu / systemd).** Обёртка `~/.local/bin/claude-vpn-guard` проверяет IP перед запуском. Служба `systemd --user` завершает Claude при обрыве туннеля или несовпадении IP.

Для проверки IP используются `api.ipify.org`, `checkip.amazonaws.com`, `icanhazip.com` и `ifconfig.me/ip`. Кэширование отключено (`ephemeral` / `no-cache`). При несовпадении IP, тайм-ауте или сетевой ошибке защита блокирует Claude.

---

## Установка

### Способ 1. Через `pipx` / `pip` (все платформы)

```bash
pipx install claude-vpn-guard   # или: pip install claude-vpn-guard
claude-vpn-guard install
```

Команды для просмотра состояния, смены IP и удаления утилиты:

```bash
claude-vpn-guard status                  # показать заданный IP, текущий IP и состояние защиты
claude-vpn-guard set-ip 203.0.113.10     # изменить заданный IP VPN
claude-vpn-guard uninstall               # остановить и удалить утилиту
```

### Способ 2. Через Homebrew (macOS)

```bash
brew tap hosseindamavandi/tap
brew install claude-vpn-guard
claude-vpn-guard install
```

### Способ 3. Готовые пакеты

Скачайте пакет для своей ОС со страницы [релизов](https://github.com/hosseindamavandi/claude-vpn-guard/releases) или соберите его из исходного кода по инструкции ниже.

#### macOS (Apple Silicon и Intel)

1. Скачайте и откройте **`ClaudeVPNGuard-Installer.dmg`**. Также можно запустить `bash ClaudeVPNGuard-Setup.sh`.
2. Щёлкните правой кнопкой мыши по **`Install Claude VPN Guard.command`** и выберите **«Открыть»**. Если Gatekeeper блокирует запуск, выберите **«Всё равно открыть»** в разделе **«Конфиденциальность и безопасность»** или выполните `bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"` в терминале.
3. Введите статический IPv4-адрес VPN.
4. После установки в системных настройках откроется раздел **«Конфиденциальность и безопасность» → «Управление приложениями»**. Добавьте `ClaudeVPNGuard.app` и включите разрешение, чтобы утилита могла менять права доступа к `/Applications/Claude.app` с помощью `chmod 000`.

[Инструкция для macOS и удаление](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/macos.md)

#### Windows 10 / 11

1. Скачайте и распакуйте **`ClaudeVPNGuard-Windows.zip`**.
2. Запустите **`Install-Claude-VPN-Guard.bat`** и введите IPv4-адрес VPN.
3. В области уведомлений появится значок щита. Зелёный цвет означает совпадение IP, красный означает блокировку. Планировщик задач запускает утилиту при входе в систему.

[Инструкция для Windows и удаление](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/windows.md)

#### Ubuntu / Linux

```bash
sudo apt update && sudo apt install -y curl zenity
bash ClaudeVPNGuard-Linux-Setup.sh
```

Введите IPv4-адрес VPN. При запуске Claude из меню приложений утилита проверит IP, а служба `claude-vpn-guard.service` (`systemd --user`) продолжит проверки, пока приложение открыто.

[Инструкция для Linux и удаление](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/ubuntu.md)

---

## Возможности

- **Смена заданного IP.** Выберите **Change Target IP...** в строке меню macOS или в области уведомлений Windows. В Ubuntu выполните `claude-vpn-set-ip` или откройте соответствующий пункт меню приложений.
- **Строгий режим (macOS и Windows).** Claude остаётся заблокированным даже при подключённом VPN, пока вы не выберете **Open Claude Desktop** в строке меню или области уведомлений. Это полезно, если вы переключаете VPN-серверы без отключения туннеля.
- **Локальный журнал.** Блокировки, разблокировки, несовпадения IP и завершения процессов записываются в `guard.log`.

---

## Сборка из исходного кода

```bash
# macOS (универсальный бинарный файл arm64/x86_64, .dmg и скрипт установки)
bash macos/build.sh

# ZIP для Windows и пакеты для Linux
bash scripts/package-win-linux.sh
```

---

## Конфиденциальность

Утилита не собирает данные. Она отправляет запросы только к публичным сервисам определения IP (`api.ipify.org`, `checkip.amazonaws.com`, `icanhazip.com` и `ifconfig.me/ip`). Исходный код для всех платформ доступен в этом репозитории.

## Лицензия

[MIT](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/LICENSE)
