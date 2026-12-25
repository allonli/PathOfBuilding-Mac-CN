-- 只翻译最终显示的文本。控件的实际值、检索键、计算结果和导出格式都使用原文。
local dict = CN.dict
local function plain(text)
	return (text:gsub("%^[xX]%x%x%x%x%x%x",""):gsub("%^%d",""):gsub("%s+"," "):match("^%s*(.-)%s*$"))
end
local function prefix(s)
	return s:match("^(%s*%^[xX]%x%x%x%x%x%x%s*)") or s:match("^(%s*%^%d%s*)")
		or s:match("^(%s*)")
end

function CN.buildName(text)
	if not CN.chinese() or not text then return text end
	if text == "Unnamed build" or text == "Unnamed Build" then return CN.script("未命名构筑") end
	if text == "Imported build" then return CN.script("导入的构筑") end
	return text
end
local nativeTitle = SetWindowTitle
function SetWindowTitle(text)
	if CN.chinese() then
		local title = CN.traditional() and "流亡黯道２構築助手" or "流放之路２构筑助手"
		text = text:gsub("PoB2 Bilingual$", title)
		text = text:gsub("^Unnamed [Bb]uild",CN.buildName("Unnamed build")):gsub("^Imported [Bb]uild",CN.buildName("Imported build"))
		text = text:gsub("%(([^()]*)%) %- " .. title .. "$", function(name)
			return "（" .. CN.name("class",name) .. "） - " .. title
		end)
	end
	return nativeTitle(text)
end

local function static(key)
	local name = key:lower()
	return dict.ui[name] or dict.class[name] or (dict.gem[name] and CN.gemTier(dict.gem[name])) or dict.item[name] or dict.monster[name]
		or dict.tag[name] or dict.node[name] or (CN.statLabels[key] and CN.statLabels[key][1])
end

-- 词缀浏览器会检索整个列表，只查本地模板，避免一键提交数千条机翻。
function CN.modLine(text)
	if CN.mode == "en" then return text end
	local result = CN.tree(text)
	if result == text then result = CN.stat(text) end
	if result == text then result = CN.items(text) end
	if result == text then result = CN.ui(text, static(text)) end
	return CN.script(result)
end

local function dynamic(key)
	local source = key:match("^Already active from: (.+)$")
	if source then return "已生效，来源：" .. CN.items(source) end
	local number, element = key:match("^This applies ([%+%-]?[%d.]+%%) (%a+) Resistance to the enemy%.$")
	local elements = {Cold="冰霜", Fire="火焰", Lightning="闪电", Physical="物理", Chaos="混沌"}
	if number and elements[element] then return "使敌人的" .. elements[element] .. "抗性 " .. number .. "。" end
	local pin = key:match("^Pin lasts ([%d.]+) seconds on enemies by default%.$")
	if pin then return "敌人被定身的基础持续时间为 " .. pin .. " 秒。" end
	local parry = key:match("^Parried enemies cannot Evade Attacks and take ([%d.]+%%) more Attack Damage%.$")
	if parry then return "被招架的敌人无法闪避攻击，受到的攻击伤害总增 " .. parry .. "。" end
	if key == "Pinned enemies cannot move, be moved or Evade. They are Light Stunned when they become Pinned." then
		return "定身的敌人无法移动、被移位或闪避，并在被定身时受到轻度晕眩。"
	end
	local short, unit = key:match("^([%d.,]+)([kMB])$")
	if short then return short .. ({k="千",M="百万",B="十亿"})[unit] end
	local slot, index = key:match("^(%a+) Rune (%d+):$")
	if slot then
		local name = ({Body="胸甲", Boots="鞋子", Gloves="手套", Helmet="头盔", Weapon="武器"})[slot]
		if name then return name .. "符文 " .. index .. "：" end
	end
	local unused = key:match("^(.-) %(Unused%)$")
	if unused then return CN.items(unused) .. "（未使用）" end
	local warnings = key:match("^(%d+) Warnings?$")
	if warnings then return warnings .. " 条警告" end
	local points, set = key:match("^You have (%d+) Weapon set (%d+) passives available$")
	if points then return "武器组 " .. set .. " 还有 " .. points .. " 点可用天赋点" end
	points, set = key:match("^You have allocated (%d+) too many weapon set (%d+) passives$")
	if points then return "武器组 " .. set .. " 超出 " .. points .. " 点天赋点" end
	local level, class = key:match("^Level (%d+) (.+)$")
	if level and dict.class[class:lower()] then return level .. " 级 " .. dict.class[class:lower()] end
	local enemy, info = key:match("^Enemy level: (%d+) %((.-) the Configuration tab%)?$")
	if enemy then return "敌人等级：" .. enemy .. (info == "overridden from" and "（已在配置页指定）" or "（可在配置页指定）") end
	local label, amount = key:match("^([^:]+): ([%d.,' ]+%%?)$")
	if label then
		local zh = ({["Average enemy accuracy"]="敌人平均命中值", ["Effective Evasion"]="有效闪避值",
			["Approximate evade chance"]="预估闪避率", ["Approximate melee evade chance"]="预估近战闪避率",
			["Approximate projectile evade chance"]="预估投射物闪避率", ["Approximate spell evade chance"]="预估法术闪避率",
			["Approximate spell projectile evade chance"]="预估法术投射物闪避率", ["Approximate deflect chance"]="预估偏斜几率"})[label]
		if zh then return zh .. "：" .. amount end
	end
	local n = key:match("^Version: (.+)$")
	if n then return "版本 " .. n end
	local path = key:match("^The default location is: (.+)$")
	if path then return "默认位置为 " .. path end
	local name, index, colon = key:match("^(%a+) (%d+)(:?)$")
	if name and static(name) then return static(name) .. " " .. index .. colon end
	local a,b = key:match("^For reference, a level 70 monster has ([%d.,]+) base life, and a level 80 monster has ([%d.,]+)%.$")
	if a then return "作为参考，70 级怪物的基础生命为 " .. a .. "，80 级为 " .. b .. "。" end
	n = key:match("^You will automatically be considered to be on Low Life if you have at least ([%d.]+)%% Life reserved")
	if n then return "保留至少 " .. n .. "% 生命时，自动视为低生命状态。" end
	n = key:match("^You can be considered to be on Full Life if you have at least ([%d.]+)%% Life left")
	if n then return "剩余生命不低于 " .. n .. "% 时可视为满生命。" end
	if key:match("^[%d%.,%% +%-]*x%s*[%d.,]+$") then return (key:gsub("x","×")) end
	if key:match("^[%d%.,%% +%-]+/s$") then return (key:gsub("/s$","/秒")) end
	local amount, unit = key:match("^([%d.,]+)%% (.+)$")
	local suffix = {["of monster Damage of each type"]="怪物各类型伤害",["of monster Damage total"]="怪物总伤害",
		["of monster Armour"]="怪物护甲",["of monster Evasion"]="怪物闪避",penetration="穿透"}
	if amount and suffix[unit] then return suffix[unit] .. "的 " .. amount .. "%" end
	if key:match("^%d+%.?%d*ms$") then return (key:gsub("ms$"," 毫秒")) end
end

local function symbols(text)
	-- 保留可操作的快捷键和输入格式。
	if not CN.windows then
		text = text:gsub("Ctrl%s*%+%s*", "⌃"):gsub("Ctrl","⌃"):gsub("Shift","⇧"):gsub("Alt","⌥")
	end
	return (text:gsub("Esc%s","退出键 "):gsub("PoB","构筑助手"):gsub("PoE2","流放之路２")
		:gsub("Full DPS","总秒伤"):gsub("DPS","秒伤"):gsub("%.build 文件","构筑文件"):gsub("%.build 檔案","構築檔案")
		:gsub("Maxroll","攻略站"):gsub("API","接口"):gsub("URL","链接")
		:gsub("XML","构筑文档"):gsub("HTTP","网页代理"))
end

local function line(text, tooltip, measuring)
	local key = plain(text)
	if not key:find("%a") then return text end
	if key:find("MCP",1,true) and (key == "MCP" or key:find("[\228-\233]")) then return text end
	if key:find("://",1,true) or key:match("^0x%x+$") or key:match("^/[%w_]+/") then return text end
	local trade = CN.tradeLine(key)
	if trade then return CN.ui(text, prefix(text) .. trade) end
	if CN.bilingual() then
		if not tooltip then return text end
		local result = CN.items(text)
		if result == text then result = CN.tree(text) end
		if result == text then result = CN.stat(text) end
		if result == text then result = CN.ui(text, CN.breakdown(text)) end
		if result == text and dict.ui[key:lower()] then result = CN.ui(text,dict.ui[key:lower()]) end
		return result
	end
	local p = prefix(text)
	local zh = dict.ui[key:lower()] or dynamic(key)
	if zh then return p .. symbols(zh) end
	if not CN.windows and key:find("/BuildPlanner/",1,true) then
		return (text:gsub("%.%.%./Path of Exile 2/BuildPlanner/Unnamed Build %[(.-)%]%.build","游戏构筑目录／未命名构筑 [%1]"))
	end
	local result = CN.items(text)
	if result == text then result = CN.tree(text) end
	if result == text then result = CN.stat(text) end
	if result == text then result = CN.calcs(text) end
	if result ~= text and not plain(result):find("%a%a") then return result end
	local formula = CN.breakdown(text)
	if formula then return formula end
	if result == text and not key:find("[\228-\233]") then
		-- 旧版宝石的换行片段会带额外空格，明细还会在数值和单位间插入颜色码。
		if key ~= text and key:find("%d") then
			local stat = CN.stat(key)
			if stat ~= key then return p .. stat end
		end
		local value = static(key) or static((key:gsub(":$","")))
		if value then return p .. value .. (key:sub(-1)==":" and "：" or "") end
	end
	if result:find("[\228-\233]") then
		result = symbols(result)
		-- 只折叠上一次语言产生的双语标签，保留名称中原有的英文前缀。
		local lead, en, zh = result:match("^([%s%^%d]*)([%a /%-]+)  (.+)$")
		if en and (not CN.windows or static(en) == zh) then result = lead .. zh end
		result = result:gsub("([%a][%a' ]*%a)",function(word)
			local zh = static(plain(word))
			return zh or word
		end)
		local words = plain(result)
		if CN.windows then
			words = words:gsub("%f[%a]Ctrl%f[%A]", ""):gsub("%f[%a]Shift%f[%A]", ""):gsub("%f[%a]Alt%f[%A]", "")
		end
		if not words:find("%a%a") then return result end
	end
	local s = plain(result)
	if s:match("^%a$") then return result end
	local function translate(src)
		local exact = static(src) or dict.unique[src:lower()]
		if exact then return exact end
		if measuring then return src end
		local out = CN.offline(src)
		if CN.windows then return out or src end
		if out == nil then return "正在翻译…" end
		if out == false then return "【译文未通过校验，请切换双语查看原文】" end
		return out
	end
	if s:find("[\228-\233]") then
		return p .. s:gsub("[%a][%a' %-]+%a",translate)
	end
	local translated = translate(s)
	if CN.windows and translated == s then return text end
	return p .. translated
end

-- 按键说明只处理一次，不改变粘贴板内容或真实绑定。
local function shortcuts(text)
	if CN.windows then return text end
	if text:find("⌘",1,true) then return text end
	if text:find("⌃",1,true) then
		text = text:gsub("⌃([A-Za-z0-9]?)","⌘%1 / ⌃%1")
	elseif text:find("Ctrl",1,true) or text:find("Control +",1,true) then
		text = text:gsub("Ctrl%s*%+%s*([A-Za-z0-9])%f[%A]","⌘%1 / Ctrl+%1")
			:gsub("Control %+", "⌘ / Ctrl +")
	end
	return (text:gsub("%f[%a]Alt%f[%A]","⌥"))
end

local cache, used, revision = {}, 0, -1
function CN.display(text, measuring)
	if type(text) ~= "string" then return text end
	if CN.windows and (text:find("%.%.%.[/\\]") or text:find("%a:[/\\]") or text:find("://",1,true)) then return text end
	if not CN.chinese() or not text:find("%a") then return shortcuts(CN.script(text)) end
	if revision ~= CN.revision or used > 8192 then cache, used, revision = {}, 0, CN.revision end
	local hit = cache[text]
	if hit then return hit end
	local translated = text:gsub("[^\n]+", function(s) return line(s,false,measuring) end)
	translated = shortcuts(CN.script(translated))
	if measuring then return translated end
	cache[text] = translated
	used = used + 1
	return translated
end

function CN.tooltip(text)
	if CN.mode == "en" then return shortcuts(text) end
	local body = text:match("^(.-) %^8%(Not supported in PoB yet%)$")
	if body then
		return CN.tooltip(body) .. " ^8" .. CN.ui("(Not supported in PoB yet)", "（构筑助手暂不支持）")
	end
	if CN.bilingual() then return shortcuts(CN.script(line(text,true))) end
	return CN.display(text)
end

CN.rawDraw, CN.rawWidth = DrawString, DrawStringWidth
function DrawString(x,y,align,h,font,text)
	return CN.rawDraw(x,y,align,h,font,CN.display(text))
end
function DrawStringWidth(h,font,text)
	return CN.rawWidth(h,font,CN.display(text,true))
end
