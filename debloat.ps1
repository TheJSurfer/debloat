# ==============================================================================
# Project: Windows Safe Debloater, Telemetry Remover & Cleaner
# Author:  Nahiyan Islam Joy (TheJSurfer)
# License: GNU GPL v3.0
# ==============================================================================

param([switch]$TrustedInstaller, [string]$UserSid = "")

# Global scope, so module cmdlets (Appx, DISM) do not try to draw progress bars
$global:ProgressPreference = 'SilentlyContinue'

function Stop-WithNote([string]$Message) {
    Write-Host "NOTE: $Message" -ForegroundColor Red
    [void](Read-Host "Press Enter to close")
    exit 1
}

# SID of the person at the desktop (not the admin account used for UAC, not SYSTEM)
function Get-DesktopUserSid {
    try {
        $session = (Get-Process -Id $PID).SessionId
        $shell = Get-CimInstance Win32_Process -Filter "Name='explorer.exe' AND SessionId=$session" -ErrorAction Stop | Select-Object -First 1
        if ($shell) {
            $owner = Invoke-CimMethod -InputObject $shell -MethodName GetOwnerSid -ErrorAction Stop
            if ($owner.Sid) { return $owner.Sid }
        }
    } catch {}
    return [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
}

function Get-GsudoExe {
    # Look for the real gsudo.exe: 'Get-Command gsudo' can return a module function instead
    $candidates = @(
        "$env:ProgramFiles\gsudo\Current\gsudo.exe",
        "${env:ProgramFiles(x86)}\gsudo\Current\gsudo.exe",
        "$env:ProgramFiles\gsudo\gsudo.exe",
        "$env:ProgramData\chocolatey\bin\gsudo.exe",
        "$env:USERPROFILE\scoop\shims\gsudo.exe"
    )
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c) { return $c } }
    $cmd = Get-Command gsudo.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Path }
    return $null
}

# Stage 1: install gsudo if missing, then relaunch as TrustedInstaller
if (!$TrustedInstaller) {
    $gsudoExe = Get-GsudoExe
    if (!$gsudoExe) {
        Write-Host "Installing gsudo from winget..." -ForegroundColor Yellow
        try {
            winget install --id gerardog.gsudo -e --source winget --accept-source-agreements --accept-package-agreements
            $env:Path = [Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [Environment]::GetEnvironmentVariable("Path","User")
        } catch {}
        $gsudoExe = Get-GsudoExe
    }
    if (!$gsudoExe) { Stop-WithNote "gsudo install failed. This tool must run as TrustedInstaller." }

    # The only text to escape: values inside PowerShell single-quoted strings.
    $esc = [System.Management.Automation.Language.CodeGeneration]
    $script = $esc::EscapeSingleQuotedStringContent($PSCommandPath)
    $sid = $esc::EscapeSingleQuotedStringContent((Get-DesktopUserSid))
    $inner = "try { & '$script' -TrustedInstaller -UserSid '$sid' } catch { Write-Host `$_ -ForegroundColor Red; [void](Read-Host 'Press Enter to close') }"

    # Base64 has no spaces, quotes or cmd metacharacters, so it passes gsudo and cmd unchanged
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($inner))

    Write-Host "Opening a TrustedInstaller window..." -ForegroundColor Yellow
    # -n: own console (the TI process owns its screen buffer). -w: wait for it.
    & $gsudoExe --ti -n -w cmd.exe /d /c powershell.exe -NoProfile -ExecutionPolicy Bypass -EncodedCommand $encoded
    if ($LASTEXITCODE -ne 0) { Stop-WithNote "gsudo --ti failed or the window did not finish (exit code $LASTEXITCODE)." }
    exit
}

# Stage 2: make sure this really is TrustedInstaller
$tiSid = "S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464"
if ([Security.Principal.WindowsIdentity]::GetCurrent().Groups.Value -notcontains $tiSid) {
    Stop-WithNote "Not running as TrustedInstaller."
}

# Everything about the real user is derived from the SID, never from $env: (that is the TI/SYSTEM profile)
$UserHive = "Registry::HKEY_USERS\$UserSid"
if ($UserSid -notmatch '^S-1-(5-21|12-1)-[\d-]+$' -or !(Test-Path -LiteralPath $UserHive)) {
    Stop-WithNote "Could not find the signed-in user's registry hive ($UserSid)."
}
$UserProfile = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$UserSid" -ErrorAction SilentlyContinue).ProfileImagePath
if (!$UserProfile) { Stop-WithNote "Could not find the signed-in user's profile folder." }
$UserLocalAppData = (Get-ItemProperty -LiteralPath "$UserHive\Volatile Environment" -ErrorAction SilentlyContinue).LOCALAPPDATA
if (!$UserLocalAppData) { $UserLocalAppData = Join-Path $UserProfile "AppData\Local" }
$UserTemp = Join-Path $UserLocalAppData "Temp"

# Delete a folder's contents without ever following junctions or symlinks
function Clear-FolderContents([string]$Path) {
    $root = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if (!$root -or ($root.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return }
    foreach ($item in Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue) {
        try {
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                $item.Delete()   # removes the link itself, not its target
            } elseif ($item.PSIsContainer) {
                Clear-FolderContents $item.FullName
                $item.Delete()   # non-recursive: only succeeds if now empty
            } else {
                Remove-Item -LiteralPath $item.FullName -Force -ErrorAction Stop
            }
        } catch {}
    }
}

function Show-Header {
    Clear-Host
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "   Windows Safe Debloater & Optimizer - by TheJSurfer     " -ForegroundColor White
    Write-Host "   Safe Mode: Edge, MS Store & Core Apps are Protected!   " -ForegroundColor Green
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host ""
}

function Create-RestorePoint {
    Write-Host "[*] Creating a System Restore Point for safety..." -ForegroundColor Yellow
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
        $warn = $null
        Checkpoint-Computer -Description "TheJSurfer_Optimizer_Backup" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop -WarningVariable warn | Out-Null
        if ($warn) {
            Write-Host "NOTE: No new Restore Point was created: $warn" -ForegroundColor Red
        } else {
            Write-Host "[+] Restore Point created successfully!" -ForegroundColor Green
        }
    } catch {
        Write-Host "NOTE: Restore Point FAILED - continuing without a backup!" -ForegroundColor Red
    }
    Start-Sleep -Seconds 1
}

function Remove-Bloatware {
    Write-Host "`n[*] Removing Safe-to-Delete Bloatware Apps..." -ForegroundColor Cyan

    # Protected: Edge, Microsoft Store, Calculator, Photos, Notepad, Snipping Tool, Defender
    $BloatApps = @(
        "Microsoft.BingNews",
        "Microsoft.BingWeather",
        "Microsoft.BingSports",
        "Microsoft.BingFinance",
        "Microsoft.GetHelp",
        "Microsoft.Getstarted",
        "Microsoft.Microsoft3DViewer",
        "Microsoft.MicrosoftOfficeHub",
        "Microsoft.MicrosoftSolitaireCollection",
        "Microsoft.MixedReality.Portal",
        "Microsoft.People",
        "Microsoft.WindowsFeedbackHub",
        "Microsoft.WindowsMaps",
        "Microsoft.YourPhone",
        "Microsoft.ZuneMusic",
        "Microsoft.ZuneVideo",
        "Clipchamp.Clipchamp",
        "Microsoft.549981C3F5F10" # Cortana
    )

    $Provisioned = Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
    foreach ($App in $BloatApps) {
        Write-Host " -> Checking $App..." -ForegroundColor Gray
        try {
            Get-AppxPackage -Name $App -AllUsers -ErrorAction Stop | Remove-AppxPackage -AllUsers -ErrorAction Stop | Out-Null
            $Provisioned | Where-Object DisplayName -EQ $App | Remove-AppxProvisionedPackage -Online -ErrorAction Stop | Out-Null
        } catch {
            Write-Host "    Could not remove $App : $($_.Exception.Message)" -ForegroundColor Red
        }
    }
    Write-Host "[+] Bloatware cleanup finished (Edge & MS Store untouched)" -ForegroundColor Green
}

function Disable-Telemetry {
    Write-Host "`n[*] Disabling Telemetry, Tracking & Ads..." -ForegroundColor Cyan

    foreach ($Service in @("DiagTrack", "dmwappushservice")) {
        Stop-Service -Name $Service -Force -ErrorAction SilentlyContinue
        Set-Service -Name $Service -StartupType Disabled -ErrorAction SilentlyContinue
    }

    foreach ($Reg in (Get-TweakList)) {
        if (!(Test-Path $Reg.Path)) { New-Item -Path $Reg.Path -Force | Out-Null }
        Set-ItemProperty -Path $Reg.Path -Name $Reg.Name -Value $Reg.Value -Type DWord -Force -ErrorAction SilentlyContinue
    }

    Write-Host "[+] Telemetry, Advertising ID & Start Menu Web Search disabled!" -ForegroundColor Green
}

function Get-TweakList {
    $cv = "$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion"
    @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name="AllowTelemetry"; Value=0}
    @{Path="$cv\AdvertisingInfo"; Name="Enabled"; Value=0}
    @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name="PublishUserActivities"; Value=0}
    @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name="UploadUserActivities"; Value=0}
    @{Path="$cv\Privacy"; Name="TailoredExperiencesWithDiagnosticDataEnabled"; Value=0}
    @{Path="$cv\ContentDeliveryManager"; Name="SubscribedContent-338388Enabled"; Value=0}
    @{Path="$cv\ContentDeliveryManager"; Name="SubscribedContent-338389Enabled"; Value=0}
    @{Path="$UserHive\SOFTWARE\Policies\Microsoft\Windows\Explorer"; Name="DisableSearchBoxSuggestions"; Value=1}
}

function Clean-SystemCache {
    Write-Host "`n[*] Cleaning Temp, Prefetch & System Cache..." -ForegroundColor Cyan

    $Folders = @(
        $UserTemp,
        "$env:windir\Temp",
        "$env:windir\Prefetch",
        "$UserLocalAppData\Microsoft\Windows\INetCache"
    )
    foreach ($Folder in $Folders) {
        Write-Host " -> Cleaning $Folder" -ForegroundColor Gray
        Clear-FolderContents $Folder
    }

    ipconfig /flushdns | Out-Null
    Write-Host "[+] Temp, Prefetch, Browser Cache & DNS flushed!" -ForegroundColor Green
}

function Restore-Defaults {
    Write-Host "`n[*] Restoring Default Windows Telemetry..." -ForegroundColor Yellow
    Set-Service -Name "DiagTrack" -StartupType Automatic -ErrorAction SilentlyContinue
    Start-Service -Name "DiagTrack" -ErrorAction SilentlyContinue
    Set-Service -Name "dmwappushservice" -StartupType Manual -ErrorAction SilentlyContinue
    foreach ($Reg in (Get-TweakList)) {
        Remove-ItemProperty -Path $Reg.Path -Name $Reg.Name -ErrorAction SilentlyContinue
    }
    Write-Host "[+] Default settings restored!" -ForegroundColor Green
}

# Main Interactive Loop
do {
    Show-Header
    Write-Host "Select an option:" -ForegroundColor Yellow
    Write-Host " [1] Run All (Restore Point + Debloat + Telemetry + Cache Clean) [Recommended]" -ForegroundColor Green
    Write-Host " [2] Remove Bloatware Only (Keeps Edge & MS Store)"
    Write-Host " [3] Disable Telemetry & Ads Only"
    Write-Host " [4] Clean Temp, Prefetch & Cache Only"
    Write-Host " [5] Create a System Restore Point Only"
    Write-Host " [6] Undo / Restore Default Telemetry"
    Write-Host " [0] Exit"
    Write-Host ""

    $Choice = Read-Host "Enter your choice (0-6)"

    switch ($Choice) {
        "1" { Create-RestorePoint; Remove-Bloatware; Disable-Telemetry; Clean-SystemCache; Pause }
        "2" { Create-RestorePoint; Remove-Bloatware; Pause }
        "3" { Create-RestorePoint; Disable-Telemetry; Pause }
        "4" { Clean-SystemCache; Pause }
        "5" { Create-RestorePoint; Pause }
        "6" { Restore-Defaults; Pause }
        "0" { Write-Host "Exiting... Have a fast PC!" -ForegroundColor Cyan; exit 0 }
        default { Write-Host "Invalid option! Please enter 0 to 6." -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
} while ($true)
