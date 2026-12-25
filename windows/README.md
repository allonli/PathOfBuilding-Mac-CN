# Windows x64 构建与验收

使用与 Mac 同一提交的 [共享代码](../shared/)、[版本](../shared/version.json) 和 `build-cn/PoB2-Resources.zip`。资源由 Mac 打包脚本生成，包含字形、词表和量化离线模型。CI 会自动传递，不包含用户构筑和授权。安装与回退见 [UPDATE.md](docs/UPDATE.md)。

## 构建

需要 Python 3.11 或以上、Visual Studio C++ x64 编译工具和 Windows SDK、.NET Framework 4.x、Windows PowerShell 5.1 和 curl.exe。以下命令从仓库根目录执行。首次构建会校验官方便携包、固定上游提交与 ONNX Runtime。使用全新工作目录，若应用目录或成品已存在，先保留旧目录，防止覆盖用户资料。

```powershell
python -X utf8 -B windows/build.py --package
python -X utf8 -B windows/tests/test_upstream.py
python -X utf8 -B tests/check_resume.py
python -X utf8 -B windows/tests/public.py --core build-cn/core
.\windows\tests\update.ps1 -AppFolder windows/app
python -X utf8 -B windows/tests/update_window.py
python -X utf8 -B windows/tests/window.py
```

手动交接时可将 Mac 的 `build-cn/core` 中的 Lua、JSON 及根目录的 TXT 和 Markdown 文件按原路径放到资源包旁的 `core` 目录。Windows 根据自己的官方清单逐个校验补丁，缺少的文件从固定提交下载。上游临时繁忙时最多重试三次。文件不匹配时构建中止，请核对两个平台的官方提交和本地缓存。

`public.py` 需要同一官方提交的 `HeadlessWrapper.lua` 和 `_SimpleGraphic.def.lua`，放在 `build-cn/core` 下。它在交付 ZIP 的临时副本里比较三套合成剔骨构筑和五种语言，使用 Windows 便携包搭载的 LuaJIT。桌面测试需要可用的图形会话。只在隔离桌面操作目标程序。

输出为 `windows/dist/PoB2-Bilingual-Windows-x64.zip`。发布前复制到 `build-cn`，与同版 Mac ZIP 一起运行 [统一检查](../docs/CROSS_PLATFORM.md)。不要打包已运行过的程序目录。

## 可选的本机构筑回归

保留早期离线资料的维护者可以给下列脚本传入 `--handoff` 指定包含去标识化样本的目录。该资料仅用于附加测试，公共构建和发布不依赖它。

```powershell
python -X utf8 -B windows/tests/matrix.py
python -X utf8 -B windows/tests/matrix.py --suite
python -X utf8 -B windows/tests/window.py --fixture
python -X utf8 -B windows/tests/restart.py
python -X utf8 -B windows/tests/mcp.py
python -X utf8 -B windows/tests/offline.py
python -X utf8 -B windows/tests/package.py
```

保留旧版 `windows-private` 安装通道字段，供原有便携版迁移脚本核对。新版从统一正式清单选择 Windows 文件，安装时检查 SHA-256、目标版本、运行状态、解压路径和资料目录。
