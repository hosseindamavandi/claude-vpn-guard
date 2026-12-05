🌐 [🇬🇧 English](ubuntu.en.md) | [🇮🇷 فارسی](ubuntu.md) | **🇷🇺 Русский** | [🇨🇳 简体中文](ubuntu.zh-CN.md)

# 🐧 Установка и использование в Ubuntu / Linux

## Необходимые пакеты

```bash
sudo apt update && sudo apt install -y curl zenity
```

## Быстрая установка

```bash
bash ClaudeVPNGuard-Linux-Setup.sh
```

Установка из репозитория:

```bash
git clone https://github.com/hosseindamavandi/claude-vpn-guard.git
cd claude-vpn-guard
bash linux/install.sh
```

## Как это работает

- При запуске из меню приложений `~/.local/bin/claude-vpn-guard` проверяет исходящий IP-адрес. Если он не совпадает с заданным, Claude не запускается.
- Служба `systemd --user` (`claude-vpn-guard.service`) проверяет IP каждые 3 секунды, пока Claude открыт. При отключении VPN или смене сервера служба закрывает приложение.
- В режиме ручной настройки прокси GNOME обе проверки используют заданный прокси SOCKS или HTTPS. Если он не отвечает, проверки не повторяются через прямое соединение. Утилита не управляет маршрутизацией трафика самого Claude.

## Смена IP-адреса

Выберите **Change Claude VPN IP** в меню приложений или выполните:

```bash
~/.local/bin/claude-vpn-set-ip 203.0.113.10
```

## Удаление

```bash
bash linux/uninstall.sh
```
