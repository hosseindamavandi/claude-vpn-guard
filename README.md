# 🛡️ Claude VPN Guard

**Claude VPN Guard** یک ابزار سبک، متن‌باز و Fail-Closed برای **macOS**، **Windows** و **Linux (Ubuntu)** است که تضمین می‌کند **Claude Desktop** **اصلاً و ابداً باز نشود** مگر اینکه VPN شما با **آی‌پی ثابت مشخص‌شده** متصل باشد — و اگر حین کار VPN قطع شود یا آی‌پی تغییر کند، کلاد را بلافاصله می‌بندد.

> 🔐 **بدون تغییر فایل اصلی Claude Desktop:** امضای دیجیتال برنامه، لاگین Keychain، افزونه مرورگر و آپدیت‌های خودکار کلاد کاملاً دست‌نخورده باقی می‌مانند.

---

## ✨ امکانات
- **قفل سطح سیستم‌عامل (Fail-Closed):**
  - **macOS:** قفل با `chmod 000` + رصد لحظه‌ای شبکه (`NWPathMonitor`, `SCDynamicStore`) و رویداد اجرا (`NSWorkspace`) + آیکون منوبار.
  - **Windows:** قفل فایل اجرایی `claude.exe` با NTFS ACL (`icacls /deny`) + آیکون System Tray کنار ساعت + اجرای خودکار در Task Scheduler.
  - **Linux (Ubuntu):** Wrapper قبل از اجرا روی `.desktop` + سرویس پس‌زمینه `systemd --user` برای بستن فوری در صورت قطع VPN.
- **بستن فوری حین کار:** بررسی مداوم هر ۳ ثانیه با چند سرویس بررسی IP به‌صورت چرخشی و بدون کش (`api.ipify.org`, `checkip.amazonaws.com`, `icanhazip.com`, `ifconfig.me/ip`).
- **تغییر آسان آی‌پی در هر زمان:** از منوی آیکون سپر در macOS / Windows یا دستور `claude-vpn-set-ip` در لینوکس می‌توانید آی‌پی سرور خود را تغییر دهید.
- **حالت `Strict Mode` (macOS و Windows):** در این حالت، کلاد حتی هنگام وصل بودن VPN هم همیشه قفل می‌ماند و فقط از طریق دکمه `Open Claude Desktop` در منوی سپر باز می‌شود (مناسب هنگام جابه‌جایی سرور داخل Shadowrocket / v2ray).

---

## 📥 نصب سریع

فایل متناسب با سیستم‌عامل خود را از صفحه **[Releases](../../releases)** دانلود کنید (یا مستقیماً از اسکریپت‌های مخزن بسازید):

### 🍎 macOS (Apple Silicon & Intel)
1. فایل `ClaudeVPNGuard-Installer.dmg` را دانلود و باز کنید (یا `ClaudeVPNGuard-Setup.sh` را اجرا کنید: `bash ClaudeVPNGuard-Setup.sh`).
2. روی `Install Claude VPN Guard.command` **راست‌کلیک → Open** بزنید و آی‌پی ثابت VPN خودتان را وارد کنید.
3. در پایان نصب، پنجره **System Settings → Privacy & Security → App Management** باز می‌شود؛ `ClaudeVPNGuard.app` را اضافه و فعال کنید تا قفل `chmod 000` در سطح سیستم‌عامل عمل کند.

📘 [راهنمای کامل macOS](docs/macos.md)

---

### 🪟 Windows 10 / 11
1. فایل `ClaudeVPNGuard-Windows.zip` را دانلود و Extract کنید.
2. روی `Install-Claude-VPN-Guard.bat` دابل‌کلیک کنید و آی‌پی ثابت VPN خودتان را وارد کنید.
3. آیکون سپر در کنار ساعت ویندوز (**System Tray**) فعال می‌شود و با هر بار ورود به ویندوز خودکار اجرا می‌گردد.

📘 [راهنمای کامل Windows](docs/windows.md)

---

### 🐧 Ubuntu / Linux (systemd)
```bash
bash ClaudeVPNGuard-Linux-Setup.sh
```
1. آی‌پی ثابت VPN خود را وارد کنید.
2. از این پس هنگام باز کردن Claude از منوی برنامه‌ها، ابتدا آی‌پی بررسی می‌شود و سرویس `systemd --user` نیز حین اجرا مراقب اتصال VPN خواهد بود.

📘 [راهنمای کامل Ubuntu / Linux](docs/ubuntu.md)

---

## 🛠️ بیلد از سورس (برای توسعه‌دهندگان)

```bash
# macOS (ساخت Universal Binary + DMG + Setup.sh)
bash macos/build.sh

# بسته‌بندی Windows ZIP و Linux tar.gz
bash scripts/package-win-linux.sh
```

---

## ⚠️ سلب مسئولیت و امنیت
- این ابزار هیچ اطلاعاتی ذخیره یا ارسال نمی‌کند و صرفاً آی‌پی عمومی خروجی سیستم شما را با سرویس‌های استاندارد (`api.ipify.org` و مشابه) چک می‌کند.
- کد منبع هر سه پلتفرم به‌صورت کامل و خوانا در همین مخزن قرار دارد تا بتوانید پیش از اجرا بررسی کنید.

## 📄 لایسنس
منتشر شده تحت لایسنس [MIT](LICENSE).
