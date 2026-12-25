-- 只在最终显示时处理物品和宝石文本。保留原有数值、颜色代码和物品内部名称。
local types = {
	Bow="弓", Crossbow="弩", Quiver="箭袋", Spear="长矛", Dagger="匕首", Claw="爪", Flail="连枷",
	Staff="长杖", Quarterstaff="长杖", Warstaff="战杖", Wand="法杖", Sceptre="权杖", Shield="盾牌",
	["Tower Shield"]="塔盾", ["Crest Shield"]="纹章盾", Buckler="轻盾",
	Focus="法器", Talisman="护符", Trap="陷阱", ["Fishing Rod"]="鱼竿", Unarmed="空手",
	["One Hand Sword"]="单手剑", ["Two Hand Sword"]="双手剑", ["Dual Swords"]="双持剑",
	["One Hand Axe"]="单手斧", ["Two Hand Axe"]="双手斧", ["Dual Daggers"]="双持匕首",
	["One Hand Mace"]="单手锤", ["Two Hand Mace"]="双手锤", ["1H Mace"]="单手锤", ["2H Mace"]="双手锤",
	["Any Martial Weapon"]="任意武术武器", ["Any Melee Martial Weapon"]="任意近战武术武器",
	["Any Melee Martial Weapon or Unarmed"]="任意近战武术武器或空手",
	["Any non-Talisman Martial Weapon"]="任意护符以外的武术武器",
	["Any non-Talisman Melee Martial Weapon"]="任意护符以外的近战武术武器",
	["Any Shield"]="任意盾牌", ["Armoured Shield"]="护甲盾牌", ["Dagger & Parrying Shield"]="匕首和招架盾牌",
	["The Unborn Lich"]="未诞巫妖", Weapon="武器", Helmet="头盔", Gloves="手套", Boots="鞋子",
	Chest="胸甲", ["Body Armour"]="胸甲", Amulet="项链", Ring="戒指", Belt="腰带", Jewel="珠宝",
	["Jewel Socket"]="珠宝插槽", Flask="药剂", ["Life Flask"]="生命药剂", ["Mana Flask"]="魔力药剂",
	Charm="护身符", Arm="手臂", Leg="腿部", ["Transcendent Limb"]="超凡肢体", ["Transcendent Arm"]="超凡手臂",
	["Transcendent Leg"]="超凡腿部", ["Prospero's Coin"]="普洛斯彼罗的硬币", Rune="符文", Socket="插槽",
}
local labels = {
	["Double-click an item from one of the lists,"]="双击列表中的物品，",
	["or copy and paste an item from in game"]="或从游戏中复制物品再粘贴到这里。",
	["(hover over the item and Ctrl+C) to view or edit"]="在游戏里悬停于物品上，按 Ctrl+C。",
	["the item and add it to your build. You can"]="粘贴后可以查看、编辑并加入构筑。",
	["also clone an item within Path of Building by"]="也可以在此复制一件相同物品，",
	["copying and pasting it with Ctrl+C and Ctrl+V."]="使用 Ctrl+C 和 Ctrl+V 即可。",
	["You can Control + Click an item to equip it, or"]="按住 Ctrl 点击物品即可装备，",
	["drag it onto the slot.  This will also add it to"]="或直接拖到装备栏位上。传奇物品和",
	["your build if it's from the unique/template list."]="稀有模板会随之加入构筑。",
	["If there's 2 slots an item can go in,"]="物品可放入两个栏位时，",
	["holding Shift will put it in the second."]="按住 Shift 可放入第二个栏位。",
	["(equipped)"]="（已装备）", Enchant="附魔", Essence="精华", Desecrated="亵渎", ["Rune-Influenced"]="符文影响",
	Bloodmarked="血印", Emotion="情绪", ["(Desecrated)"]="（亵渎）",
	["Any league"]="所有赛季", ["No league"]="不限赛季掉落", ["Any type"]="所有类型", Jewellery="饰品",
	["One Handed Melee"]="单手近战", ["Two Handed Melee"]="双手近战", ["Any slot"]="所有栏位",
	["Any requirements"]="不限需求", ["Current level"]="符合当前等级", ["Current attributes"]="符合当前属性",
	["Current useable"]="当前可用", Obtainable="可获取", ["Any source"]="所有来源", Unobtainable="无法获取",
	["Vendor Recipe"]="商店配方", Upgraded="升级获得", ["Boss Item"]="首领掉落", Corruption="腐化",
	Anywhere="全部", Names="名称", Modifiers="词缀", ["Any Loadout"]="全部方案", ["Current Loadout"]="当前方案",
	["Unused Items"]="未使用物品", ["No Loadouts"]="无方案", ["(Unused)"]="（未使用）", ["(Current)"]="（当前）",
	["No items found that match those filters."]="未找到符合筛选条件的物品。", ["Loading..."]="加载中…",
	["Shared items:"]="共享物品：", ["Shared item sets:"]="共享装备组：", ["All items:"]="全部物品：",
	["This is the list of items that have been added to this build."]="这里列出了当前构筑中的物品。",
	["You can add items to this list by dragging them from"]="从其他列表拖动物品到这里，",
	["one of the other lists, or by clicking 'Add to build' when"]="或在查看物品时点击",
	["viewing an item."]="“加入构筑”。", ["one of the other lists."]="即可在所有构筑中使用。",
	["This is a list of items that will be shared between all of"]="这里的物品可供所有构筑",
	["your builds."]="共享。", ["Add a note for this item slot"]="为该装备栏位添加备注",
	["Activate this flask."]="启用这瓶药剂。", ["Activate this charm."]="启用此护身符。",
	["Contains searches from the official trading site to help find"]="在官方交易网站搜索",
	["similar or better items for this build"]="相似或更适合当前构筑的物品。",
	["Delete All"]="全部删除", ["Delete Item"]="删除物品", ["New Item Set"]="新建装备组",
	["Rename Item Set"]="重命名装备组", ["Set Name"]="装备组名称", ["Delete Item Set"]="删除装备组",
	["Are you sure you want to delete all items in this build?"]="确定要删除此构筑中的所有物品吗？",
	["Are you sure you want to delete it?"]="确定要删除这件物品吗？",
	["This will not delete any items used by the set."]="此装备组中的物品会保留。",
	["Edit Item Text"]="编辑物品文本", ["Create Custom Item from Text"]="从文本创建自定义物品",
	["The item is invalid."]="物品无效。", ["Check that the item's title and base name are in the correct format."]="请检查物品名称和基底名称的格式。",
	["For Rare and Unique items, the first 2 lines must be the title and base name. E.g.:"]="稀有和传奇物品的前两行须依次为物品名称和基底名称，例如：",
	["For Normal and Magic items, the base name must be somewhere in the first line. E.g.:"]="普通和魔法物品的第一行须包含基底名称，例如：",
	["Unknown Item"]="未知物品", ["Item base is not supported by the current version."]="当前版本不支持此物品基底。",
	["No available variants"]="无可选变体", ["Not yet available"]="尚未推出", ["New Item"]="新物品", ["No Anoint"]="未涂油",
	["Activate"]="启用", ["Deactivate"]="停用", ["None"]="无", ["Default"]="默认", ["Item"]="物品", ["Custom"]="自定义",
	["Normal"]="普通", ["Magic"]="魔法", ["Rare"]="稀有", ["Unique"]="传奇", ["Relic"]="遗物",
	Mirrored="已复制", Sanctified="已圣化", Corrupted="已腐化", ["Twice Corrupted"]="已双重腐化",
	["Legacy Gem"]="旧版宝石", ["Gem only exists in Standard League"]="该宝石仅存在于标准赛季",
	["Additional Effects From Quality:"]="品质额外效果：", ["Adding this mod will give:"]="添加该词缀后的变化：",
	["Shift + Right-Click to add a build note (PoE2 .build export)"]="按住 Shift 并右键点击以添加构筑备注（导出 .build 时使用）",
	["Tip: Hold Shift to display a tooltip for the granted skill."]="按住 Shift 查看获得的技能说明。",
	["Tip: Hold Shift to display a tooltip for the granted skills."]="按住 Shift 查看获得的技能说明。",
	["Effective flask stats:"]="药剂实际属性：", ["Effective charm stats:"]="护身符实际属性：",
	["Activating this flask will give you:"]="启用药剂后的变化：", ["Deactivating this flask will give you:"]="停用药剂后的变化：",
	["Activating this charm will give you:"]="启用护身符后的变化：", ["Deactivating this charm will give you:"]="停用护身符后的变化：",
	["From your Charms:"]="来自已装备的护身符：", ["No equipped Charms grant Empowerment"]="已装备的护身符均未提供强化",
}
local fields = {
	Quality="品质", ["Charm Slots"]="护身符栏位", Spirit="精魂", ["Physical Damage"]="物理伤害",
	["Elemental Damage"]="元素伤害", ["Chaos Damage"]="混沌伤害", ["Fire Damage"]="火焰伤害",
	["Cold Damage"]="冰霜伤害", ["Lightning Damage"]="闪电伤害", ["Elemental DPS"]="元素秒伤",
	["Total DPS"]="总秒伤", ["Critical Hit Chance"]="暴击几率", ["Attacks per Second"]="每秒攻击次数",
	["Reload Time"]="装填时间", ["Weapon Range"]="武器范围", ["Chance to Block"]="格挡几率",
	Armour="护甲", ["Evasion Rating"]="闪避值", ["Energy Shield"]="能量护盾", ["Runic Ward"]="符文守护",
	["Limited to"]="数量上限", Radius="半径", ["Attributes in Radius"]="范围内属性", Sockets="插槽",
	["Socketed Jewel Effect"]="已镶嵌珠宝效果", Variant="变体", Variants="变体", Version="版本",
	["Exclusive to"]="限定赛季", Source="来源", ["Item Level"]="物品等级", ["Weapon Set"]="武器组",
	Level="等级", Tier="阶级", Category="类别", Cost="消耗", Reservation="保留", ["Additional Reservation"]="额外保留",
	["Cost Multiplier"]="消耗倍率", ["Reservation Multiplier"]="保留倍率",
	["Cost & Reservation Multiplier"]="消耗与保留倍率", ["Cooldown Time"]="冷却时间",
	["Soul Gain Prevention"]="灵魂获取间隔", ["Attack Speed"]="攻击速度", ["Attack Time"]="攻击时间",
	["Attack Damage"]="攻击伤害", ["Cast Time"]="施法时间", ["Damage Effectiveness"]="伤害效用",
	["Charges used"]="充能消耗", ["Charges generated"]="生成充能", ["Charge gain modifier"]="充能获取修正",
	["Chance to not consume charges"]="不消耗充能的几率", ["Flask uptime"]="药剂覆盖率",
	["Flask effect modifier"]="药剂效果修正", ["Flask effect duration"]="药剂持续时间",
	["Charm effect modifier"]="护身符效果修正", ["Charm effect duration"]="护身符持续时间",
	["Life recovered"]="生命回复量", ["Mana recovered"]="魔力回复量", ["Energy Shield recovered"]="能量护盾回复量",
	Tags="标签", Affix="词缀", Prefix="前缀", Suffix="后缀", Roll="数值", Rarity="稀有度",
	["Item set"]="装备组", ["Base type"]="物品基底", ["Item type"]="物品类型", ["Item class"]="物品类别",
}
local words = {
	Str="力量", Dex="敏捷", Int="智慧", Strength="力量", Dexterity="敏捷", Intelligence="智慧", Omni="全知",
	Life="生命", Mana="魔力", Rage="怒火", Spirit="精魂", Seconds="秒", sec="秒", metres="米", uses="次",
	Instant="瞬发", Souls="灵魂", Max="最高", DPS="秒伤", Small="小", Medium="中", Large="大", Variable="可变",
	Skill="技能", Critical="暴击", Chaos="混沌", Elemental="元素", Physical="物理", Poison="中毒", Fire="火焰",
	Cold="冰霜", Lightning="闪电", Minion="召唤物", Attribute="属性", Resistance="抗性", Evasion="闪避",
	Armour="护甲", Radius="范围", Attack="攻击", Caster="施法", Speed="速度", Defence="防御", Discipline="纪律", Malice="恶意",
}
local modifiers = {
	["Elemental Damage with Attacks"]="攻击的元素伤害", ["Critical Hit Chance for Attacks"]="攻击暴击几率",
	["Critical Damage Bonus for Attack Damage"]="攻击暴击伤害加成", ["Critical Damage Bonus"]="暴击伤害加成",
	["Block chance"]="格挡几率", ["Accuracy Rating"]="命中值", ["Cast Speed"]="施法速度",
	["Armour and Evasion"]="护甲和闪避值", ["Evasion and Energy Shield"]="闪避值和能量护盾",
	["Armour and Energy Shield"]="护甲和能量护盾", ["Evasion"]="闪避值", ["Stun Threshold"]="晕眩门槛",
	["Amount Recovered"]="回复量", ["Charges per use"]="每次使用消耗的充能", ["Movement Speed"]="移动速度",
	["Cooldown Recovery Rate"]="冷却回复速度", ["Mana Regeneration Rate"]="魔力再生速度",
	["Damage with Bow Skills"]="弓技能伤害", ["Spell Physical Damage"]="法术物理伤害",
	["Spell Damage"]="法术伤害", ["Projectile Speed with this Weapon"]="该武器的投射物速度",
	["Melee Strike Range with this weapon"]="该武器的近战打击范围", ["Freeze Buildup"]="冻结积累",
	["Bolt Speed"]="弩箭速度", ["all Attributes"]="所有属性", ["Magnitude of Poison you inflict"]="你施加的中毒幅度",
	["maximum Life"]="最大生命", ["maximum Mana"]="最大魔力", ["maximum Energy Shield"]="最大能量护盾",
	["Maximum Rage"]="最大怒火", ["maximum Rage"]="最大怒火", ["Fire Resistance"]="火焰抗性", ["Cold Resistance"]="冰霜抗性",
	["Lightning Resistance"]="闪电抗性", ["Chaos Resistance"]="混沌抗性", ["all Elemental Resistances"]="所有元素抗性",
	["Projectile Damage"]="投射物伤害", ["Melee Damage"]="近战伤害", ["Projectile Speed"]="投射物速度",
	["Minion Damage"]="召唤物伤害", ["Attack and Cast Speed"]="攻击和施法速度", ["Damage"]="伤害",
}
local function lookup(name)
	local stat = CN.statLabels and CN.statLabels[name]
	return types[name] or labels[name] or fields[name] or modifiers[name] or words[name] or stat and stat[1]
end

-- 稀有模板是 PoB 自带的通用标题，保留词缀等级标记；不改写任意用户自定义名称。
local template = {
	["Movement Speed"]="移动速度", ["Energy Shield"]="能量护盾", ["Chaos Resistance"]="混沌抗性",
	["Armour/Evasion"]="护甲与闪避", ["Armour/Energy Shield"]="护甲与能量护盾",
	["Evasion/Energy Shield"]="闪避与能量护盾", ["Purity Aura"]="净化光环",
}
-- 随机稀有名只组合已知前后缀，自定义名称不拆分。
local rarePrefix = { Maelstrom="漩涡", Empyrean="苍穹", Behemoth="巨兽", Woe="灾厄",
	Agony="苦痛", Damnation="诅咒", Plague="瘟疫", Domination="统御", Spirit="灵魂",
	Miracle="奇迹", Glyph="符文", Phoenix="凤凰", Viper="毒蛇", Sable="乌黑", Dread="恐惧",
	Doom="末日", Death="死亡", Dragon="巨龙", Blood="鲜血", Demon="恶魔", Apocalypse="天启",
	Rune="符文", Sol="烈日", Grim="冷酷", Storm="风暴", Corruption="腐蚀", Honour="荣耀",
	Armageddon="末世", Beast="野兽", Blight="枯萎", Bramble="荆棘", Brimstone="硫磺",
	Brood="巢群", Carrion="腐肉", Cataclysm="浩劫", Chimeric="奇美拉", Corpse="尸骸",
	Dire="凶煞", Dusk="暮色", Eagle="雄鹰", Entropy="熵灭", Fate="命运", Foe="宿敌",
	Fulgent="辉光", Gale="烈风", Ghoul="食尸鬼", Gloom="幽暗", Golem="魔像", Hate="憎恨",
	Havoc="破坏", Horror="惊骇", Hypnotic="迷幻", Invasion="侵袭", Kraken="海妖",
	Loath="厌恶", Mind="心灵", Morbid="病态", Oblivion="湮灭", Onslaught="猛攻",
	Pain="痛苦", Pandemonium="群魔", Rage="怒火", Rapture="狂喜", Rift="裂隙",
	Skull="骷髅", Sorrow="哀伤", Soul="灵魂", Tempest="风暴", Torment="折磨",
	Vengeance="复仇", Victory="胜利", Vivid="鲜活", Vortex="涡流", Wrath="雷霆" }
local rareSuffix = { Star="之星", Turn="之环", Beads="珠链", Slicer="切割者",
	Guard="之卫", Ornament="饰物", Tower="之塔",
	Caress="轻抚", Claw="之爪", Clutches="紧握", Fingers="之指", Fist="之拳", Hand="之手",
	Joy="欢愉", Mitts="手套", Palm="之掌", Paw="兽爪", Talons="利爪", Touch="之触",
	Urge="冲动", Vessel="容器", Vise="铁钳",
	Mantle="披风", Nails="利爪", Hold="之握", Gutter="剖腹者", Gate="之门", Goad="之刺",
	Bite="之噬", Fang="之牙", Edge="之刃", Sever="斩刃", Cleaver="劈砍者", Razor="利刃",
	Thirst="之渴", Bane="之祸", Song="之歌", Brand="烙印", Impaler="穿刺者", Spell="咒刃",
	Aegis="神盾", Badge="徽章", Band="指环", Barb="倒刺", Barrier="屏障", Bastion="堡垒",
	Beak="之喙", Bind="束缚", Bliss="之福", Blood="之血", Bloom="之花", Bond="羁绊",
	Buckle="带扣", Bulwark="壁垒", Carapace="甲壳", Circle="之环", Clasp="锁扣",
	Cloak="斗篷", Coat="外衣", Coil="之圈", Cord="绳带", Curtain="帷幕", Cut="之斩",
	Dash="疾行", Duty="职责", Emblem="纹章", Essence="精华", Eye="之眼", Fend="之御",
	Finger="之指", Glimmer="微光", Glisten="光辉", Grasp="之握", Grip="之爪",
	Guardian="守卫", Gyre="旋涡", Harness="束带", Heart="之心", Hide="兽皮", Hoof="之蹄",
	Hope="希望", Hunger="饥渴", Ichor="脓液", Jack="短甲", Keep="要塞", Knot="之结",
	Knuckle="指节", Lash="之鞭", League="远行", Leash="系带", Lock="之锁", Locket="坠饰",
	Loop="之环", March="行军", Mark="印记", Nail="之钉", Needle="之针", Pace="步伐",
	Pelt="毛皮", Refuge="庇护", Road="之路", Rock="磐石", Rook="城堡", Ruin="毁灭",
	Salvation="救赎", Sanctuary="圣所", Saw="锯刃", Scalpel="手术刀", Scar="伤疤",
	Scratch="抓痕", Shackle="镣铐", Shard="碎片", Shell="外壳", Shelter="庇所",
	Shine="光芒", Shroud="裹衣", Skewer="穿刺", Skin="之皮", Slippers="便鞋", Sliver="碎屑",
	Sole="之履", Span="之桥", Spark="火花", Spiker="尖刺", Spiral="螺旋", Stinger="毒刺",
	Strap="皮带", Suit="战衣", Tether="缰绳", Thread="丝线", Track="足迹", Trail="行迹",
	Trap="陷阱", Tread="之踏", Twine="细绳", Twirl="之旋", Veil="面纱", Ward="守护",
	Watch="守望", Whorl="旋纹", Wing="之翼", Wound="伤口", Wrap="缠带" }
-- 药剂前后缀单独查表，国际服繁体有独立译名。
local flaskPrefix = {Seething={"沸腾","沸騰"}, Concentrated={"浓缩","集中"}, Potent={"强力","功效"},
	Compact={"紧凑","緊湊"}, ["Full-bodied"]={"全型","濃郁"}, Abundant={"充裕","富裕"}, Substantial={"重多","重大"}}
local flaskSuffix = {Perpetual={"永久","永久"}, Sylvan={"林荫","森林"}, Verdant={"苍翠","自然"}, Distiller={"蒸馏","釀酒師"}}
local function flaskPart(terms, key)
	local pair = terms[key]
	if pair then return pair[CN.traditional() and 2 or 1] end
end
-- 核心会把传奇物品的文化来源和装备类型拼成一行，与底材名称分开显示。
local origins = {Kalguuran={"卡古兰","卡爾葛"}, Ezomyte={"艾兹麦","艾茲麥"},
	Vaal={"瓦尔","瓦爾"}, ["Seven-League"]={"神行","盟誓"}}
local function itemTitle(line)
	local first, last = line:match("^(%S+) (%a+)$")
	if first == "Maelström" then first = "Maelstrom" end
	if rarePrefix[first] and rareSuffix[last] then
		return CN.dict.item[line:lower()] or rarePrefix[first] .. rareSuffix[last]
	end
	local affix, flask, suffix = line:match("^([%a%-]+) (.- Flask) of the (%a+)$")
	if flask and CN.dict.item[flask:lower()] then
		local prefix, ending = flaskPart(flaskPrefix,affix), flaskPart(flaskSuffix,suffix)
		if prefix and ending then return prefix .. "的" .. CN.dict.item[flask:lower()] .. "（" .. ending .. "）" end
	end
	local slot, number = line:match("^(.-) (#?%d+)$")
	if types[slot] then return types[slot] .. " " .. number end
	local level, rest = line:match("^(%+%d+ )(.+)$")
	rest = rest or line
	local base, weapon = rest:match("^(.-) (.+)$")
	if not base then return end
	if origins[base] and types[weapon] then
		return (level or "") .. origins[base][CN.traditional() and 2 or 1] .. types[weapon]
	end
	if not types[weapon] then base, weapon = rest:match("^(.+) (%S+)$") end
	local adjective = template[base] or words[base]
	if adjective and types[weapon] then return (level or "") .. adjective .. types[weapon] end
	if level and template[rest] then return level .. template[rest] end
end

local names = {
	["Chaos Bolt"]="混沌弹", ["Purity of Lightning"]="闪电净化", ["Purity of Ice"]="冰霜净化",
	["Purity of Fire"]="火焰净化", ["Bone Blast"]="骨爆", ["Lightning Bolt"]="闪电箭", ["Power Siphon"]="力量抽取",
	["Volatile Dead"]="灵体火球", ["Parry"]="招架", ["Raise Shield"]="举盾", ["Malice"]="恶意", ["Discipline"]="纪律",
	["Mana Drain"]="魔力汲取", ["Spear Throw"]="长矛投掷", ["Sigil of Power"]="力量印记",
	["Skeletal Warrior Minion"]="骷髅战士", ["Firebolt"]="火焰弹", ["Solar Orb"]="日炎之球", ["Freezing Shards"]="冰冻碎片",
}
local function skill(name)
	local full = CN.name("gem", name)
	if full ~= name then return CN.bilingual() and full:sub(#name+3) or full end
	return names[name] or name
end

local function valueText(value)
	return (value:gsub("metres","米"):gsub("Seconds","秒"):gsub("instantly","立即"):gsub("over subsequent","随后持续"):gsub(" over "," 持续 "):gsub(" of base", "（相对基础值）"):gsub(" of "," / "):gsub(" per second", "/秒")
		:gsub("Souls Per Use", "灵魂/次"):gsub("Unreserved Mana", "未保留魔力")
		:gsub("Energy Shield", "能量护盾"):gsub("Runic Ward", "符文守护"):gsub("Very Large", "极大")
		:gsub(" %(augmented%)", "（已强化）"):gsub(" from tree", " 来自天赋树")
		:gsub("%a+", words))
end

local function requirements(line)
	local req = line:match("^Requires:?%s+(.+)$")
	if not req then return end
	local level = req:gsub("Level ", "等级 "):gsub("Class ", "职业 ")
	level = level:gsub("%^7([^%^,]+)", function(part) return "^7" .. (types[part] or part) end)
	level = level:gsub(", ([^%^,]+)", function(part) return ", " .. (types[part] or part) end)
	level = level:gsub("Dexterity","敏捷"):gsub("Intelligence","智慧"):gsub("Strength","力量")
	level = level:gsub("Str","力量"):gsub("Dex","敏捷"):gsub("Int","智慧"):gsub("Omni","全知")
	return "需求：" .. level:gsub(", ", "，")
end

local function compare(line)
	local n, name = line:match("^([+-][%d.,%% ]+) (.+)$")
	if n then
		local label, after = name:match("^(.-)( [%(^^].*)$")
		label = label or name
		local stat = lookup(label)
		if stat then return n .. " " .. stat .. (after or ""):gsub(" per point", " 每点") end
	end
	local equip = line:match("^Equipping this item in (.+) will give you:$")
	local remove = line:match("^Removing this item from (.+) will give you:$")
	local slot = equip or remove
	if slot then
		return (equip and "装备至" or "卸下") .. (types[slot] or itemTitle(slot) or slot) .. " 后的属性变化："
	end
	local tab, action = line:match("^Tip: Press Ctrl%+D(.-) to (%a+) the display of stat differences%.$")
	if action then return (tab == "" and "按 " or "在装备页按 ") .. "Ctrl+D " .. (action == "enable" and "显示" or "隐藏") .. "属性变化。" end
end

local exactMods = {
	["Opening Blows Crush targets"]="起手打击会碾压目标",
	["Grants Lesser Impact Affinity"]="获得低阶冲击亲和",
	["Grants Moderate Elusion Affinity"]="获得中等闪避亲和",
	["You cannot gain Frenzy Charges while using this Skill"]="使用该技能时无法获得狂怒球",
	["Both weapons Hit separately while Dual Wielding"]="双持时两把武器分别击中",
	["Killing Blows Dismember targets"]="致命一击会肢解目标",
	["Killing Blows grant Additional Strikes"]="致命一击会提供额外打击",
	["Strikes deal Splash Damage"]="打击造成溅射伤害", ["Rain Skills fire an additional Projectile"]="箭雨类技能额外发射一枚投射物",
	["Fissures Branch an additional time"]="裂隙额外分叉一次", ["Intimidate enemies when they Hit you"]="敌人击中你时使其受到威吓",
	["Instant Recovery"]="立即回复", ["Grenade Skills Fire an additional Projectile"]="手雷技能额外发射一枚投射物",
}
local function mod(line)
	local node = line:match("^Allocates (.+)$")
	if node and CN.dict.node[node:lower()] then return "配置天赋：" .. CN.dict.node[node:lower()] end
	if exactMods[line] then return exactMods[line] end
	local min, max, kind, target = line:match("^Adds ([%d%.%+%-%(%)]+) to ([%d%.%+%-%(%)]+) (%a+) Damage(.*)$")
	if min and words[kind] and (target == "" or target == " to Attacks" or target == " to Spells") then
		local prefix = target == "" and "" or target == " to Attacks" and "为攻击" or "为法术"
		return prefix .. "附加 " .. min .. " 至 " .. max .. " 点" .. words[kind] .. "伤害"
	end
	local amount, verb, stat = line:match("^([%d%.%+%-%(%)%%]+) (%a+) (.+)$")
	if amount then
		local attribute = lookup(stat)
		if attribute then
			if verb == "to" then return attribute .. " " .. amount end
			if verb == "increased" then return attribute .. "提高 " .. amount end
			if verb == "reduced" then return attribute .. "降低 " .. amount end
		end
		local tag = stat:match("^Level of all (.+) Skills$")
		if tag and verb == "to" then
			local damage = tag:gsub(" Spell", "")
			local cn = words[damage] or ({Spell="法术", Melee="近战", Projectile="投射物", Attack="攻击"})[damage]
			if cn then return "所有" .. cn .. (tag ~= damage and "法术" or "") .. "技能等级 " .. amount end
		end
		if stat == "for Slam Skills to create Jagged Ground" and verb == "chance" then
			return "猛击技能有 " .. amount .. " 的几率创造崎岖地面"
		end
	end
	local level, effect = line:match("^Grants Skill: Level ([%d%-%(%)]+) (.+)$")
	if level then return "获得技能：" .. level .. " 级" .. skill(effect) end
	effect = line:match("^Grants Skill: (.+)$")
	if effect then return "获得技能：" .. skill(effect) end
	local pc, element = line:match("^Gain ([%d%.%(%)%-]+%%) of Damage as Extra (%a+) Damage$")
	if pc and words[element] then return "获得等同于伤害 " .. pc .. " 的额外" .. words[element] .. "伤害" end
	local allies = line:match("^Allies in your Presence have (.+)$") or line:match("^Allies in your Presence deal (.+)$")
	if allies then
		local detail = mod(allies)
		if detail then return "你身边的友军" .. detail end
	end
	if not line:find("%d") then return end
	local patterns = {
		{"^Fissure Skills have ([%+%-]?%d+) to Limit$", "裂缝技能的数量上限 %1"},
		{"^Prevent (%+[%d%.]+%%) of Damage from Deflected Hits$", "偏转击中的伤害减免比例 %1"},
		{"^([%d%.]+%%) increased Evasion Rating from Equipped Body Armour$", "装备的胸甲提供的闪避值提高 %1"},
		{"^Recover ([%d%.]+%%) of the total Evasion Rating on your Equipped Items as Life over ([%d%.]+) seconds when you Deflect a Hit$",
			"偏转击中时，回复等同于已装备物品总闪避值 %1 的生命，持续 %2 秒"},
		{"^Requires (.+) Frenzy Charges? to use this Skill$", "使用该技能需要 %1 个狂怒球"},
		{"^Base Zone radius is (.+) metres$", "基础区域半径为 %1 米"},
		{"^Strikes (.+) times per Frenzy Charge Consumed, with (.+) more Attack Speed$", "每消耗一个狂怒球打击 %1 次，攻击速度额外提高 %2"},
		{"^Zone radius is increased by (.+) per Killing Blow with this Skill during its use, up to (.+)$", "使用此技能期间，每次致命一击使区域半径提高 %1，最多提高 %2"},
		{"^Deals (.+) more damage per previous Strike during Skill use$", "技能使用期间，每次先前的打击使伤害额外提高 %1"},
		{"^Gains (.+) Charges per Second$", "每秒获得 %1 点充能"},
		{"^Flasks gain (.+) charges per Second$", "药剂每秒获得 %1 点充能"},
		{"^Has (.+) Charm Slots?$", "拥有 %1 个护身符栏位"},
		{"^Grants (.+) additional Skill Slots?$", "额外获得 %1 个技能栏位"},
		{"^Breaks (.+) Armour on Hit$", "击中时破坏 %1 点护甲"},
		{"^Causes (.+) increased Stun Buildup$", "造成的晕眩积累提高 %1"},
		{"^Bleeding you inflict deals damage (.+) faster$", "你施加的流血造成伤害的速度加快 %1"},
		{"^Projectile Attacks have (.+) chance to Chain$", "投射物攻击有 %1 的几率连锁"},
		{"^Bow Attacks have (.+) Surpassing chance to fire an additional Projectile$", "弓攻击有 %1 的超额几率额外发射一枚投射物"},
		{"^Causes Enemies to Explode on Critical kill, for (.+) of their Life as Physical Damage$", "暴击击败的敌人爆炸，造成其生命 %1 的物理伤害"},
	}
	for _,pair in ipairs(patterns) do
		local translated, n = line:gsub(pair[1], pair[2])
		if n > 0 then return translated end
	end
end

local function field(line)
	local key, value = line:match("^([^:]+):%s*(.*)$")
	if not key then return end
	if key == "Sockets" and (value:match("^S[ S]*$") or value:match("^J[ J]*$")) then
		local _, count = value:gsub("[SJ]", "")
		return (value:sub(1, 1) == "J" and "珠宝插槽" or "装备插槽") .. "：" .. count .. " 个"
	end
	if key == "Charges used" then
		value = value:gsub("%f[%a]of%f[%A]", "/")
	elseif key:match(" recovered$") then
		-- 回复量与持续时间之间夹有颜色代码，保留原有数值和高亮。
		value = value:gsub("instantly, plus", "立即回复，另有"):gsub("%f[%a]over%f[%A]", "持续"):gsub("(%d)s", "%1秒")
	end
	local catalyst = key:match("^Quality %((%a+).-%s*%)$")
	local name = fields[key] or types[key] or itemTitle(key) or labels[key]
	if catalyst and words[catalyst] then name = "品质（" .. words[catalyst] .. "词缀）" end
	if not name then return end
	if key == "Category" then
		value = value:gsub("^%^7(.+)$", function(gem)
			-- 类别名不带等阶，原始词表按各阶宝石收录。
			local first = CN.dict.gem[gem:lower() .. " i"]
			local family = first and first:gsub(" I$", "") or CN.dict.ui[gem:lower()] or skill(gem)
			return "^7" .. family
		end)
	elseif key == "Variant" then
		local variant, count = value:match("^(.-) %((%d+) variants%)$")
		value = variant and (skill(variant) .. "（共 " .. count .. " 种）") or skill(value)
	elseif key == "Source" or key == "Version" or key == "Variants" then
		value = labels[value] or value
	else
		value = valueText(value)
	end
	return name .. "：" .. value
end

local gemBonus = {
	["Levels from Gem"]="宝石等级", ["Level from Corruption"]="腐化等级", ["Levels from Global Modifiers"]="全局词缀等级",
	["Levels from Supports"]="辅助宝石等级", ["Quality from Global Modifiers"]="全局词缀品质", ["Quality from Supports"]="辅助宝石品质",
}
local function extra(line)
	local head, suffix = line:match("^(.-) (%d+)$")
	if head == "Talisman Tier" then return "护符阶级 " .. suffix end
	local num, origin = line:match("^([%+%-%d%%]+) (.+)$")
	if origin then
		local key, capped = origin:gsub(" %(Max%)$", "")
		if gemBonus[key] then return gemBonus[key] .. " " .. num .. (capped > 0 and "（最高）" or "") end
	end
	local attr = line:match("^Sort by (.+)$")
	if attr then return "排序方式：" .. (lookup(attr) or attr) end
	local sort = line:match("^Sorting%.%.%. (.+)$")
	if sort then return "正在排序 " .. sort end
	local roll, i = line:match("^(%a+) (#?%d+:?)$")
	if roll and lookup(roll) then return lookup(roll) .. " " .. i end
	local life, resource, duration = line:match("^Recovers (.+)(%a%a%a%a) over (.+)Seconds$")
	if life and words[resource] then return "回复 " .. life .. " " .. words[resource] .. "，持续 " .. duration .. " 秒" end
	local instant, res = line:match("^Recovers (.+)(%a%a%a%a) instantly$")
	if instant and words[res] then return "立即回复 " .. instant .. " " .. words[res] end
	local used, total = line:match("^Consumes (.+)of (.+)Charges on use$")
	if used then return "使用时消耗 " .. used .. "/ " .. total .. "充能" end
	local lasts = line:match("^Lasts (.+)Seconds$")
	if lasts then return "持续 " .. lasts .. "秒" end
end

local function translate(line)
	local exact = labels[line] or types[line] or fields[line]
	if exact then return exact end
	local tag, count = line:match("^Per Equipped Item with a (.+) modifier %((%d+)%):$")
	if tag then
		local kind = words[tag] or CN.dict.tag[tag:lower()] or fields[tag] or ({Ailment="异常状态", ["Energy shield"]="能量护盾"})[tag]
		if kind then return "每件带有" .. kind .. "词缀的装备（共 " .. count .. " 件）：" end
	end
	-- 先拆掉绑定标识和亲和层级，再匹配完整词缀，防止层级编号占用数值占位符。
	local header, body = line:match("^(%d+): (.+)$")
	if not header then header, body = line:match("^(Bonded): (.+)$") end
	if body then
		local translated = mod(body)
		if not translated then
			translated = CN.stat(body)
			if translated == body then return end
			if CN.bilingual() then translated = translated:sub(#body + 3) end
		end
		if header == "Bonded" then header = CN.traditional() and "命定" or "绑定" end
		return header .. "：" .. translated
	end
	if line:find("^Requires") then return mod(line) or requirements(line) end
	if line:find("^Grants Skill:") then return mod(line) end
	local text = compare(line) or field(line) or itemTitle(line) or mod(line) or extra(line)
	if text then return text end
end

function CN.items(text)
	if CN.mode == "en" or type(text) ~= "string" or not text:find("%a") then return text end
	-- 保持前后颜色代码与空格，避免影响属性高亮、居中标题和宝石图标缩进。
	local prefix, line, tail = text:match("^(%s*)(.-)(%s*)$")
	local old = line:match("^%(replacing (.+)%)$")
	if old then
		local opening = CN.chinese() and "（替换 " or "(replacing  替换 "
		return prefix .. opening .. CN.items(old) .. (CN.chinese() and "）" or ")") .. tail
	end
	-- 表格绘制会在物品稀有度颜色前再加一个 ^7。
	while true do
		local color = line:match("^%^x%x%x%x%x%x%x%s*") or line:match("^%^%d%s*")
		if not color then break end
		prefix, line = prefix .. color, line:sub(#color + 1)
	end
	if line:sub(-2) == "^7" then line, tail = line:sub(1, -3), "^7" .. tail end
	local title, base = line:match("^([^,]+), ([^,]+)$")
	if title and not line:find("[%^:]") then
		local item = CN.name("item", base)
		local header = CN.dict.item[title:lower()] or itemTitle(title)
		if header or item ~= base then
			return prefix .. CN.ui(title, header) .. (CN.chinese() and "，" or ", ") .. item .. tail
		end
	end
	if line:find("[\128-\255]") then
		if line:find("^Maelström ") then return prefix .. CN.ui(line,itemTitle(line)) .. tail end
		if CN.chinese() and (line:find("药剂") or line:find("藥劑")) then
			line = line:gsub("^([%a%-]+) ", function(key)
				local value = flaskPart(flaskPrefix,key)
				if value then return value .. "的" end
			end):gsub(" of the (%a+)$", function(key)
				local value = flaskPart(flaskSuffix,key)
				if value then return "（" .. value .. "）" end
			end)
		end
		return prefix .. line .. tail
	end
	local content, marker = line:match("^(.-)( %^8%(Not supported in PoB yet%))$")
	local translated = translate(content or line)
	if not translated and marker then return prefix .. content .. " ^8" .. CN.ui("(Not supported in PoB yet)", "（构筑助手暂不支持）") .. tail end
	if not translated then return text end
	if marker then translated = translated .. " ^8（构筑助手暂不支持）" end
	return prefix .. CN.ui(line, translated) .. tail
end
