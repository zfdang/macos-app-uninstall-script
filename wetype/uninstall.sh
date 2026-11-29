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
if $dry_run; then
    say "Would disable any enabled WeType input sources." "将停用所有已启用的微信输入源。"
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

for app in ${app_paths[@]+"${app_paths[@]}"}; do
    if [ ! -w "${app%/*}" ] || [ ! -w "$app" ]; then
        sudo -v
        break
    fi
done

# Use macOS Text Input Source Services in the current user's session.
# macOS provides Ruby and Fiddle, so this does not need developer tools.
disable_wetype_input_sources() {
    /usr/bin/ruby - "$bundle_id" <<'RUBY'
require 'fiddle/import'

module InputSources
  extend Fiddle::Importer
  dlload '/System/Library/Frameworks/Carbon.framework/Carbon'
  extern 'void* TISCreateInputSourceList(void*, char)'
  extern 'void* TISCopyCurrentKeyboardInputSource()'
  extern 'void* TISCopyCurrentASCIICapableKeyboardLayoutInputSource()'
  extern 'void* TISGetInputSourceProperty(void*, void*)'
  extern 'int TISSelectInputSource(void*)'
  extern 'int TISDisableInputSource(void*)'
  extern 'long CFArrayGetCount(void*)'
  extern 'void* CFArrayGetValueAtIndex(void*, long)'
  extern 'char CFStringGetCString(void*, char*, long, unsigned int)'
  extern 'void CFRelease(void*)'

  SOURCE_ID = Fiddle::Pointer.new(handler.sym('kTISPropertyInputSourceID')).ptr

  def self.source_id(source)
    return '' if source.null?
    value = TISGetInputSourceProperty(source, SOURCE_ID)
    buffer = "\0" * 1024
    return '' if value.null? || CFStringGetCString(value, buffer, buffer.bytesize, 0x08000100) == 0
    buffer.split("\0", 2).first.to_s
  end

  def self.with_enabled_sources
    list = TISCreateInputSourceList(nil, 0)
    raise 'Could not read enabled input sources' if list.null?
    yield (0...CFArrayGetCount(list)).map { |index| CFArrayGetValueAtIndex(list, index) }
  ensure
    CFRelease(list) if list && !list.null?
  end
end

bundle_id = ARGV.fetch(0)
is_wetype = ->(source) do
  id = InputSources.source_id(source)
  id == bundle_id || id.start_with?(bundle_id + '.')
end

InputSources.with_enabled_sources do |sources|
  targets = sources.select(&is_wetype)
  next if targets.empty?

  current = InputSources.TISCopyCurrentKeyboardInputSource
  begin
    raise 'No current keyboard input source' if current.null?
    if is_wetype.call(current)
      fallback = InputSources.TISCopyCurrentASCIICapableKeyboardLayoutInputSource
      begin
        if fallback.null? || is_wetype.call(fallback) || InputSources.TISSelectInputSource(fallback) != 0
          raise 'Could not select a different keyboard layout'
        end
      ensure
        InputSources.CFRelease(fallback) if fallback && !fallback.null?
      end
    end
  ensure
    InputSources.CFRelease(current) unless current.null?
  end

  # Disable input modes before the parent input method, then check the result.
  targets.sort_by { |source| InputSources.source_id(source) == bundle_id ? 1 : 0 }.each do |source|
    InputSources.TISDisableInputSource(source)
  end
end

exit(InputSources.with_enabled_sources { |sources| sources.none?(&is_wetype) } ? 0 : 1)
RUBY
}

if disable_wetype_input_sources; then
    say "No enabled WeType input sources remain." "已确认没有启用的微信输入源。"
else
    say "Could not disable WeType automatically. Switch to another input source and remove WeType in System Settings → Keyboard → Text Input → Edit." \
        "无法自动停用微信输入法。请切到其他输入法，再到「系统设置 → 键盘 → 文本输入 → 编辑」移除微信输入法。" >&2
    if ! $confirmed; then
        say "Press Enter after removing WeType there, or Ctrl+C to cancel." "手动移除后按回车继续，或按 Ctrl+C 取消。"
        if ! read -r </dev/tty; then
            exit 1
        fi
    fi
fi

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
