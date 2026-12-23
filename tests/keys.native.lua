-- 仅限独立验收副本。向本进程的 GLFW 窗口交付按键，不向系统或其他应用发送事件。
local ffi = require("ffi")
ffi.cdef[[
void *glfwGetCurrentContext(void);
void _glfwInputKey(void *window, int key, int scancode, int action, int mods);
void _glfwInputScroll(void *window, double xoffset, double yoffset);
]]
local sg = ffi.load(CN.root .. "/../../MacOS/libSimpleGraphic.dylib")
local function chord(modifier, code, mask, wheel)
	local window = sg.glfwGetCurrentContext()
	assert(window ~= nil, "没有当前 GLFW 窗口")
	sg._glfwInputKey(window, modifier, code, 1, mask)
	local key = wheel and "ALT" or "CTRL"
	assert(IsKeyDown(key), "原生修饰键映射失败 " .. modifier)
	if wheel then
		sg._glfwInputScroll(window, 0, wheel)
	else
		sg._glfwInputKey(window, 68, 2, 1, mask)
		sg._glfwInputKey(window, 68, 2, 0, mask)
	end
	sg._glfwInputKey(window, modifier, code, 0, 0)
	assert(not IsKeyDown(key), "修饰键未松开 " .. modifier)
end
jit.off(chord)
local start, mode, zoom
function CN.testNativeKeys(build, scene, step)
	if scene ~= "Items" and scene ~= "Tree" then return end
	local target = scene == "Items" and build.itemsTab or build.treeTab.viewer
	if step == 2 then
		start = target.showStatDifferences
		chord(343, 55, 8) -- 左 ⌘
	elseif step == 3 then
		assert(target.showStatDifferences ~= start, scene .. " 左 ⌘D 未生效")
		chord(347, 54, 8) -- 右 ⌘
	elseif step == 4 then
		assert(target.showStatDifferences == start, scene .. " 右 ⌘D 未生效")
		chord(341, 59, 2) -- 左 Ctrl
	elseif step == 5 then
		assert(target.showStatDifferences ~= start, scene .. " 左 Ctrl+D 未生效")
		chord(345, 62, 2) -- 右 Ctrl
	elseif step == 6 then
		assert(target.showStatDifferences == start, scene .. " 右 Ctrl+D 未生效")
		if scene == "Tree" then
			mode, zoom = build.spec.allocMode, target.zoom
			build.spec.allocMode = 0
			chord(342, 58, 4, 1) -- 左 ⌥ 向上滚动
		end
	elseif scene == "Tree" and step == 7 then
		assert(build.spec.allocMode == 1 and target.zoom == zoom, "左 ⌥ 滚轮未切换武器组")
		chord(346, 61, 4, -1) -- 右 ⌥ 向下滚动
	elseif scene == "Tree" and step == 8 then
		assert(build.spec.allocMode == 0 and target.zoom == zoom, "右 ⌥ 滚轮未还原武器组")
		build.spec.allocMode = mode
	end
end

-- 只向隔离窗口的 NSTextInputClient 提交预编辑和最终文字，覆盖 Cocoa 到 Lua 的完整路径。
ffi.cdef[[
void *glfwGetCocoaWindow(void *);
void *objc_getClass(const char*);
void *sel_registerName(const char*);
void objc_msgSend(void);
typedef struct {unsigned long location, length;} CNRange;
]]
local objc = ffi.load("/usr/lib/libobjc.A.dylib")
local function send(signature, obj, selector, ...)
	return ffi.cast(signature, objc.objc_msgSend)(obj, objc.sel_registerName(selector), ...)
end
local function nsString(s)
	return send("void*(*)(void*,void*,const char*)", objc.objc_getClass("NSString"), "stringWithUTF8String:", s)
end
local function commit(s)
	local win = sg.glfwGetCocoaWindow(sg.glfwGetCurrentContext())
	local view = send("void*(*)(void*,void*)", win, "contentView")
	local empty = ffi.new("CNRange", 0, 0)
	send("void(*)(void*,void*,void*,CNRange,CNRange)", view, "setMarkedText:selectedRange:replacementRange:", nsString("bao"), empty, empty)
	send("void(*)(void*,void*,void*,CNRange)", view, "insertText:replacementRange:", nsString(s), empty)
end
jit.off(send)
jit.off(commit)

local function press(key, scan, command)
	local window = sg.glfwGetCurrentContext()
	if command then sg._glfwInputKey(window, 343, 55, 1, 8) end
	sg._glfwInputKey(window, key, scan, 1, command and 8 or 0)
	sg._glfwInputKey(window, key, scan, 0, command and 8 or 0)
	if command then sg._glfwInputKey(window, 343, 55, 0, 0) end
end
jit.off(press)
local paste
function CN.testNativeText(b, scene, step)
	if scene == "InputCalc" then
		local tab = b.calcsTab
		local search = tab.controls.search
		if step == 1 then b.controls.modeCalcs:Click()
		elseif step == 2 then press(70, 3, true)
		elseif step == 3 then
			assert(tab.selControl == search, "计算搜索没有获取焦点")
			commit("暴击錯")
		elseif step == 4 then
			assert(search.buf == "暴击錯" and not tab:SearchMatch("Crits:"), search.buf)
			press(259, 51)
		elseif step == 6 then
			assert(search.buf == "暴击" and tab:SearchMatch("MH Crit Chance:") and not tab:SearchMatch("Skill Hit Damage:"), search.buf)
		end
	elseif scene == "InputRare" then
		local tab = b.itemsTab
		local db = tab.controls.rareDB
		if step == 1 then
			local search = b.calcsTab.controls.search
			local x,y = search.controls.buttonClear:GetPos()
			GetCursorPos = function() return x+4, y+4 end
			search.controls.buttonClear:Click()
			assert(search.buf == "" and not b.calcsTab:SearchMatch("Crits:"), "未能清空计算页查询")
			b.controls.modeItems:Click()
		elseif step == 2 and tab.controls.selectDBLabel:IsShown() then
			tab.controls.rareButton:Click()
		elseif step == 3 then
			-- 高窗口会同时展开两个装备库，此时 ⌘F 默认聚焦传奇库。
			if tab.controls.selectDBLabel:IsShown() then
				press(70, 3, true)
			else
				local x,y = db.controls.search:GetPos()
				GetCursorPos = function() return x+12, y+8 end
				main:OnKeyDown("LEFTBUTTON")
				main:OnKeyUp("LEFTBUTTON")
			end
		elseif step == 5 then
			assert(db:IsShown() and tab.selControl == db.controls.search and db.controls.search.hasFocus, "稀有模板搜索未聚焦")
			commit("狂热之弓")
		elseif step == 8 then
			assert(db.controls.search.buf == "狂热之弓", "稀有模板搜索内容异常 " .. db.controls.search.buf)
			local found
			for _, item in ipairs(db.list) do
				assert(item.baseName == "Fanatic Bow", item.baseName)
				if item.title == "+4 Chaos Bow" then found = true end
			end
			assert(found, "未找到混沌弓")
		end
	elseif scene == "InputMods" then
		if step == 1 then b.controls.modeConfig:Click()
		elseif step == 2 then b.configTab.customModsBlockControls[1].controls.addModBtn:Click()
		elseif step == 3 then commit("无此词缀")
		elseif step == 5 then
			local c = main.popups[1].controls
			assert(c.search.buf == "无此词缀" and not c.save:IsEnabled(), c.search.buf)
			c.search.controls.buttonClear:Click()
			-- 使用独立剪贴板内容，避免覆盖用户剪贴板。
			paste = Paste
			Paste = function() return "深渊耗散 冰霜" end
			press(86, 9, true)
		elseif step == 7 then
			Paste = paste
			local c = main.popups[1].controls
			assert(c.search.buf == "深渊耗散 冰霜" and c.save:IsEnabled(), c.search.buf)
			assert(c.listControl.selValue.text == "Abyssal Wasting also applies -13% to Cold Resistance")
		end
	elseif scene == "InputNotes" then
		local tab = b.notesTab
		if step == 1 then
			main.popups[1].controls.close:Click()
			b.controls.modeNotes:Click()
		elseif step == 2 then
			tab:SelectControl(tab.controls.edit)
			commit("简繁測試：暴击與閃電，龘")
		elseif step == 5 then
			assert(tab.controls.edit.buf == "简繁測試：暴击與閃電，龘", tab.controls.edit.buf)
		end
	end
end
