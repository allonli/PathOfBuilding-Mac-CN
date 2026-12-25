# 更新与回退

## 从旧版迁移

1. 保存构筑，关闭要迁移的程序。下载同一正式版本的 `PoB2-Bilingual-Windows-x64.zip` 和 `SHA256SUMS` 到「下载」。不要将 ZIP 直接解压覆盖旧目录。
2. 在旧版 `PoB2 Bilingual.exe` 所在目录打开 Windows PowerShell。检查文件来自项目的正式发布页，运行下列命令。若下载文件不在默认目录，请改第一行。

```powershell
$folder = Join-Path $HOME 'Downloads'
$zip = Join-Path $folder 'PoB2-Bilingual-Windows-x64.zip'
$line = Get-Content -LiteralPath (Join-Path $folder 'SHA256SUMS') | Where-Object { $_ -cmatch '^[0-9a-f]{64}  PoB2-Bilingual-Windows-x64\.zip$' }
if (@($line).Count -ne 1) { throw '无法识别校验文件' }
$hash = $line.Substring(0, 64)
if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash -ine $hash) { throw '文件校验失败' }
.\Install-Update.ps1 -ZipPath $zip -Sha256 $hash
```

3. 脚本会在旧目录旁创建新目录，复制 `Profile`，保留旧版。如果目标已存在，请先检查此前安装的目录。打开新版，核对左下角版本、语言、构筑列表和关键数值。桌面快捷方式应指向新目录。移动程序后重新复制 MCP 配置。
4. 如果旧包缺少脚本、系统策略禁止执行脚本或安装目录不可写，可手动校验并完整解压到新目录。首次启动前复制旧版整个 `Profile`，不要复制旧的 `cn`、`Launch.lua` 或程序文件。自定义构筑目录的用户请核实路径和访问权限。不要公开含授权的设置文件。

## 日常使用

统一版默认在启动时和每小时检查一次。可在 F8 设置里关闭自动检查，也可点左下角或按 Ctrl+U 手动检查。需要 Windows 自带的 PowerShell 5.1、curl.exe 和可写的本机目录。普通用户无需 Python、编译器或旧版开发者绑定。

- 检查与下载在后台进行。看到「更新就绪」后可点「稍后」，继续使用当前版本。
- 点「确认安装」后，先保存构筑，再正常退出。程序会在退出后复制最终的 `Profile`，同盘切换目录并自动打开新版。原目录会保留为旁边的 `PoB2-Previous-…`。
- 网络中断或校验失败时点击「重试更新」。如校验持续失败，检查网络、磁盘空间和脚本策略，或按上面的手动方式升级。不会自动关闭正使用的窗口。
- 若新程序在首帧前退出，辅助程序会尝试恢复旧目录。如新版仍在运行但未能确认启动，请先另存构筑并手动退出，再检查备份。手动回退时打开备份目录中的程序即可。备份反映的是升级时的构筑，回退前请另存升级后改过的 XML。
