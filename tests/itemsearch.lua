-- 用原生装备库、制作与配置弹窗确认显示语言和查询语言互相独立。
do
	local mode, view, tab = CN.mode, build.viewMode, build.itemsTab
	local rare, unique = tab.controls.rareDB, tab.controls.uniqueDB
	local function search(db, scope, text)
		db.controls.searchMode:SetSel(scope)
		db.controls.search:SetText(text, true)
		assert(db.controls.search.buf == text)
		db:ListBuilder()
		return db.list
	end
	local function has(rows, title)
		for _, item in ipairs(rows) do
			if item.title == title then return item end
		end
	end
	build.controls.modeItems:Click()
	frame()
	local initial = #search(rare, 1, "")
	-- 整句词表未覆盖的传奇专属效果也应至少能按本地术语检索。
	local offline = CN.offline
	CN.offline = function(text) error("搜索意外调用机翻 " .. text) end
	for _, db in ipairs({rare, unique}) do
		for _, item in pairs(db.db.list) do
			assert(CN.modSearchText(item.name):find("[\228-\233]"), item.name)
			for _, lines in ipairs({item.enchantModLines, item.runeModLines, item.implicitModLines, item.explicitModLines}) do
				for _, line in pairs(lines) do
					if line.line:find("%a") then assert(CN.modSearchText(line.line):find("[\228-\233]"), line.line) end
				end
			end
		end
	end
	CN.offline = offline
	for _, language in ipairs({"en", "zh", "tw", "both", "both_tw"}) do
		assert(CN.setMode(language))
		local bow = assert(has(search(rare, 2, "混沌弓"), "+4 Chaos Bow"))
		local label = StripEscapes(rare:GetRowValue(1, 1, bow))
		assert((label:find("Fanatic Bow", 1, true) ~= nil) == not CN.chinese(), label)
		if language ~= "en" then assert(label:find(CN.traditional() and "盲信之弓" or "狂热之弓", 1, true), label) end
		for _, query in ipairs({"狂热之弓", "盲信之弓", "krzg", "mangxin", "fanatic bow"}) do
			assert(has(search(rare, 2, query), bow.title) == bow, query)
		end
		assert(not has(search(rare, 3, "狂热之弓"), bow.title))
		assert(not has(search(rare, 2, "攻击速度"), bow.title))
		for _, query in ipairs({"攻击速度", "攻擊速度", "暴击几率 +2.4%", "increased attack speed",
				"暴击率", "(火焰|冰霜)伤害", "（火焰｜冰霜）伤害", "非词缀|暴击几率"}) do
			assert(has(search(rare, 3, query), bow.title) == bow, query)
		end
		assert(has(search(rare, 1, "混沌弓 投射物"), bow.title) == bow)
		assert(not has(search(rare, 1, "混沌弓 绝无此词"), bow.title))
		assert(not has(search(rare, 3, "(冰霜|闪电)伤害"), bow.title))
		for _, query in ipairs({"玄锋", "漆黑之刃", "xf", "qiheizhiren", "玄锋 生命偷取", "(Sable|Covetous) Blade"}) do
			assert(has(search(unique, 1, query), "Sable Edge"), query)
		end
		assert(#search(rare, 1, "绝无此装备") == 0 and #search(rare, 1, "") == initial)
		assert(CN.mode == language)
	end
	search(unique, 1, "")
	local item, rarity, kind, base = tab.displayItem, tab.lastCraftRaritySel, tab.lastCraftTypeSel, tab.lastCraftBaseSel
	tab.controls.craftDisplayItem:Click()
	local c = assert(main.popups[1]).controls
	for i, name in ipairs(c.type.list) do if name == "Bow" then c.type:SetSel(i) break end end
	local function selectFirst(drop, term)
		drop:ResetSearch()
		drop:OnSearchChar(term)
		assert(drop:GetDropCount() > 0, term)
		drop:SetSel(1)
		drop:ResetSearch()
		return drop:GetSelValue()
	end
	assert(selectFirst(c.base, "狂热之弓").name == "Fanatic Bow")
	assert(selectFirst(c.base, "盲信之弓").name == "Fanatic Bow")
	assert(selectFirst(c.base, "kuangrezhigong").name == "Fanatic Bow")
	c.save:Click()
	assert(tab.displayItem.baseName == "Fanatic Bow")
	assert(selectFirst(tab.controls.displayItemAffix1, "物理伤害").modList)
	tab.controls.displayItemAddCustom:Click()
	c = assert(main.popups[1]).controls
	assert(selectFirst(c.modSelect, "完美磨砺精髓").essence.name == "Perfect Essence of Abrasion")
	local line = selectFirst(c.modSelect, "物理傷害").mod[1]
	c.save:Click()
	assert(tab.displayItem:BuildRaw():find(line, 1, true), line)
	tab:SetDisplayItem(item)
	tab.lastCraftRaritySel, tab.lastCraftTypeSel, tab.lastCraftBaseSel = rarity, kind, base
	build.controls.modeConfig:Click()
	frame()
	assert(CN.setMode("en"))
	build.configTab.customModsBlockControls[1].controls.addModBtn:Click()
	c = assert(main.popups[1]).controls
	for _, term in ipairs({"深淵耗損 冰冷", "深渊耗散　冰霜", "深渊 cold"}) do
		c.search:SetText(term, true)
		assert(c.listControl.selValue.text == "Abyssal Wasting also applies -13% to Cold Resistance", term)
	end
	c.close:Click()
	build.viewMode = view
	assert(CN.setMode(mode))
	frame()
	print("装备库、底材、制作词缀和配置词缀的跨语言检索与原值选择通过。")
end
