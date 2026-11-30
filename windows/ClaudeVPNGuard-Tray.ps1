﻿# Claude VPN Guard - Windows System Tray & NTFS Lock
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12 -bor [System.Net.SecurityProtocolType]::Tls13

$GuardDir = Join-Path $env:LOCALAPPDATA "ClaudeVPNGuard"
$ConfigPath = Join-Path $GuardDir "config.json"
$LogPath = Join-Path $GuardDir "guard.log"
$Endpoints = @(
    "https://api.ipify.org",
    "https://checkip.amazonaws.com",
    "https://icanhazip.com",
    "https://ifconfig.me/ip"
)

if (-not (Test-Path $GuardDir)) {
    New-Item -ItemType Directory -Path $GuardDir -Force | Out-Null
}

function Write-GuardLog {
    param([string]$Message)
    try {
        $line = "[{0}] {1}" -f (Get-Date).ToString("s"), $Message
        if ((Test-Path $LogPath) -and ((Get-Item $LogPath).Length -gt 1MB)) {
            $old = "$LogPath.old"
            if (Test-Path $old) { Remove-Item $old -Force -ErrorAction SilentlyContinue }
            Move-Item $LogPath $old -Force -ErrorAction SilentlyContinue
        }
        Add-Content -Path $LogPath -Value $line -Encoding UTF8
    } catch {}
}

function Test-ValidIPv4 {
    param([string]$IP)
    if ([string]::IsNullOrWhiteSpace($IP)) { return $false }
    $trimmed = $IP.Trim()
    if ($trimmed -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return $false }
    $addr = $null
    return [System.Net.IPAddress]::TryParse($trimmed, [ref]$addr) -and ($addr.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork)
}

function Load-Config {
    $cfg = [PSCustomObject]@{
        TargetVPNIP = ""
        StrictMode  = $false
    }
    if (Test-Path $ConfigPath) {
        try {
            $raw = Get-Content -Path $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($raw.TargetVPNIP -and (Test-ValidIPv4 $raw.TargetVPNIP)) {
                $cfg.TargetVPNIP = $raw.TargetVPNIP.Trim()
            }
            if ($null -ne $raw.StrictMode) {
                $cfg.StrictMode = [bool]$raw.StrictMode
            }
        } catch {}
    } else {
        Save-Config $cfg
    }
    return $cfg
}

function Save-Config {
    param($Cfg)
    $Cfg | ConvertTo-Json | Set-Content -Path $ConfigPath -Encoding UTF8
}

function Get-ClaudeExecutables {
    $paths = @()
    $roots = @(
        (Join-Path $env:LOCALAPPDATA "AnthropicClaude"),
        (Join-Path $env:LOCALAPPDATA "Programs\Claude"),
        (Join-Path $env:ProgramFiles "Claude")
    )
    foreach ($root in $roots) {
        if (Test-Path $root) {
            $found = Get-ChildItem -Path $root -Filter "claude.exe" -Recurse -ErrorAction SilentlyContinue |
                Select-Object -ExpandProperty FullName
            if ($found) { $paths += $found }
        }
    }
    return $paths | Select-Object -Unique
}

function Is-ClaudeLocked {
    $exes = Get-ClaudeExecutables
    if (-not $exes -or $exes.Count -eq 0) { return $true }
    foreach ($exe in $exes) {
        $acl = (& icacls $exe 2>$null) -join "`n"
        if ($acl -notmatch "\(DENY\)") {
            return $false
        }
    }
    return $true
}

function Lock-Claude {
    param([string]$Reason = "")
    $user = "$env:USERDOMAIN\$env:USERNAME"
    foreach ($exe in (Get-ClaudeExecutables)) {
        $acl = (& icacls $exe 2>$null) -join "`n"
        if ($acl -notmatch "\(DENY\)") {
            & icacls $exe /deny "${user}:(RX)" | Out-Null
            Write-GuardLog "LOCKED $exe ($Reason)"
        }
    }
}

function Unlock-Claude {
    param([string]$Reason = "")
    $user = "$env:USERDOMAIN\$env:USERNAME"
    foreach ($exe in (Get-ClaudeExecutables)) {
        $acl = (& icacls $exe 2>$null) -join "`n"
        if ($acl -match "\(DENY\)") {
            & icacls $exe /remove:d "$user" | Out-Null
            Write-GuardLog "UNLOCKED $exe ($Reason)"
        }
    }
}

function Is-ClaudeRunning {
    $exes = Get-ClaudeExecutables
    $procs = Get-Process -Name "Claude" -ErrorAction SilentlyContinue
    if (-not $procs) { return $false }
    if (-not $exes -or $exes.Count -eq 0) { return $true }
    foreach ($p in $procs) {
        try {
            if ($exes -contains $p.Path) { return $true }
        } catch {
            return $true
        }
    }
    return $true
}

function Stop-ClaudeProcesses {
    param([string]$Reason = "", [switch]$Notify)
    $procs = Get-Process -Name "Claude" -ErrorAction SilentlyContinue
    if ($procs) {
        $procs | Stop-Process -Force -ErrorAction SilentlyContinue
        Write-GuardLog "KILLED Claude process(es): $Reason"
        if ($Notify -and ((Get-Date) - $Script:LastNotify).TotalSeconds -gt 10) {
            $Script:LastNotify = Get-Date
            $Script:NotifyIcon.BalloonTipTitle = "Claude Desktop بسته شد"
            $Script:NotifyIcon.BalloonTipText = "اتصال VPN با آی‌پی $($Script:Config.TargetVPNIP) برقرار نیست ($Reason)."
            $Script:NotifyIcon.BalloonTipIcon = [System.Windows.Forms.ToolTipIcon]::Warning
            $Script:NotifyIcon.ShowBalloonTip(4000)
        }
    }
}

function Test-PublicIP {
    param([string]$ExpectedIP)
    if (-not (Test-ValidIPv4 $ExpectedIP)) {
        return @{ Status = "Unconfigured" }
    }
    $count = $Endpoints.Count
    $start = $Script:EndpointIdx
    $Script:EndpointIdx = ($Script:EndpointIdx + 1) % $count
    $lastErr = "Unavailable"

    for ($i = 0; $i -lt $count; $i++) {
        $url = $Endpoints[($start + $i) % $count]
        try {
            $req = [System.Net.HttpWebRequest]::Create($url)
            $req.Timeout = 3500
            $req.ReadWriteTimeout = 3500
            $req.CachePolicy = New-Object System.Net.Cache.RequestCachePolicy([System.Net.Cache.RequestCacheLevel]::NoCacheNoStore)
            $req.KeepAlive = $false
            $resp = $req.GetResponse()
            $stream = $resp.GetResponseStream()
            $reader = New-Object System.IO.StreamReader($stream)
            $body = $reader.ReadToEnd().Trim()
            $reader.Close()
            $resp.Close()

            if (Test-ValidIPv4 $body) {
                if ($body -eq $ExpectedIP) {
                    return @{ Status = "Matched"; IP = $body }
                } else {
                    return @{ Status = "Mismatch"; IP = $body }
                }
            }
        } catch {
            $lastErr = $_.Exception.Message
        }
    }
    return @{ Status = "Unavailable"; Error = $lastErr }
}

function New-ShieldIcon {
    param([System.Drawing.Color]$Color)
    $bmp = New-Object System.Drawing.Bitmap 16, 16
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)
    $brush = New-Object System.Drawing.SolidBrush($Color)
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 1.5)
    $points = @(
        (New-Object System.Drawing.Point 8, 1),
        (New-Object System.Drawing.Point 14, 3),
        (New-Object System.Drawing.Point 13, 10),
        (New-Object System.Drawing.Point 8, 15),
        (New-Object System.Drawing.Point 3, 10),
        (New-Object System.Drawing.Point 2, 3)
    )
    $g.FillPolygon($brush, $points)
    $g.DrawPolygon($pen, $points)
    $brush.Dispose()
    $pen.Dispose()
    $g.Dispose()
    return [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
}

function Show-ChangeIPDialog {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Set Target VPN IP"
    $form.Size = New-Object System.Drawing.Size(370, 165)
    $form.StartPosition = "CenterScreen"
    $form.FormBorderStyle = "FixedDialog"
    $form.MaximizeBox = $false
    $form.MinimizeBox = $false
    $form.TopMost = $true

    $label = New-Object System.Windows.Forms.Label
    $label.Text = "آی‌پی ثابت سرور VPN خود را وارد کنید (مثال: 203.0.113.10):"
    $label.AutoSize = $true
    $label.Location = New-Object System.Drawing.Point(16, 16)
    $form.Controls.Add($label)

    $box = New-Object System.Windows.Forms.TextBox
    $box.Text = $Script:Config.TargetVPNIP
    $box.Size = New-Object System.Drawing.Size(320, 26)
    $box.Location = New-Object System.Drawing.Point(16, 46)
    $form.Controls.Add($box)

    $okBtn = New-Object System.Windows.Forms.Button
    $okBtn.Text = "ذخیره"
    $okBtn.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $okBtn.Location = New-Object System.Drawing.Point(178, 88)
    $form.Controls.Add($okBtn)

    $cancelBtn = New-Object System.Windows.Forms.Button
    $cancelBtn.Text = "انصراف"
    $cancelBtn.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $cancelBtn.Location = New-Object System.Drawing.Point(261, 88)
    $form.Controls.Add($cancelBtn)

    $form.AcceptButton = $okBtn
    $form.CancelButton = $cancelBtn

    if ($form.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $newIP = $box.Text.Trim()
        if (Test-ValidIPv4 $newIP) {
            $Script:Config.TargetVPNIP = $newIP
            Save-Config $Script:Config
            $Script:IsAllowed = $false
            Stop-ClaudeProcesses -Reason "target IP changed to $newIP"
            Lock-Claude -Reason "target IP changed"
            Write-GuardLog "Target IP changed to $newIP"
            Run-GuardCheck -Force
        } else {
            [System.Windows.Forms.MessageBox]::Show(
                "لطفاً یک آدرس IPv4 معتبر وارد کنید (مثلاً 203.0.113.10).",
                "آی‌پی نامعتبر",
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Warning
            ) | Out-Null
        }
    }
    $form.Dispose()
}

# Single instance guard
$createdNew = $false
$Script:Mutex = New-Object System.Threading.Mutex($true, "Global\ClaudeVPNGuardTrayMutex", [ref]$createdNew)
if (-not $createdNew) {
    exit 0
}

$Script:Config = Load-Config
$Script:EndpointIdx = 0
$Script:IsAllowed = $false
$Script:GraceUntil = [DateTime]::MinValue
$Script:LastNotify = [DateTime]::MinValue
$Script:Tick = 0

$Script:GreenIcon = New-ShieldIcon ([System.Drawing.Color]::FromArgb(34, 197, 94))
$Script:RedIcon = New-ShieldIcon ([System.Drawing.Color]::FromArgb(239, 68, 68))

$Script:NotifyIcon = New-Object System.Windows.Forms.NotifyIcon
$Script:NotifyIcon.Icon = $Script:RedIcon
$Script:NotifyIcon.Visible = $true

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$Script:StatusItem = $menu.Items.Add("Checking VPN...")
$Script:StatusItem.Enabled = $false

$dispIP = if ($Script:Config.TargetVPNIP) { $Script:Config.TargetVPNIP } else { "Not Set" }
$Script:TargetItem = $menu.Items.Add("Required IP: $dispIP")
$Script:TargetItem.Enabled = $false

$changeItem = $menu.Items.Add("Change Target IP...")
$changeItem.Add_Click({ Show-ChangeIPDialog })

$menu.Items.Add("-") | Out-Null

$Script:OpenItem = $menu.Items.Add("Open Claude Desktop")
$Script:OpenItem.Enabled = $false
$Script:OpenItem.Add_Click({
    if (-not (Test-ValidIPv4 $Script:Config.TargetVPNIP)) {
        Show-ChangeIPDialog
        return
    }
    $res = Test-PublicIP -ExpectedIP $Script:Config.TargetVPNIP
    if ($res.Status -eq "Matched") {
        $Script:GraceUntil = (Get-Date).AddSeconds(8)
        Unlock-Claude -Reason "manual Open Claude"
        $exes = Get-ClaudeExecutables
        if ($exes.Count -gt 0) {
            Start-Process -FilePath $exes[0]
        } else {
            [System.Windows.Forms.MessageBox]::Show("فایل اجرایی Claude Desktop پیدا نشد.", "Claude VPN Guard") | Out-Null
        }
    } else {
        Stop-ClaudeProcesses -Reason "open blocked"
        Lock-Claude -Reason "open blocked"
        [System.Windows.Forms.MessageBox]::Show(
            "آی‌پی فعلی شما با آی‌پی مجاز ($($Script:Config.TargetVPNIP)) مطابقت ندارد. ابتدا VPN صحیح را وصل کنید.",
            "Claude Desktop مسدود است",
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::Warning
        ) | Out-Null
    }
})

$checkItem = $menu.Items.Add("Check VPN IP Now")
$checkItem.Add_Click({ Run-GuardCheck -Force })

$menu.Items.Add("-") | Out-Null

$Script:StrictItem = $menu.Items.Add("Strict Mode (Always Lock When Closed)")
$Script:StrictItem.CheckOnClick = $true
$Script:StrictItem.Checked = [bool]$Script:Config.StrictMode
$Script:StrictItem.Add_Click({
    $Script:Config.StrictMode = $Script:StrictItem.Checked
    Save-Config $Script:Config
    Write-GuardLog "Strict mode toggled: $($Script:Config.StrictMode)"
    if ($Script:Config.StrictMode -and -not (Is-ClaudeRunning)) {
        Lock-Claude -Reason "strict mode enabled"
    }
    Run-GuardCheck -Force
})

$logItem = $menu.Items.Add("View Guard Log")
$logItem.Add_Click({
    if (Test-Path $LogPath) { Start-Process notepad.exe $LogPath }
})

$Script:NotifyIcon.ContextMenuStrip = $menu

function Update-TrayUI {
    param([bool]$Allowed, [string]$Detail)
    $locked = Is-ClaudeLocked
    $running = Is-ClaudeRunning
    $stateLabel = if ($locked) { "Locked" } elseif ($running) { "Unlocked & Running" } else { "Unlocked" }
    $disp = if ($Script:Config.TargetVPNIP) { $Script:Config.TargetVPNIP } else { "Not Set" }
    $Script:StatusItem.Text = "$stateLabel — $Detail"
    $Script:TargetItem.Text = "Required IP: $disp"
    $Script:StrictItem.Checked = [bool]$Script:Config.StrictMode
    $Script:OpenItem.Enabled = $Allowed
    $Script:NotifyIcon.Icon = if ($Allowed -and (-not $locked -or $Script:Config.StrictMode)) { $Script:GreenIcon } else { $Script:RedIcon }
    $tip = "Claude VPN Guard ($disp): $Detail"
    if ($tip.Length -gt 63) { $tip = $tip.Substring(0, 63) }
    $Script:NotifyIcon.Text = $tip
}

function Run-GuardCheck {
    param([switch]$Force)
    $running = Is-ClaudeRunning
    $inGrace = (Get-Date) -lt $Script:GraceUntil
    $res = Test-PublicIP -ExpectedIP $Script:Config.TargetVPNIP

    if ($res.Status -eq "Unconfigured") {
        $Script:IsAllowed = $false
        Stop-ClaudeProcesses -Reason "no target IP configured"
        Lock-Claude -Reason "no target IP configured"
        Update-TrayUI -Allowed $false -Detail "No Target IP Set"
    } elseif ($res.Status -eq "Matched") {
        $wasAllowed = $Script:IsAllowed
        $Script:IsAllowed = $true
        if ($Script:Config.StrictMode -and -not $running -and -not $inGrace) {
            Lock-Claude -Reason "strict mode while closed"
        } elseif (-not $Script:Config.StrictMode) {
            Unlock-Claude -Reason "VPN IP verified"
        }
        if (-not $wasAllowed) {
            Write-GuardLog "VPN verified ($($res.IP))"
        }
        Update-TrayUI -Allowed $true -Detail "VPN OK ($($res.IP))"
    } elseif ($res.Status -eq "Mismatch") {
        $Script:IsAllowed = $false
        Stop-ClaudeProcesses -Reason "IP mismatch $($res.IP)" -Notify
        Lock-Claude -Reason "IP mismatch $($res.IP)"
        Update-TrayUI -Allowed $false -Detail "Wrong IP: $($res.IP)"
    } else {
        $Script:IsAllowed = $false
        Stop-ClaudeProcesses -Reason "VPN disconnected" -Notify
        Lock-Claude -Reason "VPN disconnected"
        Update-TrayUI -Allowed $false -Detail "VPN Disconnected"
    }
}

# Fail-closed immediately on startup
if (-not (Is-ClaudeRunning)) {
    Lock-Claude -Reason "startup fail-closed"
}
Write-GuardLog "ClaudeVPNGuard started (target IP: $($Script:Config.TargetVPNIP), strictMode: $($Script:Config.StrictMode))"
if (-not (Test-ValidIPv4 $Script:Config.TargetVPNIP)) {
    Update-TrayUI -Allowed $false -Detail "No Target IP Set"
    Show-ChangeIPDialog
} else {
    Run-GuardCheck -Force
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 3000
$timer.Add_Tick({
    $Script:Tick++
    $running = Is-ClaudeRunning
    $locked = Is-ClaudeLocked
    $inGrace = (Get-Date) -lt $Script:GraceUntil

    if ((-not $Script:IsAllowed -or ($Script:Config.StrictMode -and -not $running -and -not $inGrace)) -and -not $locked) {
        Stop-ClaudeProcesses -Reason "permissions drifted while disallowed"
        Lock-Claude -Reason "permissions drifted"
    }

    if ($running -or (-not $locked) -or ($Script:Tick % 3 -eq 0)) {
        Run-GuardCheck
    }
})
$timer.Start()

[System.Windows.Forms.Application]::Run()
