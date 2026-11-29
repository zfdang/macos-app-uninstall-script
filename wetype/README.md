# Uninstall WeType on macOS

**English** | [简体中文](README.zh-CN.md)

Run the script as your normal user. Press Enter to continue or Ctrl+C to cancel after reviewing the file list. The script switches to another keyboard layout if WeType is active and then disables WeType. If macOS cannot do this automatically, remove WeType under **System Settings → Keyboard → Text Input → Edit** when prompted. The script asks for administrator access only if an installed copy requires it.

## One-line command

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/zfdang/macos-app-uninstall-script/main/wetype/uninstall.sh)"
```

## Run locally

```bash
./wetype/uninstall.sh --dry-run
./wetype/uninstall.sh --keep-data
```

| Option | Effect |
|---|---|
| `--dry-run` or `-n` | List files without changing anything |
| `--keep-data` | Keep settings and the user dictionary while removing the app and known caches |
| `--yes` | Skip the confirmation prompt for unattended use |
| `--lang en\|zh` | Override the output language |

Without `--keep-data`, the script deletes WeType's local settings and data, including the user dictionary. It matches the WeType bundle ID `com.tencent.inputmethod.wetype` and known WeType-only files. WeChat chat data is outside that scope.

The WeType-specific rules in [Mole](https://github.com/tw93/Mole/blob/ea27f4ea30e5c7f0948cbd6516ba9bed439614e8/lib/clean/app_caches.sh#L2297-L2299) cover the image cache `com.onevcat.Kingfisher.ImageCache.WeType` and the dictionary update cache `DictUpdate` inside `~/Library/Application Support/WeType`. Both are removed by this script. `--keep-data` preserves the other contents of that directory, including `userDict` and `engine`.

If WeType is still listed after removal, log out and back in.
