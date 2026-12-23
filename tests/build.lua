-- 只读入去掉账号和笔记的副本，先导出对照，再执行可能影响当前页的操作。
local file = assert(io.open("../build.xml"))
main:SetMode("BUILD", false, "试剑", file:read("*a"))
file:close()
local function tick()
	runCallback("OnFrame")
	assert(not launch.promptMsg, launch.promptMsg)
end
tick()
local b = main.modes.BUILD
local ct, skills = b.calcsTab, b.skillsTab
local stats = assert(io.open("stats.tsv", "w"))
local keys = {}
for name, value in pairs(ct.mainOutput) do
	if type(name) == "string" and type(value) == "number" then keys[#keys+1] = name end
end
assert(#keys > 0 and #skills.socketGroupList > 0)
table.sort(keys)
for _, key in ipairs(keys) do stats:write(key, "\t", ("%.17g"):format(ct.mainOutput[key]), "\n") end
stats:close()
local saved = assert(io.open("saved.xml", "w"))
saved:write(assert(b:SaveDB("fixture")))
saved:close()
print(mode, "等级", b.characterLevel, "秒伤", ct.mainOutput.TotalDPS, "数值项", #keys)

if CN and CN.chinese() then
	local scene, problems = "加载", {}
	CN.offline = function(text)
		problems[text] = scene
		return false
	end
	CN.revision = CN.revision + 1
	local function cursor(x, y) GetCursorPos = function() return x, y end end
	local function visit(page)
		scene = page
		cursor(-20, -20)
		b.controls["mode"..page]:Click()
		tick()
		tick()
	end
	for _, page in ipairs({"Import", "Skills", "Items", "Notes", "Party", "Compare", "Config", "Tree"}) do
		visit(page)
		local controls = b[page:lower().."Tab"].controls
		if controls.setManage then
			controls.setManage:Click()
			tick()
			main:ClosePopup()
		elseif page == "Tree" then
			b.treeTab:OpenSpecManagePopup()
			tick()
			main:ClosePopup()
			b:OpenBuildSetManagePopup()
			tick()
			main:ClosePopup()
		end
		for name, control in pairs(controls) do
			if control.tooltipFunc and control:IsShown() then
				scene = page .. "." .. name
				local x, y = control:GetPos()
				cursor(x+5, y+5)
				tick()
			end
		end
	end
	local sidebar, nodes, items, gems, details = 0, 0, 0, 0, 0
	local box = b.controls.statBox
	local x, y = box:GetPos()
	local top, scroll = 0, box.controls.scrollBar
	for index, row in ipairs(box.list) do
		if row[1] then
			scene = "侧栏 " .. index
			scroll:ScrollIntoView(top, row.height)
			cursor(x+90, y+4+top-scroll.offset)
			tick()
			tick()
			assert(box.hoveredLine and box.hoveredLine.line == row, scene)
			sidebar = sidebar + 1
		end
		top = top + row.height
	end
	cursor(-20, -20)
	for id, node in pairs(b.spec.nodes) do
		if node.alloc and node.type ~= "ClassStart" then
			scene = "已点天赋 " .. id
			b.treeTab.viewer:AddNodeTooltip(new("Tooltip"):Tooltip(), node, b, 0)
			nodes = nodes + 1
		end
	end
	visit("Items")
	for id, item in pairs(b.itemsTab.items) do
		scene = "装备 " .. id
		b.itemsTab:AddItemTooltip(new("Tooltip"):Tooltip(), item)
		items = items + 1
	end
	visit("Skills")
	local library = LoadModule("Classes/GemTooltip")
	for i, group in ipairs(skills.socketGroupList) do
		scene = "技能组 " .. i
		skills.controls.groupList:SelectIndex(i)
		tick()
		skills:AddSocketGroupTooltip(new("Tooltip"):Tooltip(), group)
		for j, gem in ipairs(group.gemList) do
			scene = "宝石 " .. i .. "/" .. j
			if gem.gemData then
				library.AddGemTooltip(new("Tooltip"):Tooltip(), b, gem)
				gems = gems + 1
			end
			local slot = skills.gemSlots[j]
			for _, name in ipairs({"level", "quality", "enabled", "count", "corruptLevel"}) do
				local control = slot[name]
				if control.tooltipFunc and control:IsShown() then control.tooltipFunc(new("Tooltip"):Tooltip()) end
			end
		end
	end
	visit("Calcs")
	for _, section in ipairs(ct.sectionList) do
		for _, sub in ipairs(section.subSection) do
			for _, row in ipairs(sub.data) do
				if row.enabled then
					for index, cell in ipairs(row) do
						if cell.format and ct:CheckFlag(cell) then
							scene = (row.label or sub.label or "计算") .. "/" .. index
							ct:ClearDisplayStat()
							ct:SetDisplayStat(cell, false)
							local box = ct.controls.breakdown
							if box.shown and box.sourceData and cell.x and cell.y then
								box:Draw({x=0, y=0, width=1920, height=1080})
								details = details + 1
							end
						end
					end
				end
			end
		end
	end
	print(mode, "技能组", #skills.socketGroupList, "宝石", gems, "装备", items, "已点天赋", nodes,
		"侧栏行", sidebar, "计算明细", details)
	assert(details > 0 and sidebar > 0 and gems > 0)
	local errors = {}
	for text, where in pairs(problems) do errors[#errors+1] = where .. " 缺少本地翻译 " .. text end
	assert(#errors == 0, table.concat(errors, "\n"))
end
