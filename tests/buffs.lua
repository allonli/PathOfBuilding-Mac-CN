-- 直接使用下拉控件的原始多行提示及核心格式化函数，防止整行退回机翻。
do
	local mode, offline = CN.mode, CN.offline
	local view, cursor = build.viewMode, GetCursorPos
	build.viewMode = "CALCS"
	frame()
	frame()
	local control = build.calcsTab.sectionList[1].controls.mode
	local x, y = control:GetPos()
	GetCursorPos = function() return x+40, y+7 end
	control:OnKeyDown("LEFTBUTTON")
	control:OnKeyUp("LEFTBUTTON")
	GetCursorPos = function() return x+40, y+36 end
	local buffs = "Berserk, Cannibalism II, Direstrike II, Herbalism II, Innervate, Rage, Thornskin II, Vitality II, Wind Dancer"
	local actor = { output = {
		BuffList = buffs,
		CombatList = "3 Frenzy Charges, Onslaught, Tailwind",
		CurseList = "Vulnerability (2 stacks), Poison (1 stack)",
	} }
	CN.offline = function(text) error("效果或模式说明未命中词表 " .. text) end
	for _, lang in ipairs({"zh", "tw", "both", "both_tw", "en"}) do
		assert(CN.setMode(lang))
		frame()
		frame()
		assert(control.hoverSel == 2)
		local lines = {}
		for _, line in ipairs(control.tooltip.lines) do lines[#lines+1] = line.text end
		local tip = table.concat(lines)
		local list = CN.display(formatCalcStr("{output:BuffList}", actor))
		local combat = CN.display(formatCalcStr("{output:CombatList}", actor))
		local curse = CN.display(formatCalcStr("{output:CurseList}", actor))
		if lang ~= "en" then
			for _, word in ipairs({"本页", "左侧", "城镇", "藏身处", "猛攻", "敌人抗性"}) do
				assert(tip:find(CN.script(word), 1, true), tip)
			end
			local expected = CN.traditional() and "狂戰、食人二階、極惡打擊二階、藥草學二階、亢奮、盛怒、荊棘之皮二階、活力二階、風魔舞者"
				or "盛怒、吞灵二阶、蛮勇打击二阶、药草学二阶、闪电支配、怒火、荆棘皮肤二阶、活力二阶、风舞者"
			assert(list:find(expected, 1, true), list)
			local named = CN.formatBuffList("Ruzhan, the Blazing Sword, Spectre: Anundr, the Sandworm")
			assert(named:find(CN.traditional() and "安、幽魂：沙蟲" or "炽焰之剑、灵体：沙虫", 1, true), named)
			assert(combat:find(CN.script("狂怒球 × 3、猛攻、顺风"), 1, true), combat)
			assert(curse:find(CN.script("脆弱（2 层）、中毒（1 层）"), 1, true), curse)
		end
		if CN.chinese() then
			assert(not (tip .. list .. combat .. curse):find("%a"), tip .. list .. combat .. curse)
		else
			assert(tip:find("Unbuffed:") and list:find(buffs, 1, true), tip .. list)
		end
		assert(actor.output.BuffList == buffs and formatCalcStr("{output:BuffList}", {output={}}) == "")
	end
	control:OnKeyDown("ESCAPE")
	assert(not control.dropped)
	build.viewMode, GetCursorPos, CN.offline = view, cursor, offline
	assert(CN.setMode(mode))
	print("计算模式说明、增益与减益列表五种语言模式通过。")
end
