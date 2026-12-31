# PDF printing

Wine prints PostScript, and current macOS can no longer open it. `print-to-pdf` receives each printed list from Wine, turns it into a PDF with [Ghostscript](https://ghostscript.com), saves it in `~/Swiss-Manager/Printed` and shows it in the app's print window.

`build.sh` makes `ghostscript.tar.xz` from Ghostscript's official source code, checked by SHA-256. The result is one program for Apple and Intel chips that needs nothing but macOS itself. It is not kept in git. The licence texts are packed with it.

## When sharing a release

Ghostscript uses the GNU AGPL 3 or later. Whoever gets the installer must be able to get the matching source code in the same place. Run `./sources/get-sources.sh` and publish `dist/Swiss-Manager-Mac-Sources.tar` next to the installer. The release workflow does this by itself.
