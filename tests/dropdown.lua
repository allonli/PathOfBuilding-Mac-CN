-- 下拉框有独立的输入缓冲区。别名命中后仍须返回原始列表项，退格按字符删除。
do
	local mode, paste, keys = CN.mode, Paste, IsKeyDown
	local values = {{label="Fanatic Bow"}, {label="Eviscerate"}, {label="混合名"}}
	local menu = new("DropDownControl"):DropDownControl(nil, {0, 0, 300, 20}, values)
	for _, lang in ipairs({"en", "zh", "tw", "both", "both_tw"}) do
		assert(CN.setMode(lang))
		menu.dropped = true
		for _, term in ipairs({"混合", "剔骨", "狂热之弓", "盲信之弓", "fan BOW"}) do
			menu:OnChar(term)
			assert(menu:GetDropCount() == 1, term)
			menu:OnChar("錯")
			assert(menu:GetDropCount() == 0)
			menu:OnKeyDown("BACK")
			assert(menu.searchTerm == term and menu:GetDropCount() == 1)
			menu:OnKeyDown("ESCAPE")
			assert(menu.searchTerm == "" and menu:GetDropCount() == #values)
		end
		IsKeyDown = function(k) return k == "CTRL" end
		Paste = function() return "狂热　Bow\n" end
		menu:OnKeyDown("v")
		IsKeyDown, Paste = keys, paste
		assert(menu:GetDropCount() == 1)
		menu:SetSel(1)
		menu:ResetSearch()
		assert(menu:GetSelValue() == values[1] and CN.mode == lang)
	end
	assert(CN.setMode(mode))
end
