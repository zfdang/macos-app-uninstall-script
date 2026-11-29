# 卸载 macOS 微信输入法

[English](README.md) | **简体中文**

请以当前用户运行脚本。看过待清理列表后，按回车继续，或按 Ctrl+C 取消。如果正在使用微信输入法，脚本会先切到其他键盘布局，再停用微信输入法。如果系统无法自动完成，按提示到「系统设置 → 键盘 → 文本输入 → 编辑」手动移除。只有移除需要管理员权限的安装时，脚本才会请求授权。

## 一键卸载命令

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/zfdang/macos-app-uninstall-script/main/wetype/uninstall.sh)"
```

## 本地运行

```bash
./wetype/uninstall.sh --dry-run
./wetype/uninstall.sh --keep-data
```

| 选项 | 作用 |
|---|---|
| `--dry-run` 或 `-n` | 预览将要清理的文件 |
| `--keep-data` | 卸载程序并清理已知缓存，保留设置与用户词库 |
| `--yes` | 跳过确认提示，适用于非交互执行 |
| `--lang en\|zh` | 指定输出语言 |

省略 `--keep-data` 时，脚本会清除微信输入法的本地设置与数据，包括用户词库。脚本按应用标识 `com.tencent.inputmethod.wetype` 和已知专用路径匹配。微信聊天客户端的数据不在清理范围内。

[Mole 的 WeType 专用规则](https://github.com/tw93/Mole/blob/ea27f4ea30e5c7f0948cbd6516ba9bed439614e8/lib/clean/app_caches.sh#L2297-L2299) 清理 `~/Library/Application Support/WeType` 下的图片缓存 `com.onevcat.Kingfisher.ImageCache.WeType` 和词库更新缓存 `DictUpdate`。本脚本覆盖两处缓存。使用 `--keep-data` 时，此目录的其余内容（包括 `userDict` 和 `engine`）会保留。

如果卸载后输入法仍显示在列表中，请注销后重新登录。
