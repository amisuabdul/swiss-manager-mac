# Build it yourself

You need a Mac with Apple's Command Line Tools (`xcode-select --install`). Xcode isn't needed.

```sh
git clone https://github.com/amisuabdul/swiss-manager-mac
cd swiss-manager-mac
./pdf-printing/build.sh     # the PDF converter, a few minutes, once
./mac-app/build.sh          # Setup and the app
./install.sh                # install from your copy
```

To make the disk image, run `./build-release.sh`. It needs Python 3 and puts the file in `dist`.

## The folders

| Folder | What is in it |
| --- | --- |
| `mac-app` | Setup and the app, in Swift |
| `pdf-printing` | The PDF converter |
| `wine-patch` | The repaired Wine file, its change and how to rebuild it |
| `dmg` | How the disk image looks |
| `docs` | This website |
| `tests` | What GitHub runs on Apple and Intel Macs |
| `versions.txt` | The newest Setup and the tested Swiss-Manager versions |

## Work on this website

```sh
cd docs
npm ci
npm run dev
```

## Send a change

Read [CONTRIBUTING.md](https://github.com/amisuabdul/swiss-manager-mac/blob/main/CONTRIBUTING.md) first. For anything larger than a small fix, open an issue before you start.
