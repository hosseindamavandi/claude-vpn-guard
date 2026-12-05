🌐 [🇬🇧 English](ubuntu.en.md) | **🇮🇷 فارسی** | [🇷🇺 Русский](ubuntu.ru.md) | [🇨🇳 简体中文](ubuntu.zh-CN.md)

# 🐧 راهنمای نصب و استفاده در Ubuntu / Linux

## پیش‌نیازها
```bash
sudo apt update && sudo apt install -y curl zenity
```

## نصب سریع
```bash
bash ClaudeVPNGuard-Linux-Setup.sh
```
یا از سورس مخزن:
```bash
git clone https://github.com/hosseindamavandi/claude-vpn-guard.git
cd claude-vpn-guard
bash linux/install.sh
```

## نحوه کار
- هنگام اجرا از منوی برنامه‌ها، `~/.local/bin/claude-vpn-guard` ابتدا آی‌پی خروجی را چک می‌کند و در صورت عدم تطابق با آی‌پی تنظیم‌شده، اجازه اجرای Claude را نمی‌دهد.
- سرویس `systemd --user` (`claude-vpn-guard.service`) حین اجرای Claude هر ۳ ثانیه آی‌پی را چک می‌کند و در صورت قطع VPN یا تغییر سرور، برنامه را می‌بندد.
- در حالت پروکسی دستی GNOME، هر دو بررسی از پروکسی SOCKS یا HTTPS تنظیم‌شده استفاده می‌کنند. اگر پروکسی انتخاب‌شده پاسخ ندهد، بررسی از مسیر مستقیم تکرار نمی‌شود. Guard مسیر ترافیک خود Claude را تعیین نمی‌کند.

## تغییر آی‌پی
از منوی برنامه‌ها روی **Change Claude VPN IP** کلیک کنید یا در ترمینال بزنید:
```bash
~/.local/bin/claude-vpn-set-ip 203.0.113.10
```

## حذف کامل
```bash
bash linux/uninstall.sh
```
