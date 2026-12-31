# Swiss-Manager for Mac (unofficial)

Run the Windows version of Swiss-Manager on a Mac.

> **Test version.** Please try it and report problems, but do not rely on it for a real tournament.
>
> **Tested on:** one Mac with an Apple chip (M1 Pro) and macOS 27, with Swiss-Manager 15.0.0.17. The downloaded installer was clicked through by hand, and a licence key was activated and stayed active after a restart. A 4-round test tournament was run in demo mode. The longest run was 55 minutes, without a crash.
>
> **Not tested yet:** Intel Macs, other macOS versions, tournaments with the full version, updating or repairing with a licence key, uploading to chess-results.com and printing straight to a printer.

> **Disclaimer:** this is an unofficial community project. It is not affiliated with, endorsed by or supported by Swiss-Manager or its author, Heinz Herzog. It contains no Swiss-Manager files; they are downloaded from swiss-manager.at during setup. Please do not ask the Swiss-Manager author for help with this wrapper.

## Install (no Terminal needed)

You need an administrator account on the Mac, an internet connection and a few GB of free space.

1. Download **Swiss-Manager-Mac-Installer.dmg** from this project's [Releases page](https://github.com/amisuabdul/swiss-manager-mac/releases) and double-click it.
2. Double-click **Install Swiss-Manager.pkg** and follow the steps.
3. Click **Start** in the Setup window. A progress bar shows the downloads.
4. On an Apple Silicon Mac without Rosetta 2, Setup shows a link to Apple's licence. It installs Rosetta 2 only if you click **Agree**.
5. When the Swiss-Manager installer opens, click through it and keep the suggested folder.

When you see "Swiss-Manager is ready", open **Swiss-Manager** from Applications or Spotlight.

### If macOS blocks the installer

The installer is not signed with a paid Apple certificate, so macOS warns you. Only continue if you downloaded it from this project.

1. Double-click the installer, then click **Done** on the warning.
2. Open **System Settings > Privacy & Security** and scroll to **Security**.
3. Click **Open Anyway**, then confirm with your password.

## Demo mode or licence key

- **Demo:** Swiss-Manager starts as a demo until you enter a key. The official guide says the demo allows **at most 4 rounds**, and some functions are switched off.
- **Licence:** order it at [swiss-manager.at](https://swiss-manager.at/order.aspx?lan=1). The author emails you an installation code after payment. There are two versions: **Light** (Swiss tournaments up to 60 participants and 11 rounds) and **Full**.

To enter your key, while connected to the internet:

1. In Swiss-Manager, open **Other > Install...**
2. Click **Display conditions for use**, then **Accept conditions for use**.
3. Type your **Installation code** and click **OK**. (The code `DEMO` returns to the demo.)

Keep the code safe: you may need it again after reinstalling. The activation is stored in the `SwissManagerMac` folder in `~/Library/Application Support`, so do not delete that folder.

## Where to save tournaments

Swiss-Manager saves in the **Swiss-Manager** folder in your home folder. Back that folder up. In the Windows file window it is called **Documents**, and the rest of your Mac's files are on drive **Z:**.

If an earlier version of this setup kept your tournaments in the Mac's **Documents** folder, Setup copies them to the new place. The originals stay where they are, but Swiss-Manager no longer uses them.

## Troubleshooting

**Test all of this before a real event.** Keep a Windows PC or a manual fallback for your first tournament.

**"No printer" message, then Swiss-Manager closes.** Swiss-Manager needs at least one Windows printer to start. Setup adds one called **Print to file**, so this should not happen. If it does, run setup again.

**Swiss-Manager opens, then closes without a message.** On Apple Silicon Macs this was caused by a Rosetta 2 bug. Setup now fixes it in its own copy of Wine. If it still happens, run the newest setup again, then report it with the log file below.

**Printing and PDF.**

- **Print** in Swiss-Manager uses the printer called **Print to file**. It makes a PDF, saves it in the **Swiss-Manager/Printed** folder in your home folder, and opens it in Preview.
- **On paper:** press **Cmd+P** in Preview and choose your printer.
- **Which Macs:** this needs an Apple chip and macOS 27. On other Macs, Setup says that PDF printing is not available. Export the list to Excel instead, open it on the Mac and print from there.
- **Printing straight to a Mac printer** from Swiss-Manager has not been tested.

**Pairing check.** Create a test tournament with 8 players and pair round 1.

- Use **FIDE (Gacrux engine)**. It is built in.
- JaVaFo is not supported here. Swiss-Manager's own [change list](https://swiss-manager.at/downloadhist.aspx?lan=1) says it was switched off in build 15.0.0.17 (14 December 2026). Setup therefore no longer installs Java.
- **If the engine fails:** choose its **chess-results.com** option, which pairs online.

**The language window opens at every start.** Swiss-Manager only remembers a language that you pick from the list. Open the list, click your language even if it is already shown, then click **OK**.

**Excel files end in `.xls..xls`.** This is a small fault in Wine's save window. The files still open normally, and you can rename them in Finder.

**chess-results.com upload.** Check your internet connection, any VPN or firewall, and your upload rights on chess-results. Upload a test tournament first. If it still fails, note the exact error message.

**Updating Swiss-Manager.** Quit Swiss-Manager, open **Swiss-Manager Setup** from Applications and click **Update**. Your tournaments are kept. If the download fails, Setup lets you choose a file that you downloaded yourself.

**"This is not the version that this project was tested with."** Swiss-Manager was probably updated since this project was last tested (with version 15.0.0.17). Click **Cancel** to change nothing, or **Install Anyway** to try it. Do not try it shortly before a tournament.

**"Swiss-Manager is open" during setup.** Save your tournament and quit Swiss-Manager, then run setup again.

**Run setup again.** Open **Swiss-Manager Setup** from Applications and click **Repair**. Finished steps are skipped and your tournaments are kept.

**Log file:** `~/Library/Logs/SwissManagerMac.log`. Attach it when reporting a problem. Your user name is replaced by `~` when Swiss-Manager or Setup closes.

**Nothing seems to happen after a click.** The Dock icon appears together with the window, usually after about 5 seconds. The first start after an installation or update can take longer.

**Future macOS.** Wine here needs Rosetta 2 on Apple Silicon. Apple has said general Rosetta support ends after macOS 27, so test before upgrading to macOS 28.

## Uninstall

1. Move your tournaments out of drive C: if you saved any there. Those in the **Swiss-Manager** folder are safe.
2. In Applications, drag **Swiss-Manager** and **Swiss-Manager Setup** to the Bin.
3. To delete Wine, your settings and everything on drive C: as well, choose **Go > Go to Folder...** in Finder, enter `~/Library/Application Support`, and drag the **SwissManagerMac** folder to the Bin.

## For developers

    ./install.sh                  # install from source
    ./install.sh --update         # download Swiss-Manager again and update it
    ./pdf-printing/build.sh       # build the PDF converter; run this before the other two
    ./build-release.sh            # build the .dmg (on macOS)
    ./sources/get-sources.sh      # collect the source code to publish with it
    ./uninstall.sh                # remove; asks before deleting data

Wine is the [Gcenx macOS build](https://github.com/Gcenx/macOS_Wine_builds), pinned by version and SHA-256, with one patched file for Apple Silicon (see [wine-patch](wine-patch/README.md)). It is downloaded directly because Homebrew disabled its Wine casks on 1 September 2026. The app icon is read from the installed Swiss-Manager; no Swiss-Manager file is included here.

## Licence

MIT, for the wrapper scripts only. The `wine-patch` folder is part of Wine and uses the GNU LGPL 2.1 or later. The PDF converter is Ghostscript, which uses the GNU AGPL 3 or later (see [pdf-printing](pdf-printing/README.md)). The source code of both is in **Swiss-Manager-Mac-Sources.tar**, next to the installer on the Releases page. Swiss-Manager and Wine keep their own licences.
