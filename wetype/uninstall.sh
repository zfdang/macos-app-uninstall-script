#!/usr/bin/env bash
set -euo pipefail

dry_run=false
confirmed=false
keep_data=false
language=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        -n|--dry-run) dry_run=true ;;
        --yes) confirmed=true ;;
        --keep-data) keep_data=true ;;
        --lang)
            shift
            [ "$#" -gt 0 ] || { echo "Missing language (en or zh)." >&2; exit 2; }
            language="$1"
            ;;
        --lang=*) language="${1#*=}" ;;
        -h|--help)
            echo "Usage: $0 [--dry-run|-n] [--yes] [--keep-data] [--lang en|zh]"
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
case "$user_home" in
    /) exit 1 ;;
esac

bundle_id=com.tencent.inputmethod.wetype
system_input_dir="/Library/Input Methods"
user_input_dir="$user_home/Library/Input Methods"
app_dirs=("$system_input_dir" "$user_input_dir" /Applications "$user_home/Applications")
app_paths=()
data_paths=()

# Skip redirected parent directories. A symlink at the leaf is itself removed,
# except for app bundles, which must be real directories with the expected ID.
has_direct_parent() {
    local parent="${1%/*}"
    [ "$(cd -- "$parent" 2>/dev/null && pwd -P)" = "$parent" ]
}

for dir in "${app_dirs[@]}"; do
    app="$dir/WeType.app"
    [ -d "$app" ] && [ ! -L "$app" ] || continue
    if ! has_direct_parent "$app" ||
        [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null || true)" != "$bundle_id" ]; then
        printf '%s %s\n' "$(say 'Skipping unverified application:' '跳过无法确认身份的应用：')" "$app" >&2
        continue
    fi
    app_paths+=("$app")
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

library="$user_home/Library"
for id in "$bundle_id" "$bundle_id.FinderSync" com.tencent.WeTypeSettings \
    com.tencent.WeTypeFeedback com.tencent.WeTypeUpdater com.tencent.wetype.InstallerApp; do
    for folder in Caches Logs; do
        add_data "$library/$folder/$id"
    done
    if ! $keep_data; then
        for folder in 'Application Scripts' Containers HTTPStorages WebKit; do
            add_data "$library/$folder/$id"
        done
        add_data "$library/Preferences/$id.plist"
        add_data "$library/Saved Application State/$id.savedState"
    fi
done
support="$library/Application Support/WeType"
if $keep_data; then
    # Mole's WeType-specific cache rules preserve the engine and user dictionary.
    add_data "$support/com.onevcat.Kingfisher.ImageCache.WeType"
    add_data "$support/DictUpdate"
else
    add_data "$support"
fi
add_data "$library/Caches/WeType"
add_data "$library/Caches/SentryCrash/WeType"

if [ "${#app_paths[@]}" -eq 0 ] && [ "${#data_paths[@]}" -eq 0 ]; then
    say "No matching WeType files found." "未找到可清理的微信输入法文件。"
    exit 0
fi

if $keep_data; then
    say "WeType programs and caches to remove. Settings and user data will be kept." \
        "将移除以下微信输入法程序和缓存。设置与用户数据会保留。"
else
    say "WeType files to remove (includes local settings and user dictionary):" \
        "将移除以下微信输入法文件（包括本地设置和用户词库）："
fi
for path in ${app_paths[@]+"${app_paths[@]}"} ${data_paths[@]+"${data_paths[@]}"}; do
    printf '  %s\n' "$path"
done
say "Switch to another input source and remove WeType in System Settings → Keyboard → Text Input → Edit." \
    "请先切到其他输入法，再到「系统设置 → 键盘 → 文本输入 → 编辑」移除微信输入法。"

if $dry_run; then
    say "Dry run complete. No changes were made." "预览结束，未执行卸载。"
    exit 0
fi

if ! $confirmed; then
    say "After removing the input source, type yes to continue. Use --yes for non-interactive removal." \
        "移除输入法后，输入 yes 继续。非交互卸载请使用 --yes。"
    if [ ! -t 1 ] || ! read -r answer </dev/tty || [ "$answer" != yes ]; then
        say "Uninstall cancelled." "已取消卸载。"
        exit 1
    fi
fi

for app in ${app_paths[@]+"${app_paths[@]}"}; do
    if [ ! -w "${app%/*}" ] || [ ! -w "$app" ]; then
        sudo -v
        break
    fi
done

# Limit process matching to the current user's executables inside verified bundles.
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

for app in ${app_paths[@]+"${app_paths[@]}"}; do
    if [ -w "${app%/*}" ] && [ -w "$app" ]; then
        /bin/rm -rf -- "$app"
    else
        sudo /bin/rm -rf -- "$app"
    fi
done
for path in ${data_paths[@]+"${data_paths[@]}"}; do
    /bin/rm -rf -- "$path"
done

say "WeType files removed. Log out and back in if the input source is still listed." \
    "微信输入法文件已移除。如输入法仍出现在列表中，请注销后重新登录。"
