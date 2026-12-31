# Windows Safe Debloater installer — by Nahiyan Islam Joy (TheJSurfer)
# Usage: irm https://raw.githubusercontent.com/TheJSurfer/debloat/main/install.ps1 | iex

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$dir = Join-Path $env:LOCALAPPDATA "debloat"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$file = Join-Path $dir "debloat.ps1"

Write-Host "Downloading Windows Safe Debloater..." -ForegroundColor Cyan
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/TheJSurfer/debloat/main/debloat.ps1" -OutFile $file -UseBasicParsing

Write-Host "Starting... (Administrator approval will be requested)" -ForegroundColor Green
powershell.exe -NoProfile -ExecutionPolicy Bypass -File $file
