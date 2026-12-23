-- 从计算页输入到实际高亮。查无结果、清空及切换语言后，原有英文搜索仍可用。
do
	local mode, view, draw = CN.mode, build.viewMode, CN.drawCalc
	local tab, config = build.calcsTab, build.configTab
	local calcEdit, configEdit = tab.controls.search, config.controls.search
	local oldCalc, oldConfig = calcEdit.buf, configEdit.buf
	local highlighted
	CN.drawCalc = function(x, y, align, size, font, text, width)
		if text:sub(1, #colorCodes.HIGHLIGHT) == colorCodes.HIGHLIGHT then
			highlighted[StripEscapes(text)] = true
		end
		return draw(x, y, align, size, font, text, width)
	end
	build.viewMode = "CALCS"
	local function search(query)
		highlighted = {}
		calcEdit:SetText("")
		if query ~= "" then calcEdit:OnChar(query) end
		runCallback("OnFrame")
		assert(not launch.promptMsg and calcEdit.buf == query, launch.promptMsg or calcEdit.buf)
	end
	search("技能擊中傷害")
	assert(highlighted["Skill Hit Damage:"] and not highlighted["Crits:"])
	search("闪电")
	assert(highlighted["Lightning:"] and not highlighted["Fire:"])
	search("主手　暴击")
	assert(highlighted["MH Crit Chance:"] and not highlighted["OH Crit Chance:"])
	search("MH Multi")
	assert(highlighted["MH Crit Multiplier:"])
	search("[")
	assert(not next(highlighted))
	search("^mh crit")
	assert(highlighted["MH Crit Chance:"])
	search("")
	assert(not next(highlighted))
	CN.drawCalc = draw
	calcEdit:SetText(oldCalc)

	-- 全量检查面板实际显示的标签，包含着色文本、多余空格及简繁用词差异。
	for _, lang in ipairs({"zh", "tw"}) do
		assert(CN.setMode(lang))
		local function checkCalc(label)
			if not label then return end
			local query = StripEscapes(CN.calcs(label))
			assert(CN.searchCalc(label, query), label .. " / " .. query)
		end
		for _, section in ipairs(tab.sectionList) do
			for _, sub in ipairs(section.subSection) do
				checkCalc(sub.label)
				for _, row in ipairs(sub.data) do
					checkCalc(row.label)
					for _, col in ipairs(row) do
						if col.format and col.format:sub(-1) == ":" then checkCalc(col.format) end
					end
				end
			end
		end
		for _, option in ipairs(require("Modules.ConfigOptions")) do
			if option.label then
				local query = StripEscapes(CN.display(option.label))
				assert(CN.searchConfig(option.label, query), option.label .. " / " .. query)
			end
		end
	end
	assert(CN.setMode("en"))
	configEdit:SetText("敌人 闪电", true)
	assert(config.varControls.enemyLightningResist:IsShown() and not config.varControls.enemyLevel:IsShown())
	configEdit:SetText("敵人等級", true)
	assert(config.varControls.enemyLevel:IsShown() and not config.varControls.enemyLightningResist:IsShown())
	configEdit:SetText(oldConfig, true)
	assert(CN.searchCalc("MH Crit Chance", "暴擊機率") and CN.searchCalc("MH Inc. Att. Speed", "攻击速度"))

	local selector = new("GemSelectControl"):GemSelectControl(nil, {0,0,300,20}, build.skillsTab, 1, function() end)
	selector.sortCache = {canSupport = {}, dps = {}}
	for _, query in ipairs({"剔骨:近战:主动", "剔骨：近戰：主動", "剔骨:melee", "Eviscerate:近战"}) do
		selector:BuildList(query)
		assert(not selector.noMatches and selector.gems[selector.list[1]].name == "Eviscerate", query)
	end
	selector:BuildList("剔骨:-近战")
	assert(selector.noMatches)
	selector.dropped = true
	selector:OnChar("剔骨：近戰")
	selector:OnKeyDown("RETURN")
	assert(selector.gemName == "Eviscerate" and selector.buf == "Eviscerate")

	local viewer = build.treeTab.viewer
	local oldParams = viewer.searchParams
	for _, terms in ipairs({{"几率提高"}, {"增加15%感電機率"}, {"感电", "感電機率"}}) do
		viewer.searchParams = terms
		assert(viewer:DoesNodeMatchSearchParams(build, build.spec.nodes[4]))
		assert(not viewer:DoesNodeMatchSearchParams(build, build.spec.nodes[30]))
	end
	viewer.searchParams = oldParams
	assert(CN.searchTreeName("Melee Damage ", "近戰傷害"))
	assert(CN.searchTreeName("Armour and  Applies to Lightning Damage", "对闪电伤害生效"))
	local nodes = build.spec.tree.nodes
	local oils = new("NotableDBControl"):NotableDBControl(nil, {10,20,360,400}, build.itemsTab, nodes, "ANOINT")
	oils.controls.searchMode:SetSel(2)
	oils.controls.search:SetText("熟能生巧", true)
	assert(oils:DoesNotableMatchFilters(nodes[58397]))
	oils.controls.search:SetText("敏捷", true)
	assert(not oils:DoesNotableMatchFilters(nodes[58397]))
	oils.controls.searchMode:SetSel(3)
	assert(oils:DoesNotableMatchFilters(nodes[58397]))
	local fish = "Metadata/Monsters/Parasites/PirateFishParasite"
	local source = new("MinionSearchListControl"):MinionSearchListControl(nil, {0,80,210,230}, build.data, {fish}, {list={}}, "Source", false)
	for _, term in ipairs({"深渊之鱼", "深淵之魚", "Abyss Fish"}) do
		source.controls.searchText:SetText(term, true)
		assert(source.list[1] == fish, term)
	end
	assert(CN.setMode(mode))
	build.viewMode = view
	print("计算页高亮、配置筛选、技能标签、天赋词条、涂油及召唤物简繁搜索通过。")
end
