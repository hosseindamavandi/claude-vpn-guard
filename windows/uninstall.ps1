﻿Add-Type -AssemblyName System.Windows.Forms

$GuardDir = Join-Path $env:LOCALAPPDATA "ClaudeVPNGuard"
$TaskName = "ClaudeVPNGuard"
$user = "$env:USERDOMAIN\$env:USERNAME"

Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue

Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like "*ClaudeVPNGuard-Tray.ps1*" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

$roots = @(
    (Join-Path $env:LOCALAPPDATA "AnthropicClaude"),
    (Join-Path $env:LOCALAPPDATA "Programs\Claude"),
    (Join-Path $env:ProgramFiles "Claude")
)
foreach ($root in $roots) {
    if (Test-Path $root) {
        Get-ChildItem -Path $root -Filter "claude.exe" -Recurse -ErrorAction SilentlyContinue |
            ForEach-Object { & icacls $_.FullName /remove:d "$user" | Out-Null }
    }
}

Remove-Item -Path $GuardDir -Recurse -Force -ErrorAction SilentlyContinue

[System.Windows.Forms.MessageBox]::Show(
    "سرویس Claude VPN Guard به‌طور کامل حذف شد و دسترسی اجرای Claude Desktop بازگردانده شد.",
    "حذف کامل انجام شد",
    [System.Windows.Forms.MessageBoxButtons]::OK,
    [System.Windows.Forms.MessageBoxIcon]::Information
) | Out-Null
