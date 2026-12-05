🌐 [🇬🇧 English](README.md) | **🇮🇷 فارسی** | [🇷🇺 Русский](README.ru.md) | [🇨🇳 简体中文](README.zh-CN.md)

<div dir="rtl">

# Claude VPN Guard

اگر برای استفاده از Claude Desktop به یک VPN اختصاصی یا با IP ثابت متکی هستید، یک کلیک تصادفی در زمان قطع بودن VPN — یا قطع شدن بی‌سروصدای tunnel در میانهٔ نشست — کافی است تا ترافیک از IP اشتباه ارسال شود.

**Claude VPN Guard** یک watchdog سبک و fail-closed برای **macOS**، **Windows** و **Linux** است که Claude Desktop را قفل نگه می‌دارد تا زمانی که IP عمومی خروجی شما دقیقاً با آدرس IPv4 تنظیم‌شده مطابقت داشته باشد. اگر در حین اجرای Claude، اتصال VPN قطع شود یا به IP دیگری تغییر کند، برنامه را فوراً می‌بندد.

## چگونه امنیت Claude را حفظ می‌کند؟

به جای patch کردن یا امضای مجدد باینری Claude Desktop (که باعث خراب شدن code signature‌ها، نشست‌های Keychain، browser extension bridge‌ها و auto-update‌ها می‌شود)، Claude VPN Guard خود برنامه را دست‌نخورده باقی می‌گذارد و اجرا را در سطح سیستم‌عامل قفل می‌کند:

- **macOS:** هر زمان که IP مطابقت نداشته باشد، `/Applications/Claude.app/Contents/MacOS/Claude` را با `chmod 000` قفل می‌کند، تغییرات شبکه و proxy را به‌صورت لحظه‌ای از طریق `NWPathMonitor` و `SCDynamicStore` پایش می‌کند، رویدادهای اجرا را با `NSWorkspace` رهگیری می‌کند و یک آیکون وضعیت در menu bar نمایش می‌دهد.
- **Windows:** مجوز اجرای `claude.exe` را از طریق NTFS ACLs (`icacls`) مسدود می‌کند، به‌صورت بی‌صدا در System Tray از طریق Task Scheduler اجرا می‌شود و در زمان فعال یا unlock بودن سیستم به‌صورت دوره‌ای وضعیت را بررسی می‌کند.
- **Linux (Ubuntu / systemd):** لانچر دسکتاپ (`~/.local/bin/claude-vpn-guard`) را wrap می‌کند تا پیش از اجرای Claude، IP شما را بررسی کند و همراه با یک سرویس watchdog از نوع `systemd --user` در صورت قطع شدن tunnel، نمونه‌های در حال اجرا را متوقف می‌کند.

بررسی IP به‌صورت چرخشی بین `api.ipify.org`، `checkip.amazonaws.com`، `icanhazip.com` و `ifconfig.me/ip` و با cache غیرفعال (`ephemeral` / `no-cache`) انجام می‌شود. هرگونه عدم تطابق، timeout یا خطای شبکه به‌صورت fail-closed عمل می‌کند.

---

## نصب

### روش ۱: نصب از طریق `pipx` / `pip` (همهٔ سیستم‌عامل‌ها)

</div>

```bash
pipx install claude-vpn-guard   # یا: pip install claude-vpn-guard
claude-vpn-guard install
```

<div dir="rtl">

دستورات کاربردی CLI:

</div>

```bash
claude-vpn-guard status                  # نمایش IP تنظیم‌شده، IP فعلی و وضعیت guard
claude-vpn-guard set-ip 203.0.113.10     # تغییر IP مورد نیاز VPN در هر زمان
claude-vpn-guard uninstall               # توقف و حذف کامل guard
```

<div dir="rtl">

### روش ۲: نصب از طریق Homebrew (macOS)

</div>

```bash
brew tap hosseindamavandi/tap
brew install claude-vpn-guard
claude-vpn-guard install
```

<div dir="rtl">

### روش ۳: بسته‌های آماده

بستهٔ متناسب با سیستم‌عامل خود را از صفحهٔ [Releases](https://github.com/hosseindamavandi/claude-vpn-guard/releases) دریافت کنید (یا طبق بخش زیر از سورس بسازید).

#### macOS (Apple Silicon و Intel)

1. فایل **`ClaudeVPNGuard-Installer.dmg`** را دانلود و باز کنید (یا `bash ClaudeVPNGuard-Setup.sh` را اجرا کنید).
2. روی **`Install Claude VPN Guard.command`** راست‌کلیک کرده و **Open** را بزنید (اگر Gatekeeper به دلیل notarize نبودن باینری مانع شد، از مسیر *System Settings → Privacy & Security → Open Anyway* اجازه دهید یا در Terminal دستور `bash "/Volumes/Claude VPN Guard/Install Claude VPN Guard.command"` را اجرا کنید).
3. هنگام درخواست، آدرس IPv4 ثابت VPN خود را وارد کنید.
4. در پایان نصب، پنجرهٔ System Settings در بخش **Privacy & Security → App Management** باز می‌شود — برنامهٔ `ClaudeVPNGuard.app` را آنجا اضافه و فعال کنید. macOS این مجوز را نیاز دارد تا guard بتواند `chmod 000` را روی `/Applications/Claude.app` اعمال کند.

راهنمای کامل macOS و مراحل حذف: [docs/macos.md](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/macos.md)

#### Windows 10 / 11

1. فایل **`ClaudeVPNGuard-Windows.zip`** را دانلود و extract کنید.
2. روی **`Install-Claude-VPN-Guard.bat`** دابل‌کلیک کرده و آدرس IPv4 مربوط به VPN خود را وارد کنید.
3. یک آیکون سپر در System Tray ظاهر می‌شود (هنگام تطابق IP سبز و در حالت قفل قرمز است) و به‌صورت خودکار هنگام logon از طریق Task Scheduler اجرا می‌شود.

راهنمای کامل Windows و مراحل حذف: [docs/windows.md](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/windows.md)

#### Ubuntu / Linux

</div>

```bash
sudo apt update && sudo apt install -y curl zenity
bash ClaudeVPNGuard-Linux-Setup.sh
```

<div dir="rtl">

هنگام درخواست، آدرس IPv4 مربوط به VPN خود را وارد کنید. از این پس، اجرای Claude از منوی برنامه‌ها ابتدا IP شما را بررسی می‌کند و سرویس `claude-vpn-guard.service` (`systemd --user`) در زمان باز بودن Claude به پایش ادامه می‌دهد.

راهنمای کامل Linux و مراحل حذف: [docs/ubuntu.md](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/docs/ubuntu.md)

---

## ویژگی‌ها

- **تغییر IP هدف در هر زمان:** از گزینهٔ **Change Target IP...** در menu bar در macOS یا منوی System Tray در Windows استفاده کنید، یا دستور `claude-vpn-set-ip` را اجرا کنید (در منوی برنامه‌های Ubuntu نیز اضافه شده است).
- **Strict Mode (macOS و Windows):** برنامهٔ Claude را حتی زمانی که VPN متصل است قفل نگه می‌دارد و تنها زمانی آن را باز می‌کند که از منوی tray یا menu bar گزینهٔ **Open Claude Desktop** را بزنید. زمانی مفید است که مرتب بین سرورهای مختلف در کلاینت VPN خود جابه‌جا می‌شوید بدون آنکه رابط tunnel قطع شود.
- **Audit log محلی:** تمام قفل‌ها، باز شدن‌ها، مغایرت‌های IP و پردازش‌های بسته‌شده به‌صورت محلی ثبت می‌شوند (`guard.log`).

---

## ساخت از سورس

</div>

```bash
# macOS (ساخت باینری Universal arm64/x86_64، فایل .dmg و اسکریپت نصب)
bash macos/build.sh

# فایل ZIP ویندوز و بسته‌های لینوکس
bash scripts/package-win-linux.sh
```

<div dir="rtl">

---

## حریم خصوصی

هیچ داده‌ای به بیرون ارسال یا جمع‌آوری نمی‌شود. تنها درخواست‌های خروجی، استعلام متنی سادهٔ IP از endpoint‌های عمومی استاندارد echo (`api.ipify.org`، `checkip.amazonaws.com`، `icanhazip.com` و `ifconfig.me/ip`) است و پیاده‌سازی کامل تمام پلتفرم‌ها در همین مخزن موجود است تا پیش از اجرا بتوانید آن را بررسی کنید.

## مجوز

[MIT](https://github.com/hosseindamavandi/claude-vpn-guard/blob/main/LICENSE)

</div>
