-- 词表仅在生成界面文本及搜索候选时使用。所有内部名称、数值和存档仍用原文。
local windows = jit.os == "Windows"
local root = windows and "cn" or assert(os.getenv("SG_BASE_PATH")) .. "/cn"
local home = windows and "Profile" or assert(os.getenv("POB_MAC_USER_DIR"))
CN = {root = root, mode = "both", revision = 0, windows = windows,
    profile = windows and "Profile/" or home .. "/Profile/"}
dofile(root .. "/font.lua")
local path = home .. "/language"
local replace = os.rename
if windows then
	local ffi = require("ffi")
	ffi.cdef[[int __stdcall MoveFileExA(const char*, const char*, unsigned long);]]
	-- Windows 的 os.rename 不允许覆盖旧语言文件。相对路径只包含 ASCII。
	replace = function(src, dst) return ffi.C.MoveFileExA(src, dst, 9) ~= 0 end
end
local modes = {zh = true, en = true, both = true, tw = true, both_tw = true}
function CN.traditional() return CN.mode == "tw" or CN.mode == "both_tw" end
function CN.chinese() return CN.mode == "zh" or CN.mode == "tw" end
function CN.bilingual() return CN.mode == "both" or CN.mode == "both_tw" end

local chars = {}
for line in io.lines(root .. "/traditional.tsv") do
	local from, to = line:match("^(.+)\t(.+)$")
	chars[from] = to
end
-- 词表中没有的控件文案和机器译文才需要转换字形。输入框、存档和原始数据不经过这里。
local converted, count, fixed = {}, 0, {}
local han = "[\228-\233][\128-\191][\128-\191]"
-- 同一个字在不同语境下可能无需转换，例如「暗影斗篷」中的「斗」。
function CN.keepTraditional(value)
	for word in value:gmatch("[\128-\255]+") do
		if word:gsub(han, chars) ~= word then fixed[word] = word end
	end
end
local function convert(word)
	return fixed[word] or (word:gsub(han, chars))
end
function CN.toTraditional(text)
	if not text:find("[\228-\233]") then return text end
	if converted[text] then return converted[text] end
	local value = text:gsub("[\128-\255]+", convert)
		:gsub("設置","設定"):gsub("保存","儲存"):gsub("默認","預設"):gsub("導入","匯入"):gsub("導出","匯出")
		:gsub("鼠標","滑鼠"):gsub("快捷鍵","快速鍵"):gsub("文件夾","資料夾"):gsub("文件","檔案")
		:gsub("幾率","機率"):gsub("几率","機率"):gsub("復制","複製"):gsub("粘貼","貼上")
		:gsub("鬥篷","斗篷"):gsub("沈重","沉重"):gsub("徵服","征服")
		:gsub("低魔力","貧魔")
	if count >= 8192 then converted, count = {}, 0 end
	converted[text], count = value, count + 1
	return value
end
function CN.script(text)
	return CN.traditional() and CN.toTraditional(text) or text
end

local function windowsKeys(value)
	return (value:gsub("⌃([A-Z0-9])","Ctrl+%1"):gsub("⌘ 或 ⌃","Ctrl")
		:gsub("⌃","Ctrl"):gsub("⇧","Shift"):gsub("⌥","Alt"))
end
local simplified, traditional, dict, aliases = {}, {}, {}, {}
for line in io.lines(root .. "/dictionary.tsv") do
	local kind, key, zh, tw, py, pyTW = line:match("^([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]+)\t([^\t]*)\t(.*)$")
	assert(kind, "词表格式错误")
	if windows then zh, tw = windowsKeys(zh), windowsKeys(tw) end
	if not simplified[kind] then simplified[kind], traditional[kind] = {}, {} end
	simplified[kind][key], traditional[kind][key] = zh, tw
	CN.keepTraditional(tw)
	if py ~= "" then
		aliases[kind] = aliases[kind] or {}
		aliases[kind][key] = {py:gsub("[^a-z ]", ""), (pyTW:gsub("[^a-z ]", ""))}
	end
end
local function selectDictionary(mode)
	CN.mode = mode
	for kind, entries in pairs(CN.traditional() and traditional or simplified) do dict[kind] = entries end
end
-- 建索引时复用本地词条生成函数，不写设置、不刷新控件。异常也要还原当前语言。
function CN.withLanguage(mode, translate, ...)
	if mode == CN.mode then return translate(...) end
	local old = CN.mode
	selectDictionary(mode)
	local ok, result = pcall(translate, ...)
	selectDictionary(old)
	if not ok then error(result, 0) end
	return result
end
local function activate(mode)
	selectDictionary(mode)
	CN.revision = CN.revision + 1
end
local pref = io.open(path, "r")
if pref then
	local value = pref:read("*l")
	pref:close()
	if modes[value] then CN.mode = value end
end
activate(CN.mode)

function CN.setMode(value)
	if not modes[value] then return false end
	local tmp = path .. ".tmp"
	local f = io.open(tmp, "w")
	local ok = f and f:write(value, "\n")
	if f then ok = f:close() and ok end
	if not ok or not replace(tmp, path) then
		os.remove(tmp)
		main:OpenMessagePopup("Language", "无法保存语言设置 / Could not save language preference")
		return false
	end
	activate(value)
	if main and main.modes and main.modes.BUILD and main.modes.BUILD.spec then
		main.modes.BUILD.spec:SetWindowTitleWithBuildClass()
	elseif main then
		main:SetWindowTitleSubtext()
	end
	return true
end

local compact = {
	["Import/Export Build"]="Import/Export 导入导出", Configuration="Config 配置",
	Notes="Notes 笔记", Tree="Tree 天赋", Skills="Skills 技能", Items="Items 装备",
	Calcs="Calcs 计算", Party="Party 组队", Compare="Compare 对比", Options="Options 设置",
	About="About 关于", ["<< Back"]="Back 返回", Save="Save 保存", ["Save As"]="Save As 另存",
	["Reset Tree"]="Reset 重置天赋", ["New Folder"]="Folder 文件夹",
}
function CN.ui(en, zh, maxWidth)
	if CN.mode == "en" or not zh or zh == en then return en end
	zh = CN.script(zh)
	if CN.chinese() then return zh end
	local both = en .. "  " .. zh
	if maxWidth and DrawStringWidth(16, "VAR", both) > maxWidth then
		if compact[en] then return CN.script(compact[en]) end
		return en
	end
	return both
end

local tiers = { I = "一阶", II = "二阶", III = "三阶", IV = "四阶", V = "五阶" }
function CN.gemTier(name)
	return (name:gsub(" ?([IV]+)$", tiers))
end

function CN.name(kind, en, maxWidth)
	if not en or CN.mode == "en" then return en end
	if kind == "class" and en == "None" then return CN.ui(en, "无", maxWidth) end
	local zh = dict[kind] and dict[kind][en:lower()]
	if kind == "gem" and zh then zh = CN.gemTier(zh) end
	return CN.ui(en, zh, maxWidth)
end

function CN.aliasText(kind, en)
	local key = en:lower()
	local zh = simplified[kind] and simplified[kind][key]
	if not zh then return "" end
	local tw = traditional[kind][key]
	local index = aliases[kind] and aliases[kind][key]
	if kind == "gem" then zh, tw = CN.gemTier(zh), CN.gemTier(tw) end
	return zh .. " " .. tw .. (index and " " .. table.concat(index, " ") or "")
end

function CN.search(kind, en, term, exact)
	if not en or not term or term == "" then return false end
	-- 首轮只参与完整名称匹配，拼音前缀不能挤掉 Pin 等短英文名。
	local key = en:lower()
	if not simplified[kind] then return false end
	local zh, tw = simplified[kind][key], traditional[kind][key]
	if not zh then return false end
	if exact or term:find("[\128-\255]") then
		local function matches(name)
			if exact then return name == term end
			return name:find(term, 1, true) ~= nil
		end
		return matches(zh) or matches(tw) or (kind == "gem" and
			(matches(CN.gemTier(zh)) or matches(CN.gemTier(tw))))
	end
	local index = aliases[kind] and aliases[kind][key]
	if not index then return false end
	if #term < 2 or not term:match("^%a+$") then return false end
	for _, entry in ipairs(index) do
		local pinyin, abbr = entry:match("^(%a+) (%a+)$")
		if pinyin and (term == abbr or (#term >= 3 and pinyin:sub(1,#term) == term)) then return true end
	end
	return false
end

function CN.description(en, name)
	if CN.mode == "en" then return en end
	local zh = dict.description[name:lower()]
	if not zh then return en end
	return CN.chinese() and zh or (en .. "\n" .. zh)
end

function CN.tags(en)
	if CN.mode == "en" then return en end
	local zh = en:gsub("[^,]+", function(tag)
		local key = tag:match("^%s*(.-)%s*$")
		return dict.tag[key:lower()] or key
	end):gsub(",", "、")
	return CN.ui(en, zh)
end

-- 精确匹配完整词缀模板。保留 PoB 已计算的正负号、小数和范围，不从资料页取数。
function CN.stat(original)
	if not original or CN.mode == "en" then return original end
	local color = original:match("^%^x%x%x%x%x%x%x") or original:match("^%^%d") or ""
	local line = original:sub(#color + 1)
	local values = {}
	local key = line:gsub("[+-]?%(%-?%d+%.?%d*%-%-?%d+%.?%d*%)", function(n)
		return "\1" .. n .. "\2"
	end)
	local fragments = {}
	local function number(n)
		values[#values+1] = n
		return "#"
	end
	local pos = 1
	for left, value, right in key:gmatch("()\1(.-)\2()") do
		fragments[#fragments+1] = key:sub(pos,left-1):gsub("[+-]?%d+%.?%d*",number)
		fragments[#fragments+1] = number(value)
		pos = right
	end
	fragments[#fragments+1] = key:sub(pos):gsub("[+-]?%d+%.?%d*",number)
	local template = table.concat(fragments):lower()
	local zh = dict.stat[template]
	-- 中文词缀常把“每 N 点属性”移到句首，按占位符编号填入实际数值。
	if not zh then
		local special = dict.unique[line:lower()] or dict.unique[template]
		if special then
			zh = special:gsub("{(%d+)}", function(index) return values[tonumber(index)] end)
		end
	end
	-- 实物会把交易筛选器中的 # 换成实际数值，复用同一条译文。
	zh = zh or dict.trade_mods[template]
	if not zh then return original end
	if CN.traditional() then
		-- 补充模板中的机制名称按国际服词表处理，避免只转换字形。
		zh = zh:gsub("深淵耗散", "深淵耗損"):gsub("死亡凋零", "凋零"):gsub("怒火", "盛怒")
			:gsub("冰霜抗性", "冰冷抗性"):gsub("冰霜傷害", "冰冷傷害"):gsub("冰霜曝露", "冰冷曝曬")
			:gsub("寒冰之捷", "冰霜之捷"):gsub("聚光之石", "巨光譜"):gsub("秘術增強", "祕能波動")
			:gsub("符文結界", "符文保護"):gsub("冰霜技能", "冰冷技能")
	end
	local i = 0
	zh = zh:gsub("#",function() i=i+1 return values[i] end)
	return color .. (CN.chinese() and zh or line .. "  " .. zh)
end

-- 宝石说明可能在句中硬换行，优先匹配完整模板，独立的多条效果仍按原行显示。
function CN.gemStat(line)
	if CN.mode == "en" then return line end
	if line:find("\n", 1, true) then
		local joined = line:gsub("%s*\n%s*", " ")
		local result = CN.stat(joined)
		if result ~= joined then return result end
	end
	return CN.stat(line)
end

dofile(root .. "/stats.lua")
CN.dict = dict
dofile(root .. "/items.lua")
dofile(root .. "/tree.lua")
dofile(root .. "/calcs.lua")
dofile(root .. "/breakdown.lua")
dofile(root .. "/modtable.lua")
dofile(root .. "/offline.lua")
dofile(root .. "/trade.lua")
dofile(root .. "/display.lua")
dofile(root .. "/buffs.lua")
dofile(root .. "/groups.lua")
dofile(root .. "/input.lua")
dofile(root .. "/itemsearch.lua")
dofile(root .. "/searchpanels.lua")
dofile(root .. "/mcp.lua")
