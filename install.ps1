# Windows Safe Debloater installer - by Nahiyan Islam Joy (TheJSurfer)
# Usage: irm https://raw.githubusercontent.com/TheJSurfer/debloat/main/install.ps1 | iex

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$dir = Join-Path $env:LOCALAPPDATA "debloat"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$file = Join-Path $dir "debloat.ps1"

Write-Host "Downloading Windows Safe Debloater v1.1 - 2026-12-31..." -ForegroundColor Cyan
try {
    Invoke-WebRequest -Uri "https://raw.githubusercontent.com/TheJSurfer/debloat/main/debloat.ps1?v=$(Get-Random)" -OutFile $file -UseBasicParsing -ErrorAction Stop
} catch {
    Write-Host "NOTE: Download failed - check your internet connection and try again." -ForegroundColor Red
    Read-Host "Press Enter to exit" | Out-Null; exit
}

$downloaded = Get-Content -Path $file -Raw -ErrorAction SilentlyContinue
if (!$downloaded -or $downloaded -notmatch 'TrustedInstaller') {
    Write-Host "NOTE: Downloaded file looks incomplete (old cache?). Wait 1 minute and run the command again." -ForegroundColor Red
    Read-Host "Press Enter to exit" | Out-Null; exit
}

Write-Host "Starting via cmd (gsudo --ti will be forced)..." -ForegroundColor Green
& cmd.exe /k powershell.exe -NoProfile -ExecutionPolicy Bypass -File $file
