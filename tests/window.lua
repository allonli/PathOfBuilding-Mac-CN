-- 仅在验收副本中加载，用窗口内坐标命中真实控件，不移动系统指针。
local frame, drawText = launch.OnFrame, CN.rawDraw
local pages = {"Calcs", "ModeTip", "Enemy", "Crit", "Items", "Tree", "Config", "Mods", "NoMods", "FindMods",
	"Skills", "Notes", "Compare", "Import", "Platform", "Reading", "NoCharacter", "Character", "Party",
	"Options", "Cancel", "English", "Both", "Traditional", "TwCalcs", "TwCrit", "TwItems", "TwTree", "BothTW", "DualItems", "Chinese",
	"InputCalc", "InputRare", "InputMods", "InputNotes",
	"TradeLeague", "TradeHelp", "TradeOptions", "TradeResult"}
local modes = {English=2, Both=3, Chinese=1, Traditional=4, BothTW=5}
local report = assert(io.open(os.getenv("HOME") .. "/observed.tsv", "w"))
local fixture = io.open(os.getenv("HOME") .. "/build.xml")
local loaded, api, pending
local hovers = {}
local page, counter, capture = 1, 0, false
local function fail(err)
	report:write("Failure\t", err, "\n")
	report:flush()
	Exit()
end
function launch:ShowErrMsg(fmt, ...)
	fail(string.format(fmt, ...))
end
function CN.rawDraw(x, y, align, size, font, text)
	if capture and type(text) == "string" and text:match("%S") then
		report:write(pages[page], "\t", StripEscapes(text):gsub("[\r\n\t]+", " "), "\n")
	end
	return drawText(x, y, align, size, font, text)
end

-- 每一行都从当前存档读取，避免技能组换位时误测别的行。
local function buildPages(b)
	pages = {}
	local function add(title, i, j, field)
		pages[#pages+1] = title
		hovers[title] = {group=i, index=j, field=field}
	end
	for _, prefix in ipairs({"", "Tw"}) do
		if prefix == "Tw" then pages[#pages+1] = "Traditional" end
		pages[#pages+1] = "BuildSkills"
		for i, group in ipairs(b.skillsTab.socketGroupList) do
			add(prefix.."Group"..i, i)
			for j, gem in ipairs(group.gemList) do
				if gem.gemData then
					add(prefix.."Gem"..i.."_"..j, i, j, "nameSpec")
					add(prefix.."Quality"..i.."_"..j, i, j, "quality")
				end
			end
		end
		for _, panel in ipairs({"Side", "Calc"}) do
			pages[#pages+1] = panel == "Side" and "ManageSkills" or "Calcs"
			for i in ipairs(b.skillsTab.socketGroupList) do
				add(prefix..panel..i, i, nil, panel)
			end
		end
	end
	for _, name in ipairs({"Chinese", "Import", "Platform", "Reading", "NoCharacter", "Private", "Character",
			"InvalidData", "Imported", "InputCalc", "InputRare", "InputMods", "InputNotes"}) do
		pages[#pages+1] = name
	end
end

local function enter(b, scene)
	if scene:find("^Input") then return end
	if scene == "TradeLeague" then
		b.controls.modeItems:Click()
		local q = b.itemsTab.tradeQuery
		q.pbRealm, q.realmDropList = "poe2", {"PoE 2"}
		q.pbCurrencyConversion.poe2 = { timestamp=os.time() }
		q.allLeagues.poe2 = {"Conquerors of Wraeclast", "HC Conquerors of Wraeclast", "Standard", "Hardcore"}
		q.itemsTab.leagueDropList = q.allLeagues.poe2
		q.pbLeague = q.allLeagues.poe2[1]
		b.itemsTab.controls.priceDisplayItem:Click()
	elseif scene == "TradeHelp" then
		b.itemsTab.tradeQuery.controls.league:OnKeyDown("ESCAPE")
	elseif scene == "TradeOptions" then
		b.itemsTab.tradeQuery.controls.bestButton1:Click()
	elseif scene == "TradeResult" then
		local c = main.popups[1].controls
		c.maxPriceType:OnKeyDown("ESCAPE")
		c.cancel:Click()
		local q = b.itemsTab.tradeQuery
		q.resultTbl[1] = {{amount=2200, currency="divine", priceType="~b/o",
			item_string="Rarity: RARE\nWoe Slicer\nGreatsword\nQuality: 30\nImplicits: 0\nAdds 58 to 98 Physical Damage"}}
		q:UpdateControlsWithItems(1)
	elseif scene == "BuildSkills" then
		b.controls.modeSkills:Click()
	elseif scene == "ManageSkills" then
		b.skillsTab.controls.setManage:Click()
	elseif hovers[scene] then
		local row = hovers[scene]
		if not row.field then assert(b.skillsTab.controls.groupList:SelectIndex(row.group)) end
	elseif scene == "ModeTip" then
		return
	elseif scene == "Enemy" then
		b.calcsTab.sectionList[1].controls.mode:OnKeyDown("ESCAPE")
	elseif scene == "Mods" then
		b.configTab.customModsBlockControls[1].controls.addModBtn:Click()
	elseif scene == "NoMods" or scene == "FindMods" then
		local c = main.popups[1].controls
		c.search:SetText(scene == "NoMods" and "无此词缀" or "深渊耗散 冰霜", true)
		assert(c.save:IsEnabled() == (scene == "FindMods"))
	elseif scene == "Import" then
		-- 只替换接口返回，保留授权后的入口、平台菜单、状态转换和角色筛选。
		api = main.api
		main.api = {authToken="mock", ERROR_NO_AUTH=-1}
		function main.api:ValidateAuth(callback) callback(true, false) end
		function main.api:DownloadCharacterList(realm, callback)
			assert(realm == "poe2")
			pending = callback
		end
		function main.api:DownloadCharacter(realm, name, callback)
			assert(realm == "poe2" and name == "试剑")
			pending = callback
		end
		b.controls.modeImport:Click()
		assert(b.importTab.charImportMode == "GETACCOUNTNAME")
	elseif scene == "Platform" then
		return
	elseif scene == "Reading" then
		local tab = b.importTab
		local drop = tab.controls.accountRealm
		local x,y = drop:GetPos()
		GetCursorPos = function() return x+8, y+drop.height+8 end
		drop:OnKeyUp("LEFTBUTTON")
		assert(not drop.dropped and drop:GetSelValue().id == "PoE2")
		tab.controls.accountNameGo:Click()
		assert(tab.charImportMode == "DOWNLOADCHARLIST" and pending)
	elseif scene == "NoCharacter" then
		pending('{"characters":[]}')
		pending = nil
		assert(b.importTab.charImportMode == "GETACCOUNTNAME")
	elseif scene == "Private" then
		b.importTab.controls.accountNameGo:Click()
		pending(nil, "Response code: 403")
		assert(b.importTab.controls.accountNameGo:IsShown())
	elseif scene == "Character" then
		b.importTab.controls.accountNameGo:Click()
		pending('{"characters":[{"name":"试剑","level":81,"class":"Duelist1","league":"Conquerors"}]}')
		assert(b.importTab.charImportMode == "SELECTCHAR")
		if not fixture then main.api = api end
	elseif scene == "InvalidData" then
		-- 保持原先勾选的清空选项，确认无效响应不会改动测试副本。
		local before = b:SaveDB("fixture")
		b.importTab.controls.charImportItems:Click()
		pending('{"character":{"name":"试剑","level":81}}')
		assert(b.importTab.charImportMode == "SELECTCHAR" and before == b:SaveDB("fixture"))
	elseif scene == "Imported" then
		local controls, groups = b.importTab.controls, b.skillsTab.socketGroupList
		local count = #groups
		controls.charImportItemsClearSkills.state = false
		controls.charImportItemsClearItems.state = false
		controls.charImportItems:Click()
		pending([=[{"character":{"name":"试剑","level":81,"class":"Duelist1","league":"Conquerors",
			"equipment":[],"skills":[{"typeLine":"Eviscerate","properties":[{"name":"Level","values":[["18",0]]}]}]}}]=])
		assert(#groups == count+1 and groups[#groups].gemList[1].nameSpec == "Eviscerate")
		main.api = api
	elseif scene == "Options" then
		main.controls.options:Click()
	elseif scene == "Cancel" then
		local controls = main.popups[1].controls
		controls.language:OnKeyDown("ESCAPE")
		controls.language:SetSel(4)
		controls.cancel:Click()
	elseif modes[scene] then
		main.controls.options:Click()
		local controls = main.popups[1].controls
		controls.language:SetSel(modes[scene])
		controls.save:Click()
	elseif not scene:find("Crit") then
		if scene == "Skills" then main.popups[1].controls.close:Click() end
		local name = scene:gsub("^Tw",""):gsub("^Dual","")
		b.controls["mode" .. name]:Click()
	end
	if scene == "Tree" then
		local viewer = b.treeTab.viewer
		local draw = viewer.Draw
		function viewer:Draw(build, vp, ...)
			local node = build.spec.nodes[4]
			local scale = math.min(vp.width, vp.height) / build.spec.tree.size * self.zoom
			self.zoomX, self.zoomY = -node.x * scale, -node.y * scale
			GetCursorPos = function() return vp.x+vp.width/2, vp.y+vp.height/2 end
			draw(self, build, vp, ...)
		end
	end
end
local function hoverCell(tab, label, column)
	for _, section in ipairs(tab.sectionList) do
		for _, sub in ipairs(section.subSection) do
			for _, row in ipairs(sub.data) do
				if row.enabled and row.label == label then
					local cell = row[column]
					GetCursorPos = function() return cell.x+4, cell.y+4 end
					return
				end
			end
		end
	end
	error("缺少计算行 " .. label)
end
local function tick(self)
	local b = self.main and self.main.modes and self.main.modes.BUILD
	if not (b and b.controls and b.controls.modeCalcs and b.spec and not main.rareDB.loading) then
		return frame(self)
	end
	if fixture and not loaded then
		main:SetMode("BUILD", false, "试剑", fixture:read("*a"))
		fixture:close()
		loaded = true
		return frame(self)
	elseif fixture and page == 1 and counter == 0 then
		buildPages(b)
	end
	local scene = pages[page]
	if not scene then return end
	if counter == 0 then enter(b, scene) end
	-- 不覆盖实例的 Draw 方法，避免 PoB 父类代理再次转发到实例。
	GetCursorPos = function() return -20, -20 end
	local hover = hovers[scene]
	if hover then
		local list = b.skillsTab.controls.groupList
		if not hover.index and hover.field then
			local drop = hover.field == "Side" and b.controls.mainSocketGroup or b.calcsTab.socketGroupRow[1].control
			hover.drop = drop
			local x, y = drop:GetPos()
			local _, h = drop:GetSize()
			if not drop.dropped then
				GetCursorPos = function() return x+10, y+6 end
				drop:OnKeyDown("LEFTBUTTON")
			else
				local scroll = drop.controls.scrollBar
				scroll:ScrollIntoView((hover.group-1)*(h-4), h-4)
				local top = drop.dropUp and y-drop.dropHeight-4 or y+h
				local middle = top + (hover.group-.5)*(h-4) - scroll.offset
				GetCursorPos = function() return x+10, middle end
			end
		elseif hover.index then
			assert(b.skillsTab.displayGroup == list.list[hover.group])
			local c = b.skillsTab.gemSlots[hover.index][hover.field]
			assert(c:IsShown(), scene)
			local x,y = c:GetPos()
			GetCursorPos = function() return x+8,y+8 end
		else
			local x,y = list:GetPos()
			local offset = list.controls.scrollBarV.offset
			GetCursorPos = function() return x+60,y+2+list.rowHeight*(hover.group-.5)-offset end
		end
	elseif scene:find("^Trade") then
		local c = b.itemsTab.tradeQuery.controls
		local drop = scene == "TradeLeague" and c.league or scene == "TradeOptions" and main.popups[1].controls.maxPriceType
		local control = drop or (scene == "TradeHelp" and c.bestButton1 or c.resultDropdown1)
		local x, y = control:GetPos()
		GetCursorPos = function() return x+15, y+6 end
		if drop and counter == 2 then drop:OnKeyDown("LEFTBUTTON") drop:OnKeyUp("LEFTBUTTON") end
	elseif scene == "Platform" then
		local drop = b.importTab.controls.accountRealm
		local x, y = drop:GetPos()
		GetCursorPos = function() return x+8, y+8 end
		if counter == 2 then drop:OnKeyDown("LEFTBUTTON") end
	elseif scene == "ModeTip" then
		local drop = b.calcsTab.sectionList[1].controls.mode
		local x, y = drop:GetPos()
		GetCursorPos = function() return x+40, y+(counter > 2 and 36 or 7) end
		if counter == 2 then
			drop:OnKeyDown("LEFTBUTTON")
			drop:OnKeyUp("LEFTBUTTON")
		end
	elseif scene == "Enemy" then
		hoverCell(b.calcsTab, "MH Eff. DPS Mod", 3)
	elseif scene == "Mods" or scene == "FindMods" then
		local list = main.popups[1].controls.listControl
		local x,y = list:GetPos()
		GetCursorPos = function() return x+10, y+8 end
	elseif scene == "Options" then
		local drop = main.popups[1].controls.language
		local x, y = drop:GetPos()
		GetCursorPos = function() return x+12, y+8 end
		if counter == 3 then
			drop:OnKeyDown("LEFTBUTTON")
			drop:OnKeyUp("LEFTBUTTON")
			assert(drop.dropped)
		end
	elseif scene:find("Crit") then
		local box = b.controls.statBox
		local x, y = box:GetPos()
		for _, row in ipairs(box.list) do
			if row[1] and StripEscapes(row[1]) == "Crit Chance:" then
				GetCursorPos = function() return x+90, y+5 end
				break
			end
			y = y + row.height
		end
	elseif scene:find("Items") then
		local db = b.itemsTab.controls.rareDB
		for index, item in ipairs(db.list or {}) do
			if item.title == "+4 Chaos Bow" and item.baseName == "Fanatic Bow" then
				db.controls.scrollBarV:ScrollIntoView((index-1)*db.rowHeight, db.rowHeight)
				local x, y = db:GetPos()
				local offset = db.controls.scrollBarV.offset
				GetCursorPos = function() return x+52, y+2+db.rowHeight*(index-.5)-offset end
				break
			end
		end
	end
	counter = counter + 1
	CN.testNativeKeys(b, scene, counter)
	CN.testNativeText(b, scene, counter)
	capture = counter == (hover and 4 or 12)
	frame(self)
	if capture then
		if hover and hover.drop then
			assert(hover.drop.dropped and hover.drop.hoverSel == hover.group, scene)
			if not hovers[pages[page+1]] then hover.drop:OnKeyDown("ESCAPE") end
		elseif hover and not hover.index then
			assert(b.skillsTab.controls.groupList.hoverIndex == hover.group, scene)
		end
		if scene == "ManageSkills" then main:ClosePopup() end
		if scene == "Platform" then assert(b.importTab.controls.accountRealm.dropped) end
		report:flush()
		page, counter = page + 1, 0
		if not pages[page] then Exit() end
	end
end
function launch:OnFrame()
	local ok, err = pcall(tick, self)
	if not ok then fail(err) end
end
