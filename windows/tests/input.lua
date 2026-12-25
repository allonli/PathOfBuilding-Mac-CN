-- 仅由 tests/window.lua 的测试副本加载。只调用本进程已注册的 GLFW 回调，
-- 不向桌面发送输入，不访问系统剪贴板，也不模拟 Windows 输入法候选窗口。
local ffi, utf8 = require("ffi"), require("lua-utf8")
ffi.cdef[[
typedef void (*TestKey)(void*, int, int, int, int);
typedef void (*TestScroll)(void*, double, double);
typedef void (*TestMouse)(void*, int, int, int);
TestKey glfwSetKeyCallback(void*, TestKey);
TestScroll glfwSetScrollCallback(void*, TestScroll);
TestMouse glfwSetMouseButtonCallback(void*, TestMouse);
int glfwGetKeyScancode(int);
]]
local glfw = ffi.load("glfw3")
local window, key, char, scroll, mouse
local function bind()
	window = glfw.glfwGetCurrentContext()
	assert(window ~= nil, "未找到当前 GLFW 窗口")
	local function active(set)
		local fn = set(window, nil)
		set(window, fn)
		assert(fn ~= nil, "窗口尚未设置回调")
		return fn
	end
	key = active(glfw.glfwSetKeyCallback)
	char = active(glfw.glfwSetCharCallback)
	scroll = active(glfw.glfwSetScrollCallback)
	mouse = active(glfw.glfwSetMouseButtonCallback)
end

local function commit(text)
	if not window then bind() end
	for _, code in utf8.codes(text) do char(window, code) end
end
local function press(code, modifier, wheel)
	if not window then bind() end
	local mask = wheel and 4 or modifier and 2 or 0
	if modifier then key(window, modifier, glfw.glfwGetKeyScancode(modifier), 1, mask) end
	if wheel then
		scroll(window, 0, wheel)
	else
		local scan = glfw.glfwGetKeyScancode(code)
		key(window, code, scan, 1, mask)
		key(window, code, scan, 0, mask)
	end
	if modifier then
		key(window, modifier, glfw.glfwGetKeyScancode(modifier), 0, 0)
		assert(not IsKeyDown(wheel and "ALT" or "CTRL"))
	end
end
jit.off(press)
jit.off(commit)

local ctrl, initial, mode, zoom = 341
function CN.testNativeKeys(b, scene, step)
	if scene ~= "Items" and scene ~= "Tree" then return end
	local target = scene == "Items" and b.itemsTab or b.treeTab.viewer
	if step == 2 then
		initial = target.showStatDifferences
		press(68, ctrl)
	elseif step == 3 then
		assert(target.showStatDifferences ~= initial, scene .. " 左 Ctrl+D 未切换")
		press(68, 345)
	elseif step == 4 then
		assert(target.showStatDifferences == initial, scene .. " 右 Ctrl+D 未恢复")
		if scene == "Tree" then
			mode, zoom = b.spec.allocMode, target.zoom
			b.spec.allocMode = 0
			press(nil, 342, 1)
		end
	elseif scene == "Tree" and step == 5 then
		assert(b.spec.allocMode == 1 and target.zoom == zoom, "左 Alt+滚轮未切换武器组")
		press(nil, 346, -1)
	elseif scene == "Tree" and step == 6 then
		assert(b.spec.allocMode == 0 and target.zoom == zoom, "右 Alt+滚轮未还原武器组")
		b.spec.allocMode = mode
	end
end

local originalCopy, originalPaste, clipboard = Copy, Paste
local note, height = "简繁測試：暴击與閃電，龘"
local function dragTo(edit, prefix)
	local x, y = edit:GetPos()
	local offset = CN.rawWidth(edit.lineHeight, edit.font, prefix)
	GetCursorPos = function() return x + 3 + offset, y + 7 end
end
function CN.testNativeText(b, scene, step)
	if scene == "InputCalc" then
		local tab = b.calcsTab
		local search = tab.controls.search
		if step == 1 then b.controls.modeCalcs:Click()
		elseif step == 2 then press(70, ctrl)
		elseif step == 3 then
			assert(tab.selControl == search, "计算搜索未获取焦点")
			commit("暴击錯")
		elseif step == 4 then
			assert(search.buf == "暴击錯" and not tab:SearchMatch("Crits:"), search.buf)
			press(259)
		elseif step == 6 then
			assert(search.buf == "暴击" and tab:SearchMatch("MH Crit Chance:") and not tab:SearchMatch("Skill Hit Damage:"), search.buf)
		end
	elseif scene == "InputRare" then
		local tab = b.itemsTab
		local db = tab.controls.rareDB
		if step == 1 then
			local search = b.calcsTab.controls.search
			local x, y = search.controls.buttonClear:GetPos()
			GetCursorPos = function() return x+4, y+4 end
			search.controls.buttonClear:Click()
			assert(search.buf == "" and not b.calcsTab:SearchMatch("Crits:"), "计算搜索未清空")
			b.controls.modeItems:Click()
		elseif step == 2 and tab.controls.selectDBLabel:IsShown() then
			tab.controls.rareButton:Click()
		elseif step == 3 then
			if tab.controls.selectDBLabel:IsShown() then
				press(70, ctrl)
			else
				local x, y = db.controls.search:GetPos()
				GetCursorPos = function() return x+12, y+8 end
				main:OnKeyDown("LEFTBUTTON")
				main:OnKeyUp("LEFTBUTTON")
			end
		elseif step == 5 then
			assert(db:IsShown() and tab.selControl == db.controls.search and db.controls.search.hasFocus, "稀有模板搜索未聚焦")
			commit("狂热之弓")
		elseif step == 8 or step == 11 then
			local term = step == 8 and "狂热之弓" or "盲信之弓"
			assert(db.controls.search.buf == term, db.controls.search.buf)
			local found
			for _, item in ipairs(db.list) do
				assert(item.baseName == "Fanatic Bow", item.baseName)
				if item.title == "+4 Chaos Bow" then found = true end
			end
			assert(found, "未找到混沌弓")
			press(65, ctrl)
			commit(step == 8 and "盲信之弓" or "狂热之弓")
		end
	elseif scene == "InputMods" then
		if step == 1 then b.controls.modeConfig:Click()
		elseif step == 2 then b.configTab.customModsBlockControls[1].controls.addModBtn:Click()
		elseif step == 3 then commit("无此词缀")
		elseif step == 5 then
			local c = main.popups[1].controls
			assert(c.search.buf == "无此词缀" and not c.save:IsEnabled(), c.search.buf)
			c.search.controls.buttonClear:Click()
			clipboard = "深渊耗散 冰霜"
			Paste = function() return clipboard end
			press(86, ctrl)
		elseif step == 7 then
			Paste = originalPaste
			local c = main.popups[1].controls
			assert(c.search.buf == "深渊耗散 冰霜" and c.save:IsEnabled(), c.search.buf)
			assert(c.listControl.selValue.text == "Abyssal Wasting also applies -13% to Cold Resistance")
		end
	elseif scene == "InputNotes" then
		local tab, edit = b.notesTab, b.notesTab.controls.edit
		if step == 1 then
			main.popups[1].controls.close:Click()
			b.controls.modeNotes:Click()
			Copy = function(text) clipboard = text end
			Paste = function() return clipboard end
		elseif step == 2 then
			tab:SelectControl(edit)
			press(65, ctrl)
			commit(note)
			height = edit.lineHeight
		elseif step == 3 then
			assert(edit.buf == note, edit.buf)
			dragTo(edit, "简繁測試：")
			mouse(window, 0, 1, 0)
		elseif step == 4 then
			dragTo(edit, "简繁測試：暴击")
		elseif step == 5 then
			mouse(window, 0, 0, 0)
			assert(edit.sel and edit:GetSelText() == "暴击", "笔记拖选错位")
			press(67, ctrl)
		elseif step == 6 then
			assert(clipboard == "暴击", "笔记框选复制失败")
			press(261)
		elseif step == 7 then
			assert(edit.buf == "简繁測試：與閃電，龘", edit.buf)
			press(86, ctrl)
		elseif step == 8 then
			assert(edit.buf == note, edit.buf)
			press(269)
			press(257)
			commit("測")
			press(61, ctrl)
		elseif step == 9 then
			assert(edit.lineHeight == height + 1 and edit.buf == note .. "\n測", edit.buf)
			press(90, ctrl)
		elseif step == 10 then
			assert(edit.buf == note .. "\n", "撤销超出一步")
			press(90, ctrl)
			press(48, ctrl)
		elseif step == 11 then
			assert(edit.lineHeight == height and edit.buf == note, edit.buf)
			Copy, Paste = originalCopy, originalPaste
		end
	end
end
jit.off(CN.testNativeText, true)
