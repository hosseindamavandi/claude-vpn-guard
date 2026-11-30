راهنمای نصب Claude VPN Guard (نسخه macOS - قابل استفاده با هر آی‌پی دلخواه)
==========================================================================

این بسته یک ابزار سبک منوبار نصب می‌کند که بدون دستکاری فایل اصلی Claude Desktop،
اجازه نمی‌دهد Claude بدون اتصال VPN با آی‌پی مشخص‌شده باز شود و در صورت قطع شدن
VPN حین کار، برنامه را بلافاصله می‌بندد.

روش نصب:
1. فایل DMG را باز کنید (یا فایل ClaudeVPNGuard-Setup.sh را دانلود کنید).
2. روی «Install Claude VPN Guard.command» راست‌کلیک (Click + Control) کرده و Open را بزنید.
   (اگر macOS پیام امنیتی داد، از System Settings -> Privacy & Security گزینه Open Anyway را بزنید،
   یا در Terminal دستور زیر را بزنید:)
   bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"
3. در کادر بازشده، آی‌پی ثابت VPN خودتان را وارد کنید و «نصب و ادامه» را بزنید.
4. در پایان، پنجره App Management در System Settings و همچنین فایل ClaudeVPNGuard.app در Finder باز می‌شود؛
   فقط یک بار ClaudeVPNGuard.app را به لیست App Management اضافه و فعال کنید تا قفل کامل سطح سیستم‌عامل فعال شود.

تغییر آی‌پی در آینده:
- روی آیکون سپر در نوار منوی بالای صفحه کلیک کنید و «Change Target IP...» را بزنید.

حالت Strict Mode:
- با فعال کردن «Strict Mode» در منوبار، فایل کلاد همیشه قفل می‌ماند و فقط از گزینه «Open Claude Desktop» در همان منو باز می‌شود.

حذف کامل:
- روی «Uninstall Claude VPN Guard.command» راست‌کلیک -> Open بزنید.
