# What has been tested

"Not tested" means that nobody has told us yet. It may well work. [Tell us how it went on your Mac](https://github.com/amisuabdul/swiss-manager-mac/issues/new/choose).

## Macs

| Mac | macOS | Swiss-Manager | Result |
| --- | --- | --- | --- |
| MacBook Pro, M1 Pro | 27 | 15.0.0.17 | Works. We tested it ourselves |
| M5 | 27 | Not given | Works. An arbiter in the UK told us |
| Other Macs with an Apple chip | | | Not tested by a person |
| Macs with an Intel chip | | | **Not known to work.** Not tested by a person, see below |

GitHub's own Macs check every change automatically. With an Apple chip and macOS 15, 26 and 27: Wine starts, the Windows side is made, a small Windows program runs 20 times, and a page becomes a PDF. They don't install Swiss-Manager. [See the latest results](https://github.com/amisuabdul/swiss-manager-mac/actions/workflows/checks.yml).

**Intel:** on GitHub's Intel Macs the app's own checks and PDF printing pass, but Wine doesn't start. Those machines run with macOS's System Integrity Protection switched off. [Somebody else had the same fault](https://github.com/Gcenx/macOS_Wine_builds/issues/111), and it went away when they switched the protection on, as it is on every normal Mac. So it may well work on yours, but nobody has confirmed it. If you have an Intel Mac, your report is the most useful one of all.

## Tried on the M1 Pro

| What | Result |
| --- | --- |
| Install from nothing, repair, update, remove | Works |
| Wine download that breaks off | Carries on where it stopped |
| New installation while swiss-manager.at can't be reached | Uses the copy that comes with Setup |
| Damaged file during an update | Refused, everything put back |
| Licence key entered by its owner, then a restart | Stays active |
| Repair from 1.0.0 to 1.0.1 with a real licence and a tournament | Both kept |
| Update, activation entry in the settings | Kept (tested with a made-up entry) |
| Come back from a full-screen app to Swiss-Manager | It is in front again |
| Go back to the previous version | Works |
| 10 players, 4 rounds, paired in demo mode | Works |
| Save, close and open a tournament; double-click a tournament file | Works |
| FIDE rating list update | Works |
| Print to PDF, names with accents | Works |
| Upload a new tournament to chess-results.com, with the full version (10 players, round 1) | Works |
| Excel export | Works |
| Swiss-Manager stops while opening (tested with a program made to crash) | Tried again by itself, then explained; "Open again" worked |
| Report a problem | Makes the file, without the account name or licence data, and opens the form |
| 1.0.2: helpers' results into Swiss-Manager with one import (demo, invented players; browsers on the same Mac, not phones) | Right boards, no result replaced |
| 1.0.2: practice tournament, all ten tasks (demo) | Works as described |
| 1.0.2: rating file check, with files that Swiss-Manager made (invented players) | Complete files pass, each kind of mistake is found |
| 1.0.2: "Did it work?" | Appears after a paired round and a list, and stays away when no round was paired. A test program pressed its three buttons, and each did what it says |
| Longest run | 55 minutes, no crash |

## Not tested yet

- a real tournament with the full version
- updating a tournament that is already on chess-results.com
- players from an Excel file
- opening a tournament file made in Windows
- paper from a real printer, also the test page
- results from real phones, in the Wi-Fi of a hall
- the arbiter tools on Windows
- a rating file from a real event, and FIDE's own upload
- the big screen window with a real projector
- a second account on the same Mac
- a disk that is really full
- the pairings compared with a separate pairing checker
