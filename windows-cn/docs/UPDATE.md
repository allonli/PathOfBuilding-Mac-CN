# Windows 独立更新和回退

## 自动检查、构建、测试

已绑定本机更新器的版本会在启动及运行满 12 小时后自动检查上游 Windows 稳定版。点击左下角可手动检查。只查询官方 GitHub 仓库，更新检查不上传账号、设置或构筑。

1. 上游有新版本时，按钮依次显示检查中、构建中、测试中。可继续使用旧版。构建使用本机离线交接包、Python 3.11 和 Windows 编译工具。运行库不兼容、补丁冲突、校验失败或测试不通过均停止更新。
2. 出现“可以更新”时点开核对核心版本，可选择稍后。点“确认安装”后先保存构筑，再正常关闭程序。更新器会等待该目录的所有实例退出，校验候选文件，复制并核对整个 Profile，然后在原路径切换。不会强制退出或自动重新启动。
3. 程序目录下 cn/update-state.json 的 state 变为 installed 后，从原路径重新打开。左下角可核对版本。在安装完成前不要重复启动。旧版保留在同级的“原目录名.rollback-随机编号”目录。
4. 更新失败可点“重试更新”。诊断记录和测试结果在同级的“.原目录名-updates”目录。取消自动检查可在程序的 cn 文件夹中新建空文件 update-off，移除该文件即可恢复。关闭自动检查后仍可手动检查。

## 绑定与回退

本机已绑定的目录可直接使用。新解压的 ZIP 不携带任何本机路径或个人资料，需要按源码目录 README 准备本地资源和工具。请保持源码目录与安装目录分开，使用与运行包匹配且可信的源码。下面从含 auto_update.py 的目录运行。将路径改为实际安装位置。若没有 py 命令，可用 Python 3.11 的完整路径执行。

~~~powershell
$app = (Resolve-Path .\app).Path
$src = Join-Path $HOME 'Documents\ChatGPT\PoB2-Windows-Handoff-Offline'
py -3.11 -X utf8 -B .\auto_update.py --action bind --app $app --handoff $src
py -3.11 -X utf8 -B .\auto_update.py --action check --app $app
~~~

回退前保存并关闭应用，然后在同一源码目录执行以下命令。回退沿用你当前最新的设置和构筑，并保留回退前的程序副本。请保留相邻的回退目录及更新记录。若回退到不支持自动检查的旧版，可以继续从源码目录使用命令检查并安装。

~~~powershell
py -3.11 -X utf8 -B .\auto_update.py --action rollback --app $app
~~~

## 无绑定时使用本地 ZIP 并列安装

1. 记下当前程序目录。先保存构筑并关闭此版本，再把完整 ZIP 放在本地磁盘。另从可信交付记录取得对应的 64 位十六进制 SHA-256。单独计算下载文件的摘要无法验证来源。
2. 在**旧版**程序根目录打开 PowerShell。下例适用于本机 Windows PowerShell 5.1，执行策略只影响这次命令。根据提示输入 ZIP 绝对路径和独立取得的摘要。

```powershell
$zip = Read-Host '本地完整 ZIP 路径'
$sha = Read-Host '交付记录中的 SHA-256'
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Install-Update.ps1 -ZipPath $zip -Sha256 $sha
```

3. 成功会打印新版与旧版的启动路径。打开新版 `PoB2 Bilingual.exe`，核实语言、设置和构筑列表。使用 MCP 时从设置重新复制配置，客户端程序路径已经变化。
4. 更新程序只接受 `windows-private` 通道、根目录直接包含程序的 ZIP。程序会把旧版 `Profile` 完整复制到同级新目录，保留原目录，不会联网或自动启动。若使用过自定义外部构筑路径，该设置仍指向原路径，外部文件不会随包复制。不要把升级后的私人目录再次作为测试包分发。
5. 失败时根据报错关闭正在运行的旧版、核对摘要或重新获取完整包。默认目录为 `PoB2-Bilingual-版本号`，如果已存在，可以在命令末尾加 `-TargetName 'PoB2-复测'` 指定未使用的同级目录名。脚本不会覆盖已有目录。
6. 要回退，关闭新版并启动旧目录中的程序。旧版保留升级时的资料副本。新版保存的改动不会自动回写，应先用独立文件名备份需要保留的构筑。
