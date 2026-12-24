-- 隔离窗口操作真实设置控件。仅把网络层和剪贴板换成可验证的离线数据。
local home = os.getenv("HOME") .. "/"
local function marker(name, value)
	local file = assert(io.open(home .. name, "w"))
	file:write(value or "ok")
	file:close()
end
local function ready(name)
	local file = io.open(home .. name)
	if file then file:close() return true end
end
local function toggle(control)
	local x, y = control:GetPos()
	local original = GetCursorPos
	GetCursorPos = function() return x+5,y+5 end
	control:OnKeyDown("LEFTBUTTON")
	control:OnKeyUp("LEFTBUTTON")
	GetCursorPos = original
end
local function options()
	main:OnKeyDown("F8")
	return main.popups[1].controls
end
local function offlineTrade()
	local json = require("dkjson")
	main.api.authToken = "fixture-only-secret"
	function launch:DownloadPage(url, callback, params)
		assert(params.header:find(main.api.authToken,1,true))
		local payload
		if url:find("data/leagues",1,true) then
			payload = {{realm="poe2",id="Conquerors of Wraeclast"},{realm="pc",id="Standard"}}
		elseif url:find("trade2/search/poe2/Conquerors%20of%20Wraeclast",1,true) then
			local body = json.decode(params.body)
			assert(body.sort.price == "asc" and body.query.status.option == "online")
			local ids = body.query.name=="empty" and {} or {"a","b","c"}
			return callback({header="HTTP/2 200\r\n",body=json.encode({result=ids,id="test123",total=#ids})})
		else
			assert(url:find("trade2/fetch/b,c?query=test123",1,true))
			payload = {{id="b",item={name="Test Band",typeLine="Iron Ring",properties={{name="Quality",values={}},
				{name="Level",values={{"18",0}}}},explicitMods={"+50 to maximum Life"},
				grantedSkills={{name="Grants Skill",values={{"Raise Shield",25}}},
					{name="Grants Skill",values={{"Level 18 Cast on Block",25}}},
					{name="Grants Skill",values={}}}},
				listing={account={name="private-seller"},whisper="private-whisper",indexed="2026-01-01T10:10:00Z",
					price={type="~b/o",amount=2,currency="divine"}}}}
		end
		callback({header="HTTP/2 200\r\n",body=json.encode({result=payload})})
	end
end
local frame, state, before = launch.OnFrame, "start"
local function tick(self)
	frame(self)
	local b = self.main and self.main.modes and self.main.modes.BUILD
	if not (b and b.controls and b.controls.modeCalcs and b.spec and not main.rareDB.loading) then return end
	if state == "start" then
		if ready("restart") then
			local opts = options()
			assert(main.mcpEnabled and opts.mcp.state, "未从设置恢复")
			assert(main.cnAutoUpdate == false and not opts.cnAutoUpdate.state, "更新偏好未从设置恢复")
			main.popups[1].controls.cancel:Click()
			marker("restored")
			state = "restored"
			return
		end
		local fixture = io.open(home .. "build.xml")
		if fixture then
			main:SetMode("BUILD",false,"试剑",fixture:read("*a"))
			fixture:close()
		end
		state = "open"
	elseif state == "open" then
		local c = options()
		assert(not c.mcp.state)
		assert(c.cnAutoUpdate.state and main.controls.checkUpdate:GetProperty("label") == "检查更新")
		toggle(c.cnAutoUpdate)
		toggle(c.mcp)
		assert(c.mcp.state)
		c.cancel:Click()
		c = options()
		assert(not c.mcp.state and not main.mcpEnabled and c.cnAutoUpdate.state)
		toggle(c.cnAutoUpdate)
		toggle(c.mcp)
		local oldCopy = Copy
		Copy = function(config) marker("config.json",config) end
		c.mcpCopy:Click()
		Copy = oldCopy
		assert(c.mcpCopy.label:find("已复制"))
		c.save:Click()
		assert(main.mcpEnabled and not main.popups[1])
		state = "settle"
	elseif state == "settle" then
		before = b:SaveDB("fixture")
		marker("enabled")
		state = "ready"
	elseif state == "ready" and ready("auth") then
		offlineTrade()
		marker("signed")
		state = "signed"
	elseif state == "signed" and ready("finish") then
		main.api.authToken = nil
		assert(before == b:SaveDB("fixture"), "读取或估价修改了构筑")
		marker("verified")
		Exit()
		state = "done"
	elseif state == "restored" and ready("disable") then
		local c = options()
		toggle(c.cnAutoUpdate)
		toggle(c.mcp)
		c.save:Click()
		assert(not main.mcpEnabled and main.cnAutoUpdate)
		marker("disabled")
		state = "disabled"
	elseif state == "disabled" and ready("quit") then
		Exit()
	end
end
function launch:OnFrame()
	local ok, err = pcall(tick, self)
	if not ok then marker("failure",tostring(err)) Exit() end
end
