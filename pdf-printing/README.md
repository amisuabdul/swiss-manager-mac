# PDF printing

Wine prints PostScript, and current macOS can no longer open it. `print-to-pdf` receives each printed page from Wine, turns it into a PDF with [Ghostscript](https://ghostscript.com), saves it in `~/Swiss-Manager/Printed` and opens it in Preview.

- `build.sh` makes `ghostscript-arm64.tar.xz` from Homebrew's ready-made packages. It is not kept in git.
- `parts.txt` lists every part with its version, SHA-256, licence and source code address.
- The packages are for Apple chips and macOS 27 only. Elsewhere, setup falls back to PostScript files.

## Before giving this to anyone

**Not done yet.** Ghostscript and jbig2dec use the GNU AGPL 3 or later, and some other parts use the GPL or LGPL. Before a release that contains `ghostscript-arm64.tar.xz` is shared:

- offer the matching source code for those parts together with the release;
- add the missing licence text for leptonica (its Homebrew package has none), and check the others in `ghostscript/licences`.
