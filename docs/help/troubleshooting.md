# Fix a problem

**Try this first:** quit Swiss-Manager, open **Swiss-Manager Setup** from Applications and click **Repair**. Your tournaments and your licence stay. If that doesn't help, find your problem below or [report it](/help/report).

## macOS says it can't open Setup

That is expected the first time. See [Allow it once](/guide/install#_2-allow-it-once).

## Swiss-Manager closes or doesn't open

- Wait a moment: the first start after an installation takes longer.
- On an Intel Mac, see [Which Macs work](/help/tested).
- If you see **Swiss-Manager closed unexpectedly**, click **Open again**. If it keeps happening, click **Report a problem**.

## It says that there is no printer

Swiss-Manager needs a Windows printer to start, even if you never print. Setup adds one called **Print to file**. Run **Repair** to add it again.

## A printed list doesn't appear

1. Look in **Swiss-Manager/Printed** in your home folder.
2. Check that the printer **Print to file** is selected in Swiss-Manager.
3. Click the pawn, then **Tournament check**. The Printing line shows whether PDFs can be made.

## Pairing fails

Choose **FIDE (Gacrux engine)** with its local option. JaVaFo was switched off by Swiss-Manager itself in version 15.0.0.17, see its [list of changes](https://swiss-manager.at/downloadhist.aspx?lan=1).

If players look out of order, choose **Input > Resort starting rank list** before you pair round 1.

## chess-results.com upload fails

Uploading hasn't been tested with this project yet.

1. Open chess-results.com in your browser to check the connection.
2. Check that you have the right to upload there.
3. Turn off a VPN and try again.
4. [Report](/help/report) the exact message, also if it works in Windows.

## The text is too small

Click the pawn, then **Settings**, and choose **Large** or **Extra large**. Then quit and open Swiss-Manager.

## The language window opens at every start

Click the pawn, then **Settings**, and choose your language there.

## I can't find a tournament

- Look in the **Swiss-Manager** folder in your home folder. The pawn's **Open my tournaments folder** opens it.
- Files saved on drive C: are in a hidden folder. In Finder choose **Go > Go to Folder...** and enter `~/Library/Application Support/SwissManagerMac/prefix/drive_c`.

## The pawn isn't there

It only appears while Swiss-Manager is open. On Macs with many menu bar icons, macOS hides those that don't fit; quit another menu bar app to make room.
