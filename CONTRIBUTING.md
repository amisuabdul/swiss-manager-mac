# Helping

Swiss-Manager for Mac is made by Amisu Abdulsemiu Omotoyosi. Help is welcome.

**The most useful thing** is to try it on a Mac that is not in [TESTED.md](TESTED.md) yet and say how it went, good or bad, with the [report form](https://github.com/amisuabdul/swiss-manager-mac/issues/new/choose).

**Changing the code.** Open an issue first for anything larger than a small fix. Then:

    ./pdf-printing/build.sh     # once, takes a few minutes
    ./mac-app/build.sh          # the Setup window and the app
    ./install.sh                # install from your copy
    ./build-release.sh          # the disk image

You need a Mac with Apple's Command Line Tools (`xcode-select --install`). GitHub checks every pull request on Apple and Intel Macs.

| Folder | What it is |
| --- | --- |
| `install.sh`, `uninstall.sh` | do the work; the Setup window shows what they report |
| `mac-app` | Setup, the app, and its windows, in Swift |
| `pdf-printing` | turns printed lists into PDF files |
| `wine-patch` | the fix for Apple chips |
| `dmg` | how the disk image looks |
| `docs` | the old website, which sends readers to the new one; see [Build it yourself](https://swiss-manager-mac.vercel.app/docs/developers/build) |
| `tests` | what GitHub runs |

**Your changes** come under the same licence as the project, the [GNU AGPL, version 3 or later](NOTICE.md). You keep the copyright on what you wrote.

**Please never**

- add files from Swiss-Manager, or licence keys, to an issue or to the code
- change or go around the demo limits or the activation
- send data anywhere without the user doing it themselves
- write that something works before somebody has tried it on a real Mac
