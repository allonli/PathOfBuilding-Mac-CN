local leagues = {
	All = "全部", Standard = "标准", Hardcore = "专家",
	Conqueror = "征服者", Conquerors = "征服者", ["The Conquerors"] = "征服者",
	["SSF Standard"] = "独狼标准", ["SSF Hardcore"] = "独狼专家",
	["Hardcore Conquerors"] = "专家征服者", ["HC Conquerors"] = "专家征服者",
	["SSF Conquerors"] = "独狼征服者", ["HC SSF Conquerors"] = "独狼专家征服者",
}

local function leagueLabel(name)
	return CN.ui(name, leagues[name])
end

local function importAliases(row)
	if row.realmCode == "poe2" then return "流放之路 2 流亡黯道 2" end
	local league = leagues[row.cnLeague or row.label] or ""
	return league .. " " .. CN.toTraditional(league) .. " " .. CN.aliasText("class", row.cnClass or "")
end

-- 接口也可能返回能解析的错误对象，不能用它替换选中的角色或清空原装备。
local function validCharacterList(data)
	if type(data) ~= "table" or type(data.characters) ~= "table" then return false end
	for _, char in ipairs(data.characters) do
		if type(char) ~= "table" or type(char.name) ~= "string" or type(char.league) ~= "string"
			or type(char.class) ~= "string" or type(char.level) ~= "number" then return false end
	end
	return true
end

local function validCharacter(data, part)
	local char = type(data) == "table" and data.character
	if type(char) ~= "table" or type(char.name) ~= "string" or type(char.level) ~= "number" then return false end
	if part == "items" then return type(char.equipment) == "table" and type(char.skills) == "table" end
	if part == "tree" then return type(char.passives) == "table" and type(char.jewels) == "table" end
	return true
end

-- 仅渲染响应代码和已知错误类型，原始网络错误在英文和双语模式中保留。
local function importError(template, zh, reason)
	local code = reason:match("Response code: (%d+)")
	local detail = code and "响应码 " .. code
	if reason:lower():match("timed?%s*out") then detail = "连接超时" end
	if reason == "OAuth state mismatch" then detail = "授权状态不匹配" end
	if detail then zh = zh .. "（" .. detail .. "）" end
	local en = template:format((reason:gsub("\n", " ")))
	return function() return colorCodes.NEGATIVE .. CN.ui(en, zh) end
end

local function rateLimitStatus(untilTime)
	return function()
		local seconds = math.max(0, untilTime - os.time())
		return colorCodes.NEGATIVE .. CN.ui("Requests are being sent too fast, try again in " .. seconds .. " seconds.",
			"请求过于频繁，" .. seconds .. " 秒后重试")
	end
end

-- 只翻译已知的结构化字段。搜索关键字、私有赛季和玩家名称都不送入通用翻译。
local function drawImportRow(self, row, y, width, height)
	local label, detail
	if not row then
		if not self:IsSearchActive() then return end
		label = CN.ui("Search: ", "搜索：") .. self:GetSearchTermPretty()
	elseif row.realmCode then
		-- 平台代码用于请求，只有显示名称跟随界面语言。
		label = CN.ui(row.label, row.realmCode == "poe2" and (CN.traditional() and "流亡黯道 2" or "流放之路 2"))
	elseif row.cnClass then
		label, detail = row.label, row.detail
		if CN.mode ~= "en" then
			detail = row.cnColor .. CN.name("class", row.cnClass) .. " ^x808080"
				.. CN.ui("lvl " .. row.cnLevel, row.cnLevel .. " 级")
			if row.cnLeague then detail = detail .. " · " .. leagueLabel(row.cnLeague) end
		end
	else
		label = leagueLabel(row.label)
	end
	local size, right = height, 0
	while true do
		if detail then right = CN.rawWidth(size, "VAR", detail) end
		if size <= 9 or CN.rawWidth(size, "VAR", label) + 8 + right <= width then break end
		size = size - 1
	end
	y = y + (height - size) / 2
	CN.rawDraw(0, y, "LEFT", size, "VAR", label)
	if detail then CN.rawDraw(width - right, y, "LEFT", size, "VAR", detail) end
end
