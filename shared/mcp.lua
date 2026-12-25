-- 本地 stdio 客户端通过同一用户的本机通信通道连接正在运行的应用。未开启时不加载动态库。
local ffi = require("ffi")
ffi.cdef[[
	int cn_mcp_start(void);
	const char* cn_mcp_client_path(void);
	void cn_mcp_stop(void);
	const char* cn_mcp_read(void);
	void cn_mcp_reply(const char*);
]]
local data = dofile(CN.root .. "/mcpdata.lua")
local trade = dofile(CN.root .. "/mcptrade.lua")
local binaries = not CN.windows and os.getenv("SG_BASE_PATH"):gsub("/Resources/?$", "") .. "/MacOS/"
local rpc, enabled, pending, json
local function library()
	return ffi.load(CN.windows and "./pob2rpc.dll" or binaries .. "pob2rpc.dylib")
end
local object = {__jsontype="object"}
local versions = {["2024-11-05"]=true, ["2025-03-26"]=true, ["2025-06-18"]=true, ["2025-11-25"]=true}
local tools, byName = {}, {}
local function tool(name, description, properties, required, online)
	local spec = {name=name, description=description,
		inputSchema={type="object",properties=setmetatable(properties, object),additionalProperties=false,required=required},
		annotations={readOnlyHint=true,destructiveHint=false,openWorldHint=online==true}}
	tools[#tools+1], byName[name] = spec, spec
end
tool("get_build", "Read the open build, including unsaved changes. Default overview. All excludes private notes, available only via notes.", {
	section={type="string",enum={"overview","stats","items","skills","tree","config","calcs","party","all","notes"}},
})
tool("trade_stats", "Find PoE 2 trade stat IDs locally by English, ID, or a supported Simplified/Traditional Chinese modifier.", {
	text={type="string",minLength=1,maxLength=240}, type={type="string",maxLength=40},
	offset={type="integer",minimum=0,maximum=20000}, limit={type="integer",minimum=1,maximum=50},
}, {"text"})
tool("trade_leagues", "List international PoE 2 trade league IDs through PoB.", {}, nil, true)
tool("trade_search", "Run a native PoB trade query using the signed-in account. Returns prices and untrusted item text. Optional slot previews one replacement at a time, without changing the build. Check requirements separately.", {
	league={type="string",minLength=1,maxLength=150,description="Exact league id from trade_leagues"},
	query={type="object",description="PoE 2 query object including status, stats and filters. Do not include the outer query wrapper."},
	sort={type="object",description="Default ascending price"},
	limit={type="integer",minimum=1,maximum=10}, offset={type="integer",minimum=0,maximum=90},
	slot={type="string",minLength=1,maxLength=80,description="PoB slot e.g. Helmet, Ring 1 or Body Armour"},
}, {"league","query"}, true)

function CN.mcpConfig()
	local command
	if CN.windows then
		rpc = rpc or library()
		command = ffi.string(rpc.cn_mcp_client_path())
		assert(command ~= "" and io.open("pob2-mcp.exe", "rb")):close()
	else
		command = binaries .. "pob2-mcp"
	end
	return require("dkjson").encode({mcpServers={pob2={command=command,args={}}}})
end

function CN.enableMcp(state)
	if not state then
		enabled, pending = false, nil
		if rpc then rpc.cn_mcp_stop() end
		return true
	end
	if enabled then return true end
	local ok, started = pcall(function()
		json = require("dkjson")
		rpc = rpc or library()
		return rpc.cn_mcp_start() == 1
	end)
	enabled = ok and started
	return enabled
end

local function isObject(t)
	return type(t) == "table" and t ~= json.null and (getmetatable(t) or {}).__jsontype ~= "array"
end
local function valid(schema, args)
	if not isObject(args) then return false end
	for _, key in ipairs(schema.required or {}) do if args[key] == nil then return false end end
	for key, value in pairs(args) do
		local spec = schema.properties[key]
		if not spec then return false end
		if spec.type == "integer" then
			if type(value) ~= "number" or value % 1 ~= 0 or value < spec.minimum or value > spec.maximum then return false end
		elseif spec.type == "string" then
			if type(value) ~= "string" or #value < (spec.minLength or 0) or #value > (spec.maxLength or 240) then return false end
			if spec.enum then
				local match = false
				for _, choice in ipairs(spec.enum) do if value == choice then match = true end end
				if not match then return false end
			end
		elseif spec.type == "object" and not isObject(value) then return false end
	end
	return true
end

local function respond(id, result, code, message)
	local response = {jsonrpc="2.0", id=id or json.null, result=result}
	if code then response.error = {code=code, message=message} end
	rpc.cn_mcp_reply(json.encode(response))
end
local function toolResponse(id, content, err)
	local result = {isError=err~=nil, structuredContent=content,
		content={{type="text",text=json.encode(content or {error=err})}}}
	respond(id,result)
end

local function dispatch(host, line)
	local req, pos, err = json.decode(line,1,json.null)
	if err or line:find("%S",pos) then return respond(nil,nil,-32700,"Parse error") end
	if not isObject(req) or req.jsonrpc ~= "2.0" or type(req.method) ~= "string" or
		(req.id ~= nil and type(req.id) ~= "number" and type(req.id) ~= "string") then
		return respond(nil,nil,-32600,"Invalid Request")
	end
	local id, method, params = req.id, req.method, req.params or {}
	if id == nil then return rpc.cn_mcp_reply("") end
	if not isObject(params) then return respond(id,nil,-32602,"Invalid params") end
	if method == "initialize" then
		return respond(id,{protocolVersion=versions[params.protocolVersion] and params.protocolVersion or "2025-11-25",
			capabilities={tools={listChanged=false}}, serverInfo={name="pob2-bilingual",version=CN.version}})
	elseif method == "ping" then return respond(id,setmetatable({},object))
	elseif method == "tools/list" then return respond(id,{tools=tools})
	elseif method ~= "tools/call" then return respond(id,nil,-32601,"Method not found") end
	local name, args = params.name, params.arguments
	if args == nil then args = {} end
	if not byName[name] or not valid(byName[name].inputSchema, args) then
		return respond(id,nil,-32602,"Unknown tool or invalid arguments. See tools/list.")
	end
	if name == "trade_stats" then return toolResponse(id,trade.stats(args)) end
	local b = host.mode == "BUILD" and not host.newMode and host.modes.BUILD
	if not b or not b.savers or not b.calcsTab.mainOutput then
		return toolResponse(id,nil,"Open a build in PoB and retry.")
	end
	if name == "get_build" then return toolResponse(id,data.read(b,args.section or "overview")) end
	if not host.api or not host.api.authToken then
		return toolResponse(id,nil,"Sign in from the PoB Trade window before searching.")
	end
	local job = {id=id, tool=name, build=b, revision=b.outputRevision, start=GetTime()}
	pending = job
	function job.fail(message)
		if pending ~= job then return end
		pending = nil
		toolResponse(id,nil,message)
	end
	function job.current()
		if pending ~= job then return false end
		if host.mode ~= "BUILD" or host.newMode or b ~= host.modes.BUILD or b.outputRevision ~= job.revision then
			job.fail("The build changed during the request. Retry on the current build.")
			return false
		end
		return true
	end
	function job.finish(content)
		if not job.current() then return end
		toolResponse(id,content)
		pending = nil
	end
	trade.start(job,args,data,json)
end

function CN.pollMcp(host)
	if enabled == nil and not CN.enableMcp(host.mcpEnabled == true) then
		host.mcpEnabled = false
		host:OpenMessagePopup("MCP",CN.ui("MCP unavailable. Check Options.", "只读接口启动失败，请检查设置。"))
	end
	if not enabled then return end
	local job = pending
	if job then
		if not job.current() then return end
		if GetTime() - job.start > 35000 then return job.fail("Trade timed out. Retry later.") end
		if not pcall(job.request.ProcessQueue,job.request,function(wait)
			if wait > 35 then job.fail("Trade rate limited. Retry after " .. wait .. " seconds.") end
		end) then job.fail("Trade unavailable.") end
		return
	end
	local buf = rpc.cn_mcp_read()
	if buf == nil then return end
	local line = ffi.string(buf)
	if not pcall(dispatch,host,line) then
		pending = nil
		local ok, req = pcall(json.decode,line)
		local id = ok and type(req) == "table" and req.id
		respond((type(id)=="number" or type(id)=="string") and id or nil,nil,-32603,"Internal error")
	end
end
