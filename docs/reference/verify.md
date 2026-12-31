# Check your download

The .dmg isn't made on somebody's computer. GitHub builds it from the public code and signs a record of that.

## Prove where it came from

With [GitHub's command line tool](https://cli.github.com):

```sh
gh attestation verify Swiss-Manager-Mac-Installer.dmg -R amisuabdul/swiss-manager-mac
```

It succeeds only if GitHub built exactly this file from this project.

## Compare the checksum

Download `SHA256SUMS.txt` from the [same release](https://github.com/amisuabdul/swiss-manager-mac/releases/latest), then run this and compare:

```sh
shasum -a 256 Swiss-Manager-Mac-Installer.dmg
```

## What Setup checks

| Download | Check |
| --- | --- |
| Wine | Must match a fixed SHA-256 checksum, or it is thrown away |
| Swiss-Manager | Comes over HTTPS from swiss-manager.at. Setup asks you if it isn't a [tested version](https://github.com/amisuabdul/swiss-manager-mac/blob/main/versions.txt). |
| The repaired Wine file | Must match a fixed checksum. You can [rebuild it](https://github.com/amisuabdul/swiss-manager-mac/tree/main/wine-patch) from Wine's source. |
