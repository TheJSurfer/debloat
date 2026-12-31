# Windows Safe Debloater, Telemetry Remover & Cleaner

[![Windows Safe Debloater](https://i.postimg.cc/QBCxwsh7/Messenger-creation-9620F874-A54A-46A1-9F46-A395003950FF.jpg)](https://postimg.cc/QBCxwsh7)

🌐 **Website:** https://thejsurfer.github.io/debloat/

Remove Windows bloatware safely, disable telemetry & ads, and clean temp/cache — **Edge, Microsoft Store & core apps are protected!**

By **Nahiyan Islam Joy (TheJSurfer)** · License: GNU GPL v3.0

## Quick Start (PowerShell)

Open **PowerShell** and run this one command:

```powershell
irm https://raw.githubusercontent.com/TheJSurfer/debloat/main/install.ps1 | iex
```

This downloads `debloat.ps1` to `%LOCALAPPDATA%\debloat` and starts it right away. First it installs **gsudo** (`gerardog.gsudo`) from winget and relaunches itself as TrustedInstaller (`gsudo --ti`); it then opens its own TrustedInstaller window with the menu. If gsudo or TrustedInstaller fails, it shows a short red note and exits - it never runs in a weaker mode. Run the command again any time to get the latest version.

## How to Use

Pick an option from the menu:

| Option | What it does |
|---|---|
| `[1]` Run All | Restore Point + Debloat + Telemetry + Cache Clean **[Recommended]** |
| `[2]` Remove Bloatware Only | Removes safe-to-delete apps (keeps Edge & MS Store) |
| `[3]` Disable Telemetry & Ads Only | Stops tracking services, Advertising ID, Start Menu web search |
| `[4]` Clean Temp, Prefetch & Cache Only | Cleans temp folders and flushes DNS |
| `[5]` Create a System Restore Point Only | Safety backup before changes |
| `[6]` Undo / Restore Default Telemetry | Turns default telemetry back on |
| `[0]` Exit | Close the tool |

## What gets removed?

Only safe-to-delete bloatware, for example: Bing News/Weather/Sports/Finance, Get Help, Get Started, 3D Viewer, Office Hub, Solitaire Collection, Mixed Reality Portal, People, Feedback Hub, Maps, Your Phone, Zune Music/Video, Clipchamp and Cortana.

**Protected (never touched):** Microsoft Edge, Microsoft Store, Calculator, Photos, Notepad, Snipping Tool, Windows Defender.

## ⚠️ Warning

- Removed apps are uninstalled for all users. Most can be reinstalled later from the Microsoft Store, but check the list above first.
- The tool creates a System Restore Point before debloating/telemetry changes (options 1–3).
- Use at your own risk — the developer is not responsible for any misuse or data loss.

## Requirements

- Windows 10 / 11
- PowerShell (already included in Windows)
- Administrator approval for the UAC prompt (gsudo is installed from winget on first run)

## Repository

https://github.com/TheJSurfer/debloat
