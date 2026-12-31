# Windows Safe Debloater installer - by Nahiyan Islam Joy (TheJSurfer)
# Usage: irm https://raw.githubusercontent.com/TheJSurfer/debloat/main/install.ps1 | iex

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$dir = Join-Path $env:LOCALAPPDATA "debloat"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$file = Join-Path $dir "debloat.ps1"

Write-Host "Downloading Windows Safe Debloater..." -ForegroundColor Cyan
try {
    Invoke-WebRequest -Uri "https://raw.githubusercontent.com/TheJSurfer/debloat/main/debloat.ps1?v=$(Get-Random)" -OutFile $file -UseBasicParsing -ErrorAction Stop
} catch {
    Write-Host "NOTE: Download failed - check your internet connection and try again." -ForegroundColor Red
    Pause; exit
}

Write-Host "Starting... (Administrator approval will be requested)" -ForegroundColor Green
$bat = Join-Path $env:TEMP "debloat-run.bat"
Set-Content -Path $bat -Value "@echo off`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$file`"`r`npause`r`n" -Encoding ASCII
cmd.exe /k "$bat"
