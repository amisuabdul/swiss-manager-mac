# Source code

Swiss-Manager for Mac contains two pieces made by others. This is their source code, as their licences ask.

- **pdf-printing**: Ghostscript 10.08.1 and the libraries it uses, which turn printed pages into PDF files. Ghostscript and jbig2dec use the GNU AGPL 3 or later. The other licences are listed in `parts.txt`. `recipes` holds the Homebrew recipes the ready-made packages were built with, and `patches` the changes those recipes make. `build.sh` puts the packages together.
- **wine-patch**: one file from Wine 11.0 with a small change, under the GNU LGPL 2.1 or later. `build.sh` rebuilds it.

Swiss-Manager itself is not included here or in the installer. Wine is downloaded by Setup from [Gcenx](https://github.com/Gcenx/macOS_Wine_builds) and is not part of the release.
