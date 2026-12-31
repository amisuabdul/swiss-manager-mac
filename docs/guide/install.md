# Install

You need macOS 12 or newer, an internet connection and about 3 GB of free space. Check [which Macs work](/help/tested) first, above all if yours has an Intel chip.

## 1. Download

[Download Swiss-Manager-Mac-Installer.dmg](https://github.com/amisuabdul/swiss-manager-mac/releases/latest/download/Swiss-Manager-Mac-Installer.dmg), open it and double-click **Swiss-Manager Setup**.

## 2. Allow it once

macOS stops Setup the first time, because this free project has no paid Apple certificate.

1. Click **Done** on the warning.
2. Open **System Settings**, then **Privacy & Security**.
3. Scroll down, click **Open Anyway** and enter your password.

![The three steps, as shown in the disk image window](/open-anyway.png)

::: tip
Only do this for a file that you downloaded from this project. You can also [check your download](/reference/verify).
:::

## 3. Start setup

Click **Start setup**. You can keep using your Mac while the pawn moves up the board.

| Square | What happens |
| --- | --- |
| e3 | Rosetta, a free part of macOS that Apple chips need. If it is missing, Setup asks you to accept Apple's licence. |
| e4 | Downloads Wine, about 185 MB |
| e5 | Prepares the Windows settings and printing |
| e6 | Downloads Swiss-Manager from its author's website |
| e7 | Installs it |
| e8 | Ready |

Then open **Swiss-Manager** from Applications or Spotlight.

## Slow or no internet

Setup carries on where a broken download stopped. For several Macs, or a club with slow internet, download the Wine file once:

1. Get `wine-stable-11.0_1-macos-x64.tar.xz` from [this page](https://github.com/Gcenx/macOS_Wine_builds/releases/tag/11.0_1).
2. Put it in the same folder as the .dmg, for example on a USB stick.
3. Open the .dmg from there. Setup finds the file, checks it and skips that download.

Swiss-Manager itself, about 16 MB, still comes from the internet.
