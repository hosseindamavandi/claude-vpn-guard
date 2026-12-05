🌐 [🇬🇧 English](windows.en.md) | [🇮🇷 فارسی](windows.md) | **🇷🇺 Русский** | [🇨🇳 简体中文](windows.zh-CN.md)

# 🪟 Установка и использование в Windows

## Установка из готового пакета

1. Скачайте `ClaudeVPNGuard-Windows.zip` со страницы [релизов](https://github.com/hosseindamavandi/claude-vpn-guard/releases) и распакуйте архив.
2. Дважды щёлкните по `Install-Claude-VPN-Guard.bat`.
3. Введите статический IP-адрес VPN-сервера и нажмите кнопку установки.
4. В области уведомлений Windows появится значок щита. Планировщик задач запускает утилиту при каждом входе в систему.

## Как это работает

- Если исходящий IP не совпадает с заданным, утилита запрещает запуск `claude.exe` через `icacls /deny` и сразу завершает запущенные процессы Claude.
- Щёлкните правой кнопкой мыши по значку щита в области уведомлений, чтобы:
  - Сменить IP через **Change Target IP...**.
  - Включить **Strict Mode**.
  - Посмотреть журнал `%LocalAppData%\ClaudeVPNGuard\guard.log`.

## Удаление

Дважды щёлкните по `Uninstall-Claude-VPN-Guard.bat`.
