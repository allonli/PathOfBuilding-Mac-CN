-- 经过配置页的实际弹窗控件，检查空结果、重新搜索、选中、添加及撤销。
do
	local mode, view, cursor = CN.mode, build.viewMode, GetCursorPos
	local tab = build.configTab
	local original = "Abyssal Wasting also applies -13% to Cold Resistance"
	local function values(text)
		local numbers = {}
		for n in text:gmatch("[+-]?%d+%.?%d*%%?") do numbers[#numbers + 1] = n end
		table.sort(numbers)
		return table.concat(numbers, " ")
	end
	local function hover(control)
		local x, y = control:GetPos()
		GetCursorPos = function() return x+8, y+8 end
		frame()
		local lines = {}
		for _, line in ipairs(control.tooltip.lines) do lines[#lines+1] = StripEscapes(line.text) end
		return table.concat(lines)
	end
	build.controls.modeConfig:Click()
	frame()
	for _, language in ipairs({"en", "zh", "tw", "both", "both_tw"}) do
		assert(CN.setMode(language))
		local block = tab.customModsBlockControls[1]
		local before = block.blockData.text
		block.controls.addModBtn:Click()
		local popup = assert(main.popups[1])
		local c = popup.controls
		local list, search = c.listControl, c.search
		if CN.chinese() then
			assert(#list.list > 2000)
			for i, row in ipairs(list.list) do
				local label = StripEscapes(list:GetRowValue(1, i, row))
				assert(not label:find("[%a#{}]") and label:find("[\228-\233]"), row.text .. " -> " .. label)
				assert(values(row.text) == values(label), row.text .. " -> " .. label)
			end
			assert(CN.modLine("+8 Accuracy Rating per 5 Intelligence") == CN.script("每 5 点智慧使命中值 +8"))
			if CN.traditional() then assert(CN.modLine(original) == "深淵耗損還使冰冷抗性 -13%") end
		end
		local help = hover(c.whatDoesItDo)
		assert(popup.title == CN.ui("Mod Browser", "词缀浏览器"))
		assert(c.searchLabel.label == "^7" .. CN.ui("Search:", "搜索："))
		assert(c.save.label == CN.ui("Add", "添加") and c.close.label == CN.ui("Cancel", "取消"))
		if language ~= "en" then
			for _, word in ipairs({"部分词缀", "自定义词缀", "计入其效果"}) do
				assert(help:find(CN.script(word), 1, true), help)
			end
			if CN.chinese() then
				assert(not help:find("%a"), help)
				local checked, tooltip = {}, new("Tooltip"):Tooltip()
				for index, value in ipairs(list.list) do
					for source in pairs(value.sources) do
						if not checked[source] then
							list:AddValueTooltip(tooltip, index, value)
							for _, line in ipairs(tooltip.lines) do
								assert(not StripEscapes(line.text):find("%a"), source)
							end
							checked[source] = true
						end
					end
				end
			end
		end
		if not CN.chinese() then assert(help:find("This menu"), help) end

		search:SetText("no-such-mod-12345", true)
		local empty = list.selValue
		assert(not c.save:IsEnabled() and empty.text == "No matching modifiers found")
		assert(list:GetRowValue(1, 1, empty) == CN.ui(empty.text, "未找到匹配的词缀"))
		list:OnSelClick(1, empty, true)
		assert(main.popups[1] == popup and block.blockData.text == before)

		search:SetText("abyssal wasting", true)
		assert(list.selValue.text == original and c.save:IsEnabled())
		local source = hover(list)
		assert(source == CN.ui("Item mod", "装备词缀"), source)
		if language ~= "en" then
			search:SetText("", true)
			local paste, key = Paste, IsKeyDown
			Paste = function() return CN.script("深渊") end
			IsKeyDown = function(k) return k == "CTRL" end
			search:OnKeyDown("v")
			Paste, IsKeyDown = paste, key
			assert(search.buf == CN.script("深渊") and list.selValue.text == original)
			local value = StripEscapes(list:GetRowValue(1, 1, list.selValue))
			assert(value:find(CN.script("深渊"), 1, true) and value:find("-13%", 1, true), value)
			assert((value:find(original, 1, true) ~= nil) == CN.bilingual(), value)
			search:OnChar(" cold")
			assert(list.selValue.text == original)
		end
		if language == "zh" then
			tab:AddUndoState()
			list:OnSelClick(1, list.selValue, true)
			assert(block.blockData.text:sub(-#original) == original)
			tab:Undo()
			assert(tab.customModsBlockControls[1].blockData.text == before)
		else
			c.close:Click()
			assert(block.blockData.text == before)
		end
		assert(not main.popups[1])
		GetCursorPos = cursor
	end
	build.viewMode = view
	assert(CN.setMode(mode))
	frame()
	print("词缀浏览器的五种语言、搜索、来源、说明、添加原文和撤销通过。")
end
