﻿Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$GuardDir = Join-Path $env:LOCALAPPDATA "ClaudeVPNGuard"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$TrayScriptSrc = Join-Path $ScriptDir "ClaudeVPNGuard-Tray.ps1"
$TrayScriptDst = Join-Path $GuardDir "ClaudeVPNGuard-Tray.ps1"
$ConfigPath = Join-Path $GuardDir "config.json"
$TaskName = "ClaudeVPNGuard"

function Test-ValidIPv4 {
    param([string]$IP)
    if ([string]::IsNullOrWhiteSpace($IP)) { return $false }
    $trimmed = $IP.Trim()
    if ($trimmed -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return $false }
    $addr = $null
    return [System.Net.IPAddress]::TryParse($trimmed, [ref]$addr) -and ($addr.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork)
}

function Prompt-TargetIP {
    while ($true) {
        $form = New-Object System.Windows.Forms.Form
        $form.Text = "Claude VPN Guard Installer"
        $form.Size = New-Object System.Drawing.Size(400, 175)
        $form.StartPosition = "CenterScreen"
        $form.FormBorderStyle = "FixedDialog"
        $form.MaximizeBox = $false
        $form.MinimizeBox = $false
        $form.TopMost = $true

        $label = New-Object System.Windows.Forms.Label
        $label.Text = "آی‌پی ثابت سرور VPN خود را وارد کنید (مثال: 203.0.113.10):"
        $label.AutoSize = $true
        $label.Location = New-Object System.Drawing.Point(16, 18)
        $form.Controls.Add($label)

        $box = New-Object System.Windows.Forms.TextBox
        $box.Text = ""
        $box.Size = New-Object System.Drawing.Size(350, 26)
        $box.Location = New-Object System.Drawing.Point(16, 48)
        $form.Controls.Add($box)

        $okBtn = New-Object System.Windows.Forms.Button
        $okBtn.Text = "نصب و ادامه"
        $okBtn.DialogResult = [System.Windows.Forms.DialogResult]::OK
        $okBtn.Location = New-Object System.Drawing.Point(190, 92)
        $okBtn.Size = New-Object System.Drawing.Size(90, 28)
        $form.Controls.Add($okBtn)

        $cancelBtn = New-Object System.Windows.Forms.Button
        $cancelBtn.Text = "انصراف"
        $cancelBtn.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
        $cancelBtn.Location = New-Object System.Drawing.Point(286, 92)
        $cancelBtn.Size = New-Object System.Drawing.Size(80, 28)
        $form.Controls.Add($cancelBtn)

        $form.AcceptButton = $okBtn
        $form.CancelButton = $cancelBtn

        $res = $form.ShowDialog()
        $val = $box.Text.Trim()
        $form.Dispose()

        if ($res -ne [System.Windows.Forms.DialogResult]::OK) {
            return $null
        }
        if (Test-ValidIPv4 $val) {
            return $val
        }
        [System.Windows.Forms.MessageBox]::Show(
            "آی‌پی واردشده معتبر نیست. مثال معتبر: 203.0.113.10",
            "خطا",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
    }
}

$targetIP = Prompt-TargetIP
if (-not $targetIP) {
    Write-Host "Installation cancelled."
    exit 0
}

Write-Host "Stopping any existing ClaudeVPNGuard..."
Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -like "*ClaudeVPNGuard-Tray.ps1*" } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

New-Item -ItemType Directory -Path $GuardDir -Force | Out-Null
Copy-Item -Path $TrayScriptSrc -Destination $TrayScriptDst -Force

$cfg = [PSCustomObject]@{
    TargetVPNIP = $targetIP
    StrictMode  = $false
}
$cfg | ConvertTo-Json | Set-Content -Path $ConfigPath -Encoding UTF8

$action = New-ScheduledTaskAction `
    -Execute "powershell.exe" `
    -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$TrayScriptDst`""

$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Days 3650) `
    -RestartCount 999 `
    -RestartInterval (New-TimeSpan -Minutes 1)

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Force | Out-Null

Start-ScheduledTask -TaskName $TaskName

[System.Windows.Forms.MessageBox]::Show(
    "محافظ Claude Desktop با آی‌پی $targetIP نصب و فعال شد!`n`nآیکون سپر در System Tray (کنار ساعت ویندوز) اضافه شده است و هر زمان خواستید از گزینه Change Target IP می‌توانید آی‌پی را تغییر دهید.",
    "نصب کامل شد",
    [System.Windows.Forms.MessageBoxButtons]::OK,
    [System.Windows.Forms.MessageBoxIcon]::Information
) | Out-Null
