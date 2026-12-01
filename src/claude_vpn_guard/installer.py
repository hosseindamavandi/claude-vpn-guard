"""Cross-platform install, status, IP update, and uninstall handlers."""

from __future__ import annotations

import ipaddress
import json
import os
from pathlib import Path
import platform
import shutil
import stat
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request

from .assets import copy_asset, resolve_asset


MACOS_LABEL = "com.claudevpnguard.agent"
MACOS_SUPPORT_DIR = Path.home() / "Library" / "Application Support" / "ClaudeVPNGuard"
MACOS_APP_PATH = MACOS_SUPPORT_DIR / "ClaudeVPNGuard.app"
MACOS_PLIST_PATH = Path.home() / "Library" / "LaunchAgents" / f"{MACOS_LABEL}.plist"
MACOS_CLAUDE_EXEC = Path("/Applications/Claude.app/Contents/MacOS/Claude")
MACOS_RELEASE_SETUP_URL = (
    "https://github.com/hosseindamavandi/claude-vpn-guard/releases/latest/download/ClaudeVPNGuard-Setup.sh"
)

WINDOWS_TASK_NAME = "ClaudeVPNGuard"

IP_ENDPOINTS = (
    "https://api.ipify.org",
    "https://checkip.amazonaws.com",
    "https://icanhazip.com",
    "https://ifconfig.me/ip",
)


def validate_ipv4(value: str) -> str | None:
    """Return normalized IPv4 string if valid, else None."""
    cleaned = value.strip()
    try:
        addr = ipaddress.ip_address(cleaned)
    except ValueError:
        return None
    if addr.version != 4:
        return None
    return str(addr)


def prompt_ipv4(initial: str | None = None) -> str:
    """Interactively prompt for a valid IPv4 address."""
    if initial:
        valid = validate_ipv4(initial)
        if valid:
            return valid
        raise SystemExit(f"Invalid IPv4 address: {initial}")

    while True:
        raw = input("Enter required VPN static IPv4 (e.g. 203.0.113.10): ").strip()
        valid = validate_ipv4(raw)
        if valid:
            return valid
        print(f"Invalid IPv4 address: '{raw}'. Please try again.")


def fetch_public_ip(timeout: float = 3.5) -> str | None:
    """Query public IP echo endpoints without caching."""
    for url in IP_ENDPOINTS:
        req = urllib.request.Request(
            url,
            headers={"Cache-Control": "no-cache", "Connection": "close"},
        )
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                body = resp.read().decode("utf-8", errors="replace").strip()
                valid = validate_ipv4(body)
                if valid:
                    return valid
        except (urllib.error.URLError, TimeoutError, OSError):
            continue
    return None


def _run(cmd: list[str], check: bool = True, capture: bool = False) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, check=check, text=True, capture_output=capture)


# MARK: - macOS


def _has_xcode_clt() -> bool:
    res = subprocess.run(["xcode-select", "-p"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return res.returncode == 0


def _write_macos_launchagent() -> None:
    MACOS_PLIST_PATH.parent.mkdir(parents=True, exist_ok=True)
    plist_content = f"""<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>{MACOS_LABEL}</string>
    <key>ProgramArguments</key>
    <array>
        <string>{MACOS_APP_PATH}/Contents/MacOS/ClaudeVPNGuard</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>StandardOutPath</key>
    <string>{MACOS_SUPPORT_DIR}/launchd.log</string>
    <key>StandardErrorPath</key>
    <string>{MACOS_SUPPORT_DIR}/launchd.log</string>
</dict>
</plist>
"""
    MACOS_PLIST_PATH.write_text(plist_content, encoding="utf-8")


def _install_macos(target_ip: str) -> None:
    if not Path("/Applications/Claude.app").exists():
        print("Warning: /Applications/Claude.app was not found. Continuing installation anyway.")

    _run(["launchctl", "unload", str(MACOS_PLIST_PATH)], check=False, capture=True)
    _run(["pkill", "-x", "ClaudeVPNGuard"], check=False, capture=True)

    MACOS_SUPPORT_DIR.mkdir(parents=True, exist_ok=True)
    if MACOS_APP_PATH.exists():
        shutil.rmtree(MACOS_APP_PATH)

    if _has_xcode_clt():
        print("Compiling ClaudeVPNGuard.app from bundled Swift source...")
        src_copy = MACOS_SUPPORT_DIR / "src" / "main.swift"
        copy_asset("macos/main.swift", src_copy)
        copy_asset("macos/Info.plist", MACOS_APP_PATH / "Contents" / "Info.plist")
        bin_path = MACOS_APP_PATH / "Contents" / "MacOS" / "ClaudeVPNGuard"
        bin_path.parent.mkdir(parents=True, exist_ok=True)
        _run(
            [
                "swiftc",
                "-O",
                "-framework",
                "Cocoa",
                "-framework",
                "Network",
                "-framework",
                "SystemConfiguration",
                str(src_copy),
                "-o",
                str(bin_path),
            ]
        )
        _run(["codesign", "--force", "--sign", "-", str(MACOS_APP_PATH)])
    else:
        print("Xcode Command Line Tools not found; downloading prebuilt Universal binary from GitHub Releases...")
        with tempfile.TemporaryDirectory(prefix="cvg-dl-") as tmp:
            setup_sh = Path(tmp) / "ClaudeVPNGuard-Setup.sh"
            try:
                with urllib.request.urlopen(MACOS_RELEASE_SETUP_URL, timeout=30) as resp:
                    setup_sh.write_bytes(resp.read())
            except Exception as exc:
                raise SystemExit(
                    f"Failed to download prebuilt release ({exc}). "
                    "Install Xcode Command Line Tools (`xcode-select --install`) and retry."
                ) from exc

            lines = setup_sh.read_bytes().splitlines(keepends=True)
            marker_idx = next(
                (i for i, ln in enumerate(lines) if ln.strip() == b"__ARCHIVE_BELOW__"),
                None,
            )
            if marker_idx is None:
                raise SystemExit("Invalid release archive format.")
            b64_payload = b"".join(lines[marker_idx + 1 :])
            import base64
            import io
            import tarfile

            raw_tar = base64.b64decode(b64_payload)
            with tarfile.open(fileobj=io.BytesIO(raw_tar), mode="r:gz") as tf:
                for member in tf.getmembers():
                    member_path = Path(member.name)
                    if member_path.is_absolute() or ".." in member_path.parts:
                        raise SystemExit(f"Unsafe archive entry: {member.name}")
                if sys.version_info >= (3, 12):
                    tf.extractall(path=MACOS_SUPPORT_DIR, filter="data")
                else:
                    tf.extractall(path=MACOS_SUPPORT_DIR)

        _run(["xattr", "-dr", "com.apple.quarantine", str(MACOS_APP_PATH)], check=False, capture=True)
        _run(["codesign", "--force", "--sign", "-", str(MACOS_APP_PATH)], check=False, capture=True)

    _run(["defaults", "write", MACOS_LABEL, "TargetVPNIP", "-string", target_ip])
    _write_macos_launchagent()
    _run(["launchctl", "load", "-w", str(MACOS_PLIST_PATH)])

    print(f"\nInstalled Claude VPN Guard for macOS (Target IP: {target_ip}).")
    print("Important: Enable ClaudeVPNGuard.app under System Settings -> Privacy & Security -> App Management")
    print("so macOS allows locking /Applications/Claude.app with chmod 000.")
    _run(["open", "x-apple.systempreferences:com.apple.preference.security?Privacy_AppManagement"], check=False)
    _run(["open", "-R", str(MACOS_APP_PATH)], check=False)


def _set_ip_macos(target_ip: str) -> None:
    _run(["defaults", "write", MACOS_LABEL, "TargetVPNIP", "-string", target_ip])
    _run(["launchctl", "unload", str(MACOS_PLIST_PATH)], check=False, capture=True)
    _run(["pkill", "-x", "ClaudeVPNGuard"], check=False, capture=True)
    if MACOS_PLIST_PATH.exists():
        _run(["launchctl", "load", "-w", str(MACOS_PLIST_PATH)])
    print(f"Updated macOS target VPN IP to {target_ip} and restarted guard.")


def _uninstall_macos() -> None:
    _run(["launchctl", "unload", str(MACOS_PLIST_PATH)], check=False, capture=True)
    _run(["pkill", "-x", "ClaudeVPNGuard"], check=False, capture=True)
    MACOS_PLIST_PATH.unlink(missing_ok=True)
    if MACOS_CLAUDE_EXEC.exists():
        try:
            os.chmod(MACOS_CLAUDE_EXEC, 0o755)
        except OSError:
            print(f"Note: Run `chmod 755 {MACOS_CLAUDE_EXEC}` if Claude remains locked.")
    _run(["defaults", "delete", MACOS_LABEL], check=False, capture=True)
    shutil.rmtree(MACOS_SUPPORT_DIR, ignore_errors=True)
    print("Uninstalled Claude VPN Guard from macOS.")


def _status_macos() -> dict[str, str]:
    res = _run(["defaults", "read", MACOS_LABEL, "TargetVPNIP"], check=False, capture=True)
    configured = res.stdout.strip() if res.returncode == 0 else "not set"
    ps = _run(["pgrep", "-x", "ClaudeVPNGuard"], check=False, capture=True)
    running = "running" if ps.returncode == 0 else "stopped"
    if MACOS_CLAUDE_EXEC.exists():
        mode = MACOS_CLAUDE_EXEC.stat().st_mode
        locked = "locked (no +x)" if (mode & (stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)) == 0 else "unlocked"
    else:
        locked = "Claude.app not found"
    return {"configured_ip": configured, "service": running, "claude_binary": locked}


# MARK: - Windows


def _windows_guard_dir() -> Path:
    local_app = os.environ.get("LOCALAPPDATA")
    base = Path(local_app) if local_app else (Path.home() / "AppData" / "Local")
    return base / "ClaudeVPNGuard"


def _stop_windows_tray() -> None:
    _run(["powershell.exe", "-NoProfile", "-Command", f"Stop-ScheduledTask -TaskName '{WINDOWS_TASK_NAME}' -ErrorAction SilentlyContinue"], check=False, capture=True)
    _run(
        [
            "powershell.exe",
            "-NoProfile",
            "-Command",
            "Get-CimInstance Win32_Process -Filter \"Name='powershell.exe'\" -ErrorAction SilentlyContinue | "
            "Where-Object { $_.CommandLine -like '*ClaudeVPNGuard-Tray.ps1*' } | "
            "ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }",
        ],
        check=False,
        capture=True,
    )


def _install_windows(target_ip: str) -> None:
    guard_dir = _windows_guard_dir()
    tray_dst = guard_dir / "ClaudeVPNGuard-Tray.ps1"
    cfg_path = guard_dir / "config.json"

    _stop_windows_tray()
    copy_asset("windows/ClaudeVPNGuard-Tray.ps1", tray_dst)
    # Ensure UTF-8 with BOM for Windows PowerShell 5.1 compatibility.
    raw_text = tray_dst.read_text(encoding="utf-8-sig").replace("\r\n", "\n").replace("\n", "\r\n")
    tray_dst.write_bytes(b"\xef\xbb\xbf" + raw_text.encode("utf-8"))

    cfg_path.write_text(json.dumps({"TargetVPNIP": target_ip, "StrictMode": False}, indent=2), encoding="utf-8")

    ps_register = (
        f"$action = New-ScheduledTaskAction -Execute 'powershell.exe' "
        f"-Argument '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File \"{tray_dst}\"'; "
        f"$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME; "
        f"$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries "
        f"-ExecutionTimeLimit (New-TimeSpan -Days 3650) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1); "
        f"Register-ScheduledTask -TaskName '{WINDOWS_TASK_NAME}' -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null; "
        f"Start-ScheduledTask -TaskName '{WINDOWS_TASK_NAME}'"
    )
    _run(["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", ps_register])
    print(f"Installed Claude VPN Guard for Windows (Target IP: {target_ip}).")


def _set_ip_windows(target_ip: str) -> None:
    cfg_path = _windows_guard_dir() / "config.json"
    strict = False
    if cfg_path.exists():
        try:
            strict = bool(json.loads(cfg_path.read_text(encoding="utf-8-sig")).get("StrictMode", False))
        except Exception:
            pass
    cfg_path.parent.mkdir(parents=True, exist_ok=True)
    cfg_path.write_text(json.dumps({"TargetVPNIP": target_ip, "StrictMode": strict}, indent=2), encoding="utf-8")
    _stop_windows_tray()
    _run(["powershell.exe", "-NoProfile", "-Command", f"Start-ScheduledTask -TaskName '{WINDOWS_TASK_NAME}'"], check=False)
    print(f"Updated Windows target VPN IP to {target_ip}.")


def _uninstall_windows() -> None:
    _stop_windows_tray()
    _run(["powershell.exe", "-NoProfile", "-Command", f"Unregister-ScheduledTask -TaskName '{WINDOWS_TASK_NAME}' -Confirm:$false -ErrorAction SilentlyContinue"], check=False, capture=True)
    ps_unlock = (
        "$user = \"$env:USERDOMAIN\\$env:USERNAME\"; "
        "$roots = @(\"$env:LOCALAPPDATA\\AnthropicClaude\", \"$env:LOCALAPPDATA\\Programs\\Claude\", \"$env:ProgramFiles\\Claude\"); "
        "foreach ($r in $roots) { if (Test-Path $r) { Get-ChildItem -Path $r -Filter 'claude.exe' -Recurse -ErrorAction SilentlyContinue | "
        "ForEach-Object { & icacls $_.FullName /remove:d \"$user\" | Out-Null } } }"
    )
    _run(["powershell.exe", "-NoProfile", "-Command", ps_unlock], check=False, capture=True)
    shutil.rmtree(_windows_guard_dir(), ignore_errors=True)
    print("Uninstalled Claude VPN Guard from Windows.")


def _status_windows() -> dict[str, str]:
    cfg_path = _windows_guard_dir() / "config.json"
    configured = "not set"
    if cfg_path.exists():
        try:
            configured = json.loads(cfg_path.read_text(encoding="utf-8-sig")).get("TargetVPNIP") or "not set"
        except Exception:
            pass
    res = _run(
        ["powershell.exe", "-NoProfile", "-Command", f"(Get-ScheduledTask -TaskName '{WINDOWS_TASK_NAME}' -ErrorAction SilentlyContinue).State"],
        check=False,
        capture=True,
    )
    state = res.stdout.strip() or "not installed"
    return {"configured_ip": configured, "service": state}


# MARK: - Linux


def _install_linux(target_ip: str) -> None:
    with resolve_asset("linux/install.sh") as script_path:
        # Feed IP automatically via stdin for headless/CLI installs when zenity isn't desired.
        env = os.environ.copy()
        env.pop("DISPLAY", None)
        env.pop("WAYLAND_DISPLAY", None)
        proc = subprocess.run(
            ["bash", str(script_path)],
            input=f"{target_ip}\n\n",
            text=True,
            env=env,
        )
        if proc.returncode != 0:
            raise SystemExit(proc.returncode)


def _set_ip_linux(target_ip: str) -> None:
    set_ip_bin = Path.home() / ".local" / "bin" / "claude-vpn-set-ip"
    if not set_ip_bin.exists():
        raise SystemExit("claude-vpn-guard is not installed yet. Run `claude-vpn-guard install` first.")
    _run([str(set_ip_bin), target_ip])


def _uninstall_linux() -> None:
    with resolve_asset("linux/uninstall.sh") as script_path:
        _run(["bash", str(script_path)])


def _status_linux() -> dict[str, str]:
    cfg_file = Path.home() / ".config" / "claude-vpn-guard" / "config.env"
    configured = "not set"
    if cfg_file.exists():
        for line in cfg_file.read_text(encoding="utf-8").splitlines():
            if line.startswith("TARGET_IP="):
                configured = line.split("=", 1)[1].strip().strip('"')
    res = _run(["systemctl", "--user", "is-active", "claude-vpn-guard.service"], check=False, capture=True)
    state = res.stdout.strip() or "inactive"
    return {"configured_ip": configured, "service": state}


# MARK: - Public dispatch


def current_os() -> str:
    sys_name = platform.system().lower()
    if sys_name == "darwin":
        return "macos"
    if sys_name == "windows":
        return "windows"
    if sys_name == "linux":
        return "linux"
    raise SystemExit(f"Unsupported OS: {platform.system()}")


def install_guard(ip: str | None) -> None:
    target_ip = prompt_ipv4(ip)
    os_name = current_os()
    if os_name == "macos":
        _install_macos(target_ip)
    elif os_name == "windows":
        _install_windows(target_ip)
    else:
        _install_linux(target_ip)


def set_ip(ip: str | None) -> None:
    target_ip = prompt_ipv4(ip)
    os_name = current_os()
    if os_name == "macos":
        _set_ip_macos(target_ip)
    elif os_name == "windows":
        _set_ip_windows(target_ip)
    else:
        _set_ip_linux(target_ip)


def uninstall_guard() -> None:
    os_name = current_os()
    if os_name == "macos":
        _uninstall_macos()
    elif os_name == "windows":
        _uninstall_windows()
    else:
        _uninstall_linux()


def print_status() -> None:
    os_name = current_os()
    if os_name == "macos":
        info = _status_macos()
    elif os_name == "windows":
        info = _status_windows()
    else:
        info = _status_linux()
    public_ip = fetch_public_ip() or "unavailable"
    print(f"OS            : {os_name}")
    print(f"Configured IP : {info['configured_ip']}")
    print(f"Current IP    : {public_ip}")
    print(f"Guard Service : {info['service']}")
    if "claude_binary" in info:
        print(f"Claude Binary : {info['claude_binary']}")
    matched = info["configured_ip"] != "not set" and public_ip == info["configured_ip"]
    print(f"VPN Match     : {'OK' if matched else 'BLOCKED'}")
    if sys.platform == "darwin" and not matched and info.get("claude_binary") == "unlocked":
        print("Hint          : Enable ClaudeVPNGuard.app in System Settings -> Privacy & Security -> App Management.")
