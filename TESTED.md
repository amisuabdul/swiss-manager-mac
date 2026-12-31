# What has been tested

"Not tested" means that nobody has told us yet. It may well work. [Tell us how it went on your Mac](https://github.com/amisuabdul/swiss-manager-mac/issues/new/choose).

## Macs

| Mac | macOS | Swiss-Manager | Result |
| --- | --- | --- | --- |
| MacBook Pro, M1 Pro | 27 | 15.0.0.17 | Works |
| Other Macs with an Apple chip | | | Not tested by a person |
| Macs with an Intel chip | | | Not tested by a person |

GitHub's own Macs check every change automatically, with Apple and Intel chips and several macOS versions: Wine starts, the Windows side is made, a small Windows program runs 20 times, and a page becomes a PDF. They don't install Swiss-Manager. [See the latest results](https://github.com/amisuabdul/swiss-manager-mac/actions/workflows/checks.yml).

## Tried on the M1 Pro

| What | Result |
| --- | --- |
| Install from nothing, repair, update, remove | Works |
| Wine download that breaks off | Carries on where it stopped |
| Damaged file during an update | Refused, everything put back |
| Licence key entered by its owner, then a restart | Stays active |
| Repair and update, activation entry in the settings | Kept (tested with a made-up entry) |
| Go back to the previous version | Works |
| 10 players, 4 rounds, paired in demo mode | Works |
| Save, close and open a tournament; double-click a tournament file | Works |
| FIDE rating list update | Works |
| Print to PDF, names with accents | Works |
| Excel export | Works |
| Longest run | 55 minutes, no crash |

## Not tested yet

- a real tournament with the full version
- uploading to chess-results.com
- paper from a real printer
- the big screen window with a real projector
- a second account on the same Mac
- the pairings compared with a separate pairing checker
