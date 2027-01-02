# Arbiter tools

One page for Mac and Windows: hall screen, round clock, a sign with a QR code, and checks. Not published yet.

On a Mac, the app shows this page from the pawn menu (`mac-app/ArbiterTools.swift`) and finds the two files in the Swiss-Manager folder by itself.

It reads two files that the arbiter saves in Swiss-Manager with File > XML-Export: **Export Players** and **Export Player Results**. It changes nothing in Swiss-Manager, can't send anything, and stores no player.

## What Swiss-Manager 15.0.0.17 exports

Tested on 2 January 2027 in the demo, in English, with invented players. The files are in `tests/arbiter-tools`.

| | Players and results, XML | FIDE file, TRF26 |
| --- | --- | --- |
| Board numbers | Yes, `PairingNo` | No |
| Games without a result | Yes, `Res=""` | Not tested |
| Names such as Šarić, Ọlájídé, Иванов | Right | Right, but Müller becomes Mueller |
| A bye | `PlayerBlackSNo="-1"` | Not tested |
| Players who are not paired | Missing from the results | Not tested |

The source for all tools is the XML. The Excel list and other languages of Swiss-Manager are not tested.

## Results back into Swiss-Manager

File > XML-Import > Import Player-Results finds the board by the two starting numbers. The export writes `1:0`, the import takes `1-0`.

**It replaces a result that is already there, without a warning.** A tool that makes this file must leave out every board that has a result, or ask the arbiter.

## Not tested

A real projector, an hour in a hall, Windows, Safari, Firefox, real phones, paper. No International Arbiter has read the checks yet.
