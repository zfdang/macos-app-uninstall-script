# 卸载 macOS TablePlus

[English](README.md) | **简体中文**

## 一键卸载命令

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/zfdang/macos-app-uninstall-script/main/tableplus/uninstall.sh)"
```

## 本地运行

```bash
./tableplus/uninstall.sh --dry-run
./tableplus/uninstall.sh
```

请以当前用户运行。查看清理清单后按回车继续，或按 Ctrl+C 取消。如果通过 Homebrew 安装，脚本会交给 Homebrew 卸载。对于独立安装，脚本会先校验应用标识，再从「应用程序」目录或用户自己的 `~/Applications` 移除程序。

| 选项 | 作用 |
|---|---|
| `--dry-run` 或 `-n` | 预览将要卸载和清理的项目 |
| `--purge-data` | 同时清理 TablePlus 的应用数据、偏好设置、网页存储、Cookie、最近打开记录和窗口状态 |
| `--yes` | 跳过提示，适用于非交互执行 |
| `--lang en\|zh` | 指定输出语言 |

默认移除程序和缓存，保留已保存的连接、设置和本地历史。使用 `--purge-data` 前，可先导出需要保留的连接。钥匙串凭据、数据库文件、SSH 密钥、下载的安装包和已导出的连接仍会保留。 [TablePlus 连接导出说明](https://docs.tableplus.com/gui-tools/manage-connections)

清理路径参考了 [Homebrew 的 TablePlus cask](https://github.com/Homebrew/homebrew-cask/blob/HEAD/Casks/t/tableplus.rb) 和 [Mole 的 TablePlus 缓存规则](https://github.com/tw93/Mole/blob/ea27f4ea30e5c7f0948cbd6516ba9bed439614e8/lib/clean/dev.sh#L4658)。
