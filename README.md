<div align="center">
<img src="docs/icon.png" width="112" alt="">

# Swiss-Manager for Mac

Run the Windows chess tournament program Swiss-Manager on your Mac. Free, open source, unofficial.

**Made by Amisu Abdulsemiu Omotoyosi**

[**Download for Mac**](https://github.com/amisuabdul/swiss-manager-mac/releases/latest) · [What has been tested](TESTED.md) · [Report a problem](https://github.com/amisuabdul/swiss-manager-mac/issues/new/choose)

[![Checks](https://github.com/amisuabdul/swiss-manager-mac/actions/workflows/checks.yml/badge.svg)](https://github.com/amisuabdul/swiss-manager-mac/actions/workflows/checks.yml)
</div>

![The Setup window](docs/setup.png)

> **Unofficial.** This project is not affiliated with, endorsed by or supported by Swiss-Manager or its author, Heinz Herzog. It contains no Swiss-Manager files; Setup downloads them from swiss-manager.at. Please don't ask the author of Swiss-Manager for help with this Mac version.

## What you get

- **Setup does the work.** No Terminal and no Windows. It downloads everything, can carry on after a lost connection, and can update, repair and remove.
- **It behaves like a Mac app.** One icon in the Dock, Cmd+C, Cmd+V and Cmd+S, and tournament files that open with a double-click.
- **Printing works.** Print makes a PDF and shows it, ready for your printer, as a picture for a WhatsApp group, or for AirDrop and Mail.
- **Help on tournament day.** A pawn in the menu bar checks your Mac before round 1, opens earlier copies of a tournament and keeps a second copy on a USB stick or in iCloud Drive.

| After printing | Tournament check |
| --- | --- |
| ![Print window](docs/print.png) | ![Tournament check window](docs/check.png) |

## Before you rely on it

It has been tested by hand on **one Mac**: a MacBook Pro with an M1 Pro chip and macOS 27, with Swiss-Manager 15.0.0.17. macOS 15 and 26 on Apple chips are only checked automatically, without Swiss-Manager. **Intel Macs are not known to work yet.** Nobody has run a real tournament with it yet. [The full list is here.](TESTED.md)

Try your whole tournament day first, and keep a Windows PC or another fallback nearby for your first event.

## Install

You need macOS 12 or newer, an internet connection and about 3 GB of free space.

1. [Download **Swiss-Manager-Mac-Installer.dmg**](https://github.com/amisuabdul/swiss-manager-mac/releases/latest), open it and double-click **Swiss-Manager Setup**.
2. macOS stops it the first time, because this free project has no paid Apple certificate. Click **Done**, open **System Settings > Privacy & Security**, scroll down, click **Open Anyway** and enter your password.
3. Click **Start setup**. On an Apple chip, Setup may first ask you to accept Apple's licence for Rosetta 2.

When Setup says that Swiss-Manager is ready, open it from Applications or Spotlight.

**Slow internet?** Put `wine-stable-11.0_1-macos-x64.tar.xz` from [here](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1) in the same folder as the downloaded .dmg, for example on a USB stick. Setup checks it and skips that download.

### Check your download

The .dmg is built by GitHub from the code on this page, not on somebody's computer. With [GitHub's command line tool](https://cli.github.com) you can prove it:

    gh attestation verify Swiss-Manager-Mac-Installer.dmg -R amisuabdul/swiss-manager-mac

`SHA256SUMS.txt` on the download page has the checksums.

## Demo or licence key

Swiss-Manager starts as a demo with at most 4 rounds. You order a key from its author at [swiss-manager.at](https://swiss-manager.at/order.aspx?lan=1); this project has nothing to do with sales. To enter it, while online:

1. Open **Other > Install...**
2. Click **Display conditions for use**, then **Accept conditions for use**.
3. Type your installation code and click **OK**.

Keep the code. Setup keeps your activation when it repairs or updates, and undoes everything if the activation would be lost.

## Where your tournaments are

In the **Swiss-Manager** folder in your home folder. In Swiss-Manager's own file window that folder is called **Documents**, and the rest of your Mac is drive **Z:**. The pawn's **Settings** can keep a second copy somewhere else.

## If something goes wrong

**Click the pawn in the menu bar, then Report a problem.** It makes a file with the log and the version numbers and opens the form. Your account name and your tournaments are not in it, and nothing is sent until you send it. Or use the [report form](https://github.com/amisuabdul/swiss-manager-mac/issues/new/choose) directly.

**Try this first:** open **Swiss-Manager Setup** from Applications and click **Repair**. Your tournaments and your licence stay.

<details><summary>More answers</summary>

- **The FIDE pairing engine:** choose **FIDE (Gacrux engine)**. It is built in. JaVaFo was switched off by Swiss-Manager itself in build 15.0.0.17 (see its [change list](https://swiss-manager.at/downloadhist.aspx?lan=1)).
- **chess-results.com upload:** upload a test tournament first. If it fails, check your internet connection and your rights on chess-results.com, and report the exact message.
- **Setup says that the version is newer than the tested one:** it will probably work, but don't try it right before a tournament. You can go back with the pawn's **Settings > Go back a version**.
- **Text too small:** the pawn's **Settings** have three sizes.
- **Future macOS:** on Apple chips this needs Rosetta 2. Apple has said that general Rosetta support ends after macOS 27, so wait and check here before you install macOS 28.
- **Log file:** `~/Library/Logs/SwissManagerMac.log`

</details>

## Remove it

Open **Swiss-Manager Setup** and click **Remove**. You choose whether your licence activation is kept. Your tournaments always stay.

## Privacy

This project collects nothing. Setup downloads from GitHub and swiss-manager.at. The tournament check asks GitHub for the newest version numbers and tests whether chess-results.com answers.

## How it works

Swiss-Manager runs in [Wine](https://www.winehq.org), using the [Gcenx build](https://github.com/Gcenx/macOS_Wine_builds) checked by SHA-256, with [one repaired file](wine-patch/README.md) for Apple chips. The Windows side stays in one folder in your Library and changes nothing else on your Mac. To build or improve it, see [CONTRIBUTING.md](CONTRIBUTING.md).

## Licence

Copyright 2026 **Amisu Abdulsemiu Omotoyosi**. [MIT licence](LICENSE): use it, change it and share it, but keep this name and the licence with it.

`wine-patch` is part of Wine (GNU LGPL 2.1 or later), and the PDF converter is [Ghostscript](pdf-printing/README.md) (GNU AGPL 3 or later). Their source code is in **Swiss-Manager-Mac-Sources.tar** next to every download. Swiss-Manager belongs to its author and has its own licence.
