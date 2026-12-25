# PoB2 Bilingual · Windows 与 macOS

**仅支持《流放之路 2》国际服。** 简体中文使用国服文本，繁体中文使用国际服译名。选择简中只改变显示和检索，不支持国服账号或角色导入。

| 系统 | 下载 | 使用 |
| --- | --- | --- |
| Windows x64 | [便携版 ZIP](https://github.com/allonli/PoB2-Bilingual/releases/latest/download/PoB2-Bilingual-Windows-x64.zip) | 完整解压至本机可写的新目录，运行 `PoB2 Bilingual.exe`。已有便携版请先[迁移资料](windows/docs/UPDATE.md)。 |
| Mac Apple Silicon，macOS 13.3 及以上 | [独立版 ZIP](https://github.com/allonli/PoB2-Bilingual/releases/latest/download/PoB2-Bilingual.zip) | 将 `PoB2 Bilingual.app` 拖到「应用程序」。使用本机临时签名，未经 Apple 公证。 |

[最新版本与校验文件](https://github.com/allonli/PoB2-Bilingual/releases/latest) · [只读 MCP 和交易查询](docs/MCP.md) · [双平台构建](docs/CROSS_PLATFORM.md)

两端可以与英文版共存。首次打开默认中英双语。点击左下角 **Options 设置 → 语言**，可选择 **中文、英文、中英双语、中文(繁)、中(繁)英双语**。点击 **Save 保存** 后生效，取消则保留原设置。也可以按 F8 打开设置，部分 Mac 需要同时按 Fn。

## 更新

左下角上行是双语版号，下行是实际运行的官方核心版本。两个平台使用同一份正式发布清单，分别下载自己的安装包。新装版本对应的核心和提交号见 [version.json](shared/version.json)。

1. 默认在启动时和每小时自动检查，后台下载期间可继续编辑构筑。点击左下角「检查更新」或按 Ctrl+U 手动检查，Mac 也支持 ⌘U。按 F8 可关闭自动检查。
2. **Mac 官方核心更新**仍由原版按文件下载。左下角显示进度，例如「下载中 3/11」。下载完成后显示绿色的「更新就绪」。关闭通知后按钮仍在。确认安装后重新加载核心。词表及汉化片段保留在应用包内。
3. **双语版整包更新**显示下载百分比，完成校验后点击「更新就绪」，可选择「稍后」。确认后请自行保存构筑并正常退出。安装完成会自动重开。下载失败时可点「重试更新」，不会强制关闭窗口。Windows 使用已编译的整包，无需本机编译工具。

<img src="docs/screenshots/update-ready.png" width="318" alt="Mac 左下角的官方核心更新就绪提示">

### 从旧版迁移一次

| 旧版 | 迁移方式 |
| --- | --- |
| Mac 0.x、1.0、1.0.2 | 1.0 的更新器严格校验旧仓库地址，1.0.2 只检查官方核心。请下载一次新版 ZIP，保存退出后替换同名双语应用。应用外的设置和构筑会保留。 |
| Mac 1.0.1 | 可先按 ⌘U 检查。若旧地址不可用或下载长时间停滞，按上一行手动替换。 |
| Windows 旧便携版 | 用旧目录的 `Install-Update.ps1` 安装统一版，或在新目录首次启动前复制旧版 `Profile`。旧目录可保留回退，详见 [Windows 更新说明](windows/docs/UPDATE.md)。 |

**请保留英文应用与个人资料目录。** Mac 自动换包的上一版在双语版数据目录的 `Updates/Previous.app`。Windows 自动更新时，在安装目录旁保留 `PoB2-Previous-…` 供回退。

## 使用范围

- 打开 **装备 → 在交易网站搜索装备**。赛季、通货、搜索说明、权重和评分明细按语言显示。价格保留数量和完整单位，例如「2200 神圣石」。必选和排除词缀支持简繁中文及英文检索。
- 在 **设置 → MCP 只读接口** 勾选并保存后，可信的本地客户端可读取当前构筑、检索词条、通过 PoB 搜索国际服装备、预览单件替换。默认关闭。[连接方式、JSON 示例和隐私说明](docs/MCP.md)

- 普通文本框和下拉搜索支持中文输入、粘贴、按字退格。笔记和构筑名称保留输入的简繁字形。数字框等受限字段仍遵守原有格式。
- 五种界面语言均可用简体、繁体或英文检索。计算页搜索 `暴击` 高亮匹配行，装备库可按名称或词缀筛选，搜 `狂热之弓` 和 `盲信之弓` 可找到同一底材。空格分隔多个关键词，如 `混沌弓 投射物`。制作装备时可直接在底材和词缀下拉框里输入中文。特殊传奇词缀缺少整句译文时，按已有的中文术语检索。
- 配置、对比、天赋属性、涂油和召唤物选择也支持中文查询。技能可加中文标签，如 `剔骨：近战`。搜索使用本地索引，选中后仍使用原始游戏数据。
- 技能、辅助宝石、天赋、装备、职业、属性侧栏和常用界面使用本地简繁中文词表。技能、天赋和物品库的名称支持简体、繁体和拼音检索。可以在技能搜索框试试 `剔骨`、`tigu`、`tg` 或 `Eviscerate`。
- 繁中模式使用原始词表中的国际服名称，并按类别补入 [繁中天赋树](https://poe2db.tw/tw/passive-skill-tree/)、[技能](https://poe2db.tw/tw/Skill_Gems)与[辅助](https://poe2db.tw/tw/Support_Gems)译文。例如「行者」显示为「僧侶」，「狂热之弓」显示为「盲信之弓」。缺少地区译文的界面和说明使用简中转繁体。
- 中文模式下，计算明细、天赋悬停、物品属性和装备对比优先使用本地词表及模板。数值来自当前构筑，保留范围、符号和小数。词表结合 [PoE2DB](https://poe2db.tw/cn/passive-skill-tree/)、[WebPoB](https://github.com/zhnpeng/WebPoB) 和人工补充译文。详见[来源和许可](shared/licenses/SOURCES.txt)。
- 导入角色时，平台下拉框按语言显示「流放之路 2」或「流亡黯道 2」。保留玩家名与自定义赛季名，职业、等级和已知赛季分别显示。若账号资料未公开，处理后可重新点击「开始」。授权过期时会重新显示授权按钮。
- 技能页左侧、主技能下拉框和计算页的技能组悬停共用同一份提示。来源、主动技能和辅助宝石名称、基础等级、加成、品质及未生效原因分别显示。计算页的技能标签、条件、来源和增益逐项翻译，切换语言后重新计算明细表的列宽。
- 计算页的晕眩门槛明细会标明来自天赋的基础值。「宝石爱好者」的辅助宝石计数按红、绿、蓝三种颜色显示。点燃、流血和中毒的计算明细会列出异常状态的叠层、平均取值和秒伤范围。
- 宝石说明优先整句匹配[效果模板](shared/gemstats.tsv)，再按窗口宽度换行。保留「构筑助手暂不支持」标记，表示核心尚未实现该效果。部分装备名和背景引言使用人工译名。
- 在 **配置 → 自定义词缀 → 加词缀** 中，可混合简繁中文和英文原文搜索。添加后显示译文，点击编辑时显示可供核心解析的英文原文。离开输入框即可回到译文。数值会按中文语序填入[词缀模板](shared/modlines.tsv)。
- 缺少译文时，内置的 [OPUS-MT 英译中模型](https://huggingface.co/Xenova/opus-mt-en-zh) 在后台翻译，首次可能短暂显示「正在翻译…」。翻译不联网，不需要密钥，不另起常驻服务。缓存只在本次运行内有效，最多保留 2048 条。机器翻译可能误解游戏机制。若模型不可用或译文未通过数字检查，Mac 会给出提示，Windows 会保留原文。可按 F8 切换双语核对。
- 中文模式保留用户输入的构筑名、笔记、链接、导入码、快捷键和颜色值。双语模式在空间有限处使用简称或单语。英文模式沿用原文。
- 计算、构筑 XML 和复制的装备文本沿用英文数据。导入装备请使用英文物品文本。原版的构筑可通过分享码导入，或将 XML **复制**到双语版的 Builds 目录。
- Windows 将构筑和设置保存在程序目录下的 `Profile` 中。语言文件为 `Profile/language`。请勿共享含授权和构筑的整个目录。
- Mac 使用独立的应用标识 `me.allon.PoB2Bilingual`。默认数据目录为 `~/Library/Application Support/PathOfBuildingMacPoE2CN/`，构筑在 `Profile/Builds/`，设置在 `Profile/Settings.xml`，语言在 `language`。不会自动迁移英文版账号、缓存或存档。
- 基于 Mac 移植版 mac-v0.1.4。安装包内置一份可离线使用的核心。原版更新器在双语版数据目录的 `src/` 中更新核心，词表、汉化片段与本地工具保留在应用包内。

## 实机界面

点击图片可查看完整尺寸。示例使用演示构筑。

| 五种显示模式 | 繁中和英文同屏 |
| --- | --- |
| ![语言菜单](docs/screenshots/settings.png) | ![双语装备提示](docs/screenshots/dual.png) |
| **天赋效果** | **技能说明** |
| ![天赋悬停](docs/screenshots/tree.png) | ![风舞者](docs/screenshots/wind.png) |
| **装备和词缀** | **计算页中文检索** |
| ![稀有模板](docs/screenshots/items.png) | ![暴击高亮](docs/screenshots/search.png) |

## 快捷键

Windows 使用 Ctrl 和 Alt。以下是 Mac 对应操作，保留 Ctrl，同一操作也可以用 ⌘ Command。Alt 对应 ⌥ Option。左右修饰键均可用。系统截获的组合键不会传入程序。

| 操作 | 快捷键 |
| --- | --- |
| 天赋或装备页显示或隐藏属性差异 | ⌘D 或 Ctrl+D |
| 打开天赋或装备页 | ⌘1 或 ⌘3，亦可用 Ctrl 替代 ⌘ |
| 聚焦当前页的搜索框 | ⌘F 或 Ctrl+F |
| 手动检查核心更新 | ⌘U 或 Ctrl+U |
| 在天赋树上切换主树与武器组 | 按住 ⌥ 滚动 |
| 放大或缩小天赋树 | 按住 ⌘ 或 Ctrl 左击或右击 |

## 本地构建

[Windows 构建说明](windows/README.md)和 [Mac 与 Windows 的共用资源](docs/CROSS_PLATFORM.md)列出完整流程。以下是 Mac 的两个构建入口，需要 Xcode Command Line Tools 和 Python 3.9 或更高版本。

- **公开材料构建**。按 [双语版工作流](.github/workflows/bilingual.yml) 的打包步骤，校验并解压 cn-v0.3.3 的公开 ZIP，用 `shared/release.py stage` 整理 [version.json](shared/version.json) 中 `upstream` 固定的上游提交。源码下载地址为 `https://codeload.github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/tar.gz/<upstream>`。将解出的应用传给 `macos/build-cn.py --seed`，整理后的核心目录传给 `--core`。构建会复用基础词典、模型和 Mac 运行库，再生成仓库内的词表与汉化片段。可在没有英文应用和私有词表的机器上运行。
- **本地词表构建**。先安装并启动英文版，确认核心与 `shared/version.json` 的 `core` 一致。脚本只在临时副本生成汉化片段，首次构建会下载并校验模型及 ONNX Runtime，缓存到 `build-data/translation/`，之后可离线构建。

将 Poe2Glossary 的 `affix-study/data/` 中的 `glossary.csv`、`glossary-metadata.json`、`skills.json`、`sentences.json` 放到本仓库的 `build-data/`，或构建时用 `--data` 指定目录。私有快照与构建产物均由 Git 忽略。人工补充词条放在 [supplement.tsv](shared/supplement.tsv)。

```sh
python3 -B macos/build-cn.py
python3 -B tests/test_release.py
python3 -B tests/test_distribution.py
python3 -B tests/check_packages.py
python3 -B tests/check_package_window.py
python3 -B tests/check_installer.py
python3 -B tests/check_update.py
python3 -B tests/compare_dps.py
python3 -B tests/check_window.py
python3 -B tests/check_mcp.py
```

解压 `build-cn/PoB2-Bilingual.zip`，把 `PoB2 Bilingual.app` 拖入「应用程序」。构建可用 `--base` 和 `--core` 指定其他英文应用和核心目录。对照测试用 `POB_TEST_CONTENTS` 和 `POB_TEST_CORE` 选择参考应用的 Contents 和英文核心，默认使用已安装英文版。在临时目录对比普通剑、魔法剑和双持三组剔骨测试，检查五种显示模式的命中、整轮伤害、秒伤与存档 XML。

## 整包发布

共享代码在 [shared](shared/)，平台输入、运行库、更新安装及本机通信分别在 [macos](macos/) 和 [windows](windows/)。一个版本对应一个标签和一个 GitHub Release，包含两份平台包、`PoB2-Bilingual.json` 和 `SHA256SUMS`。两个平台均通过验证，四个文件的摘要都核对无误后才公开。详见[维护与发布](docs/CROSS_PLATFORM.md)和[验收剧本](docs/ACCEPTANCE.md)。

## 窗口验收

升级验收使用隔离的旧核心副本。开启自动检查，启动后应在左下角看到文件进度，无需先确认。关闭下载完成通知，确认绿色按钮仍在。点「更新就绪」，先取消，再点击并确认。重启后核对左下角核心版本、语言和构筑，手动复查应提示已是最新版本。用 `tests/check_update.py` 在临时目录模拟文件损坏，确认被拒绝、重试成功且不会重复下载，并验证旧版换包后的启动确认。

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
14. 按 F8 取消勾选自动检查，点取消后重开设置确认未生效。再关闭并保存，重开应用确认保留。此时应仍能手动检查。模拟断网，确认左下角提示失败，恢复网络后可重新检查。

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
