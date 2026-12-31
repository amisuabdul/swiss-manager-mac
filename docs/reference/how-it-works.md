# How it works

| Part | What it does |
| --- | --- |
| **Setup** (`Setup.swift`, `install.sh`) | The window shows what the script reports, and the script does the work |
| **Wine 11.0** | Translates what a Windows program asks for into macOS. It isn't a virtual machine and contains no Windows. |
| **The Windows side** | One folder with drive C:, the settings and the activation |
| **Swiss-Manager.app** (`Starter.swift`) | Starts Swiss-Manager in Wine and adds the pawn menu |
| **print-to-pdf** | Turns printed lists into PDF files with Ghostscript |

## The repaired Wine file

Swiss-Manager is a 32-bit program. On Apple chips, Rosetta sometimes misses the switch from 32-bit to 64-bit code, and the program closes without a message seconds after opening. Setup replaces one small Wine file, `wow64cpu.dll`, in its own copy of Wine to avoid that. The change comes from CodeWeavers and the Wine community. [Details and source](https://github.com/amisuabdul/swiss-manager-mac/tree/main/wine-patch).

## The printer

Swiss-Manager quits at start when Windows has no printer, so Setup adds one inside Wine. Your Mac's printer settings aren't touched. Wine prints PostScript, which current macOS can't open, so `print-to-pdf` converts each list.

## One icon in the Dock

macOS would show Wine as a separate program. The app tells Wine to register its window under the name and icon of Swiss-Manager.app.

## Undo

Before Setup changes anything it copies the Windows side, which takes almost no space on a Mac disk. If a step fails, or the activation would be lost, the copy goes back.
