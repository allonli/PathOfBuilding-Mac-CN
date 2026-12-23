-- 三个入口都走整组提示。保留同一个提示对象切换语言，覆盖缓存失效和未生效宝石。
do
	local mode, offline = CN.mode, CN.offline
	local tab = build.skillsTab
	local skill = {effectList = {}, minion = {mainSkill = {effectList = {
		{grantedEffect = {name="Sword Slash"}, level=12, quality=3},
	}}}}
	local group = {
		enabled = true, sourceItem = {name="Sable Edge, Covetous Blade", rarity="UNIQUE"},
		displaySkillList = {skill}, gemList = {},
	}
	for i, name in ipairs({"Feasting Blade", "Vitality II", "Cannibalism II", "Herbalism II", "Thornskin II"}) do
		local gem = {nameSpec=name, level=i == 1 and 18 or 1, quality=0, enabled=true}
		group.gemList[i] = gem
		skill.effectList[i] = {grantedEffect={name=name}, srcInstance=gem, level=gem.level, quality=0}
	end
	group.gemList[1].corrupted, group.gemList[1].corruptLevel = true, -1
	skill.effectList[1].level, skill.effectList[1].quality = 23, 6
	for i, name in ipairs({"Execute III", "Rapid Attacks II", "Rage III", "Brutality I"}) do
		table.insert(group.gemList, {nameSpec=name, level=1, quality=0, color=colorCodes.NORMAL,
			grantedEffect=i > 1 and {name=name, support=true}, enabled=i ~= 2, superseded=i == 3})
	end
	local index = #tab.socketGroupList + 1
	tab.socketGroupList[index] = group
	local list, side, calc = new("Tooltip"):Tooltip(), new("Tooltip"):Tooltip(), new("Tooltip"):Tooltip()
	local names, count = {}, 0
	for _, gem in pairs(data.gems) do
		if not names[gem.name] then
			names[gem.name], count = true, count + 1
		end
	end
	assert(count >= 1228)
	local function read(tip)
		local lines = {}
		for _, line in ipairs(tip.lines) do
			if line.text then lines[#lines+1] = StripEscapes(CN.display(line.text)) end
		end
		return table.concat(lines)
	end
	CN.offline = function(text) error("技能组不应调用机翻 " .. text) end
	for _, lang in ipairs({"zh", "both", "tw", "both_tw", "en"}) do
		assert(CN.setMode(lang))
		tab.controls.groupList:AddValueTooltip(list, index, group)
		build.controls.mainSocketGroup.tooltipFunc(side, nil, index)
		build.calcsTab.socketGroupRow[1].control.tooltipFunc(calc, nil, index)
		local text = read(list)
		assert(text == read(side) and text == read(calc), text)
		if lang ~= "en" then
			local expected = CN.traditional() and {"漆黑之刃", "狂宴之刃", "活力二階", "食人二階", "藥草學二階", "荊棘之皮二階"}
				or {"玄锋", "噬血之刃", "活力二阶", "吞灵二阶", "药草学二阶", "荆棘皮肤二阶"}
			for _, name in ipairs(expected) do assert(text:find(name, 1, true), text) end
			for _, word in ipairs({"主动技能 1：", "等级 18+5", "品质 0+6%", "腐化-1", "召唤物主技能",
					"未生效的宝石", "暂不支持", "已禁用", "已被其他宝石替代", "无法辅助"}) do
				assert(text:find(CN.script(word), 1, true), text)
			end
		end
		if CN.chinese() then
			assert(not text:find("%a"), text)
			for name in pairs(names) do
				local title = CN.name("gem", name)
				local line = StripEscapes(CN.tooltip(CN.groupGem("^7", name, 17, "+5", 6, "+9")))
				assert(title ~= name and not line:find("%a") and line:find(title, 1, true), lang .. " " .. name .. " " .. line)
			end
		else
			assert(text:find("Feasting Blade", 1, true) and text:find("Cannibalism II", 1, true), text)
		end
		if lang == "en" then assert(text:find("Feasting Blade 18+5/0+6 C-1", 1, true), text) end
	end
	tab.socketGroupList[index], CN.offline = nil, offline
	assert(CN.setMode(mode))
	print("技能、主技能与计算页的技能组提示五种模式通过，简繁各检查 " .. count .. " 个技能和宝石名。")
end
