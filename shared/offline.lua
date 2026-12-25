-- 模型只处理规则和词表未命中的文本。结果只在当前进程缓存，不写入玩家内容。
local ffi = require("ffi")
ffi.cdef[[
int cn_submit(const char *root, int id, const char *line);
int cn_receive(char *text, int size);
void cn_shutdown(void);
]]
local service, buffer
local queue, waiting, memory = {}, {}, {}
local serial, count = 0, 0
local function openService()
	if service == nil then
		local ok, lib = pcall(ffi.load, CN.windows and "./cntranslate.dll" or CN.root .. "/../../MacOS/cntranslate.dylib")
		service = ok and lib or false
		buffer = ffi.new("char[4096]")
		if service then
			-- 无窗口对照测试没有 OnExit，Lua 关闭时也需先等待后端线程退出。
			ffi.gc(buffer, function() lib.cn_shutdown() end)
		end
	end
	return service
end

function CN.shutdown()
	if service then
		service.cn_shutdown()
		ffi.gc(buffer, nil)
		service = false
	end
end

local function digits(s)
	local t = {}
	for n in s:gmatch("[%+%-]?%d+%.?%d*%%?") do t[#t+1] = n:gsub("%.$","") end
	return table.concat(t, ",")
end

local function clean(source, zh)
	zh = zh:gsub(" *。","。"):gsub(" *，","，"):gsub(" +$","")
		:gsub("建筑物","构筑"):gsub("建筑","构筑"):gsub("建造","构筑"):gsub("构建","构筑")
		:gsub("项目","物品"):gsub("此字符","此角色"):gsub("角色名字符","角色名称")
		:gsub("火灾损坏","火焰伤害"):gsub("物质伤害","物理伤害"):gsub("闪电损坏","闪电伤害")
		:gsub("暴力袭击","暴击"):gsub("被动技能","天赋技能")
	if zh == "" or not zh:find("[\228-\233]") or zh:find("<unk>",1,true)
		or zh:find("%a%a%a") or digits(source) ~= digits(zh) then return nil end
	return zh
end

function CN.poll()
	if not service or not next(queue) then return end
	while true do
		local id = service.cn_receive(buffer,4096)
		if id == 0 then break end
		local src = queue[id]
		if src then
			queue[id], waiting[src] = nil, nil
			local result = clean(src,ffi.string(buffer))
			if count >= 2048 then memory, count = {}, 0 end
			memory[src] = result or false
			count = count + 1
			CN.revision = CN.revision + 1
		end
	end
end

function CN.offline(src)
	if memory[src] ~= nil then return memory[src] end
	if waiting[src] then return nil end
	if not openService() then return false end
	serial = serial + 1
	local status = service.cn_submit(CN.root .. "/model",serial,src)
	if status < 0 then return false end
	if status == 1 then
		queue[serial], waiting[src] = src, true
	end
	return nil
end
