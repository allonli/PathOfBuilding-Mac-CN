# Windows 与 macOS 共用汉化代码

建议在同一个仓库维护词表、汉化、搜索和计算回归测试。每次锁定一份官方核心，并行生成 Windows x64 和 macOS arm64 两个安装包。两端验证通过后，在同一个 GitHub Release 发布。当前 Mac 与 Windows 仍独立更新。

## 0.28.1 实测

对照 [Windows 工程 66e94da](https://github.com/allonli/PathOfBuilding-PoE2-CN/tree/66e94da83c6290265452ac2473d5e9515121d751/windows-cn) 和本仓库的 1.0.1，两端都使用[官方提交 60e8e7c](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/commit/60e8e7c4b761f12421c6b883e17cf6fa7a94ab65)。在 Mac 临时目录校验 Windows 离线交接包，调用 Windows 构建代码重放公共补丁，再运行按键、显示和词条补充三个适配步骤。在 Mac 上用官方 Windows 0.28.0 便携包重放了 11 项更新，Windows 工程的 7 项核心更新测试通过。本次未在 Windows 编译或启动程序。

| 核对项 | 结果 |
| --- | --- |
| 官方核心 | 1,970 个共用文件的清单摘要相同，其中 684 个逐字节相同、1,286 个仅换行符不同。Windows 另有 146 个运行库文件 |
| 基础词表 | 17,186 条词条、1,615 行繁简转换及两份各 4,335 行的天赋表逐字节一致 |
| 平台适配前的补丁 | 51 个输出中 49 个一致。差异在启动入口 `mac_entry.lua` 和 `Launch.lua` 的检查间隔。上游修改过的 `Classes/ImportTab.lua` 已成功重放 |
| 平台适配前的资源 | 21 份 Lua 源文件与生成的 `atlas.lua` 全部一致 |
| 三项适配后 | 改动了 `input.lua`、`display.lua`、`tree.lua`、`breakdown.lua` 和 `modtable.lua`。完整 Windows 打包还会修改库加载、更新入口和 MCP |

## 1.0.2 如何共用汉化

Mac 的官方源码保留在磁盘上，汉化片段单独打包。每次加载模块时，按上下文匹配并在内存应用。用相同版本的 Windows 官方文件做了对照，统一换行符后，50 个文件的 496 处改动都能匹配，生成的代码与 Mac 汉化构建副本完全一致。此项只验证匹配与替换，包含 Mac 路径和快捷键的代码仍须按平台适配。

在 Mac 上用 Windows 交接包的 14 个场景与同版英文核心对照，五种语言共核对 49,180 项数值和 70 对存档，结果一致。这些数据不能替代 Windows 原生窗口和输入法测试。

## 分工

| 共用部分 | 按平台保留 |
| --- | --- |
| 官方版本和固定提交、公共 Lua 补丁、简繁词表、拼音索引、数值与 XML 对照 | Windows 英文便携包和 macOS 运行库分别校验，各自过滤平台文件 |
| 搜索、交易、计算明细、离线翻译算法及模型、MCP 业务方法与 JSON 格式 | Mac 使用 AppKit、Command / Option、动态库和本地套接字。Windows 使用 Win32、Ctrl / Alt、DLL 和命名管道 |
| 稳定版筛选、版本规则、发布说明、下载校验原则 | Mac 直接运行 PoB 官方增量更新，保留独立用户目录。Windows 目前由本机编译更新，保留 Profile 和上一个版本 |

## 最短迁移路径

1. 保留现有 Mac 发布仓库和 `cn-v` 标签，减少已安装客户端的迁移成本。引入 Windows 工程的 `windows-cn/` 适配代码和测试，保留上游开发版源码在原仓库。把通用汉化文件移到共享目录，让两端引用。
2. 去掉 Windows 对私人交接包及固定 Mac 1.0 补丁摘要的依赖。用可公开、固定摘要的资源复建词典、模型和字形。核对许可和署名，仅将合成或脱敏用例用于公开回归。把 Windows 补充的技能词条等通用修正移回共享层。分别处理快捷键、路径和翻译失败时的显示差异。
3. 统一版本清单，记录双语版号、构建号、核心版号和官方提交。去掉 Windows 界面写死的 `1.0`。一个检查任务生成计划，两台原生构建机并行打包。分别与同版英文核心对照五种显示模式下的数值和存档，再测中文输入、搜索、MCP、更新和回退。Windows 交互测试需要可用的桌面会话。
4. 两端构建通过后向同一份发布草稿上传 `PoB2-Bilingual.zip` 和独立命名的 Windows x64 包，核对摘要后一起发布。保留现有 Mac 包名、地址及供旧版迁移的 `PoB2-Bilingual.json`。Windows 可先把启动、用户目录和运行库适配移出官方文件，再像 Mac 一样直接跟随官方核心清单。
5. 分开验证核心热修复和纯汉化修订。核心更新验证无版本标签、损坏文件、取消重试和保留设置。汉化修订验证两端安装包及升级迁移，单端未通过时保留此前发布。两端可以同时提供新版安装包，看到核心更新的时间取决于各自的启动时间、网络和检查间隔。

相关代码见 [Mac 发布计划](../macos/cn/release.py)、[Mac 更新入口](../macos/mac_entry.lua)、[汉化加载](../macos/cn/overlay.lua)、[Windows 构建](https://github.com/allonli/PathOfBuilding-PoE2-CN/blob/66e94da83c6290265452ac2473d5e9515121d751/windows-cn/build.py) 和 [Windows 更新器](https://github.com/allonli/PathOfBuilding-PoE2-CN/blob/66e94da83c6290265452ac2473d5e9515121d751/windows-cn/auto_update.py)。
