# PoB2 Bilingual for Mac

**仅支持《流放之路 2》国际服。** 简体中文采用与国服一致的文本，繁体中文采用国际服用词。选择简中只切换显示和搜索，不支持国服账号或角色导入。

**[下载 Mac 独立版](https://github.com/allonli/PathOfBuilding-Mac-CN/releases/latest/download/PoB2-Bilingual.zip)** · [最新版本与校验值](https://github.com/allonli/PathOfBuilding-Mac-CN/releases/latest) · [MCP 只读接口](docs/MCP.md)

**双语版 1.0.1** 跟进 [PoB 2 核心 0.28.1](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/commit/60e8e7c4b761f12421c6b883e17cf6fa7a94ab65)，修复没有发布标签时漏掉官方补丁的问题。应用版本和核心版本分别编号，仓库当前使用的版本见 [version.json](macos/cn/version.json)。

0.28.0 [修正了部分技能的双持命中次数](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/pull/2995)。例如「剔骨」会计入双手分别造成的命中。同一构筑的估算秒伤可能翻倍，升级工具不会改变游戏内伤害。比较换装收益时请在同一核心上重算两套构筑。

解压后将 `PoB2 Bilingual.app` 拖入「应用程序」。不需要 Windows 或预装英文版，可与英文版共存。此社区构建使用本机临时签名，未经 Apple 公证。仅支持 Apple Silicon。

需要 macOS 13.3 或更高版本。首次启动默认显示中英双语。打开左下角 **Options 设置 → 语言**，选择 **中文、英文、中英双语、中文(繁)、中(繁)英双语**，点击 **Save 保存**。取消会保留原设置。也可以按 F8（部分 Mac 需同时按 Fn），用上下键选择，回车保存或按 Esc 取消。

## 更新双语版

1. 从 0.x 升级时先保存构筑、退出双语版，下载上面的 ZIP 并替换「应用程序」下同名应用一次。英文版继续独立更新。
2. 已安装 **1.0** 时，可直接按 **⌘U** 跳过旧版 12 小时的检查间隔。从 **1.0.1** 起，默认每次正常启动检查一次，保持打开时每小时检查一次。安装后自动重开会跳过一次检查。按 F8 可关闭「自动检查双语版更新」并保存。手动检查可用左下角「检查更新」或 ⌘U。检查只访问 GitHub，不上传个人构筑。
3. 有新版时选择「下载」或「稍后」。下载后检查文件大小、正式发布记录的 SHA-256、软件包标识、版本、核心清单及本地签名。选择「退出后安装」，保存构筑并正常退出，程序会替换应用后自动重开。左下角可核对版本。
4. 1.0.1 优先读取正式包旁的 [更新清单](https://github.com/allonli/PathOfBuilding-Mac-CN/releases/latest/download/PoB2-Bilingual.json)，无需 GitHub 账号。清单不可用时回退到 GitHub Releases API。两条通道分别遵守限流时间。网络或校验失败时保留现有应用，可按 ⌘U 重试。1.0 只能使用 API，若出现限流请等提示时间后重试。
5. 新版启动后在首帧确认前退出，会自动换回旧版。如果启动一直没有响应，更新程序不会强行关闭窗口。正常安装后，上一份应用在 `~/Library/Application Support/PathOfBuildingMacPoE2CN/Updates/Previous.app`。手动恢复时先退出双语版，将备份复制为「应用程序」中的 `PoB2 Bilingual.app`。跨卷或无写入权限时请手动安装。

## 使用范围

- 打开 **装备 → 在交易网站搜索装备**。赛季、通货、搜索说明、权重和评分明细按语言显示。价格保留数量和完整单位，例如「2200 神圣石」。必选和排除词缀支持简繁中文及英文检索。
- 在 **设置 → MCP 只读接口** 勾选并保存后，可信的本地客户端可读取当前构筑、检索词条、通过 PoB 搜索国际服装备、预览单件替换。默认关闭。[连接方式、JSON 示例和隐私说明](docs/MCP.md)

- 普通文本框和下拉搜索支持 macOS 中文输入法、粘贴、按字退格。笔记和构筑名称保留输入的简繁字形。数字框等受限字段仍遵守原有格式。
- 五种界面语言均可用简体、繁体或英文检索。计算页搜索 `暴击` 高亮匹配行，装备库可按名称或词缀筛选，搜 `狂热之弓` 和 `盲信之弓` 可找到同一底材。空格分隔多个关键词，如 `混沌弓 投射物`。制作装备时可直接在底材和词缀下拉框里输入中文。特殊传奇词缀缺少整句译文时，按已有的中文术语检索。
- 配置、对比、天赋属性、涂油和召唤物选择也支持中文查询。技能可加中文标签，如 `剔骨：近战`。搜索使用本地索引，选中后仍使用原始游戏数据。
- 技能、辅助宝石、天赋、装备、职业、属性侧栏和常用界面使用本地简繁中文词表。技能、天赋和物品库的名称支持简体、繁体和拼音检索。可以在技能搜索框试试 `剔骨`、`tigu`、`tg` 或 `Eviscerate`。
- 繁中模式使用原始词表中的国际服名称，并按类别补入 [繁中天赋树](https://poe2db.tw/tw/passive-skill-tree/)、[技能](https://poe2db.tw/tw/Skill_Gems)与[辅助](https://poe2db.tw/tw/Support_Gems)译文。例如「行者」显示为「僧侶」，「狂热之弓」显示为「盲信之弓」。缺少地区译文的界面和说明使用简中转繁体。
- 中文模式下，计算明细、天赋悬停、物品属性和装备对比优先使用本地词表及模板。数值来自当前构筑，保留范围、符号和小数。词表结合 [PoE2DB](https://poe2db.tw/cn/passive-skill-tree/)、[WebPoB](https://github.com/zhnpeng/WebPoB) 和人工补充译文。详见[来源和许可](macos/cn/licenses/SOURCES.txt)。
- 导入角色时，平台下拉框按语言显示「流放之路 2」或「流亡黯道 2」。保留玩家名与自定义赛季名，职业、等级和已知赛季分别显示。若账号资料未公开，处理后可重新点击「开始」。授权过期时会重新显示授权按钮。
- 技能页左侧、主技能下拉框和计算页的技能组悬停共用同一份提示。来源、主动技能和辅助宝石名称、基础等级、加成、品质及未生效原因分别显示。计算页的技能标签、条件、来源和增益逐项翻译，切换语言后重新计算明细表的列宽。
- 计算页的晕眩门槛明细会标明来自天赋的基础值。「宝石爱好者」的辅助宝石计数按红、绿、蓝三种颜色显示。点燃、流血和中毒的计算明细会列出异常状态的叠层、平均取值和秒伤范围。
- 宝石说明优先整句匹配[效果模板](macos/cn/gemstats.tsv)，再按窗口宽度换行。保留「构筑助手暂不支持」标记，表示核心尚未实现该效果。部分装备名和背景引言使用人工译名。
- 在 **配置 → 自定义词缀 → 加词缀** 中，可混合简繁中文和英文原文搜索。添加后显示译文，点击编辑时显示可供核心解析的英文原文。离开输入框即可回到译文。数值会按中文语序填入[词缀模板](macos/cn/modlines.tsv)。
- 缺少译文时，内置的 [OPUS-MT 英译中模型](https://huggingface.co/Xenova/opus-mt-en-zh) 在后台翻译，首次可能短暂显示「正在翻译…」。翻译不联网，不需要密钥，不另起常驻服务。缓存只在本次运行内有效，最多保留 2048 条。机器翻译可能误解游戏机制。若模型不可用或译文未通过数字等检查，会出现中文提示，可按 F8 切到双语查看原文。
- 中文模式保留用户输入的构筑名、笔记、链接、导入码、快捷键和颜色值。双语模式在空间有限处使用简称或单语。英文模式沿用原文。
- 计算、构筑 XML 和复制的装备文本沿用英文数据。导入装备请使用英文物品文本。原版的构筑可通过分享码导入，或将 XML **复制**到双语版的 Builds 目录。
- 与英文版分别安装，使用独立的应用标识 `me.allon.PoB2Bilingual`。默认数据目录为 `~/Library/Application Support/PathOfBuildingMacPoE2CN/`，构筑在 `Profile/Builds/`，设置在 `Profile/Settings.xml`，语言在 `language`。不会自动迁移英文版账号、缓存或存档。
- 基于 Mac 移植版 mac-v0.1.4。双语版的核心、翻译和本地工具随经过测试的整包一起安装，避免上游增量更新覆盖本地化脚本。

## 实机界面

点击图片可查看完整尺寸。示例使用演示构筑。

| 五种显示模式 | 繁中和英文同屏 |
| --- | --- |
| ![语言菜单](docs/screenshots/settings.png) | ![双语装备提示](docs/screenshots/dual.png) |
| **天赋效果** | **技能说明** |
| ![天赋悬停](docs/screenshots/tree.png) | ![风舞者](docs/screenshots/wind.png) |
| **装备和词缀** | **计算页中文检索** |
| ![稀有模板](docs/screenshots/items.png) | ![暴击高亮](docs/screenshots/search.png) |

## Mac 快捷键

保留原来的 Ctrl 操作，同一操作也可以用 ⌘ Command。Alt 对应 ⌥ Option。左右修饰键均可用。系统截获的组合键不会传入程序。

| 操作 | 快捷键 |
| --- | --- |
| 天赋或装备页显示或隐藏属性差异 | ⌘D 或 Ctrl+D |
| 打开天赋或装备页 | ⌘1 或 ⌘3，亦可用 Ctrl 替代 ⌘ |
| 聚焦当前页的搜索框 | ⌘F 或 Ctrl+F |
| 手动检查双语版更新 | ⌘U 或 Ctrl+U |
| 在天赋树上切换主树与武器组 | 按住 ⌥ 滚动 |
| 放大或缩小天赋树 | 按住 ⌘ 或 Ctrl 左击或右击 |

## 本地构建

需要 Xcode Command Line Tools 和 Python 3.9 或以上版本。有两种构建方式。

- **公开材料构建**。按 [双语版工作流](.github/workflows/bilingual.yml) 的打包步骤，校验并解压 cn-v0.3.3 的公开 ZIP，用 `macos/cn/release.py stage` 整理 [version.json](macos/cn/version.json) 中 `upstream` 固定的上游提交。源码下载地址为 `https://codeload.github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/tar.gz/<upstream>`。将解出的应用传给 `macos/build-cn.py --seed`，整理后的核心目录传给 `--core`。构建会复用基础词典、模型和 Mac 运行库，再应用仓库内的词表与补丁。可在没有英文应用和私有词表的机器上运行。
- **本地词表构建**。先安装并启动英文版，确认核心与 `macos/cn/version.json` 的 `core` 一致。脚本只在暂存目录修改 Lua，首次构建会下载并校验模型及 ONNX Runtime，缓存到 `build-data/translation/`，之后可离线构建。

将 Poe2Glossary 的 `affix-study/data/` 中的 `glossary.csv`、`glossary-metadata.json`、`skills.json`、`sentences.json` 放到本仓库的 `build-data/`，或构建时用 `--data` 指定目录。私有快照与构建产物均由 Git 忽略。人工补充词条放在 [supplement.tsv](macos/cn/supplement.tsv)。

```sh
python3 -B macos/build-cn.py
python3 -B tests/test_release.py
python3 -B tests/check_update.py
python3 -B tests/compare_dps.py
python3 -B tests/check_window.py
python3 -B tests/check_mcp.py
```

解压 `build-cn/PoB2-Bilingual.zip`，把 `PoB2 Bilingual.app` 拖入「应用程序」。构建可用 `--base` 和 `--core` 指定其他英文应用和核心目录。对照测试用 `POB_TEST_CONTENTS` 和 `POB_TEST_CORE` 选择参考应用的 Contents 和英文核心，默认使用已安装英文版。在临时目录对比普通剑、魔法剑和双持三组剔骨测试，检查五种显示模式的命中、整轮伤害、秒伤与存档 XML。

## 跟进上游正式版

[Update canary](.github/workflows/update-canary.yml) 计划每小时第 17 分钟运行，也会在 master 更新发布流程或版本文件时运行。它调用[双语版工作流](.github/workflows/bilingual.yml)，先读取官方 master 提交号，再从该提交读取 `manifest.xml` 的稳定版本。版本提高时自动递增双语版补丁号和构建号，按同一提交取源码。即使官方没有创建 Release 或同名标签，也能跟进热修复。相同版本不会重复发布。

Mac 构建机检查架构、文件摘要和补丁定位，运行签名、计算、语言、原生窗口和 MCP 测试。通过后才提交版本、创建标签、向草稿上传 `PoB2-Bilingual.zip` 和 `PoB2-Bilingual.json`，分别核对 GitHub 的 SHA-256 后再同时公开。手工发布也须保留两个原始文件名。构建失败或排队时继续提供旧版。版本提交后上传中断，下次自动检查会优先补发该补丁。标签指向冲突或版本跳号会停止发布，需人工核查。GitHub 排队、限流和本地检查间隔都可能延迟更新。

维护者可在 Actions 手动运行 PoB2 Bilingual，`check` 仅验证，`auto` 检查上游，`publish` 发布当前源码声明的版本。若发布中断，请先核对标签指向和草稿，再以 `publish` 重试。工作流只在本仓库 master 发布，依赖公开基础包和 GitHub Actions。请保留 cn-v0.3.3。GitHub 可能在公开仓库连续 60 天没有活动后[暂停定时工作流](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/disable-and-enable-workflows)，可在 Actions 中重新启用 Update canary。

[Windows 与 macOS 共用代码调研](docs/CROSS_PLATFORM.md) 记录了两端的实测差异和迁移建议。当前工作流只发布 Mac 包。

## 窗口验收

升级验收使用上一版的真实安装。备份存档并确认自动检查已开启，在检查间隔到期后启动，核对新版本提示。选「稍后」后应仍能使用旧版。再次检查，选「下载」，等校验完成后选「退出后安装」，保存并正常退出。确认程序自动重开，左下角版本、核心清单及构筑均正确，上一版已备份。按 ⌘U 应提示已是最新版。用 `tests/check_update.py` 在临时副本验证损坏包会被拒绝。

原生窗口测试在临时目录解包，使用隔离的配置和存档运行，模拟窗口内部鼠标位置，向窗口的 macOS 文本输入接口发送预编辑和提交事件，检查提交绘制的文字。粘贴测试使用隔离内容，保留系统剪贴板。需要已登录的图形桌面。

要复测已有的剔骨构筑，运行下列命令并将文件名替换为本地存档名。脚本去掉临时副本中的角色导入记录、笔记和组队信息，对照英文版与五种语言的数值和导出文档。简繁模式会检查实际技能、装备、已点天赋、属性侧栏和计算明细，再启动原生窗口逐组、逐颗悬停。导入流程使用模拟接口响应，不需要登录。测试结束自动清理临时副本，并核对原文件内容未变。

```sh
python3 -B tests/check_build.py "$HOME/Library/Application Support/PathOfBuildingMacPoE2CN/Profile/Builds/构筑名.xml"
```

1. 打开独立版新构筑，进入设置，选中文并保存。逐一打开九个页签，确认「笔记」「对比」和计算页右侧的「技能击中伤害」「主手暴击率」等均为中文。
2. 在装备库的稀有模板中悬停于「+4 混沌弓，狂热之弓」，核对总秒伤 245.6、等级 79、敏捷 163、五条词缀及装备前后差异。再到天赋树悬停于「感电几率」，核对「感电几率提高 15%」与路径提示。
3. 悬停于侧栏「暴击率」，检查基础值和百分比两行均为公式。再移到「实际暴击率」，检查命中率和暴击确认判定。
4. 在装备和天赋页快速按下并松开 ⌘D，确认属性差异消失。用 Ctrl+D 恢复。按住 ⌥ 上下滚动，确认武器组切换并还原，天赋树没有缩放。
5. 打开语言下拉列表，试选中文(繁)并取消，确认仍为简中。依次保存英文、中英双语、中文(繁)与中(繁)英双语。核对「盲信之弓」和「集風」的单语与双语标题，退出重开检查语言保留。按 F8 可切回中文。
6. 在导入页确认已授权，展开平台菜单，核对选中项和列表均为「流放之路 2」。选择后点击「开始」，依次模拟空列表和资料未公开，确认可重试。再选择赛季和角色，核对名字、升华与等级。点击「装备和技能」，遇到缺少数据的响应时核对构筑未变。重试导入有效样例，确认显示「已导入装备和技能」。
7. 在计算页展开「计算模式」，悬停「有增益」并核对四种模式的说明。按 Esc 收起后悬停「主手秒伤修正」的闪电列，检查「敌人配置」「受到的诅咒效果」及对应数值没有重叠。双持构筑还可检查「副手总提高幅度」的技能类型与生效条件。
8. 在配置页点击「加词缀」，悬停首行查看来源。搜索「无此词缀」，确认无法添加。改搜「深渊耗散 冰霜」，添加后核对抗性的负号和百分比，撤销后应还原原有词缀。
9. 在技能页悬停「近战二阶」，核对近距离伤害加成和衰减距离属于同一条说明，并检查「主」「辅」筛选按钮。装备页悬停「玄锋」，查看插槽、绑定词缀和装备对比。
10. 载入带有「噬血之刃」和「吞灵二阶」的构筑。分别在技能页左侧、主技能菜单和计算页悬停同一组，检查来源、等级和品质一致。悬停「剔骨」的品质框，确认每消耗一个狂怒球打击次数 +1。切换繁中复测，再切回简中。
11. 打开已有构筑的计算页，按 ⌘F 输入「暴击錯」，退格一次后只剩「暴击」，暴击相关行高亮。清空后到装备页选择稀有模板，搜「狂热之弓」，确认出现「+4 混沌弓」。若两个装备库同时显示，直接点击下方稀有模板的搜索框。在配置页打开「加词缀」，搜「无此词缀」应无法添加。清空后按 ⌘V 粘贴「深渊耗散 冰霜」，确认出现冰霜抗性 -13% 且可添加。取消弹窗，到笔记输入「简繁測試：暴击與閃電，龘」，核对字形和标点。

12. 装备页打开交易搜索，展开赛季列表，悬停「查找升级」，展开通货列表，选择词缀并检查结果的名称、价格、百分比和评分明细。取消后重新进入，确认切换语言不会修改查询内容。没有授权时可先通过 PoB 登录。
13. 按 F8 勾选 MCP 后取消，确认仍关闭。重新勾选，复制配置，保存并连接客户端。读取当前构筑，对照等级、主技能和装备。重启后确认恢复。关闭并保存，客户端应提示启用，重新开启后可恢复连接。测试脚本在临时目录使用离线交易样本，不会购买物品。
14. 按 F8，取消勾选自动检查后点取消，重新打开设置确认未生效。再关闭并保存，重开应用确认保留。手动检查应显示当前双语版和核心版本。断网重试应收到网络提示，恢复连接后可重新检查。有更新时先点「稍后」再检查，下载并在正常退出后安装，核对重启后的版本、语言与构筑。损坏的包应被拒绝，新版启动即退出应恢复旧版。

## 上游 Mac 移植版

以下为原项目说明。下载链接和应用内更新功能适用于英文原版。

Unofficial macOS port of Path of Building, an offline build planner for Path of Exile.

## Features

* Faithful port of Path of Building to macOS, with a focus on performance and user experience
* Supports both PoE 1 and PoE 2
* Native Apple Silicon (M1, M2 etc.) support
* Uses same engine as Windows (SimpleGraphic), with Metal backend via ANGLE
* Supports in-app updates (will update to latest version of the official PoB Lua core, i.e. passive tree etc.). The app itself is not auto-updated, but it notifies you when a new release is available.

## System requirements

* macOS 11 (Big Sur) or later
* Apple Silicon (M1+), Intel-based Macs are not supported

## Download

You can download the latest version from the [releases page](https://github.com/stevschmid/PathOfBuilding-Mac/releases).

* `PathOfBuilding-Mac.dmg` is the standalone app for Path of Building (Path of Exile 1).
* `PathOfBuilding-Mac-PoE2.dmg` is the standalone app for Path of Building (Path of Exile 2).

Download, open the DMG, drag the app to your Applications folder, and launch it from there.

## Credits

* [PathOfBuildingCommunity](https://github.com/PathOfBuildingCommunity) for the outstanding work on the upstream project
* [PR #98](https://github.com/PathOfBuildingCommunity/PathOfBuilding-SimpleGraphic/pull/98) by @velomeister for the Linux port that helped kickstart this project

## How to file issues

Please use this [repository](https://github.com/stevschmid/PathOfBuilding-Mac/issues) to report any bugs or suggest features (**do not use the official PoB repo**).
Please include what PathOfBuilding-Mac version you are using, plus your macOS version and which port you use (PoE 1 or PoE 2).

## License

[MIT](https://github.com/stevschmid/PathOfBuilding-Mac/blob/master/LICENSE)

For 3rd-party licenses of Path of Building, see [License.md](https://github.com/PathOfBuildingCommunity/PathOfBuilding/blob/dev/LICENSE.md).
