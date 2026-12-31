# Source code

Swiss-Manager for Mac contains two pieces made by others. This is their source code, as their licences ask.

- **pdf-printing**: Ghostscript 10.08.1, which turns printed lists into PDF files, with the libraries that come with it. GNU AGPL 3 or later. `build.sh` builds it.
- **wine-patch**: one file from Wine 11.0 with a small change. GNU LGPL 2.1 or later. `build.sh` rebuilds it.

Swiss-Manager itself is not included here or in the installer. Wine is downloaded by Setup from [Gcenx](https://github.com/Gcenx/macOS_Wine_builds) and is not part of the release.
