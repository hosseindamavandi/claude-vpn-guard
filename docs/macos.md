🌐 [🇬🇧 English](macos.en.md) | **🇮🇷 فارسی** | [🇷🇺 Русский](macos.ru.md) | [🇨🇳 简体中文](macos.zh-CN.md)

# 🍎 راهنمای نصب و استفاده در macOS

## نصب با Homebrew
```bash
brew tap hosseindamavandi/tap
brew install claude-vpn-guard
claude-vpn-guard install
```

## نصب با فایل آماده (DMG / اسکریپت)
1. فایل `ClaudeVPNGuard-Installer.dmg` را از صفحه **Releases** دانلود و باز کنید (یا فایل `ClaudeVPNGuard-Setup.sh` را در ترمینال اجرا کنید).
2. روی `Install Claude VPN Guard.command` **راست‌کلیک → Open** بزنید.
   - اگر macOS به‌خاطر امضا نشدن فایل هشدار داد، از **System Settings → Privacy & Security** گزینه **Open Anyway** را بزنید، یا در ترمینال دستور زیر را اجرا کنید:
     ```bash
     bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"
     ```
3. آی‌پی ثابت سرور VPN خود را وارد کنید (مثلاً `203.0.113.10`).
4. در پایان، پنجره **App Management** در System Settings و همچنین فایل `ClaudeVPNGuard.app` در Finder باز می‌شود؛ `ClaudeVPNGuard.app` را اضافه و فعال کنید تا قفل `chmod 000` در سطح سیستم‌عامل عمل کند.

## بیلد مستقیم از سورس مخزن
```bash
git clone https://github.com/hosseindamavandi/claude-vpn-guard.git
cd claude-vpn-guard
bash macos/build.sh
bash dist/ClaudeVPNGuard-Setup.sh
```

## امکانات منوبار
- **Change Target IP...**: تغییر آی‌پی مجاز در هر زمان
- **Open Claude Desktop**: بررسی هم‌زمان آی‌پی و باز کردن کلاد
- **Strict Mode**: قفل دائمی کلاد حتی هنگام وصل بودن VPN (باز شدن فقط از منوبار)
- **View Guard Log**: مشاهده لاگ (`~/Library/Application Support/ClaudeVPNGuard/guard.log`)

## حذف کامل
روی `Uninstall Claude VPN Guard.command` راست‌کلیک → **Open** بزنید یا:
```bash
launchctl unload "$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
rm -f "$HOME/Library/LaunchAgents/com.claudevpnguard.agent.plist"
chmod 755 /Applications/Claude.app/Contents/MacOS/Claude
rm -rf "$HOME/Library/Application Support/ClaudeVPNGuard"
```
