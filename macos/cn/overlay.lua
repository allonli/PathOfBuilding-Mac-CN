-- 原版更新器校验磁盘文件。仅在执行界面模块时把匹配的汉化片段拼进内存。
local patches = dofile(CN.root .. "/patches.lua")
local function localized(name)
	local path = name:match("%.lua$") and name or name .. ".lua"
	local edits = patches[path]
	if not edits then return end
	local file = io.open(path, "rb")
	if not file then return end
	local source = file:read("*a"):gsub("\r\n", "\n")
	file:close()
	local result, offset = {}, 1
	for _, pair in ipairs(edits) do
		local first, last = source:find(pair[1], offset, true)
		if first and not source:find(pair[1], last + 1, true) then
			result[#result+1] = source:sub(offset, first - 1)
			result[#result+1] = pair[2]
			offset = last + 1
		else
			-- 热修复改动了同一段时保留上游内容，不猜测行号，也不覆盖新逻辑。
			ConPrintf("PoB2 Bilingual: skipped unmatched translation in %s", path)
		end
	end
	result[#result+1] = source:sub(offset)
	local body = table.concat(result):gsub("^#[^\n]*\n", "\n")
	local chunk, err = loadstring(body, "@" .. path)
	if not chunk then ConPrintf("PoB2 Bilingual: using original %s (%s)", path, err) end
	return chunk
end

local loadOriginal, protectedOriginal = LoadModule, PLoadModule
-- 原版的词缀浏览器等模块使用 require，仍由 Lua 管理缓存。
table.insert(package.loaders, 2, function(name)
	return localized((name:gsub("%.", "/")))
end)

function LoadModule(name, ...)
	local chunk = localized(name)
	if chunk then return chunk(...) end
	return loadOriginal(name, ...)
end

function PLoadModule(name, ...)
	local chunk = localized(name)
	if chunk then return PCall(chunk, ...) end
	return protectedOriginal(name, ...)
end

LoadModule("Launch")
