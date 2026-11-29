# Uninstall TablePlus on macOS

**English** | [简体中文](README.zh-CN.md)

## One-line command

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/zfdang/macos-app-uninstall-script/main/tableplus/uninstall.sh)"
```

## Run locally

```bash
./tableplus/uninstall.sh --dry-run
./tableplus/uninstall.sh
```

Run as your normal user. Review the list, then press Enter to uninstall or Ctrl+C to cancel. If Homebrew installed TablePlus, the script uses Homebrew to remove the cask. For a standalone install, it verifies the bundle identifier before removing the app from `/Applications` or `~/Applications`.

| Option | Effect |
|---|---|
| `--dry-run` or `-n` | Show the uninstall plan |
| `--purge-data` | Also delete TablePlus application support, preferences, storage, cookies, recent documents list, and saved window state |
| `--yes` | Skip the prompt for unattended use |
| `--lang en\|zh` | Set the output language |

By default, the script removes the app and its cache while keeping saved connections, settings, and local history. Before using `--purge-data`, export any connections you want to keep. Keychain credentials, database files, SSH keys, downloaded installers, and exported connections remain on disk. [TablePlus connection export guide](https://docs.tableplus.com/gui-tools/manage-connections)

The cleanup paths are based on the [Homebrew TablePlus cask](https://github.com/Homebrew/homebrew-cask/blob/HEAD/Casks/t/tableplus.rb) and [Mole's TablePlus cache rule](https://github.com/tw93/Mole/blob/ea27f4ea30e5c7f0948cbd6516ba9bed439614e8/lib/clean/dev.sh#L4658).
