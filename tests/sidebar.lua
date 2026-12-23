-- 逐行悬停默认构筑侧栏，尤其检查暴击率公式，确保数值没有送进机器翻译。
do
	local mode, get, draw, offline = CN.mode, GetCursorPos, CN.rawDraw, CN.offline
	local missing, seen = {}, {}
	CN.offline = function(line) missing[line] = true return nil end
	CN.rawDraw = function(x, y, align, size, font, text)
		if type(text) == "string" then seen[StripEscapes(text)] = true end
		return draw(x, y, align, size, font, text)
	end
	build.viewMode = "TREE"
	for _, lang in ipairs({"zh", "tw"}) do
		assert(CN.setMode(lang))
		seen = {}
		frame()
		local box = build.controls.statBox
		local x, y = box:GetPos()
		y = y+2
		for _, row in ipairs(box.list) do
			if row.breakdown then
				GetCursorPos = function() return x+90, y+3 end
				frame()
				frame()
			end
			y = y+row.height
		end
		assert(seen[lang == "zh" and "= 5.00% (暴击率)" or "= 5.00% (暴擊率)"], lang)
		assert(seen[lang == "zh" and "暴击确认判定：" or "暴擊確認判定："], lang)
		assert(seen["× 0.25 (命中率)"])
	end
	GetCursorPos, CN.rawDraw, CN.offline = get, draw, offline
	assert(CN.setMode(mode))
	frame()
	local failures = {}
	for input in pairs(missing) do failures[#failures+1] = input end
	assert(#failures == 0, table.concat(failures, "\n"))
	assert(CN.breakdown("^7x 0.13 ^8(chance to hit)") == "^7× 0.13 ^8(命中率)")
	print("侧栏悬停简繁明细和暴击确认判定通过。")
end
