"""在隔离副本上接入显示逻辑。遇到上游源码漂移时停止打包。"""
from .options import patch_options
from .panels import patch_panels
from .tree import patch_tree
from .calcs import patch_calcs
from .buffs import patch_buffs
from .modtable import patch_modtable
from .modbrowser import patch_modbrowser
from .character import patch_character
from .groups import patch_groups
from .keys import patch_keys
from .editing import patch_editing
from .itemsearch import patch_itemsearch
from .searchpanels import patch_searchpanels


def one(source, old, new):
    if source.count(old) != 1:
        raise ValueError(f"未找到唯一的 PoB 源码锚点 {old!r}")
    return source.replace(old, new)


def patch(src):
    def edit(file, changes):
        path = src / (file + ".lua")
        text = path.read_text()
        for old, new in changes:
            text = one(text, old, new)
        path.write_text(text)

    # 构筑和设置放在运行时 src 之外，重新构建也不会清除。
    main = src / "Modules/Main.lua"
    text = patch_options(main.read_text())
    text = one(text, 'function main:OnFrame()', 'function main:OnFrame()\n\tCN.poll()')
    text = one(text, 'self:CallMode("OnFrame", self.inputEvents, self.viewPort)',
               'self:CallMode("OnFrame", self.inputEvents, self.viewPort)\n\tCN.pollMcp(self)\n\tif CN.confirmUpgrade then CN.confirmUpgrade() end')
    first = text.index("\tif launch.devMode or (GetScriptPath()")
    last = text.index("\tself.buildSortMode", first)
    text = text[:first] + '\tself.userPath = CN.profile\n\n' + text[last:]
    text = one(text, 'return launch.updateCheckRunning and launch.updateProgress or "Check for Update"',
               'return CN.updateLabel(launch.updateCheckRunning and launch.updateProgress)')
    text = one(text, '"^x50E050Update Ready", function()',
               'function() return "^x50E050" .. CN.updateReady() end, function()')
    text = one(text, '80, 20 }, "Dismiss", function()',
               '80, 20 }, function() return CN.ui(CN.bilingual() and "Hide" or "Dismiss", "关闭", 76) end, function()')
    text = one(text, '"Update Available\\nAn update has been downloaded and is ready\\nto be applied."',
               'CN.updateNotice("ready")')
    text = one(text, '"No update available\\nYou are running the latest version."',
               'CN.updateNotice("current")')
    text = one(text, 'string.format("Update check failed!\\n%s", launch.updateErrMsg)',
               'CN.updateNotice("error", launch.updateErrMsg)')
    text = one(text, 'return "^8PoB Community Fork"',
               'return "^8" .. CN.ui("Bilingual", "双语版") .. " " .. CN.version')
    text = one(text, 'self:OpenPopup(800, 600, "Update Available", controls)',
               'self:OpenPopup(800, 600, CN.ui("Update Available", "有可用更新"), controls)')
    text = one(text, 'function main:OnKeyDown(key, doubleClick)', '''function main:OnKeyDown(key, doubleClick)
	if key == "F8" and not self.popups[1] then
		self:OpenOptionsPopup()
		return
	end''')
    text = one(text, 'local originalDrawControls = popup.DrawControls', '''local originalDrawControls = popup.DrawControls
	-- 支持不用鼠标在设置页切换语言，仍由原有保存/取消按钮提交。
	local process = popup.ProcessInput
	function popup:ProcessInput(events, viewPort)
		if not self.selControl then
			for id, event in pairs(events) do
				if event.type == "KeyUp" and (event.key == "UP" or event.key == "DOWN") then
					controls.language:SetSel(controls.language.selIndex + (event.key == "UP" and -1 or 1))
					events[id] = nil
				end
			end
		end
		return process(self, events, viewPort)
	end''')
    main.write_text(text)
    edit("Classes/TradeQueryRequests", [
        # 下载完成回调发生在后续帧，外部客户端需要收到解析错误而非一直等待。
        ('request.callback(response.body, errMsg, unpack(request.callbackParams or {}))', '''if self.cnParseFailure then
							if not pcall(request.callback, response.body, errMsg) then self.cnParseFailure() end
						else
							request.callback(response.body, errMsg, unpack(request.callbackParams or {}))
						end'''),
        # 查询与取回之间可能下架，按请求批次而非商品数量判定完成。
        ('local max_block_size = 10', '''local max_block_size = 10
	if quantity_found == 0 then return callback({}) end
	local remaining = math.ceil(quantity_found / max_block_size)'''),
        ('if #items >= quantity_found then', 'remaining = remaining - 1\n\t\t\tif remaining == 0 then'),
        ('for _, trade_entry in pairs(response.result) do', '''for _, trade_entry in ipairs(response.result) do
				if trade_entry.item and trade_entry.listing and trade_entry.listing.price then'''),
        # 宝石和通货没有装备的 rarity，一些纯标签属性也没有数值。
        ('"Rarity: " .. item.rarity)', '"Rarity: " .. (item.rarity or "Normal"))'),
        ('if item.name ~= "" then', 'if item.name and item.name ~= "" then'),
        ('local name = escapeGGGString(property.name)', '''local name = property.values and property.values[1] and property.values[1][1]
							and escapeGGGString(property.name or "")'''),
        ('if requirement.name == "Level"  then', 'if requirement.name == "Level" and requirement.values and requirement.values[1] then'),
        ('trader = trade_entry.listing.account.name,', 'trader = trade_entry.listing.account and trade_entry.listing.account.name or "",'),
        # 交易站把装备自带技能单列。按角色导入的格式写在固定词缀内，保留无等级的技能。
        ('item.implicitMods = item.implicitMods or { }', '''item.implicitMods = item.implicitMods or { }
				for _, skill in ipairs(item.grantedSkills or {}) do
					local value = skill.values and skill.values[1] and skill.values[1][1]
					if type(skill.name) == "string" and type(value) == "string" and value ~= "" then
						t_insert(item.implicitMods, skill.name .. ": " .. value)
					end
				end'''),
        ('local function processLine(modLine)', '''local function processLine(modLine)
					if type(modLine) == "string" then return escapeGGGString(modLine) end'''),
        ('id = trade_entry.id\n\t\t\t\t})', '''id = trade_entry.id, indexed = trade_entry.listing.indexed,
					properties = item.properties, requirements = item.requirements, stackSize = item.stackSize,
				})
				end'''),
        ('weight = trade_entry.item.pseudoMods and pseudoModLine:match', 'weight = type(pseudoModLine) == "string" and pseudoModLine:match'),
        ('errMsg = json_data and json_data.error or "Failed to parse trade leagues JSON"',
         'return callback({}, "Failed to parse trade leagues JSON")'),
        ('if not json_data or json_data.error then', 'if not json_data or json_data.error or not json_data.result then'),
    ])
    edit("Classes/TradeQuery", [
        ('self.controls.league:SetSel(self.pbLeagueIndex)\n\tself.controls.league.enabled',
         '''self.controls.league.cnDrawRow = CN.drawTradeRow
	self.controls.league.cnSearchText = function(name) return CN.leagueName(name) end
	self.controls.league:SetSel(self.pbLeagueIndex)
	self.controls.league.enabled'''),
        ('label = colorCodes[item.rarity] .. item.name .. price,',
         '''label = colorCodes[item.rarity] .. item.name .. price,
				itemName = item.name, baseName = item.baseName, colour = colorCodes[item.rarity],
				amount = result.amount, currency = result.currency,'''),
        ('controls["resultDropdown"..row_idx].enableDroppedWidth = true',
         '''controls["resultDropdown"..row_idx].cnDrawRow = CN.drawTradeRow
	controls["resultDropdown"..row_idx].enableDroppedWidth = true'''),
    ])
    edit("Classes/TradeQueryGenerator", [
        ('{ label = text, tradeId = modData.tradeMod.id }', 'CN.tradeModRow(text, modData.tradeMod, modType)'),
        ('{ label = s_format(colorCodes.MEMORY .. "%s ^7(Pseudo)", entry.text), tradeId = entry.id }',
         'CN.tradeModRow(s_format(colorCodes.MEMORY .. "%s ^7(Pseudo)", entry.text), entry, "Pseudo")'),
        ('dropdown:SetList({})', 'dropdown.cnSearchText = function(entry) return entry.aliases end\n\t\tdropdown:SetList({})'),
    ])
    launch = src / "Launch.lua"
    text = one(launch.read_text(), 'APP_NAME = "Path of Building (PoE2)"', 'APP_NAME = "PoB2 Bilingual"')
    text = one(text, 'function launch:OnFrame()', 'function launch:OnFrame()\n\tCN.attachInput()')
    text = one(text, 'function launch:OnChar(key)', 'function launch:OnChar(key)\n\tkey = CN.inputChar(key)')
    text = one(text, 'function launch:OnExit()', 'function launch:OnExit()\n\tCN.enableMcp(false)\n\tCN.detachInput()\n\tCN.shutdown()')
    # 启动、进度、下载和应用更新均走上游逻辑。保留原有的自动检查偏好。
    text = one(text, 'function launch:CheckForUpdate(inBackground)', '''function launch:CheckForUpdate(inBackground)
	if inBackground and (not main or main.cnAutoUpdate == false or os.getenv("POB_SKIP_UPDATE") == "1" or self.updateAvailable) then
		self.lastUpdateCheck = GetTime()
		return
	end
	if CN.checkPackage(inBackground) then
		self.lastUpdateCheck = GetTime()
		return
	end''')
    text = one(text, '(GetTime() - self.lastUpdateCheck) > 1000*60*60*12',
               '(GetTime() - self.lastUpdateCheck) >= 1000*60*60')
    text = one(text, 'self:ShowErrMsg("In update thread: %s", errMsg)', 'self.updateErrMsg = errMsg')
    launch.write_text(text.replace('every 12 hours', 'every hour'))

    edit("Modules/Build", [
        ('self.controls.characterLevel, "RIGHT" }, { 8, 0, 90, 20 }',
         'self.controls.characterLevel, "RIGHT" }, { 8, 0, main.screenW >= 1500 and 144 or 90, 20 }'),
        ('self.controls.classDrop, "RIGHT" }, { 8, 0, 120, 20 }',
         'self.controls.classDrop, "RIGHT" }, { 8, 0, main.screenW >= 1500 and 216 or 120, 20 }'),
    ])
    edit("Classes/GemTooltip", [
        ('iconNameIndent .. gemInstance.gemData.name,', 'iconNameIndent .. CN.name("gem", gemInstance.gemData.name, 346),'),
        ('iconTagIndent .. gemInstance.gemData.gemType,', 'iconTagIndent .. CN.name("tag", gemInstance.gemData.gemType),'),
        ('"   ^x7F7F7F" .. gemInstance.gemData.tagString,', '"   ^x7F7F7F" .. CN.tags(gemInstance.gemData.tagString),'),
        ('colorCodes.GEMDESCRIPTION .. grantedEffect.description,',
         'colorCodes.GEMDESCRIPTION .. CN.description(grantedEffect.description, grantedEffect.name),'),
        ('(colorCode or colorCodes.MAGIC) .. line,', '(colorCode or colorCodes.MAGIC) .. CN.gemStat(line),'),
        ('line = colorCodes.UNSUPPORTED .. line', 'line = colorCodes.UNSUPPORTED .. CN.gemStat(line)'),
    ])
    edit("Classes/EditControl", [
        ('function EditClass:Draw(viewPort, noTooltip)', '''function EditClass:Draw(viewPort, noTooltip)
	if self.cnSearch and self.prompt then self.prompt = CN.ui("Search", "搜索", 80) end'''),
    ])
    edit("Classes/TreeTab", [
        ("self.controls.treeSearch.tooltipText =", "self.controls.treeSearch.cnSearch = true\n\tself.controls.treeSearch.tooltipText ="),
    ])
    edit("Classes/GemSelectControl", [
        ('"Sorting " .. self.sortPercentage', 'CN.ui("Sorting ", "排序中 ") .. self.sortPercentage'),
        ('local title = "Note: " .. ((gemInstance.nameSpec and gemInstance.nameSpec ~= "") and gemInstance.nameSpec or "Gem")',
         '''local name = gemInstance.nameSpec
			local title = CN.ui("Note: ", "备注：") .. (name and name ~= "" and CN.name("gem", name) or CN.ui("Gem", "宝石"))'''),
        *[(f'DrawString(sx + 8, y, "CENTER_X", height - 2, "VAR", "{key}")',
           f'DrawString(sx + 8, y + (CN.chinese() and 2 or 0), "CENTER_X", CN.chinese() and 14 or height - 2, "VAR", CN.chinese() and "{label}" or "{key}")')
          for key, label in (("S", "辅"), ("A", "主"))],
        ('''self:EditControl(anchor, rect, nil, nil, "^ %a':-")''',
         r'''self:EditControl(anchor, rect, nil, nil, "^ %a':\128-\255-")
	self.cnSearch = true
	self.inactiveText = function(name) return CN.name("gem", name, self.width - 22) end'''),
        ('((" "..gemData.name:lower()):match(pattern))',
         '((" "..gemData.name:lower()):match(pattern) or (i <= 2 and CN.search("gem", gemData.name, lowerSearch, i == 1)))'),
        ('local gemText = gemData and gemData.name or "<No matches>"',
         'local gemText = gemData and CN.name("gem", gemData.name, width - 45) or CN.ui("<No matches>", "无结果")'),
    ])
    edit("Classes/PassiveTreeView", [
        ("local nodeName = node.dn", 'local nodeName = CN.name("node", node.dn)'),
        ('nodeName = "^xF8E6CA" .. node.dn', 'nodeName = "^xF8E6CA" .. nodeName'),
        ('if self.searchStrCached ~= self.searchStr then', '''if self.searchStrCached ~= self.searchStr or self.cnMode ~= CN.mode then
		self.cnMode = CN.mode'''),
        ('-- Check node name\n', '''-- Check node name
	for i = #needMatches, 1, -1 do
		if CN.search("node", node.dn, needMatches[i]) then table.remove(needMatches, i) end
	end
'''),
        ('tooltip:AddLine(fontSizeBig, colorCodes.MAGIC..line, "FONTIN SC")',
         'tooltip:AddLine(fontSizeBig, colorCodes.MAGIC..CN.stat(line), "FONTIN SC")'),
    ])
    edit("Classes/ItemsTab", [
        # 导出快照时只生成文本，不能重新解析并替换用户的物品实例。
        ('item:BuildAndParseRaw()\n\t\tt_insert(child, item.raw)', '''if xml.cnSnapshot then
			t_insert(child, item:BuildRaw())
		else
			item:BuildAndParseRaw()
			t_insert(child, item.raw)
		end'''),
        ('rarityCode..item.title, "FONTIN SC"', 'rarityCode..CN.name("item", item.title), "FONTIN SC"'),
        ('rarityCode..item.baseName:gsub(" %(.+%)",""),', 'rarityCode..CN.name("item", (item.baseName:gsub(" %(.+%)",""))),'),
        ('item.namePrefix..item.baseName:gsub(" %(.+%)","")..item.nameSuffix,',
         'item.namePrefix..CN.name("item", (item.baseName:gsub(" %(.+%)","")))..item.nameSuffix,'),
        ('tooltip:AddLine(fontSizeBig, formattedModLine, "FONTIN SC", bg, modLine)',
         'tooltip:AddLine(fontSizeBig, CN.stat(formattedModLine), "FONTIN SC", bg, modLine)'),
    ])
    edit("Classes/ItemDBControl", [
        ('self.controls.searchMode = new(', 'self.controls.search.cnSearch = true\n\tself.controls.searchMode = new('),
        ('function ItemDBClass:Draw(viewPort)', '''function ItemDBClass:Draw(viewPort)
	if self.cnMode ~= CN.mode then
		self.cnMode = CN.mode
		self.listBuildFlag = true
	end'''),
    ])
    edit("Classes/Tooltip", [
        ('if doUpdate or self.updateParams.notSupportedModTooltips ~= main.notSupportedModTooltips then',
         'if doUpdate or self.updateParams.notSupportedModTooltips ~= main.notSupportedModTooltips or self.updateParams.cnMode ~= CN.mode or self.updateParams.cnRevision ~= CN.revision then\n\t\tself.updateParams.cnMode = CN.mode\n\t\tself.updateParams.cnRevision = CN.revision'),
        ('for word, id in pairs(self.keywords) do', 'for word, id in pairs(CN.keywordNames(self.keywords)) do'),
        ('if self.maxWidth then\n\t\t\t\tlocal rowStart = 1\n\t\t\t\tfor _, wrappedLine in ipairs(main:WrapString(line, size, self.maxWidth - H_PAD)) do',
         r'''line = CN.tooltip(line)
			local parts
			if line:find("[\128-\255]") then
				parts = CN.wrap(line, size, (self.maxWidth or 600) - H_PAD, fontToUse)
				local block = self.blocks[#self.blocks]
				block.height = block.height + (#parts - 1) * (size + 2)
			end
			if parts or self.maxWidth then
				local rowStart = 1
				for _, wrappedLine in ipairs(parts or main:WrapString(line, size, self.maxWidth - H_PAD)) do'''),
        # 中文逐字断行保留每个字节，上游按空格断行会去掉一个空格。
        ('rowStart = rowStart + rowLength + 1', 'rowStart = rowStart + rowLength + (parts and 0 or 1)'),
    ])
    edit("Classes/DropDownControl", [
        ("selLabel = selItem.label", '''selLabel = selItem.label
			if selItem.classId or selItem.ascendClassId then selLabel = CN.name("class", selLabel, self.width - 22) end'''),
        ("label = listVal.label", '''label = listVal.label
					if listVal.classId or listVal.ascendClassId then label = CN.name("class", label, self.droppedWidth - 16) end'''),
    ])
    edit("Classes/CheckBoxControl", [
        ('self.labelWidth = DrawStringWidth(self.width - 4, "VAR", label or "") + 5',
         'self.labelWidth = DrawStringWidth(self.width - 4, "VAR", self:GetProperty("label") or "") + 5'),
        ('width = width + self.labelWidth', '''if self.cnMode ~= CN.mode and type(self.label) == "function" then
			self.labelWidth = DrawStringWidth(self.width - 4, "VAR", label) + 5
			self.cnMode = CN.mode
		end
		width = width + self.labelWidth'''),
    ])
    edit("Classes/ButtonControl", [
        ('local label = self:GetProperty("label")', 'local label = CN.display(self:GetProperty("label"))'),
        ('DrawString(x + width / 2, y + 2 - overSize, "CENTER_X", height - 4 + overSize * 2, "VAR", label)',
         r'''local size = height - 4 + overSize * 2
		if type(label) == "string" and label:find("[\128-\255]") then
			while size > 10 and DrawStringWidth(size, "VAR", label) > width - 4 do size = size - 1 end
		end
		DrawString(x + width / 2, y + (height-size)/2, "CENTER_X", size, "VAR", label)'''),
    ])
    patch_panels(src)
    patch_calcs(src)
    patch_modtable(src)
    patch_modbrowser(src)
    patch_buffs(src)
    patch_tree(src)
    edit("Classes/ConfigTab", [
        ('(IsKeyDown("ALT") and strippedLine or line)',
         '(IsKeyDown("ALT") and strippedLine or (mods and not extra and line == strippedLine and CN.modLine(line) or line))'),
        ('self.controls.addModBtn = new("ButtonControl")', '''self.controls.titleEdit.inactiveText = function(name)
		return name == "Default" and CN.ui("Default", "默认") or name
	end
	self.controls.addModBtn = new("ButtonControl")'''),
    ])
    edit("Modules/Build", [
        ('DrawString(94, 0, "LEFT", 16, "VAR", self.buildName)',
         'CN.rawDraw(94, 0, "LEFT", 16, "VAR", CN.buildName(self.buildName))'),
        ('local bnw = DrawStringWidth(16, "VAR", self.buildName)',
         'local bnw = CN.rawWidth(16, "VAR", CN.buildName(self.buildName))'),
        ('{ 4, 0, 72, 20 }, function() return CN.ui("Compare"', '{ 4, 0, 90, 20 }, function() return CN.ui("Compare"'),
    ])
    # 文件和文件夹名保持原样。列内容在截断前翻译一次，避免截断后的文字再次送入翻译。
    edit("Classes/BuildListControl", [
        ('self.listMode = listMode', 'self.listMode = listMode\n\tself.cnFileNames = true'),
    ])
    # 管理列表保留玩家自定义名称，单独显示默认名称、职业、点数和当前标记。
    for kind, var in (("SkillSet", "skillSet"), ("ItemSet", "itemSet"), ("ConfigSet", "configSet"),
                      ("PassiveSpec", "spec"), ("BuildSet", "spec")):
        prefix = "\n\t\t\t.. " if var == "spec" else "return "
        changes = [
            ('self:ListControl(anchor, rect, 16,', 'self.cnFileNames = true\n\tself:ListControl(anchor, rect, 16,'),
            (prefix + f'({var}.title or "Default")',
             prefix + f'({var}.title and {var}.title ~= "Default" and {var}.title or CN.ui("Default", "默认"))'),
            ('"  ^9(Current)"', '"  ^9" .. CN.ui("(Current)", "（当前）")'),
        ]
        if var == "spec":
            changes.extend([
                ('(spec.curAscendClassName ~= "None" and spec.curAscendClassName or spec.curClassName)',
                 'CN.name("class", spec.curAscendClassName ~= "None" and spec.curAscendClassName or spec.curClassName)'),
                ('used .. " points)"', 'used .. CN.ui(" points", " 点") .. ")"'),
            ])
        edit(f"Classes/{kind}ListControl", changes)
    edit("Classes/ListControl", [
        ('local text = self:GetRowValue(colIndex, index, value)',
         'local text = self:GetRowValue(colIndex, index, value)\n\t\t\tif colIndex ~= 1 or not self.cnFileNames then text = CN.display(text) end'),
        ('local textWidth = DrawStringWidth(textHeight, colFont, text)',
         'local textWidth = CN.rawWidth(textHeight, colFont, text)'),
        ('textWidth = DrawStringWidth(textHeight, colFont, text)',
         'textWidth = CN.rawWidth(textHeight, colFont, text)'),
        ('DrawString(colOffset + textX, lineY + textOffsetY, "LEFT", textHeight, colFont, text)',
         'CN.rawDraw(colOffset + textX, lineY + textOffsetY, "LEFT", textHeight, colFont, text)'),
    ])
    # 输入、选区、导入码和笔记不能经过翻译，否则鼠标选中的字节和实际复制内容会不一致。
    editor = src / "Classes/EditControl.lua"
    lines = editor.read_text().splitlines(keepends=True)
    for i, line in enumerate(lines):
        if "self.prompt" not in line and "self.placeholder" not in line and "inactiveText" not in line:
            lines[i] = line.replace("DrawStringWidth(", "CN.rawWidth(").replace("DrawString(", "CN.rawDraw(")
    editor.write_text("".join(lines))
    patch_character(src)
    patch_groups(src)
    patch_keys(src)
    patch_editing(src)
    patch_itemsearch(src)
    patch_searchpanels(src)

    # 匹配别名只影响可见行。选择时仍用原下标，不能拿译文的字节位置去截取原标签。
    edit("Classes/SearchHost", [
        ('local SearchHostClass =', 'local utf8 = require("lua-utf8")\nlocal SearchHostClass ='),
        ('local function matchTerm(searchTerm, list, valueAccessor, ignoreOrder)',
         'local function matchTerm(searchTerm, list, valueAccessor, ignoreOrder, aliases)'),
        ('self.searchListAccessor(), self.valueAccessor, self.ignoreOrder)',
         'self.searchListAccessor(), self.valueAccessor, self.ignoreOrder, self.cnSearchText)'),
        ('local searchPatterns = wordsToCaselessPatterns(splitWords(searchTerm))',
         '''local query = searchTerm:gsub("　", " ")
	local searchPatterns = wordsToCaselessPatterns(splitWords(query))
	local chinese = query:find("[\\128-\\255]")'''),
        ('searchInfos[idx] = matchWords(searchPatterns, entry, valueAccessor, ignoreOrder)',
         '''local info = matchWords(searchPatterns, entry, valueAccessor, ignoreOrder)
		if not info.matches and (chinese or (aliases and #query >= 2 and query:match("^%a+$"))) then
			local raw = valueAccessor and valueAccessor(entry) or entry
			local extra = aliases and aliases(entry) or CN.modSearchText(raw)
			if extra and extra ~= "" then
				info = matchWords(searchPatterns, raw .. "\\n" .. extra, nil, true)
				info.ranges = {}
			end
		end
		searchInfos[idx] = info'''),
        ('if char:match("%s") then', 'if char == "　" then char = " " end\n\tif char == " " then'),
        ('if not char:match("%c") then', 'if not char:match("%c") and utf8.isvalid(char) then'),
        ('if self:IsSearchActive() and key == "ESCAPE" then',
         '''if key == "v" and CN.controlKey("CTRL") then
		local text = (Paste() or ""):gsub("%c+", " "):match("^%s*(.-)%s*$")
		return self:OnSearchChar(text)
	elseif self:IsSearchActive() and key == "ESCAPE" then'''),
        ('self.searchTerm:sub(1, -2)', 'utf8.sub(self.searchTerm, 1, -2)'),
    ])
    edit("Classes/DropDownControl", [
        ('selLabel = "Search: " ..', 'selLabel = CN.ui("Search: ", "搜索：") ..'),
        ('DrawString(0, 0, "LEFT", lineHeight, "VAR", selLabel or "")',
         '''if self:IsSearchActive() then
			CN.rawDraw(0, 0, "LEFT", lineHeight, "VAR", selLabel)
		else
			DrawString(0, 0, "LEFT", lineHeight, "VAR", selLabel or "")
		end'''),
        ('local strippedLabel = StripEscapes(label)', '''local strippedLabel = StripEscapes(label)
		if self.cnDrawRow or #searchInfo.ranges == 0 or CN.display(label, true) ~= label then return end'''),
    ])
