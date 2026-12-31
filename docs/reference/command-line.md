# Command line

You never need this. It is for people who prefer Terminal or look after several Macs. Run the scripts from a [copy of the project](/reference/build), as your normal user and without `sudo`.

## install.sh

```sh
./install.sh [options]
```

| Option | What it does |
| --- | --- |
| *(none)* | Installs, or repairs what is there |
| `--update` | Downloads Swiss-Manager again and installs it over the old one |
| `--installer FILE` | Uses a `SwissManagerUniCodeSetup.exe` that you downloaded |
| `--allow-untested` | Doesn't ask when the Swiss-Manager version is not a tested one |
| `--ui` | [Talks to the Setup window](/reference/protocol) |
| `--help` | Lists the options |

It ends with 0 when it worked or you stopped it, 1 after an error and 2 for an unknown option.

## uninstall.sh

```sh
./uninstall.sh [option]
```

| Option | What it does |
| --- | --- |
| *(none)* | Asks what to do with the licence |
| `--keep-licence` | Removes the apps and Wine, keeps the activation and settings |
| `--purge` | Removes those as well. **This can't be undone.** |

Tournaments in `~/Swiss-Manager` are never touched, and those on drive C: are copied out before a purge. It ends with 3 when Swiss-Manager is open.

## The log

```sh
tail -f ~/Library/Logs/SwissManagerMac.log
```
