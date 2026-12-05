🌐 [🇬🇧 English](windows.en.md) | **🇮🇷 فارسی** | [🇷🇺 Русский](windows.ru.md) | [🇨🇳 简体中文](windows.zh-CN.md)

# 🪟 راهنمای نصب و استفاده در Windows

## نصب با فایل آماده
1. فایل `ClaudeVPNGuard-Windows.zip` را از صفحه **Releases** دانلود و Extract کنید.
2. روی `Install-Claude-VPN-Guard.bat` دابل‌کلیک کنید.
3. در پنجره بازشده آی‌پی ثابت سرور VPN خود را وارد کرده و **نصب و ادامه** را بزنید.
4. آیکون سپر در **System Tray** (کنار ساعت ویندوز) اضافه می‌شود و از طریق **Task Scheduler** با هر بار ورود به ویندوز خودکار اجرا می‌گردد.

## نحوه کار
- وقتی آی‌پی خروجی با آی‌پی تنظیم‌شده برابر نباشد، دسترسی اجرای `claude.exe` با `icacls /deny` بسته می‌شود و هر پردازش در حال اجرا فوراً متوقف می‌گردد.
- با کلیک راست روی آیکون سپر کنار ساعت می‌توانید:
  - آی‌پی را با **`Change Target IP...`** تغییر دهید.
  - **`Strict Mode`** را فعال کنید.
  - لاگ (`%LocalAppData%\ClaudeVPNGuard\guard.log`) را ببینید.

## حذف کامل
روی `Uninstall-Claude-VPN-Guard.bat` دابل‌کلیک کنید.
