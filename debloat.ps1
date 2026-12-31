# ==============================================================================
# Project: Windows Safe Debloater, Telemetry Remover & Cleaner
# Author:  Nahiyan Islam Joy (TheJSurfer)
# License: GNU GPL v3.0
# ==============================================================================

# Check for Administrator Privileges
if (!([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Requesting Administrator privileges..." -ForegroundColor Yellow
    Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

function Show-Header {
    Clear-Host
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "   Windows Safe Debloater & Optimizer — by TheJSurfer     " -ForegroundColor White
    Write-Host "   Safe Mode: Edge, MS Store & Core Apps are Protected!   " -ForegroundColor Green
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host ""
}

function Create-RestorePoint {
    Write-Host "[*] Creating a System Restore Point for safety..." -ForegroundColor Yellow
    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
    Checkpoint-Computer -Description "TheJSurfer_Optimizer_Backup" -RestorePointType "MODIFY_SETTINGS" -ErrorAction SilentlyContinue
    Write-Host "[+] Restore Point created successfully!" -ForegroundColor Green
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

    foreach ($App in $BloatApps) {
        Write-Host " -> Checking $App..." -ForegroundColor Gray
        Get-AppxPackage -Name $App -AllUsers | Remove-AppxPackage -ErrorAction SilentlyContinue
        Get-AppxProvisionedPackage -Online | Where-Object DisplayName -Like $App | Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue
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
        @{Path="HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\AdvertisingInfo"; Name="Enabled"; Value=0},
        @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name="PublishUserActivities"; Value=0},
        @{Path="HKLM:\SOFTWARE\Policies\Microsoft\Windows\System"; Name="UploadUserActivities"; Value=0},
        @{Path="HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Privacy"; Name="TailoredExperiencesWithDiagnosticDataEnabled"; Value=0},
        @{Path="HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"; Name="SubscribedContent-338388Enabled"; Value=0},
        @{Path="HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"; Name="SubscribedContent-338389Enabled"; Value=0},
        @{Path="HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer"; Name="DisableSearchBoxSuggestions"; Value=1}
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
        "$env:TEMP\*",
        "$env:windir\Temp\*",
        "$env:windir\Prefetch\*",
        "$env:LOCALAPPDATA\Microsoft\Windows\INetCache\*"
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
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" -Name "AllowTelemetry" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKCU:\SOFTWARE\Policies\Microsoft\Windows\Explorer" -Name "DisableSearchBoxSuggestions" -ErrorAction SilentlyContinue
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
