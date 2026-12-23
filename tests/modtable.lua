-- 把原始词缀交给 PoB 明细控件，固定表格后切换五种语言，复查列宽、来源定位和数值。
do
	local mode, offline = CN.mode, CN.offline
	local ctl = new("CalcBreakdownControl"):CalcBreakdownControl(build.calcsTab)
	local actor = ctl:GetActor()
	local function mod(value, kind, name, source, flags, tag)
		return { value=value, mod={ name=name, type=kind, source=source, flags=flags or 0, keywordFlags=0, tag } }
	end
	local rows = {
		mod(40, "INC", "Damage", "Tree:30636", OR64(ModFlag.Hit, ModFlag.Weapon2H), {type="Condition", var="WeaponSet1"}),
		mod(20, "INC", "Damage", "Base", OR64(ModFlag.Hit, ModFlag.Weapon2H, ModFlag.WeaponMelee), {type="Condition", var="DualWielding"}),
		mod(12, "INC", "Damage", "Base", OR64(ModFlag.Hit, ModFlag.Sword)),
		mod(3, "BASE", "Multiplier:WindDancerStacksLimit", "Skill:WindDancerPlayer", 0, {type="GlobalEffect", effectType="Buff"}),
		mod(50, "BASE", "LightningResist", "EnemyConfig"),
		mod(-50, "MORE", "CurseEffectOnSelf", "Unique", 0, {type="Condition", var="Effective"}),
	}
	actor.breakdown.CNTestRows = {modList=rows}
	local data = { x=10, y=20, width=10, {breakdown="CNTestRows"} }
	local view = { x=0, y=0, width=1920, height=1080 }
	CN.offline = function(text) error("来源表不应调用机器翻译：" .. text) end
	assert(CN.setMode("en"))
	ctl:SetBreakdownData(data, true)
	for _, lang in ipairs({"zh", "tw", "both", "both_tw", "en"}) do
		assert(CN.setMode(lang))
		local draw, seen = CN.rawDraw, {}
		CN.rawDraw = function(x, y, align, size, font, text)
			seen[StripEscapes(text)] = true
			return draw(x, y, align, size, font, text)
		end
		ctl:Draw(view)
		CN.rawDraw = draw
		local section = ctl.sectionList[1]
		local byValue = {}
		for _, row in ipairs(section.rowList) do
			byValue[row.value] = row
			for _, col in ipairs(section.colList) do
				local value = row[col.key]
				if value then
					assert(seen[StripEscapes(value)], "明细被重复翻译：" .. value)
					assert(col.width >= DrawStringWidth(12, "VAR", value) + 6, value)
					if CN.chinese() then assert(not StripEscapes(value):find("%a"), value) end
				end
			end
		end
		assert(byValue[40].sourceNameNode.dn == "Two Handed Damage")
		assert(byValue[40].flags == CN.ui("Hit, Weapon2H", "击中、双手武器"))
		assert(byValue[40].tags == CN.ui("Condition: Weapon Set 1", "条件：武器组 1"))
		assert(byValue[20].flags == CN.ui("Hit, Weapon2H, WeaponMelee", "击中、双手武器、近战武器"))
		assert(byValue[20].tags == CN.ui("Condition: Dual Wielding", "条件：双持"))
		assert(byValue[12].flags == CN.ui("Hit, Sword", "击中、剑"))
		assert(byValue[3].sourceName == CN.ui("Wind Dancer", CN.traditional() and "風魔舞者" or "风舞者"))
		assert(byValue[50].displayValue == CN.ui("+50 base", "基础 +50"))
		assert(byValue[50].source == CN.ui("EnemyConfig", "敌人配置"))
		assert(byValue[50].name == CN.ui("Lightning Resist", "闪电抗性"))
		assert(byValue[-50].name == CN.ui("Curse Effect On Self", "受到的诅咒效果"))
		assert(byValue[-50].tags == CN.ui("Condition: Effective", "条件：实际秒伤模式"))
		assert(byValue[-50].displayValue == CN.ui("50% less", "总降 50%"))
		assert(byValue[-50].source == CN.ui("Unique", "传奇敌人"))
		local extra = {source="Eviscerate Strikes", name="Life Degen Percent"}
		CN.formatModSection({colList={}, rowList={extra}})
		assert(extra.source == CN.ui("Eviscerate Strikes", "剔骨连击"))
		assert(extra.name == CN.ui("Life Degen Percent", "每秒流失生命百分比"))
		assert(section.colList[4].label == CN.ui("Notes", "条件与效果"))
		assert(CN.modValue("+50 base Lightning Resist") == CN.ui("+50 base Lightning Resist", "闪电抗性基础 +50"))
		assert(CN.modTotal("Tree") == CN.ui("Total from Tree:", "天赋合计："))
		if CN.chinese() then
			for _, family in ipairs({ ModFlag, KeywordFlag }) do
				for flag in pairs(family) do
					local row = {flags=flag, source="Base"}
					CN.formatModSection({colList={}, rowList={row}})
					assert(not row.flags:find("%a"), flag)
				end
			end
		end
	end
	assert(not rows[1].displayValue and rows[1].mod[1].var == "WeaponSet1")
	actor.breakdown.CNTestRows = nil
	CN.offline = offline
	assert(CN.setMode(mode))
	print("词缀来源表、技能标记、表格列宽与固定后语言切换通过。")
end
