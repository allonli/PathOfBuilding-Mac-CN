-- 无需联网，沿用角色列表构建、赛季筛选、选中和展开的实际绘制逻辑。
do
	local mode, raw, offline = CN.mode, CN.rawDraw, CN.offline
	local tab = new("ImportTab"):ImportTab(build)
	local list, league = tab.controls.charSelect, tab.controls.charSelectLeague
	local api, realm, prevLeague = main.api, main.lastRealm, charSelectLeague
	local platform, go = tab.controls.accountRealm, tab.controls.accountNameGo
	local pending
	main.api = {ERROR_NO_AUTH = -1}
	function main.api:FetchAuthToken(callback)
		pending = callback
	end
	function main.api:ValidateAuth(callback)
		callback(true, false)
	end
	function main.api:DownloadCharacterList(code, callback)
		assert(code == "poe2")
		pending = callback
	end
	function main.api:DownloadCharacter(code, name, callback)
		assert(code == "poe2" and name == "试剑")
		callback([[{"character":{"name":"试剑","level":95,"class":"Duelist1","league":"Conquerors"}}]])
	end
	local function draw(control)
		local lines = {}
		CN.rawDraw = function(x,y,align,size,font,text)
			lines[#lines+1] = StripEscapes(text)
		end
		CN.offline = function(text) error("意外调用翻译 " .. text) end
		control:Draw({x=0, y=0, width=1200, height=800}, true)
		CN.rawDraw, CN.offline = raw, offline
		return table.concat(lines, "\n")
	end
	assert(CN.setMode("zh"))
	tab.controls.authenticateButton:Click()
	assert(draw(tab.controls.charImportStatusLabel):find("等待授权（%d+ 秒）"))
	pending(nil, "OAuth state mismatch")
	assert(draw(tab.controls.charImportStatusLabel):find("授权失败，请重试（授权状态不匹配）"))
	main.api.authToken = "mock"
	tab:RefreshAuthStatus()
	assert(tab.charImportMode == "GETACCOUNTNAME" and platform:IsShown() and go:IsShown())
	local cursor = GetCursorPos
	for lang, expected in pairs({
		zh="流放之路 2", tw="流亡黯道 2", en="PoE2",
		both="PoE2  流放之路 2", both_tw="PoE2  流亡黯道 2",
	}) do
		assert(CN.setMode(lang))
		assert(draw(platform) == expected)
		assert(draw(tab.controls.charImportStatusLabel):find(CN.ui("Authenticated", "已授权"), 1, true))
		assert(CN.rawWidth(16, "VAR", expected) <= platform.width - 22)
		local x,y = platform:GetPos()
		GetCursorPos = function() return x + 8, y + 8 end
		platform:OnKeyDown("LEFTBUTTON")
		assert(platform.dropped and draw(platform) == expected.."\n"..expected)
		GetCursorPos = function() return x + 8, y + platform.height + 8 end
		platform:OnKeyUp("LEFTBUTTON")
		local row = platform:GetSelValue()
		assert(not platform.dropped and row.label == "PoE2" and row.id == "PoE2" and row.realmCode == "poe2")
	end
	GetCursorPos = cursor
	assert(CN.setMode("zh"))
	go:Click()
	pending(nil, "Response code: 401")
	assert(tab.controls.authenticateButton:IsShown() and draw(tab.controls.charImportStatusLabel):find("请先登录"))
	tab:RefreshAuthStatus()
	for _, response in ipairs({
		{'{"characters":[]}', nil, "此账号没有可导入的角色"},
		{"...", nil, "无法解析角色列表"},
		{"{}", nil, "无法解析角色列表"},
		{"null", nil, "无法解析角色列表"},
		{'{"characters":[{}]}', nil, "无法解析角色列表"},
		{nil, "Response code: 403", "账号资料未公开"},
		{nil, "Response code: 500", "响应码 500"},
		{nil, "Request timed out", "连接超时"},
		{os.time() + 10, "Response code: 429", "请求过于频繁，%d+ 秒后重试"},
	}) do
		go:Click()
		assert(tab.charImportMode == "DOWNLOADCHARLIST" and draw(tab.controls.charImportStatusLabel):find("正在读取角色列表"))
		pending(response[1], response[2])
		local status = draw(tab.controls.charImportStatusLabel)
		assert(tab.charImportMode == "GETACCOUNTNAME" and status:find(response[3]), status)
		local label, logout = tab.controls.charImportStatusLabel, tab.controls.logoutApiButton
		assert(logout:GetPos() >= label:GetPos() + label:GetSize())
		assert(draw(platform) == "流放之路 2")
	end
	pending = nil
	go:Click()
	pending([[{"characters":[
		{"name":"试剑","level":95,"class":"Duelist1","league":"Conquerors"},
		{"name":"Notes","level":37,"class":"Monk","league":"Standard"}
	]}]])
	assert(tab.charImportMode == "SELECTCHAR" and list:GetDropCount() == 1)
	assert(not platform:IsShown() and main.lastRealm == "PoE2" and tab.lastRealm == "PoE2")
	local entry = list.list[1]
	assert(entry.char == tab.lastCharList[1] and entry.searchFilter == "试剑 Master at Arms")
	-- 模拟详情中缺失装备或天赋，验证按钮可重试，原角色条目未被换掉。
	tab:DownloadItems()
	assert(entry.char == tab.lastCharList[1] and draw(tab.controls.charImportStatusLabel):find("无法解析角色数据"))
	tab:DownloadPassiveTree()
	assert(entry.char == tab.lastCharList[1] and draw(tab.controls.charImportStatusLabel):find("无法解析角色数据"))
	tab:DownloadCharacter(function(char) assert(char.class == "Duelist1" and entry.char == char) end)
	main.api, main.lastRealm, charSelectLeague = api, realm, prevLeague
	for lang, expected in pairs({
		zh="武器大师 95 级", tw="萬兵之主 95 級", en="Master at Arms lvl 95",
		both="Master at Arms  武器大师 lvl 95  95 级", both_tw="Master at Arms  萬兵之主 lvl 95  95 級",
	}) do
		assert(CN.setMode(lang))
		local value = draw(list)
		assert(value == "试剑\n"..expected, value)
		assert(list:GetSelValue() == entry)
	end
	assert(CN.setMode("zh"))
	assert(draw(league) == "征服者")
	league:SetSel(#league.list)
	list.dropped = true
	local rows = draw(list)
	assert(rows:find("Notes\n行者 37 级 · 标准") and rows:find("试剑\n武器大师 95 级 · 征服者"), rows)
	list:OnChar("master")
	assert(list:GetDropCount() == 1 and draw(list):find("武器大师"))
	list:OnChar("x")
	assert(list:GetDropCount() == 0 and draw(list):find("没有匹配项"))
	list:OnKeyDown("ESCAPE")
	assert(list:GetDropCount() == 2)
	for _, term in ipairs({"试剑", "武器大师", "萬兵之主", "试剑 征服者"}) do
		list:OnChar(term)
		assert(list:GetDropCount() == 1 and draw(list):find("武器大师"), term)
		list:OnKeyDown("ESCAPE")
	end
	league:SetSel(1)
	assert(list:GetDropCount() == 1 and list:GetSelValue().char == tab.lastCharList[1])
	assert(CN.setMode(mode))
	print("授权、平台展开选择、接口异常重试、角色名、职业、等级、赛季、语言切换与下拉筛选通过。")
end
