# PoB 2 国际服汉化 · Windows x64

`1.0-win.1` 提供简中、繁中、英文、中英双语和繁中英双语。默认中英双语，在程序内按 F8 选择语言并保存。构筑、设置和缓存使用程序自己的 `Profile`。本机只读 MCP 默认关闭，支持构筑读取、词缀检索、国际服交易查询和单件试穿。

这个目录包含 Windows 适配源码、构建入口和回归脚本。为便于复现已验证的版本，构建脚本使用 [0.28.0 便携版](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/releases/tag/v0.28.0)，与仓库根目录的开发版源码分开。

**构建还需要已在本机准备的 PoB2-Windows-Handoff-Offline 离线资源包。** 其中保留了对应版本的补丁、词典、模型、字形图集和测试资料。此仓库不包含该包、个人构筑或可下载的汉化成品。请勿将本机资料提交到公开仓库。

## 构建

使用 Windows x64、64 位 Python 3.11、Visual Studio Build Tools 的 MSVC x64 工具链和 Windows SDK、vswhere、.NET Framework 4.x 的 csc.exe、curl.exe。Python 仅使用标准库。以下命令从仓库根目录的 PowerShell 运行。将 `$src` 指向包含 `verify.py` 和 `SHA256SUMS.txt` 的离线包目录。

```powershell
$src = Join-Path $HOME 'Documents\ChatGPT\PoB2-Windows-Handoff-Offline'
py -3.11 -X utf8 -B .\windows-cn\build.py --handoff $src --package
if ($LASTEXITCODE) { throw 'Windows 构建失败' }
Get-FileHash -Algorithm SHA256 .\windows-cn\dist\PoB2-Bilingual-1.0-win.1-x64.zip
```

没有 py 启动器时，使用本机 Python 3.11 的可执行文件代替 `py -3.11`。安装了 uv 的环境也可用 `& (uv python find --offline 3.11) -X utf8 -B .\windows-cn\build.py --handoff $src --package`。

- 首次构建会获取上游 Windows 便携包和 [ONNX Runtime 1.22.1](https://github.com/microsoft/onnxruntime/releases/tag/v1.22.1)。已有文件可按 `portable.zip` 和 `ort.zip` 放到 `windows-cn` 目录，脚本校验 SHA-256 后复用。
- 构建核对交接清单，并在临时目录重放补丁。仅对已知的任务说明 `prompt.md` 摘要差异报警，其他输入不一致时停止。使用前请确认本机离线资料来自可信来源。
- 程序入口为 `windows-cn\app\PoB2 Bilingual.exe`。打包结果在 `windows-cn\dist`。既有目录和同名 ZIP 受到保护。再次构建可将 `--package` 改为 `--out app-next`，输出到新的同级目录。
- 首次测试应用时，复制一份国际服 PoB 2 XML 到 `app\Profile\Builds`，点击“返回”并打开构筑。另存新名称后再进行修改。

## 回归

使用新构建的干净副本，关闭其他已开启 PoB2 MCP 的实例。保持 `$src` 指向本机离线包。部分测试会在独立的 Win32 桌面启动真实窗口，需要图形桌面环境。

```powershell
$python = (py -3.11 -c "import sys; print(sys.executable)")
function Invoke-PobTest {
    & $python -X utf8 -B @args --handoff $src
    if ($LASTEXITCODE) { throw "测试失败 $args" }
}
Invoke-PobTest .\windows-cn\tests\matrix.py --only 05
Invoke-PobTest .\windows-cn\tests\matrix.py
Invoke-PobTest .\windows-cn\tests\matrix.py --suite
Invoke-PobTest .\windows-cn\tests\restart.py
Invoke-PobTest .\windows-cn\tests\window.py
Invoke-PobTest .\windows-cn\tests\window.py --fixture --report window05
Invoke-PobTest .\windows-cn\tests\offline.py
Invoke-PobTest .\windows-cn\tests\mcp.py
Invoke-PobTest .\windows-cn\tests\package.py
& $python -X utf8 -B .\windows-cn\tests\ime.py
if ($LASTEXITCODE) { throw '输入测试失败' }
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\windows-cn\tests\update.ps1
if ($LASTEXITCODE) { throw '更新测试失败' }
```

本版本在 Windows 验收时，五种语言下 49,180 项数值及 70 对重存 XML 与同版英文基线一致。两套真实窗口剧本共通过 333 个场景。交易授权和查询使用离线响应。隔离桌面的中文字符输入与退格已验证，输入法候选选词仍待确认，需单独查看 `ime-result.txt` 的 `candidateSelection` 字段。

[构建入口](build.py) · [Windows 适配](win/) · [本地 MCP](win/mcp/README.md) · [手动更新和回退](docs/UPDATE.md)
