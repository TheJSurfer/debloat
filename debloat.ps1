# ==============================================================================
# Project: Windows Safe Debloater, Telemetry Remover & Cleaner
# Author:  Nahiyan Islam Joy (TheJSurfer)
# License: GNU GPL v3.0
# ==============================================================================

param([switch]$TrustedInstaller, [string]$UserSid = "", [string]$UserProfile = "", [string]$UserTemp = "", [string]$UserLocalAppData = "")
if (!$UserSid) { $UserSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value }
if (!$UserProfile) { $UserProfile = $env:USERPROFILE }
if (!$UserTemp) { $UserTemp = $env:TEMP }
if (!$UserLocalAppData) { $UserLocalAppData = $env:LOCALAPPDATA }
$UserHive = "Registry::HKEY_USERS\$UserSid"
$ProgressPreference = 'SilentlyContinue'
$PassArgs = "-TrustedInstaller -UserSid '$UserSid' -UserProfile '$UserProfile' -UserTemp '$UserTemp' -UserLocalAppData '$UserLocalAppData'"

function Get-GsudoExe {
    # Find the real gsudo.exe (Get-Command gsudo can return the gsudoModule, whose Source is not a path)
    $candidates = @(
        "$env:ProgramFiles\gsudo\gsudo.exe",
        "${env:ProgramFiles(x86)}\gsudo\gsudo.exe",
        "C:\ProgramData\chocolatey\bin\gsudo.exe",
        "$env:USERPROFILE\scoop\shims\gsudo.exe"
    )
    foreach ($c in $candidates) { if (Test-Path $c) { return $c } }
    $cmd = Get-Command gsudo.exe -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Path -and (Test-Path $cmd.Path)) { return $cmd.Path }
    $found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Recurse -Filter gsudo.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { return $found.FullName }
    return $null
}

# First: install gsudo (gerardog.gsudo) from winget, then relaunch as TrustedInstaller (gsudo --ti)
if (!$TrustedInstaller) {
    $gsudoExe = Get-GsudoExe
    if (!$gsudoExe) {
        Write-Host "Installing gsudo from winget..." -ForegroundColor Yellow
        try {
            winget install --id gerardog.gsudo -e --source winget --accept-source-agreements --accept-package-agreements --disable-interactivity
            $env:Path = [Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [Environment]::GetEnvironmentVariable("Path","User")
        } catch {}
        $gsudoExe = Get-GsudoExe
    }
    if ($gsudoExe) {
        Write-Host "Relaunching as TrustedInstaller (gsudo --ti cmd)..." -ForegroundColor Yellow
        $bat = Join-Path $env:TEMP "debloat-ti.bat"
        $batContent = "@echo off`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -TrustedInstaller -UserSid `"$UserSid`" -UserProfile `"$UserProfile`" -UserTemp `"$UserTemp`" -UserLocalAppData `"$UserLocalAppData`"`r`npause`r`n"
        Set-Content -Path $bat -Value $batContent -Encoding ASCII
        & $gsudoExe --ti cmd.exe /k "$bat"
        if ($LASTEXITCODE -eq 999) {
            Write-Host "NOTE: gsudo --ti failed. This tool must run as TrustedInstaller - exiting." -ForegroundColor Red
            Pause; exit
        } else { exit }
    } else {
        Write-Host "NOTE: gsudo install failed. This tool must run as TrustedInstaller (gsudo --ti) - exiting." -ForegroundColor Red
        Pause; exit
    }
}

# Check for Administrator Privileges (fallback if gsudo failed)
if (!([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Requesting Administrator privileges..." -ForegroundColor Yellow
    Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -Command `"& '$PSCommandPath' $PassArgs`"" -Verb RunAs
    exit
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
        Checkpoint-Computer -Description "TheJSurfer_Optimizer_Backup" -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop | Out-Null
        Write-Host "[+] Restore Point created successfully!" -ForegroundColor Green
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
        Get-AppxPackage -Name $App -AllUsers -ErrorAction SilentlyContinue | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Out-Null
        $Provisioned | Where-Object DisplayName -EQ $App | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
    }
    Write-Host "[+] Bloatware cleanup completed! (Edge & MS Store untouched)" -ForegroundColor Green
}

function Disable-Telemetry {
    Write-Host "`n[*] Disabling Telemetry, Tracking & Ads..." -ForegroundColor Cyan

    # Disable Telemetry Services
    $Services = @("DiagTrack", "dmwappushservice")
    foreach ($Service in $Services) {
        Stop-Service -Name $Service -Force -ErrorAction SilentlyContinue
        Set-Service -Name $Service -StartupType Disabled -ErrorAction SilentlyContinue
    }

    # Registry Tweaks for Privacy & Telemetry
    $RegPaths = @(
        @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name="AllowTelemetry"; Value=0},
        @{Path="$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo"; Name="Enabled"; Value=0},
        @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name="PublishUserActivities"; Value=0},
        @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name="UploadUserActivities"; Value=0},
        @{Path="$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy"; Name="TailoredExperiencesWithDiagnosticDataEnabled"; Value=0},
        @{Path="$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"; Name="SubscribedContent-338388Enabled"; Value=0},
        @{Path="$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"; Name="SubscribedContent-338389Enabled"; Value=0},
        @{Path="$UserHive\SOFTWARE\Policies\Microsoft\Windows\Explorer"; Name="DisableSearchBoxSuggestions"; Value=1}
    )

    foreach ($Reg in $RegPaths) {
        if (!(Test-Path $Reg.Path)) { New-Item -Path $Reg.Path -Force | Out-Null }
        Set-ItemProperty -Path $Reg.Path -Name $Reg.Name -Value $Reg.Value -Type DWord -Force -ErrorAction SilentlyContinue
    }

    Write-Host "[+] Telemetry, Advertising ID & Start Menu Web Search disabled!" -ForegroundColor Green
}

function Clean-SystemCache {
    Write-Host "`n[*] Cleaning Temp, Prefetch & System Cache..." -ForegroundColor Cyan

    $Folders = @(
        "$UserTemp\*",
        "$env:windir\Temp\*",
        "$env:windir\Prefetch\*",
        "$UserLocalAppData\Microsoft\Windows\INetCache\*"
    )

    foreach ($Folder in $Folders) {
        Write-Host " -> Cleaning $Folder" -ForegroundColor Gray
        Remove-Item -Path $Folder -Recurse -Force -ErrorAction SilentlyContinue
    }

    # Flush DNS Cache
    ipconfig /flushdns | Out-Null
    Write-Host "[+] Temp, Prefetch, Browser Cache & DNS flushed!" -ForegroundColor Green
}

function Restore-Defaults {
    Write-Host "`n[*] Restoring Default Windows Telemetry..." -ForegroundColor Yellow
    Set-Service -Name "DiagTrack" -StartupType Automatic -ErrorAction SilentlyContinue
    Start-Service -Name "DiagTrack" -ErrorAction SilentlyContinue
    Set-Service -Name "dmwappushservice" -StartupType Manual -ErrorAction SilentlyContinue
    $UndoRegs = @(
        @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection"; Name="AllowTelemetry"},
        @{Path="$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo"; Name="Enabled"},
        @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name="PublishUserActivities"},
        @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name="UploadUserActivities"},
        @{Path="$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy"; Name="TailoredExperiencesWithDiagnosticDataEnabled"},
        @{Path="$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"; Name="SubscribedContent-338388Enabled"},
        @{Path="$UserHive\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"; Name="SubscribedContent-338389Enabled"},
        @{Path="$UserHive\SOFTWARE\Policies\Microsoft\Windows\Explorer"; Name="DisableSearchBoxSuggestions"}
    )
    foreach ($Reg in $UndoRegs) {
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
        "0" { Write-Host "Exiting... Have a fast PC!" -ForegroundColor Cyan; exit }
        default { Write-Host "Invalid option! Please enter 0 to 6." -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
} while ($true)
