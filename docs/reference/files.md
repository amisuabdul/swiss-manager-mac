# Files and folders

`~` is your home folder. Nothing is installed anywhere else.

| Place | What it is |
| --- | --- |
| `/Applications/Swiss-Manager.app` | The app |
| `/Applications/Swiss-Manager Setup.app` | Update, repair, remove |
| `~/Swiss-Manager` | Your tournaments, rating lists and exports |
| `~/Swiss-Manager/Printed` | Printed lists as PDF files |
| `~/Swiss-Manager/Problem reports` | Report files you made |
| `~/Library/Logs/SwissManagerMac.log` | The log |
| `~/Library/Application Support/SwissManagerMac` | Everything else, see below |

If your account can't change `/Applications`, both apps go to `~/Applications`.

## Inside SwissManagerMac

| Name | What it is | Can it be downloaded again? |
| --- | --- | --- |
| `prefix` | The Windows side, with your **licence activation** | **No** |
| `previous-version` | The Windows side before the last update | No |
| `Wine Stable.app` | Wine | Yes |
| `pdf-printing` | The PDF converter | Yes |

::: danger
Don't delete `prefix`. You would have to enter your installation code again.
:::

## Remove everything by hand

Setup's **Remove** does this for you. Without it, move the two apps and the `SwissManagerMac` folder to the Bin. Keep `~/Swiss-Manager`: it has your tournaments.
