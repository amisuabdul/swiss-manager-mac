# Setup protocol

For developers. With `--ui`, `install.sh` writes one message per line to standard output, and the Setup window shows it. You could put another window on top of the same script.

| Line | Meaning |
| --- | --- |
| `step NAME` | Now at `rosetta`, `wine`, `windows`, `swiss` or `installer` |
| `here rosetta` | Rosetta is already installed |
| `bytes HAVE TOTAL` | Progress of a download |
| `percent N` | Progress of other steps |
| `cancel 0` or `cancel 1` | Whether stopping is safe now |
| `ask QUESTION` | Waits for an answer: `rosetta`, `open`, `space`, `offline`, `installer` or `untested VERSION` |
| `note TEXT` | Something to tell the user at the end |
| `error TEXT` | It failed and stopped |
| `ready` | Finished |

Answer a question with a line `yes` on standard input. Anything else means no, and Setup stops. To cancel, send the script the signal `TERM`.
