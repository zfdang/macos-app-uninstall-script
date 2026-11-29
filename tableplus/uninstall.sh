#!/usr/bin/env bash
set -euo pipefail

dry_run=false
purge_data=false
confirmed=false
language=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        -n|--dry-run) dry_run=true ;;
        --purge-data) purge_data=true ;;
        --yes) confirmed=true ;;
        --lang)
            shift
            [ "$#" -gt 0 ] || { echo "Missing language (en or zh)." >&2; exit 2; }
            language="$1"
            ;;
        --lang=*) language="${1#*=}" ;;
        -h|--help)
            echo "Usage: $0 [--dry-run|-n] [--purge-data] [--yes] [--lang en|zh]"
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
bundle_id=com.tinyapp.TablePlus
app_paths=()
data_paths=()
brew_managed=false

if command -v brew >/dev/null 2>&1 &&
    HOMEBREW_NO_AUTO_UPDATE=1 brew list --cask tableplus >/dev/null 2>&1; then
    brew_managed=true
fi

has_direct_parent() {
    local parent="${1%/*}"
    [ "$(cd -- "$parent" 2>/dev/null && pwd -P)" = "$parent" ]
}

is_tableplus_bundle() {
    local app="$1"
    [ -d "$app" ] && [ ! -L "$app" ] && has_direct_parent "$app" &&
        [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null || true)" = "$bundle_id" ]
}

for app in /Applications/TablePlus.app "$user_home/Applications/TablePlus.app"; do
    [ -e "$app" ] || [ -L "$app" ] || continue
    if is_tableplus_bundle "$app"; then
        app_paths+=("$app")
    elif ! $brew_managed; then
        printf '%s %s\n' "$(say 'Skipping unverified application:' '跳过无法确认身份的应用：')" "$app" >&2
    fi
done

add_data() {
    local path="$1"
    [ -e "$path" ] || [ -L "$path" ] || return 0
    if has_direct_parent "$path"; then
        data_paths+=("$path")
    else
        printf '%s %s\n' "$(say 'Skipping redirected path:' '跳过通过链接重定向的路径：')" "$path" >&2
    fi
}

add_data "$library/Caches/$bundle_id"
if $purge_data; then
    add_data "$library/Application Support/$bundle_id"
    add_data "$library/Cookies/$bundle_id.binarycookies"
    add_data "$library/HTTPStorages/$bundle_id"
    add_data "$library/HTTPStorages/$bundle_id.binarycookies"
    add_data "$library/Preferences/$bundle_id.plist"
    add_data "$library/Saved Application State/$bundle_id.savedState"
    recent_dir="$library/Application Support/com.apple.sharedfilelist/com.apple.LSSharedFileList.ApplicationRecentDocuments"
    for extension in sfl sfl2 sfl3 sfl4; do
        add_data "$recent_dir/com.tinyapp.tableplus.$extension"
    done
fi

if ! $brew_managed && [ "${#app_paths[@]}" -eq 0 ] && [ "${#data_paths[@]}" -eq 0 ]; then
    say "No matching TablePlus files found for this mode." "当前模式下未找到可清理的 TablePlus 文件。"
    exit 0
fi

say "TablePlus uninstall plan:" "TablePlus 卸载清单："
if $brew_managed; then
    printf '  %s\n' 'brew uninstall --cask tableplus'
fi
for path in ${app_paths[@]+"${app_paths[@]}"} ${data_paths[@]+"${data_paths[@]}"}; do
    printf '  %s\n' "$path"
done

if $purge_data; then
    say "The list may include saved connections, query history and settings." "清理范围包含已保存的连接、查询历史和设置。"
else
    say "Saved connections and settings will be kept." "已保存的连接和设置会保留。"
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

# Stop only this user's processes running inside a verified TablePlus bundle.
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
    HOMEBREW_NO_AUTO_UPDATE=1 brew uninstall --cask tableplus
fi
for app in ${app_paths[@]+"${app_paths[@]}"}; do
    is_tableplus_bundle "$app" || continue
    if [ -w "${app%/*}" ] && [ -w "$app" ]; then
        /bin/rm -rf -- "$app"
    else
        sudo /bin/rm -rf -- "$app"
    fi
done
for path in ${data_paths[@]+"${data_paths[@]}"}; do
    if has_direct_parent "$path"; then
        /bin/rm -rf -- "$path"
    fi
done

say "TablePlus uninstall complete. Keychain items and database files were left in place." \
    "TablePlus 卸载完成。钥匙串项目和数据库文件仍保留。"
