-- 由 compare_dps.py 在构筑用例之前加载，同时检查数据覆盖及真实天赋提示的组装路径。
do
	local modeBefore = CN.mode
	CN.mode = "zh"
	local names, stats, variants, flavour = 0, 0, 0, 0
	local function numbers(line)
		local values = {}
		for token in line:gmatch("%d+%.?%d*%%?") do table.insert(values, token) end
		table.sort(values)
		return table.concat(values, ",")
	end
	local function check(text, isStat)
		local result = CN.tree("^x8888FF" .. text)
		assert(result:sub(1, 8) == "^x8888FF", result)
		if isStat then assert(numbers(text) == numbers(result:sub(9)), text .. " / " .. result) end
		assert(result:find("[\228-\233]") and not result:find("%a%a%a", 9) and not result:find("{"), result)
	end
	for _, node in pairs(dofile("TreeData/1_0/tree.lua").nodes) do
		check(node.name)
		names = names + 1
		for _, line in ipairs(node.stats) do check(line, true) stats = stats + 1 end
		for _, option in pairs(node.options or {}) do
			if option.name then check(option.name) variants = variants + 1 end
			for _, line in ipairs(option.stats or {}) do check(line, true) stats = stats + 1 end
		end
		if node.flavourText then check(node.flavourText) flavour = flavour + 1 end
	end
	assert(names >= 5459 and stats >= 8794 and variants >= 2059 and flavour >= 94)
	print("已验证天赋、词缀、变体、背景文本", names, stats, variants, flavour)
	local function hover(id)
		local tip = new("Tooltip"):Tooltip()
		build.treeTab.viewer:AddNodeTooltip(tip, build.spec.nodes[id], build, 0)
		local result = {}
		for _, line in ipairs(tip.lines) do result[#result + 1] = line.text end
		return table.concat(result, "\n")
	end
	local shock = hover(4)
	assert(shock:find("感电几率") and shock:find("提高 15%", 1, true) and shock:find("隐藏提示"), shock)
	assert(not shock:find("正在翻译") and not shock:find("未通过校验"), shock)
	-- 0.28 按住 ⌥ 后可跨行悬停，不得把中文字符拆成多个字节。
	local keyword = new("Tooltip"):Tooltip()
	keyword.keywords = {Shock = "Shock"}
	keyword.maxWidth = 27
	keyword:AddLine(14, "^x8888FF触发感电")
	local word = ""
	for _, row in ipairs(keyword.lines) do
		for _, span in ipairs(row.keywords) do
			assert(span.id == "Shock" and #span.text == 3, row.text)
			word = word .. span.text
		end
	end
	assert(word == "感电" and keyword.keywords["感电"] == nil, word)
	local tailwind = hover(30)
	assert(tailwind:find("聚风") and tailwind:find("提速尾流"), tailwind)
	assert(CN.tree("Projectiles deal 16.5% increased Damage with Hits against Enemies further than 6m")
		:find("6 米外的敌人造成的击中伤害提高 16.5%", 1, true))
	assert(CN.tree("^1Unknown modifier ^8(Not supported in PoB yet)") == "^1Unknown modifier ^8（PoB 暂不支持）")
	assert(CN.tree("Unknown modifier") == "Unknown modifier")
	assert(CN.tree("^x33FF77-0.25s Cast Time ^8[-0.1s per point]") == "^x33FF77-0.25秒 施法时间 ^8[-0.1秒 每点]")
	assert(CN.tree("Gain 3 Rage when you kill a Bleeding Enemy"):find("3 点怒火", 1, true))
	CN.mode = "en"
	assert(hover(4):find("15% increased chance to Shock", 1, true))
	CN.mode = "both"
	local both = hover(4)
	assert(both:find("Shock Chance") and both:find("感电几率"), both)
	CN.mode = modeBefore
	print("1.0 天赋及变体、词缀、背景文本、悬停提示和三种语言通过。")
end
