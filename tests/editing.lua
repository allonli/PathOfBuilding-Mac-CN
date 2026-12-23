-- 直接操作计算、配置、笔记和构筑名称控件。使用独立剪贴板，不保存文件。
do
	local utf8 = require("lua-utf8")
	local oldPaste, oldCopy, oldKeys, oldCursor, oldView = Paste, Copy, IsKeyDown, GetCursorPos, build.viewMode
	local clipboard, held
	Paste = function() return clipboard end
	Copy = function(str) clipboard = str end
	GetCursorPos = function() return -20, -20 end
	IsKeyDown = function(key) return key == held end
	local function key(edit, name, modifier)
		held = modifier
		edit:OnKeyDown(name)
		held = nil
		assert(utf8.isvalid(edit.buf) and utf8.isvalid(edit.buf:sub(1, edit.caret - 1)), name)
	end

	for _, edit in ipairs({build.calcsTab.controls.search, build.configTab.controls.search}) do
		local original = edit.buf
		edit:SetText("")
		edit:OnChar("暴")
		clipboard = "击率"
		key(edit, "v", "CTRL")
		assert(edit.buf == "暴击率", edit.buf)
		key(edit, "LEFT")
		key(edit, "LEFT", "SHIFT")
		assert(edit:GetSelText() == "击")
		key(edit, "x", "CTRL")
		assert(edit.buf == "暴率" and clipboard == "击")
		key(edit, "v", "CTRL")
		assert(edit.buf == "暴击率")
		key(edit, "BACK")
		assert(edit.buf == "暴率")
		key(edit, "DELETE")
		assert(edit.buf == "暴")
		key(edit, "z", "CTRL")
		assert(edit.buf == "暴率")
		key(edit, "y", "CTRL")
		assert(edit.buf == "暴")
		key(edit, "a", "CTRL")
		clipboard = "A 攻擊速度 "
		key(edit, "v", "CTRL")
		key(edit, "BACK", "CTRL")
		assert(edit.buf == "A ")
		edit:OnChar("伤害")
		key(edit, "HOME")
		key(edit, "RIGHT")
		key(edit, "DELETE", "CTRL")
		assert(edit.buf == "A")
		edit:SetText(original, true)
	end

	-- 每字宽 16 像素，点上下两行汉字的前半、后半，应落在相邻的完整字之间。
	local mouseEdit = new("EditControl"):EditControl(nil, {20,20,200,60}, "暴击\n护甲", nil, nil, nil, nil, 16)
	local left, top = mouseEdit:GetPos()
	for _, point in ipairs({{4,8,1}, {12,8,4}, {28,8,7}, {12,24,11}, {28,24,14}}) do
		GetCursorPos = function() return left + 2 + point[1], top + 2 + point[2] end
		key(mouseEdit, "LEFTBUTTON")
		mouseEdit:OnKeyUp("LEFTBUTTON")
		assert(mouseEdit.caret == point[3], mouseEdit.caret)
	end
	key(mouseEdit, "BACK")
	assert(mouseEdit.buf == "暴击\n护")
	GetCursorPos = function() return -20, -20 end

	build.viewMode = "NOTES"
	runCallback("OnFrame")
	local notes, edit = build.notesTab, build.notesTab.controls.edit
	local original, show = edit.buf, notes.showColorCodes
	edit:SetText("")
	clipboard = "^7装备\r\n剔骨 力量"
	key(edit, "v", "CTRL")
	assert(edit.buf == "^7装备\n剔骨 力量")
	key(edit, "LEFT", "SHIFT")
	notes:SetShowColorCodes(true)
	assert(edit:GetSelText() == "量" and edit.buf == "^_7装备\n剔骨 力量")
	edit:OnChar("場")
	key(edit, "z", "CTRL")
	assert(edit.buf == "^_7装备\n剔骨 力量")
	key(edit, "RIGHT", "SHIFT")
	notes:SetShowColorCodes(false)
	edit:OnChar("場")
	assert(edit.buf == "^7装备\n剔骨 力場")
	key(edit, "HOME")
	key(edit, "RIGHT")
	local x, y = edit:GetPos()
	GetCursorPos = function() return x + 10, y + 10 end
	edit:OnKeyDown("LEFTBUTTON", true)
	assert(edit:GetSelText() == "剔骨")
	GetCursorPos = function() return -20, -20 end
	local cursorIndex = DrawStringCursorIndex
	DrawStringCursorIndex = function() return 4 end
	key(edit, "UP")
	assert(edit.caret == 3)
	DrawStringCursorIndex = cursorIndex
	notes:SetShowColorCodes(show)
	edit:SetText(original)

	build:OpenSaveAsPopup()
	local popup = main.popups[1].controls
	popup.edit:SelectAll()
	clipboard = ("剔骨"):rep(20)
	key(popup.edit, "v", "CTRL")
	assert(popup.edit.buf == clipboard)
	popup.edit:OnChar("/")
	assert(popup.edit.buf == clipboard)
	popup.close:Click()
	local limited = new("EditControl"):EditControl(nil, {0,0,200,20}, "", nil, nil, 3)
	limited:OnChar("盾力𠮷")
	limited:OnChar("甲")
	assert(limited.buf == "盾力𠮷")
	limited:SelectAll()
	limited:OnChar("\228")
	assert(limited.buf == "盾力𠮷")
	local level = new("EditControl"):EditControl(nil, {0,0,200,20}, "21", nil, "%D", 3)
	level:SelectAll()
	level:OnChar("甲")
	assert(level.buf == "21")

	assert(sanitiseText("<tag>• äöíó – − 123") == "aoio - - 123")
	assert(sanitiseText("\150\151\228\246\255") == "--ao?")
	build.itemsTab:EditDisplayItemText()
	local item = main.popups[1].controls
	item.edit:SelectAll()
	clipboard = "中文護甲\r\nFanatic Bow\r\n20–30"
	key(item.edit, "v", "CTRL")
	assert(item.edit.buf == "中文護甲\nFanatic Bow\n20-30", item.edit.buf)
	item.cancel:Click()

	local buildFlag = build.buildFlag
	local skills = new("SkillsTab"):SkillsTab(build)
	local label = "主攻—剔骨 <測試>"
	skills:CopySocketGroup({label=label, gemList={{nameSpec="Eviscerate", level=18, quality=10, enabled=true}}})
	skills:PasteSocketGroup()
	assert(skills.displayGroup.label == label and skills.displayGroup.gemList[1].nameSpec == "Eviscerate")
	build.buildFlag = buildFlag
	Paste, Copy, IsKeyDown, GetCursorPos, build.viewMode = oldPaste, oldCopy, oldKeys, oldCursor, oldView
	runCallback("OnFrame")
	print("计算和配置搜索、笔记、构筑名称、装备文本及技能组中文编辑和复制粘贴通过。")
end
