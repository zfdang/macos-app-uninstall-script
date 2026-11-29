# Uninstall Typeless on macOS

**English** | [简体中文](README.zh-CN.md)

## One-line command

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/zfdang/macos-app-uninstall-script/main/typeless/uninstall.sh)"
```

Run as your normal user. Review the list, then press Enter to uninstall or Ctrl+C to cancel. If Homebrew installed Typeless, the script uses Homebrew to remove the cask.

| Option | Effect |
|---|---|
| `--dry-run` or `-n` | Preview the uninstall plan |
| `--keep-data` | Remove the app and known caches while keeping local recordings, history, settings, and the Keychain device identifier |
| `--yes` | Skip the prompt for unattended execution |
| `--lang en\|zh` | Set the output language |

For a local checkout, run `./typeless/uninstall.sh --dry-run`. To preview the remote command, append `-- --dry-run`.

Full uninstall removes the app's support data, caches, settings, saved window state, recent-document entries, and the exact `now.typeless.desktop.deviceIdentifier` Keychain item when present. Save any dictation you want to keep first. If macOS blocks deletion of a recent-document record, the script reports the remaining record and continues uninstalling. To revoke remaining Accessibility or Microphone permissions, open **System Settings → Privacy & Security**. Manage any subscription separately.

[Mole's Typeless guide](https://mole.fit/tested-apps/typeless) and the [Homebrew cask](https://github.com/Homebrew/homebrew-cask/blob/HEAD/Casks/t/typeless.rb) list the cleanup paths. The macOS install checked here also stores recordings and a local database under `~/Library/Application Support/Typeless`.
