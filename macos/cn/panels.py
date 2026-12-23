"""Localize PoB 2 panel captions in the isolated source tree at package time."""
from pathlib import Path
import re


# Only allow named presentation constructors with constant caption arguments.
# Never substitute literals globally. Many English strings double as save keys.
_PANELS = (
    "Modules/BuildList", "Modules/BuildListHelpers", "Modules/Build",
    "Classes/BuildListControl", "Classes/BuildSetListControl",
    "Classes/ImportTab", "Classes/ConfigTab", "Classes/TreeTab",
    "Classes/SkillsTab", "Classes/ItemsTab", "Classes/CalcsTab",
    "Classes/NotesTab", "Classes/PartyTab", "Classes/CompareTab",
    "Classes/ConfigSetListControl", "Classes/SkillSetListControl",
    "Classes/ItemSetListControl", "Classes/PassiveSpecListControl",
    "Classes/SkillListControl", "Classes/ItemListControl",
    "Classes/SharedItemSetListControl", "Classes/SharedItemListControl",
    "Classes/MinionListControl", "Classes/TextListControl",
)

# Buttons/sections get their width from the constructor. Labels and checkboxes
# instead need the available space between columns (not the checkbox size).
_CAPTIONS = {
    "New": "新建", "New Folder": "新建文件夹", "New Folder...": "新建文件夹",
    "Open": "打开", "Copy": "复制", "Rename": "重命名", "Delete": "删除",
    "Save": "保存", "Save As": "另存为", "Don't Save": "不保存", "Cancel": "取消",
    "Close": "关闭", "Done": "完成", "Add": "添加", "Remove": "移除",
    "Reset": "重置", "Manage...": "管理", "Clear": "清空", "Sort": "排序",
    "Create": "创建", "Search": "搜索", "Refresh": "刷新", "Delete All": "全部删除",
    "Del Unused": "删未用项", "Del All": "全删", "<< Back": "返回",
    "Import/Export Build": "导入/导出构筑", "Notes": "笔记", "Configuration": "配置",
    "Tree": "天赋", "Skills": "技能", "Items": "装备", "Calcs": "计算",
    "Party": "组队", "Compare": "对比", "Main Skill:": ("主技能：", 180),
    "Stages:": ("层数：", 68), "Active Mines:": ("已放置地雷：", 100),
    "Manage Spectres...": "管理灵体", "Manage Beasts...": "管理野兽",
    "Enter new build name:": ("输入新构筑名称：", 300), "Folder:": ("文件夹：", 78),
    "Enter name for this loadout:": ("输入方案名称：", 300),
    "Enter name for this passive tree:": ("输入天赋树名称：", 300),
    "Character Import": "导入角色", "Logout from Path of Exile API": "退出流放之路授权",
    "Authorize with Path of Exile": "通过流放之路官网授权",
    "To start importing a character, select your character's realm:": ("选择角色所在平台：", 550),
    "Start": "开始", "Choose character to import data from:": ("选择要导入的角色：", 620),
    "League:": ("赛季：", 130), "Import:": ("导入：", 58), "Import": "导入",
    "Passive Tree and Jewels": "天赋树和珠宝", "Items and Skills": "装备和技能",
    "Delete jewels:": ("清空珠宝：", 82), "Delete skills:": ("清空技能", 78),
    "Delete equipment:": ("清空装备：", 106), "Ignore weapon swap:": ("忽略切换武器：", 130),
    "Build Sharing": "分享构筑",
    "Generate a code to share this build with other Path of Building users:": ("生成构筑代码，分享给其他 PoB 玩家：", 424),
    "Generate": "生成", "Share": "分享", "Export Support": ("导出辅助", 92),
    "Note: this code can be very long; you can use 'Share' to shrink it.": ("代码较长，可用「分享」生成短链接。", 622),
    "To import a build, enter URL or code here:": ("粘贴链接或代码导入构筑：", 622),
    "In-game build planner": "游戏内构筑规划器",
    "Save this build as a .build file the in-game build planner can load, or import a tree from one.": ("导出为游戏内规划器可读取的 .build 文件，或从文件导入天赋树。", 622),
    "Each file holds one passive tree, one skill set and one item set.": ("每个文件包含一套天赋、技能和装备。", 622),
    "Skill": ("技能", 174), "Item": ("装备", 174),
    "Generated text for empty item notes": ("自动生成空白装备备注", 565),
    "Description:": ("说明：", 240), "Open Folder": "打开文件夹",
    "Show full path": ("显示完整路径", 110), "Export Selected Sets": "导出所选组合",
    "Export All Loadouts": "导出全部方案", "Import Tree": "导入天赋", "Import Skills": "导入技能",
    "Import a passive tree or skills from a .build file in the save folder:": ("从保存目录中的 .build 文件导入天赋或技能：", 622),
    "Compare:": ("对比：", 64), "Reset Tree": "重置天赋", "Version:": ("版本：", 60),
    "Show Node Power:": ("显示天赋收益：", 120), "Convert": "转换",
    "Copy + Convert": "复制并转换", "Allocate": "分配", "Shrink with PoEURL": "生成 PoEURL 短链",
    "Enter passive tree link:": ("输入天赋树链接：", 350),
    "Passive tree link:": ("天赋树链接：", 330),
    "This is an older tree version, which may not be fully compatible with the current game version.": ("旧版天赋树可能与当前游戏版本不完全兼容。", 580),
    "Add Mod": "加词缀", "Add Mod Group": "添加词缀组",
    "Config set:": ("配置组：", 70), "Skill set:": ("技能组：", 70),
    "Item set:": ("装备组：", 70), "Tree set:": ("天赋组：", 70),
    "Gem Options": "宝石设置", "Sort gems by DPS:": ("按 DPS 排序：", 155),
    "Default gem level:": ("默认宝石等级：", 155), "Default gem quality:": ("默认宝石品质：", 155),
    "Show support gems:": ("显示辅助宝石：", 155), "Show legacy gems:": ("显示旧版宝石：", 155),
    "Enabled:": ("启用：", 54), "Include in Full DPS:": ("计入总 DPS：", 126),
    "Count:": ("数量：", 54), "Gem name:": ("宝石名称：", 174), "Level:": ("等级：", 48),
    "Quality:": ("品质：", 52), "Corrupt:": ("腐化：", 72),
    "Trade for these items": "在交易网站搜索装备", "Passive tree:": ("天赋树：", 84),
    "Equipped items:": ("已装备：", 118), "Weapon Set:": ("武器组：", 90),
    "Import from:": ("导入来源：", 90), "Uniques": "传奇装备", "Rare Templates": "稀有模板",
    "Craft item...": "制作装备", "Create custom...": "自定义装备", "Edit...": "编辑",
    "Anoint...": "涂油", "Corrupt...": "腐化", "Buy similar": "购买同类",
    "Added Passives:": ("附加天赋：", 110), "Modifier sorting:": ("词缀排序：", 112),
    "Add modifier...": "添加词缀", "Rarity:": ("稀有度：", 66), "Type:": ("类型：", 60),
    "Base:": ("基底：", 60), "Enchants": "附魔", "Roll Ranges": "数值范围",
    "Source:": ("来源：", 70), "Sort by:": ("排序：", 66), "Corrupted": "已腐化",
    "Modifier:": ("词缀：", 74), "Show Color Codes": "显示颜色代码", "DEFAULT": "默认",
    "NORMAL": "普通", "MAGIC": "魔法", "RARE": "稀有", "UNIQUE": "传奇",
    "FIRE": "火焰", "COLD": "冰霜", "LIGHTNING": "闪电", "CHAOS": "混沌",
    "STRENGTH": "力量", "DEXTERITY": "敏捷", "INTELLIGENCE": "智慧",
    "Enter a build code/URL below:": ("输入构筑代码或链接：", 425),
    "Append": ("追加", 60), "Show Advanced Info": ("显示详细信息", 148),
    "Disable Party Effects": "禁用队伍效果", "Rebuild All": "全部重算",
    "Auras": ("光环", 170), "Warcry Skills": ("战吼技能", 170),
    "Link Skills": ("连接技能", 170), "Party Member Stats": ("队员属性", 190),
    "Enemy Conditions": ("敌人状态", 190), "Enemy Modifiers": ("敌人词缀", 190),
    "Curses": ("诅咒", 170), "Compare with:": ("对比目标：", 105),
    "Import...": "导入", "Re-import Current": "重新导入当前构筑",
    "Skill:": ("技能：", 56), "Mines:": ("地雷：", 58),
    "Show only differences": ("只看差异", 150), "Overlay comparison": ("叠加对比", 145),
    "Expanded mode": ("展开模式", 108), "Copy tree": "复制天赋", "Copy and use": "复制并应用",
    "Tree:": ("天赋", 46), "Items:": ("装备：", 52), "Skill gems:": ("技能宝石：", 80),
    "Support gems:": ("辅助宝石：", 95), "Config:": ("配置：", 56),
    "Paste a build code or URL to import as comparison:": ("粘贴构筑代码或链接用于对比：", 465),
    "Import from Folder": "从文件夹导入",
}
for _kind, _zh in (("skill", "技能"), ("item", "装备"), ("config", "配置")):
    for _adj in ("new", "this"):
        _CAPTIONS[f"Enter name for {_adj} {_kind} set:"] = (f"输入{_zh}组名称：", 305)
for _index in range(2, 5):
    _CAPTIONS[f"Anoint {_index}..."] = f"涂油 {_index}"


_CONSTRUCTOR = re.compile(
    r'^(?P<head>[ \t]*(?:[\w.]+\s*=\s*)?new\("(?P<kind>Button|Label|Section|CheckBox)Control"\)'
    r':(?P=kind)Control\((?:nil|\{[^}\n]*\}),\s*\{(?P<rect>[^}\n]+)\},\s*'
    r'(?:colorCodes\.\w+ *\.\. *)?)"(?P<color>\^\d)?(?P<en>[^"\n]+)"(?=[,)])',
    re.MULTILINE,
)


def _caption(match):
    en = match["en"]
    if en not in _CAPTIONS:
        return match[0]
    spec = _CAPTIONS[en]
    zh, width = spec if isinstance(spec, tuple) else (spec, 170)
    if match["kind"] in ("Button", "Section"):
        width_arg = match["rect"].split(",")[2].strip()
        if width_arg.isdecimal():
            width = int(width_arg) - (22 if match["kind"] == "Section" else 6)
    color = f'"{match["color"]}" .. ' if match["color"] else ""
    text = f'{color}CN.ui("{en}", "{zh}", {width})'
    if "colorCodes." not in match["head"]:
        text = f"function() return {text} end"
    return match["head"] + text


# Only change display labels. Retain keys, indices, default filenames, search
# syntax, and text buffer contents. Check each special-case anchor for drift.
_EXACT = {
    "Classes/TextListControl": [
        ('DrawString(textX, lineY, align, lineInfo.height, lineInfo.font or "VAR", lineInfo[colIndex])',
         '''local caption, size = lineInfo[colIndex], lineInfo.height
				-- Per-skill DPS rows contain a name rather than a statistic.
				if self.cnStatBox and colIndex == 1 and align == "RIGHT_X"
					and (lineInfo.actorName or not lineInfo[2] or caption:find("Chaos Resistance:", 1, true)) then
					caption, size = CN.statLabel(caption, size, textX - 6)
				end
				DrawString(textX, lineY + math.floor((lineInfo.height - size) / 2), align, size, lineInfo.font or "VAR", caption)'''),
        ('DrawStringWidth(lineInfo.height, "VAR", StripEscapes(lineInfo[colIndex]))',
         'DrawStringWidth(size, "VAR", StripEscapes(caption))'),
    ],
    "Modules/Build": [
        # PoB rebuilds these display-only lists each frame. Preserve English
        # search keys and use the original text for matched character offsets.
        ('controls.mainSocketGroup.list[i] = { val = i, label = socketGroup.displayLabel }',
         '''controls.mainSocketGroup.list[i] = {
			val = i, searchFilter = socketGroup.displayLabel,
			label = (controls ~= self.controls or controls.mainSocketGroup:IsSearchActive()) and socketGroup.displayLabel
				or self.skillsTab:GetGroupCaption(socketGroup, 276),
		}'''),
        ('t_insert(controls.mainSkill.list, { val = i, label = colourCoded or self.calcsTab.calcs.getActiveSkillDisplayName(activeSkill) })',
         '''local name = colourCoded or self.calcsTab.calcs.getActiveSkillDisplayName(activeSkill)
			t_insert(controls.mainSkill.list, {
				val = i, searchFilter = name,
				label = (controls ~= self.controls or colourCoded or controls.mainSkill:IsSearchActive()) and name or CN.name("gem", name, 276),
			})'''),
        ('self.controls.statBox.height = function(control)',
         'self.controls.statBox.cnStatBox = true\n\tself.controls.statBox.height = function(control)'),
        ('DrawString(0, 0, "LEFT", 16, "VAR", "Current build:  "..self.buildName)',
         'DrawString(0, 0, "LEFT", 16, "VAR", CN.ui("Current build:", "当前构筑：", 88))\n'
         '\t\tDrawString(94, 0, "LEFT", 16, "VAR", self.buildName)'),
        ('self.characterLevelAutoMode and "Auto" or "Manual"',
         'self.characterLevelAutoMode and CN.ui("Auto", "自动", 44) or CN.ui("Manual", "手动", 44)', 2),
        ('self.controls.levelScalingButton.label = "Manual"',
         'self.controls.levelScalingButton.label = CN.ui("Manual", "手动", 44)'),
        ('label = "<No skills added yet>"', 'label = CN.ui("<No skills added yet>", "尚未添加技能", 256)'),
        ('self.dbFileName and "Save As" or "Save", controls',
         'self.dbFileName and CN.ui("Save As", "另存为") or CN.ui("Save", "保存"), controls'),
        (r'"^7This build has unsaved changes.\nDo you want to save them " .. modeDesc[mode]',
         r'"^7" .. CN.ui("This build has unsaved changes.\nDo you want to save them " .. modeDesc[mode], "当前构筑有未保存的更改。\n是否保存？", 276)'),
    ],
    "Classes/CalcsTab": [
        ('self.build.controls.mainSkillLabel.label = "^7Main Skill: " .. self.build.skillsTab:GetSocketGroupWeaponSetLabel(self.build.skillsTab.socketGroupList[self.build.mainSocketGroup])',
         '''self.build.controls.mainSkillLabel.label = function()
			local skills = self.build.skillsTab
			local en = skills:GetSocketGroupWeaponSetLabel(skills.socketGroupList[self.build.mainSocketGroup])
			local zh = en == "Both" and "两组武器" or en == "All" and "全部武器组"
				or en == "Sets " and "无武器组" or en:gsub("^Sets? ", "武器组 ")
			return "^7" .. CN.ui("Main Skill: " .. en, "主技能：" .. zh, 296)
		end'''),
    ],
    "Classes/SkillsTab": [
        ('function SkillsTabClass:GetSocketGroupWeaponSetLabel(socketGroup)',
         '''-- Keep original group names intact for copying, saving and calculation.
function SkillsTabClass:GetGroupCaption(group, width)
	local label = group.displayLabel
	if not label or CN.mode == "en" or (group.label and group.label:match("%S")) then return label end
	if label == "<No active skills>" then return CN.ui(label, "没有主动技能", width) end
	if not label:find(", ", 1, true) then return CN.name("gem", label, width) end
	local names = {}
	for name in (label .. ", "):gmatch("(.-), ") do
		names[#names + 1] = CN.name("gem", name)
	end
	local caption = table.concat(names, ", ")
	if CN.bilingual() and DrawStringWidth(16, "VAR", caption) > width then return label end
	return caption
end

function SkillsTabClass:GetSocketGroupWeaponSetLabel(socketGroup)'''),
    ],
    "Classes/SkillListControl": [
        ('self.label = "^7Socket Groups:"', 'self.label = function() return "^7" .. CN.ui("Socket Groups:", "技能组合：", 122) end'),
        ('local label = socketGroup.displayLabel or "?"',
         'local label = self.skillsTab:GetGroupCaption(socketGroup, 252) or "?"'),
    ],
    "Classes/BuildListControl": [
        ('(copyOnName and "Copy " or "Rename ")..(build.folderName and "Folder" or "Build"), controls',
         'CN.ui((copyOnName and "Copy " or "Rename ")..(build.folderName and "Folder" or "Build"), (copyOnName and "复制" or "重命名") .. (build.folderName and "文件夹" or "构筑"), 322), controls'),
        ('"^7Enter the new name for this " .. (build.folderName and "folder:" or "build:")',
         '"^7" .. CN.ui("Enter the new name for this " .. (build.folderName and "folder:" or "build:"), build.folderName and "输入文件夹新名称：" or "输入构筑新名称：", 344)'),
    ],
    "Modules/BuildListHelpers": [
        (f'label = "Sort by {key}", sortMode =', f'label = CN.ui("Sort by {key}", "按{zh}排序", 112), sortMode =')
        for key, zh in (("Name", "名称"), ("Class", "职业"), ("Last Edited", "修改时间"), ("Level", "等级"))
    ],
    "Classes/TreeTab": [
        ('self.controls.powerReportList.shown and "Hide Power Report" or "Show Power Report"',
         'self.controls.powerReportList.shown and CN.ui("Hide Power Report", "隐藏收益报告", 144) or CN.ui("Show Power Report", "显示收益报告", 144)'),
        ('t_insert(newSpecList, "Manage trees... (ctrl-m)")',
         't_insert(newSpecList, CN.ui("Manage trees... (ctrl-m)", "管理天赋树 (Ctrl+M)", 164))'),
        (r'"^7Warning: resetting your passive tree cannot be undone.\n"',
         r'"^7" .. CN.ui("Warning: resetting your passive tree cannot be undone.\n", "警告：重置天赋树后无法撤销。\n", 444)'),
    ],
    "Classes/ImportTab": [
        # 状态会保留到下次请求。和原版倒计时一样，在绘制时才决定使用哪个语言。
        ('self.charImportStatus = colorCodes.WARNING.."Not authenticated"',
         'self.charImportStatus = function() return colorCodes.WARNING..CN.ui("Not authenticated", "未授权", 228) end', 6),
        ('self.charImportStatus = "Authenticated"',
         'self.charImportStatus = function() return CN.ui("Authenticated", "已授权", 228) end', 2),
        ('return "^7Character import status: "..', 'return "^7" .. CN.ui("Character import status: ", "角色导入状态：", 162) ..'),
        ('self.controls.generateCodeByLink.label = "Creating link..."',
         'self.controls.generateCodeByLink.label = CN.ui("Creating link...", "生成链接中", 94)'),
        ('self.controls.generateCodeByLink.label = "Share"',
         'self.controls.generateCodeByLink.label = CN.ui("Share", "分享", 94)'),
        ('self.importCodeFetching and "Retrieving paste.." or "Import"',
         'self.importCodeFetching and CN.ui("Retrieving paste..", "正在获取代码", 154) or CN.ui("Import", "导入", 154)'),
        ('{ "Import to this build", "Import to a new build", "Import as comparison" }',
         '{ CN.ui("Import to this build", "导入当前构筑", 174), CN.ui("Import to a new build", "导入新构筑", 174), CN.ui("Import as comparison", "导入用于对比", 174) }'),
        ('return "^8Save location: " ..', 'return "^8" .. CN.ui("Save location: ", "保存位置：", 112) ..'),
    ],
    "Classes/ItemsTab": [
        ('return self.items[self.displayItem.id] and "Save" or "Add to build"',
         'return self.items[self.displayItem.id] and CN.ui("Save", "保存", 94) or CN.ui("Add to build", "加入构筑", 94)'),
    ],
    "Classes/NotesTab": [
        (f'self.controls.toggleColorCodes.label = "{en} Color Codes"',
         f'self.controls.toggleColorCodes.label = CN.ui("{en} Color Codes", "{zh}颜色代码", 154)')
        for en, zh in (("Show", "显示"), ("Hide", "隐藏"))
    ],
    "Classes/CompareTab": [
        ('0, 72, 20 }, tabName, function()',
         '0, 72, 20 }, CN.ui(tabName, ({ Summary="概要", Tree="天赋", Skills="技能", Items="装备", Calcs="计算", Config="配置" })[tabName], 66), function()'),
    ],
}
for _en, _zh in (
    ("Retrieving character list...", "正在读取角色列表"),
    ("Retrieving character data...", "正在读取角色数据"),
    ("Character list successfully retrieved.", "已获取角色列表"),
    ("Passive tree and jewels successfully imported.", "已导入天赋树和珠宝"),
    ("Items and skills successfully imported.", "已导入装备和技能"),
    ("Sign-in is required.", "请先登录"),
    ("Account profile is private.", "账号资料未公开"),
    ("Account name is incorrect.", "账号名不正确"),
    ("The account has no characters to import.", "此账号没有可导入的角色"),
    ("Error processing character list, try again later", "无法解析角色列表，请稍后重试"),
    ("Error processing character data, try again later.", "无法解析角色数据，请稍后重试"),
    ("Failed to retrieve character data, try again.", "读取角色数据失败，请重试"),
):
    _color = ""
    if _en.startswith(("Passive tree", "Items and skills")):
        _color = "colorCodes.POSITIVE.."
    elif not _en.startswith(("Retrieving", "Character list")):
        _color = "colorCodes.NEGATIVE.."
    _EXACT["Classes/ImportTab"].append((
        f'self.charImportStatus = {_color}"{_en}"',
        f'self.charImportStatus = function() return {_color}CN.ui("{_en}", "{_zh}", 268) end',
    ))
for _en, _zh in (("Unbuffed", "无增益"), ("Buffed", "有增益"), ("In Combat", "战斗中"), ("Effective DPS", "实际 DPS")):
    _EXACT["Classes/CalcsTab"].append((
        f'label = "{_en}", buffMode =', f'label = CN.ui("{_en}", "{_zh}", 80), buffMode =',
    ))
for _path in ("Classes/ConfigTab", "Classes/CompareTab"):
    _EXACT.setdefault(_path, []).append((
        'and "Hide Ineligible Configurations" or "Show All Configurations"',
        'and CN.ui("Hide Ineligible Configurations", "隐藏不适用的配置", 194) or CN.ui("Show All Configurations", "显示全部配置", 194)',
    ))


_TITLES = {
    "Reset Tree": "重置天赋树", "Manage Passive Trees": "管理天赋树",
    "Import Tree": "导入天赋树", "Export Tree": "导出天赋树", "Choose Attribute": "选择属性",
    "Manage Loadouts": "管理方案", "Create Custom Loadout": "创建自定义方案",
    "Save Changes": "保存更改", "Game Version": "游戏版本",
    "Craft Item": "制作装备", "Anoint Item": "涂油", "Corrupted Item": "腐化装备",
    "Add Modifier to Item": "添加装备词缀", "Import Comparison Build": "导入对比构筑",
    "Import from Folder": "从文件夹导入", "Spectre Library": "灵体库", "Beast Library": "野兽库",
}
for _kind, _zh in (("Skill", "技能"), ("Item", "装备"), ("Config", "配置")):
    _TITLES[f"Manage {_kind} Sets"] = f"管理{_zh}组"
    _TITLES[f"Create {_kind} Set"] = f"创建{_zh}组"
    _TITLES[f"Copy {_kind} Set"] = f"复制{_zh}组"


def _patch(name: str, text: str) -> str:
    if name in ("Modules/BuildList", "Modules/Build"):
        required = ("New", "New Folder", "Open", "Copy", "Rename", "Delete") if name == "Modules/BuildList" else (
            "<< Back", "Save", "Save As", "Import/Export Build", "Notes", "Configuration",
            "Tree", "Skills", "Items", "Calcs", "Party", "Compare",
        )
        labels = {m["en"] for m in _CONSTRUCTOR.finditer(text) if m["kind"] == "Button"}
        missing = set(required) - labels
        if missing:
            raise ValueError(f"Missing PoB buttons in {name}: {sorted(missing)}")
    text = _CONSTRUCTOR.sub(_caption, text)
    for entry in _EXACT.get(name, ()):
        before, after, *count = entry
        if text.count(before) != (count[0] if count else 1):
            raise ValueError(f"Unexpected PoB panel source in {name}: {before}")
        text = text.replace(before, after)

    def title(match):
        en = match[2]
        if en not in _TITLES:
            return match[0]
        return f'{match[1]}CN.ui("{en}", "{_TITLES[en]}", 268)'

    text = re.sub(r'(main:OpenPopup\([^,\n]+, [^,\n]+, )"([^"\n]+)"(?=, )', title, text)

    # Only the prompt parameter is a caption. The initial value, filter,
    # placeholder (sometimes used when exporting) and callbacks stay intact.
    for en, zh, width in (("Search", "搜索", 80), ("Level", "等级", 48), ("Label", "标签", 64),
                          ("Code", "代码", 62), ("Build name", "构筑名称", 90), ("Author name", "作者", 90)):
        text = re.sub(r'(:EditControl\([^\n]*?\}, (?:self\.filterBuildList|""|nil), )"' + en + r'"(?=,)',
                      lambda m: f'{m[1]}CN.ui("{en}", "{zh}", {width})', text)
    if "CN.ui(" not in text and name != "Classes/TextListControl":
        raise ValueError(f"Missing control anchors in {name}")
    return text


def patch_panels(src: Path) -> None:
    """Patch a clean staging tree, checking all files before writing any."""
    changes = {}
    for name in _PANELS:
        file = src / (name + ".lua")
        changes[file] = _patch(name, file.read_bytes().decode("utf-8"))
    for file, text in changes.items():
        file.write_bytes(text.encode("utf-8"))
