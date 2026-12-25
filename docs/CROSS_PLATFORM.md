# 双平台维护

两端以 [shared/version.json](../shared/version.json) 中的 `core` 和 `upstream` 确定同一版官方 PoB。源码从 [PathOfBuildingCommunity/PathOfBuilding-PoE2](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2) 的固定提交取得。计算和存档保留英文标识。旧 Windows 工程只迁入桌面集成与测试，不在本仓库复制另一份官方代码树或个人资料。

| 范围 | 共用实现 | Mac | Windows |
| --- | --- | --- | --- |
| 汉化与搜索 | `shared/` 下的 Lua、词典、简繁转换、拼音、中文图集与离线翻译 | 加载时匹配片段，官方文件保留原样 | 打包时把同一批改动应用到干净的便携包 |
| 输入与快捷键 | 中文编辑和搜索规则 | 处理 macOS 组合输入与 Command、Option | GLFW 字符回调、Ctrl、Alt |
| 只读 MCP | 构筑、物价和试穿方法及 JSON 协议 | 本机 Unix 套接字 | 同用户命名管道 |
| 更新 | `shared/packages.lua` 选择平台，校验正式版本和摘要格式 | 保留原生核心增量更新，另用 Swift 安装双语版 | PowerShell 校验预编译包、复制个人资料并同盘切换 |
| 发布 | `shared/distribution.py` 验证版本、文件与两端一致性 | `PoB2-Bilingual.zip` | `PoB2-Bilingual-Windows-x64.zip` |

## 同一次构建

1. 在 Mac 按[工作流](../.github/workflows/bilingual.yml)校验并解压 `cn-v0.3.3` 基础包。它提供 Mac 运行库、基础词典与离线模型。保留这个历史附件，使用固定 SHA-256 校验。用 `shared/release.py stage` 从固定提交整理官方核心，或使用相同版本的本地核心。
2. 运行 `python3 -B macos/build-cn.py --seed "build-cn/base/PoB2 Bilingual.app" --core build-cn/core`。构建会重新编译两端共用的翻译服务的 Mac 版本，生成 Mac 应用与 `build-cn/PoB2-Resources.zip`。首次获取 ONNX Runtime 头文件遇到网络故障时会改用 GitHub 文件接口，两个入口使用同一份固定摘要。校验失败时停止构建。本机生成的单平台 JSON 仅用于 Mac 自测，不能发布。
3. Windows 检出同一提交，将资源包放到相同位置，按 [Windows 构建步骤](../windows/README.md)编译和验收。资源包含源码指纹和逐文件摘要，修改共享源码后必须重新生成。工作流一并传递官方原始清单、同一提交下 `build-cn/core` 里的 Lua、JSON、根目录文本和两个测试入口，保留相对路径。Windows 按原始清单验证补丁，仅单独下载缺少的文件。不要传递已改成 Mac 平台的清单，不要打包个人 XML、Profile、授权和本机交接目录。
4. 将两个 ZIP 放到同一个 `build-cn` 目录，运行 `python3 -B shared/distribution.py build-cn`。该命令会核对两个应用的版本、官方提交、安装器、共用模块、词典、图集、模型和资料目录，再生成正式的 `PoB2-Bilingual.json` 和 `SHA256SUMS`。
5. 按[验收剧本](ACCEPTANCE.md)完成正常路径及失败恢复。正式发布应包含两份安装包、正式 JSON 和校验文件。在草稿中核对四个文件的 GitHub SHA-256 后一起发布。任一平台失败都保留上次正式版本。

## 版本与升级

- `version` 是三段式双语版号，`build` 每次递增。词表、界面、应用和安装逻辑变化时，将 `localization` 设为新 `build`。只跟进官方核心时保持 `localization` 不变，Mac 就能沿用官方差异下载。
- `cn-v<version>` 指向经过验证的源码。两端选择内置仓库的正式清单，以明确的文件名定位本平台安装包。Mac 1.0.1 会核对清单中的历史仓库地址，保留它的兼容字段。统一版自行拼装下载地址。
- Mac 1.0.2 没有整包检查功能，1.0 严格校验旧 API 地址。需要时下载一次 Mac ZIP。Windows 旧开发者绑定只会跟进官方核心。旧版的迁移脚本仍可安装新版并保留 Profile，详见[迁移与回退](../windows/docs/UPDATE.md)。
- 整包检查只接受正式发布。失败时可重试，应用退出前不接管存档。安装后必须收到新版本启动确认。程序提前退出时尝试回退，不强制结束仍在运行的应用。

## 发布流程

已有的 [Update canary](../.github/workflows/update-canary.yml) 每小时检查上游。读取官方清单失败时会通过 GitHub Contents API 读取同一提交。相关发布文件的推送只触发检查。手动运行 [PoB2 Bilingual](../.github/workflows/bilingual.yml) 时可选择 `check` 验证当前提交、`auto` 跟进官方稳定版、`publish` 发布当前版本。部署在仓库的 `master` 分支上。构建任务只具备读取权限，发布任务只接收经验证的成品。

GitHub 首次构建使用与原项目一致的 Apple Silicon 环境 `macos-15`。如果任务因等待构建机超时，可在原运行记录中选择「Re-run failed jobs」，重跑时改用 `macos-latest`。两次都需通过原生构建和校验，排队失败时不发布。

如果上游改变了 Windows 原生运行库、汉化入口或官方文件结构，构建会中止，需复核后再发布。若已创建标签而上传中断，核对标签和草稿后用 `publish` 重试。上传操作不得覆盖已公开的正式版本。
