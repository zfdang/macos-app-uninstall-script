#!/usr/bin/env bash
set -euo pipefail

dry_run=false
keep_data=false
confirmed=false
language=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        -n|--dry-run) dry_run=true ;;
        --keep-data) keep_data=true ;;
        --yes) confirmed=true ;;
        --lang)
            shift
            [ "$#" -gt 0 ] || { echo "Missing language (en or zh)." >&2; exit 2; }
            language="$1"
            ;;
        --lang=*) language="${1#*=}" ;;
        -h|--help)
            echo "Usage: $0 [--dry-run|-n] [--keep-data] [--yes] [--lang en|zh]"
            exit 0
            ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
    case "$language" in
        ""|en|zh) ;;
        *) printf 'Unsupported language: %s\n' "$language" >&2; exit 2 ;;
    esac
    shift
done

if [ -z "$language" ]; then
    case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in
        zh*|ZH*) language=zh ;;
        *)
            if [[ "$(defaults read -g AppleLanguages 2>/dev/null || true)" == *zh* ]]; then
                language=zh
            else
                language=en
            fi
            ;;
    esac
fi

say() {
    if [ "$language" = zh ]; then
        printf '%s\n' "$2"
    else
        printf '%s\n' "$1"
    fi
}

if [ "$(uname -s)" != Darwin ] || [ "$EUID" -eq 0 ]; then
    say "Run this on macOS as your normal user, without sudo." "请在 macOS 上以当前用户运行，无需在命令前加 sudo。" >&2
    exit 1
fi

user_home="$(cd -- "${HOME:?}" && pwd -P)"
[ "$user_home" != / ] || exit 1
library="$user_home/Library"
bundle_id=now.typeless.desktop
app_paths=()
data_paths=()
keychain_service="$bundle_id.deviceIdentifier"
remove_device_id=false
brew_managed=false

if command -v brew >/dev/null 2>&1 &&
    HOMEBREW_NO_AUTO_UPDATE=1 brew list --cask typeless >/dev/null 2>&1; then
    brew_managed=true
fi

has_direct_parent() {
    local parent="${1%/*}"
    [ "$(cd -- "$parent" 2>/dev/null && pwd -P)" = "$parent" ]
}

is_typeless_bundle() {
    local app="$1"
    [ -d "$app" ] && [ ! -L "$app" ] && has_direct_parent "$app" &&
        [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null || true)" = "$bundle_id" ]
}

for app in /Applications/Typeless.app "$user_home/Applications/Typeless.app"; do
    [ -e "$app" ] || [ -L "$app" ] || continue
    if is_typeless_bundle "$app"; then
        app_paths+=("$app")
    elif ! $brew_managed; then
        printf '%s %s\n' "$(say 'Skipping unverified application:' '跳过无法确认身份的应用：')" "$app" >&2
    fi
done

add_data() {
    local path="$1"
    [ -e "$path" ] || [ -L "$path" ] || return 0
    if ! has_direct_parent "$path"; then
        printf '%s %s\n' "$(say 'Skipping redirected path:' '跳过通过链接重定向的路径：')" "$path" >&2
        return 0
    fi
    local existing
    for existing in ${data_paths[@]+"${data_paths[@]}"}; do
        # Only deduplicate real directories, including case aliases on APFS.
        if [ -d "$path" ] && [ ! -L "$path" ] && [ ! -L "$existing" ] && [ "$path" -ef "$existing" ]; then
            return 0
        fi
    done
    data_paths+=("$path")
}

add_data "$library/Caches/typeless"
support="$library/Application Support"
recent_dir="$support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments"
if $keep_data; then
    for directory in "$support/Typeless" "$support/typeless" "$support/$bundle_id"; do
        for cache in Cache 'Code Cache' GPUCache; do
            add_data "$directory/$cache"
        done
    done
else
    add_data "$support/$bundle_id"
    add_data "$support/Typeless"
    add_data "$support/typeless"
    add_data "$library/Preferences/$bundle_id.plist"
    add_data "$library/Preferences/com.typeless.plist"
    add_data "$library/Saved Application State/$bundle_id.savedState"
    for extension in sfl sfl2 sfl3 sfl4; do
        add_data "$recent_dir/$bundle_id.$extension"
    done
    if security find-generic-password -s "$keychain_service" >/dev/null 2>&1; then
        remove_device_id=true
    fi
fi

if ! $brew_managed && ! $remove_device_id && [ "${#app_paths[@]}" -eq 0 ] && [ "${#data_paths[@]}" -eq 0 ]; then
    say "No matching Typeless files found for this mode." "当前模式下未找到可清理的 Typeless 文件。"
    exit 0
fi

say "Typeless uninstall plan:" "Typeless 卸载清单："
if $brew_managed; then
    printf '  %s\n' 'brew uninstall --cask typeless'
fi
for path in ${app_paths[@]+"${app_paths[@]}"} ${data_paths[@]+"${data_paths[@]}"}; do
    printf '  %s\n' "$path"
done

if $remove_device_id; then
    printf '  %s %s\n' "$(say 'Keychain service:' '钥匙串服务：')" "$keychain_service"
fi
if $keep_data; then
    say "Local recordings, history, settings, and the device identifier will be kept." \
        "保留本地录音、历史、设置和设备标识。"
else
    say "Full removal includes local recordings, history, and settings." \
        "完整卸载会删除本地录音、历史和设置。"
fi
if $dry_run; then
    say "Dry run complete. No changes were made." "预览结束，未执行卸载。"
    exit 0
fi
if ! $confirmed; then
    say "Press Enter to continue or Ctrl+C to cancel. Use --yes for unattended removal." \
        "按回车继续，或按 Ctrl+C 取消。非交互卸载请使用 --yes。"
    if [ ! -t 1 ] || ! read -r </dev/tty; then
        say "Uninstall cancelled." "已取消卸载。"
        exit 1
    fi
fi

# Stop only this user's processes running inside a verified Typeless bundle.
processes="$(ps -axo uid=,pid=,comm=)"
while read -r uid pid executable; do
    [ "$uid" = "$EUID" ] || continue
    for app in ${app_paths[@]+"${app_paths[@]}"}; do
        case "$executable" in
            "$app/Contents/"*)
                kill "$pid" 2>/dev/null || true
                break
                ;;
        esac
    done
done <<< "$processes"

if $brew_managed; then
    HOMEBREW_NO_AUTO_UPDATE=1 brew uninstall --cask typeless
fi
for app in ${app_paths[@]+"${app_paths[@]}"}; do
    is_typeless_bundle "$app" || continue
    if [ -w "${app%/*}" ] && [ -w "$app" ]; then
        /bin/rm -rf -- "$app"
    else
        sudo /bin/rm -rf -- "$app"
    fi
done
for path in ${data_paths[@]+"${data_paths[@]}"}; do
    has_direct_parent "$path" || continue
    if [ "${path%/*}" = "$recent_dir" ]; then
        if ! /bin/rm -f -- "$path" 2>/dev/null; then
            warning="$(say 'Could not remove this recent-item record. Continuing:' \
                '无法移除这条最近打开记录，继续卸载：')"
            printf '%s %s\n' "$warning" "$path" >&2
        fi
    else
        /bin/rm -rf -- "$path"
    fi
done

if $remove_device_id && ! security delete-generic-password -s "$keychain_service" >/dev/null; then
    say "Files were removed, but the Typeless device identifier could not be removed from Keychain." \
        "文件已移除，但未能删除钥匙串里的 Typeless 设备标识。" >&2
    exit 1
fi

say "Typeless uninstall complete." "Typeless 卸载完成。"
say "To remove any remaining Accessibility or Microphone permissions, open System Settings → Privacy & Security." \
    "如需撤销残留的辅助功能或麦克风权限，请打开「系统设置 → 隐私与安全性」。"
