# 卸载 macOS Typeless

[English](README.md) | **简体中文**

## 一键卸载命令

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/zfdang/macos-app-uninstall-script/main/typeless/uninstall.sh)"
```

请以当前用户运行。查看清理清单后按回车继续，或按 Ctrl+C 取消。通过 Homebrew 安装的 Typeless 会由 Homebrew 卸载。

| 选项 | 作用 |
|---|---|
| `--dry-run` 或 `-n` | 预览将要卸载和清理的项目 |
| `--keep-data` | 移除程序和已知缓存，保留本地录音、历史、设置和钥匙串设备标识 |
| `--yes` | 跳过提示，适用于非交互执行 |
| `--lang en\|zh` | 指定输出语言 |

在本地仓库里可以运行 `./typeless/uninstall.sh --dry-run`。使用上面的远程命令预览时，在末尾加上 `-- --dry-run`。

完整卸载会清理应用数据、缓存、设置、窗口状态和最近打开记录，并移除钥匙串中名称为 `now.typeless.desktop.deviceIdentifier` 的项目。请先保存想保留的听写内容。如果 macOS 拒绝删除某条最近打开记录，脚本会提示该记录仍在，并继续卸载。残留的辅助功能和麦克风权限可在「系统设置 → 隐私与安全性」中撤销。付费订阅需另行管理。

清理路径参考了 [Mole 的 Typeless 卸载指南](https://mole.fit/tested-apps/typeless) 和 [Homebrew 的 Typeless cask](https://github.com/Homebrew/homebrew-cask/blob/HEAD/Casks/t/typeless.rb)。本机版本还在 `~/Library/Application Support/Typeless` 下保存录音和本地数据库。
