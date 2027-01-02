# Arbiter tools

One page for Mac and Windows: hall screen, round clock, a sign with a QR code, and checks. Not published yet.

On a Mac, the app shows this page from the pawn menu (`mac-app/ArbiterTools.swift`) and finds the two files in the Swiss-Manager folder by itself.

It reads two files that the arbiter saves in Swiss-Manager with File > XML-Export: **Export Players** and **Export Player Results**. It changes nothing in Swiss-Manager, can't send anything, and stores no player.

## What Swiss-Manager 15.0.0.17 exports

Tested on 2 January 2027 in the demo, in English, with invented players. The files are in `tests/arbiter-tools`.

| | Players and results, XML | FIDE file, TRF26 |
| --- | --- | --- |
| Board numbers | Yes, `PairingNo` | No |
| Games without a result | Yes, `Res=""` | Yes, with an empty result |
| Names such as Šarić, Ọlájídé, Иванов | Right | Right, but Müller becomes Mueller |
| A bye | `PlayerBlackSNo="-1"` | Not tested |
| Players who are not paired | Missing from the results | Not tested |

The source for all tools is the XML. The Excel list and other languages of Swiss-Manager are not tested.

## Results back into Swiss-Manager

File > XML-Import > Import Player-Results finds the board by the two starting numbers. The export writes `1:0`, the import takes `1-0`.

**It replaces a result that is already there, without a warning.** A tool that makes this file must leave out every board that has a result, or ask the arbiter.

## Not tested

A real projector, an hour in a hall, Windows, Safari, Firefox, real phones, paper. No International Arbiter has read the checks yet.

## Results from the hall

`phone.html` is the page for helpers. On a Mac, `mac-app/PhoneDoor.swift` serves it in the local network on port 8642 (8643 or 8644 if that is taken), only while the arbiter collects results. All decisions are made in `index.html`; the door only carries requests to it.

- A device gets in with the code in the QR link, and sees or sends something only after the arbiter accepts it.
- The file for Swiss-Manager leaves out every board that had a result in the last export, and every board with two different results. Swiss-Manager would replace an existing result without asking.
- It writes `1-0`, `1/2`, `0-1`, `1-0F`, `0-1F` and `0-0F`. Swiss-Manager 15.0.0.17 (demo, English) imported all six on the right boards; `tests/arbiter-tools/phones-after.xml` is its export afterwards.
- The connection is plain HTTP, because there is no certificate for an address in a local network. Somebody in the same Wi-Fi with the right tools could read names and results, or copy a helper's key. Use a Wi-Fi with a password, and compare the results with the signed slips.

### Connect another app

Any app or website server in the same network can send results. Nothing needs to be registered. Use the address and the code that the arbiter sees, for example `http://192.168.1.20:8642/#abcdefghjk`.

| Request | Send | Answer |
| --- | --- | --- |
| `POST /api/join` | `{"code":"abcdefghjk","name":"My app"}` | `{"key":"..."}`. The arbiter then sees the name and clicks Accept. |
| `GET /api/state` | header `X-Key` | `{"accepted":false}`, or `accepted`, `event`, `round` and `boards` with `board`, `white`, `black`, `result`, `done` |
| `POST /api/result` | header `X-Key`, `{"round":4,"board":12,"result":"1-0"}` | `{"ok":true}`. `"result":null` takes it back. |

Errors come as `{"error":"..."}`: 400 not understood, 401 join first, 403 wrong code or not accepted yet, 404 no such board, 409 other round or already settled, 429 too many waiting, 503 not collecting now (try again later). A request may have at most 4 KB. A page in a browser can't use this from another website; an app or a server can.

Without a connection, an app can give the arbiter a list to paste, one board in each line: `12;1-0`.

**Not tested yet:** real phones, a hall Wi-Fi, more than two phones at once, and a real tournament.

## Practice tournament

The tab **Practice** has 20 invented players, a preparation step and ten tasks for two rounds. Each task says what the arbiter should see. The tasks can be printed, for a Mac or for Windows.

Played through in Swiss-Manager 15.0.0.17 (demo, English) on 2 January 2027, with the file the button makes: the set-up, the late player, both pairings of round 2, the results typed with the keys, the player who leaves and the corrected result. `tests/arbiter-tools/practice-round-2.xml` is the export after it. Number 1 must get White, or all pairings differ.

**Not tested yet:** the upload to chess-results with the demo, the tasks on a Windows computer, and a workshop with real people. A new version of Swiss-Manager may pair differently, so play it through again after an update.

## Rating file

Under **Checks**. It reads the file from **Other > FIDE Data Export TRF26** and never changes it. The code is the same as on the website (`src/lib/rating-file.mjs` there, with its tests and six real exports): change both together. The required fields come from FIDE's [TRF26 description](https://handbook.fide.com/files/handbook/TRF26.pdf).

What Swiss-Manager 15.0.0.17 does itself, tried in the demo on 2 January 2027: it exports without a warning when the chief arbiter, the days of the rounds, FIDE IDs or results are missing. `FIDE_Export_Logfile.TXT` only names IDs that aren't in its rating list, so this check leaves those out. A game without a result has an opponent and a colour, and an empty result.

**Not tested:** a file from a real event, a team tournament, files of other programs, and what FIDE's own upload reports.
