-- 使用 PoB 自带模板，经过真实物品解析、词缀取值和装备对比。
do
	local before = CN.mode
	local bow
	for _, item in pairs(main.rareDB.list) do
		if item.title == "+4 Chaos Bow" and item.baseName == "Fanatic Bow" then bow = item break end
	end
	assert(bow, "找不到 Fanatic Bow 模板")
	local function describe(mode)
		CN.mode = mode
		local tip = new("Tooltip"):Tooltip()
		build.itemsTab:AddItemTooltip(tip, bow, nil, true)
		local lines = {}
		for _, line in ipairs(tip.lines) do
			if line.text then lines[#lines+1] = StripEscapes(line.text) end
		end
		return table.concat(lines, "\n")
	end
	local original = describe("en")
	local zh = describe("zh")
	assert(not zh:gsub("⌘D / ⌃D",""):find("%a"), zh)
	for _, s in ipairs({
		"+4 混沌弓", "狂热之弓", "品质", "物理伤害", "火焰伤害", "元素秒伤", "混沌伤害", "总秒伤",
		"暴击几率", "每秒攻击次数", "需求", "等级", "敏捷", "附加 53 至 86 点火焰伤害",
		"攻击的元素伤害提高 68%", "暴击几率 +2.4%", "攻击速度提高 9%", "投射物技能等级",
		"⌘D / ⌃D", "武器 1", "平均伤害", "攻击频率", "实际暴击率", "击中秒伤", "敏捷需求"
	}) do
		assert(zh:find(s, 1, true), s .. "\n" .. zh)
	end
	local function numbers(text)
		local out = {}
		for n in text:gmatch("[+-]?%d+%.?%d*%%?") do out[#out+1] = n end
		return table.concat(out, " ")
	end
	assert(numbers(original) == numbers(zh), zh)
	local both = describe("both")
	for _, s in ipairs({"Chaos Bow", "混沌弓", "Fanatic Bow", "狂热之弓", "Total DPS", "总秒伤"}) do
		assert(both:find(s, 1, true), both)
	end
	assert(bow.title == "+4 Chaos Bow" and bow.baseName == "Fanatic Bow")
	CN.mode = "zh"
	assert(CN.items("^7^xFFFF77Maelstrom Star, Ruby") == "^7^xFFFF77漩涡之星，红玉")
	assert(CN.items("^xAF6025Sable Edge, Covetous Blade") == "^xAF6025玄锋，贪欲之刃")
	assert(CN.items("Seething Ultimate Life Flask of the Perpetual") == "沸腾的终极生命药剂（永久）")
	assert(CN.stat("3% increased Spell Damage per 12 Intelligence") == "每 12 点智慧使法术伤害提高 3%")
	assert(CN.stat("2 to 7 Added Attack Fire Damage per 15 Strength") == "每 15 点力量使攻击附加 2 至 7 点火焰伤害")
	assert(describe("en") == original)
	CN.mode = before
	print("狂热之弓的名称、词缀、需求、装备对比及数值通过。")
end

-- 装备比较、药剂与亲和说明中有内嵌色码和层级编号，不能整句交给机翻。
do
	local mode, offline = CN.mode, CN.offline
	local examples = {
		["(replacing ^xFFFF77Empyrean Turn, Prismatic Ring^7)"]="（替换 ^xFFFF77苍穹之环，三相戒指^7）",
		["^x7F7F7FSockets: S S S"]="^x7F7F7F装备插槽：3 个",
		["^x7F7F7FSockets: J"]="^x7F7F7F珠宝插槽：1 个",
		["^xF05050Parried lasts for an additional +2 seconds ^8(Not supported in PoB yet)"]=
			"^xF05050被招架状态持续时间 +2 秒 ^8（构筑助手暂不支持）",
		["^8Mana recovered: ^71438 ^8over ^711.70s"]="^8魔力回复量：^71438 ^8持续 ^711.70秒",
		["^8Charges used: ^78 ^8of ^736 ^8(^74 ^8uses)"]="^8充能消耗：^78 ^8/ ^736 ^8(^74 ^8次)",
		["^x7F7F7FPer Equipped Item with a Physical modifier (5):"]="^x7F7F7F每件带有物理词缀的装备（共 5 件）：",
		["^x8888FF1: 12% increased Global Physical Damage"]="^x8888FF1：全局物理伤害提高 12%",
		["^x8888FF3: Prevent +1% of Damage from Deflected Hits"]="^x8888FF3：偏转击中的伤害减免比例 +1%",
		['show them what happens to those who challenge the Vaal?"']="见识一下，挑战瓦尔人是什么下场？”",
		["^xB8DAF1Bonded: Fissure Skills have +2 to Limit"]="^xB8DAF1绑定：裂缝技能的数量上限 +2",
		["^xF05050Bonded: 15% chance for Damage of Enemies Hitting you to be Unlucky ^8(Not supported in PoB yet)"]=
			"^xF05050绑定：敌人击中你的伤害有 15% 的几率不幸 ^8（构筑助手暂不支持）",
	}
	CN.offline = function(text) error("装备说明未命中词表：" .. text) end
	for _, lang in ipairs({"zh", "tw", "both", "both_tw", "en"}) do
		assert(CN.setMode(lang))
		for original, expected in pairs(examples) do
			local actual = CN.tooltip(original)
			if lang == "zh" then assert(actual == expected, actual) end
			if lang == "en" then assert(actual == original, actual) end
			if CN.chinese() then assert(not StripEscapes(actual):find("%a"), actual) end
			if CN.bilingual() then assert(actual ~= original and StripEscapes(actual):find("%a"), actual) end
		end
		if lang == "tw" then assert(CN.tooltip("Bonded: +20 to maximum Life"):find("命定：")) end
	end
	CN.offline = offline
	assert(CN.setMode(mode))
	print("装备替换、插槽、药剂、绑定词缀和亲和说明通过。")
end

do
	local mode = CN.mode
	local original = "Supported Skills deal 30% more Attack Damage to \nenemies within 1 metre of you, scaling down to\nno bonus at 3.5 metres or further"
	local zh = "被辅助技能对 1 米内敌人造成的攻击伤害总增 30%，该加成随距离递减，达到 3.5 米后不再生效"
	assert(CN.setMode("zh"))
	assert(CN.gemStat(original) == zh)
	assert(CN.gemStat("Supported Skills Gain 2% of Damage as extra Physical Damage per 20 Life cost, up to 40%") ==
		"被辅助技能每消耗 20 点生命，获得等同于伤害 2% 的额外物理伤害，最多 40%")
	assert(CN.tooltip("^x6F9A98   Category: ^7Rapid Attacks") == "^x6F9A98   类别：^7快速攻击")
	assert(CN.gemStat("While Dual Wielding, both weapons Hit separately with 35%\nless damage") ==
		"双持时，两把武器分别击中，伤害总降 35%")
	assert(CN.setMode("tw"))
	assert(CN.gemStat(original) == CN.script(zh))
	assert(CN.setMode("en"))
	assert(CN.gemStat(original) == original)
	assert(CN.setMode(mode))
end
