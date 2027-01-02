Swiss-Manager for Mac, version 1.0.2. Made by **Amisu Abdulsemiu Omotoyosi**. Free. Heinz Herzog, the author of Swiss-Manager, has agreed to it.

**Download `Swiss-Manager-Mac-Installer.dmg`**, open it and double-click **Swiss-Manager Setup**. macOS stops it the first time because this project has no paid Apple certificate; the window shows the three clicks that allow it.

**New in 1.0.2**

- A new tournament check. Your pawn moves up the board with each thing that is ready, and becomes a queen. It now also shows your latest tournament, your printer, and charger and space.
- "In the hall": a second list to tick before you leave, from the practice tournament to the charger.
- "Each round": a third list with the seven steps of a round, and a button for the next round.
- Arbiter tools, in the pawn menu: pairings for the hall by board and by name, a round clock, a sign with a code for phones, and checks. Save the players and the results in Swiss-Manager with File > XML-Export, and they appear by themselves.
- Results from the hall, in the Arbiter tools: helpers scan a code and tap the results on their phones, in the hall's own Wi-Fi and without internet. You accept each phone. Two different results for one board are shown to you. Then bring all results into Swiss-Manager with one import, or print the list and type them in. A list from another app works too.
- Practice, in the Arbiter tools: an invented tournament with 20 players and ten tasks, from a late player to a wrong result, each with what you should see. It works in the free demo, and you can print the tasks for a workshop.
- Check the rating file, in the Arbiter tools under Checks: it shows missing FIDE IDs, birthdays, results, dates and the arbiter before your rating officer finds them. The file stays on your Mac, and the check never changes it.
- After you have paired a round, made a list and quit Swiss-Manager, the app asks once: "Did Swiss-Manager work on this Mac?" An answer opens a page in your browser, and nothing is sent until you press Send there. "It works on my Mac" is also in the pawn menu.
- A new big screen for the hall: the pairings in large letters next to a clock that counts down to the round, with the default time if you want it. You can try it without a projector.
- A bigger window after printing: a large preview you can click to enlarge, the name of your printer, and "Copy all pages" to paste every page into a WhatsApp group as pictures.
- "Print a test page", to try the printer in the hall. Lists now print on the paper your Mac uses, A4 or US Letter.
- Lists with a name in Cyrillic or Greek are saved as "List" with the date, not with an empty name.
- "Leave a tip" in the last window of Setup and in the pawn menu. It opens a page where you choose your currency. Tips are optional and change nothing in the app.
- The code is now under the GNU AGPL instead of the MIT licence. For arbiters nothing changes: it stays free, also at paid tournaments.

**New in 1.0.1**

- When you come back from another desktop or a full-screen app, Swiss-Manager is in front again. Before, macOS put Finder or another app there.
- If swiss-manager.at can't be reached during a new installation, Setup uses the copy of Swiss-Manager that now comes with it. Its author, Heinz Herzog, has agreed to this.
- Help and "Report a problem" open the new website, https://swiss-manager-mac.vercel.app

**Have an older version?** Save your tournament and quit Swiss-Manager, open the new Setup and click **Repair**. Your tournaments and your licence stay.

**What it does**

- Installs Swiss-Manager on a Mac without Terminal or Windows, and updates, repairs and removes it
- Carries on after a lost connection, and puts everything back if something fails
- Keeps your licence activation during repairs and updates
- Prints to PDF, with a window to print, copy as a picture or share
- A pawn in the menu bar: tournament check, earlier copies, a second copy on a USB stick or iCloud Drive, bigger text, language, going back a version, and reporting a problem

**Tested by hand** on a MacBook Pro with an M1 Pro chip and macOS 27, with Swiss-Manager 15.0.0.17.

**Where this file comes from:** it was built on the maintainer's Mac from the code of this version, because GitHub had no free Mac that day. Versions 1.0.0 and 1.0.1 were built by GitHub. The checksums are in `SHA256SUMS.txt`.

**Not known to work yet:** Macs with an Intel chip. Wine did not start on GitHub's Intel test machines, which have a macOS protection switched off that normal Macs have on. If you have an Intel Mac, please tell us how it goes.

**Not tested yet:** Swiss-Manager on other macOS versions, a real tournament with the full version, players from an Excel file, printing on paper, a real projector, and results from real phones in the Wi-Fi of a hall. Try your whole tournament day before you rely on it, and keep a fallback nearby. [Full list](https://github.com/amisuabdul/swiss-manager-mac/blob/main/TESTED.md)

**Something wrong, or does it work on your Mac?** [Tell us here](https://swiss-manager-mac.vercel.app/report), no account needed.

`Swiss-Manager-Mac-Sources.tar` is the source code of Ghostscript and the Wine file, as their licences ask. You don't need it to install.
