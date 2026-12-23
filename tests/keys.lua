-- 运行库已经把左右 ⌘ / Ctrl 映射到 CTRL，左右 ⌥ 映射到 ALT。
-- 同一轮事件中按下并释放全部按键，绘制帧到来时修饰键已经松开。
do
	local oldKey, oldCursor, oldView = IsKeyDown, GetCursorPos, build.viewMode
	local held = {}
	IsKeyDown = function(key) return held[key] == true end
	GetCursorPos = function() return 950, 450 end
	local function tap(key, modifier)
		if modifier then
			held[modifier] = true
			main:OnKeyDown(modifier)
		end
		main:OnKeyDown(key)
		main:OnKeyUp(key)
		if modifier then
			held[modifier] = nil
			main:OnKeyUp(modifier)
		end
		frame()
	end

	build.viewMode = "TREE"
	frame()
	local viewer = build.treeTab.viewer
	local before = viewer.showStatDifferences
	tap("d", "CTRL")
	assert(viewer.showStatDifferences ~= before, "天赋树的快速 ⌘D 未切换属性差异")
	tap("d")
	assert(viewer.showStatDifferences ~= before, "松开后不应继续触发快捷键")
	tap("d", "CTRL")
	assert(viewer.showStatDifferences == before)

	local mode, zoom = build.spec.allocMode, viewer.zoom
	build.spec.allocMode = 0
	tap("WHEELUP", "ALT")
	assert(build.spec.allocMode == 1 and viewer.zoom == zoom, "⌥ 滚轮应切换武器组且不缩放")
	tap("WHEELDOWN", "ALT")
	assert(build.spec.allocMode == 0 and viewer.zoom == zoom)
	build.spec.allocMode = mode
	local level = viewer.zoomLevel
	tap("LEFTBUTTON", "CTRL")
	assert(viewer.zoomLevel == level + 2, "⌘ 单击未按预期放大")
	tap("RIGHTBUTTON", "CTRL")
	assert(viewer.zoomLevel == level, "⌘ 右击未按预期缩小")

	tap("3", "CTRL")
	assert(build.viewMode == "ITEMS", "⌘3 未打开装备页")
	before = build.itemsTab.showStatDifferences
	tap("d", "CTRL")
	assert(build.itemsTab.showStatDifferences ~= before, "装备页的快速 ⌘D 未切换属性差异")
	tap("d", "CTRL")
	assert(build.itemsTab.showStatDifferences == before)

	tap("1", "CTRL")
	tap("f", "CTRL")
	local search = build.treeTab.controls.treeSearch
	assert(search.hasFocus)
	local text = search.buf
	search:SetText("quick")
	tap("a", "CTRL")
	assert(search.sel and search.sel ~= search.caret, "快速 ⌘A 未全选搜索文字")
	search:SetText(text)
	build.treeTab:SelectControl()
	IsKeyDown, GetCursorPos, build.viewMode = oldKey, oldCursor, oldView
	frame()
	print("快捷键快按、松开、天赋与装备页、选项键滚轮、焦点和全选通过。")
end
