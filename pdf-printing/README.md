# PDF printing

Wine prints PostScript, and current macOS can no longer open it. `print-to-pdf` receives each printed page from Wine, turns it into a PDF with [Ghostscript](https://ghostscript.com), saves it in `~/Swiss-Manager/Printed` and opens it in Preview.

- `build.sh` makes `ghostscript-arm64.tar.xz` from Homebrew's ready-made packages. It is not kept in git.
- `parts.txt` lists every part with its version, SHA-256, licence and source code address.
- The packages are for Apple chips and macOS 27 only. Elsewhere, setup falls back to PostScript files.

- `licences` holds full licence texts that the packages only mention. The converter contains them all, in `ghostscript/licences`.

## When sharing a release

Ghostscript and jbig2dec use the GNU AGPL 3 or later, and some other parts use the GPL or LGPL. Whoever gets the installer must be able to get the matching source code in the same place. Run `./sources/get-sources.sh` and publish `dist/Swiss-Manager-Mac-Sources.tar` next to the installer. Do this again after every change to `parts.txt` or `wine-patch`.
