-- 交易链接、分数和币种代码仍由英文核心处理，切换语言只能改变显示。
do
	local mode = CN.mode
	local price = "^7Price: 2200 divine"
	local score = "  ^x00FF00Full DPS: +61.2%^7 (weight: 1.00)"
	local function has(value, part)
		assert(value:find(part, 1, true), value .. " 缺少 " .. part)
	end
	assert(CN.setMode("zh"))
	has(CN.tooltip(price), "2200 神圣石")
	has(CN.tooltip("Tower Shield"), "塔盾")
	has(CN.tooltip("^x7F7F7FKalguuran Tower Shield"), "^x7F7F7F卡古兰塔盾")
	has(CN.tooltip("Agony Guard"), "苦痛之卫")
	has(CN.tooltip("Plague Tower"), "瘟疫之塔")
	has(CN.tooltip("Damnation Ornament"), "诅咒饰物")
	has(CN.tooltip("Allocates Chakra of Thought"), "思维脉轮")
	has(CN.tooltip("Concentrated Ultimate Mana Flask of the Sylvan"), "浓缩的终极魔力药剂（林荫）")
	has(CN.tooltip("Full-bodied Ultimate Mana Flask of the Verdant"), "全型的终极魔力药剂（苍翠）")
	has(CN.tooltip("Compact 终极魔力药剂 of the Verdant"), "紧凑的终极魔力药剂（苍翠）")
	has(CN.tooltip("Fate Twirl"), "命运之旋")
	has(CN.tooltip("Maelström Refuge"), "漩涡庇护")
	has(CN.tooltip("Oblivion Paw"), "湮灭兽爪")
	has(CN.tooltip("Ghoul Hand"), "食尸鬼之手")
	has(CN.tooltip("Storm Guard"), "风暴之卫")
	has(CN.items("Sable Edge"), "玄锋")
	assert(CN.items("My Sword") == "My Sword")
	has(CN.tooltip("92% chance to Intimidate enemies in your Presence on kill"), "92% 的几率威吓")
	has(CN.tooltip("Purifies on Killing Blow"), "击杀时净化")
	has(CN.tooltip("Buried Blades are Ancestrally Boosted"), "先祖加持")
	has(CN.tooltip("Can have 1 additional Crafted Modifier"), "额外拥有 1 条工艺词缀")
	has(CN.tooltip("+110 to Stun and Ailment Threshold"), "晕眩和异常状态阈值 +110")
	has(CN.oil("Fear"), "浓缩的液化恐惧")
	has(CN.oil("Disgust"), "液化憎恶")
	has(CN.oil("Guilt"), "稀释的液化内疚")
	has(CN.tooltip("Supported Skills deal 35% more Melee Physical Damage"), "近战物理伤害额外提高 35%")
	has(CN.tooltip("Can Block Projectile Damage from enemies within 1.5 metres"), "1.5 米内")
	has(CN.tooltip("Grants Skill: Level 18 Feasting Blade"), "18 级噬血之刃")
	has(CN.tooltip(score), "总秒伤：+61.2%^7（权重 1.00）")
	has(CN.tooltip("  ^2Overall: +61.2%"), "综合评分：+61.2%")
	has(CN.display("Total Price: 1.5 divine, 8 chaos"), "1.5 神圣石，8 混沌石")
	has(CN.display("Search for 2200 divine"), "2200 神圣石")
	has(CN.display("0.50: Effective Hit Pool"), "0.50：有效生命池")
	has(CN.display("Exalted Orb Equivalent"), "等值崇高石")
	has(CN.display("Rune Behaviour:"), "符文处理")
	has(CN.display("# of Empty Sockets:"), "空插槽")
	local function check(entry)
		local zh = CN.tradeMod(entry.text)
		local _, expected = entry.text:gsub("#", "")
		local _, count = zh:gsub("#", "")
		assert(not zh:find("%a") and count == expected, entry.text .. " → " .. zh)
	end
	local mods = LoadModule("Data/QueryMods")
	for _, language in ipairs({"tw", "zh"}) do
		assert(CN.setMode(language))
		has(CN.tooltip("Soul Core of Tacati"), language == "tw" and "特卡蒂靈魂核心" or "塔卡提的灵核")
		for _, emotion in pairs(data.emotions) do
			local title = CN.tooltip(emotion.name)
			assert(title == CN.name("item", emotion.name) and not title:find("%a"), emotion.name)
			has(CN.itemSearchText({emotion=emotion}), title)
		end
		for _, kind in ipairs({"Explicit","Implicit","Corrupted"}) do
			for _, mod in pairs(mods[kind]) do check(mod.tradeMod) end
		end
		for _, group in ipairs(require("Data.TradeSiteStats")) do
			if group.id == "pseudo" then for _, entry in ipairs(group.entries) do check(entry) end end
		end
	end
	has(CN.tradeLeague("HC Conquerors of Wraeclast"),"专家")
	has(CN.tradeLeague("Hardcore"), "专家")
	assert(CN.tradeLeague("Private 37") == "Private 37")
	for _, stat in ipairs(data.powerStatList) do
		if stat.stat then
			local line = CN.tooltip("  ^1" .. stat.label .. ": -12.5%^7 (weight: 0.50)")
			has(line, "-12.5%^7（权重 0.50）")
			assert(not StripEscapes(line):find("%a"), line)
		end
	end
	for id, zh in pairs({exalted="崇高石", chaos="混沌石", divine="神圣石", aug="增幅石",
		transmute="蜕变石", regal="富豪石", vaal="瓦尔宝珠", annul="剥离石", alch="点金石", mirror="卡兰德的魔镜"}) do
		has(CN.tooltip("Price: 2 " .. id), "2 " .. zh)
	end
	assert(CN.setMode("tw"))
	has(CN.tooltip("Kalguuran Tower Shield"), "卡爾葛塔盾")
	assert(CN.tradeLeague("Standard") == "標準")
	has(CN.tooltip(price),"2200 神聖石")
	has(CN.tooltip("Full-bodied Ultimate Mana Flask of the Sylvan"), "濃郁的終極魔力藥劑（森林）")
	has(CN.oil("Guilt"), "稀釋的液態罪惡")
	has(CN.display("Orb of Annulment"), "無效石")
	for _, pair in ipairs({{"both","神圣石"},{"both_tw","神聖石"}}) do
		assert(CN.setMode(pair[1]))
		has(CN.tooltip(price),pair[2])
		has(CN.tooltip(price),"divine")
	end
	assert(CN.setMode("en"))
	assert(CN.oil("Fear") == "Fear")
	assert(CN.tooltip(price)==price and CN.tooltip(score)==score)
	assert(CN.setMode(mode))
end
