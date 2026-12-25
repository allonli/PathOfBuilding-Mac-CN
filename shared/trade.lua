-- 价格、物品名和评分分别排版，严禁把价格代码送进通用翻译或改写查询参数。
local currencies = {
	exalted="Exalted Orb", chaos="Chaos Orb", divine="Divine Orb", aug="Orb of Augmentation",
	transmute="Orb of Transmutation", regal="Regal Orb", vaal="Vaal Orb", annul="Orb of Annulment",
	alch="Orb of Alchemy", mirror="Mirror of Kalandra", chance="Orb of Chance",
	artificer="Artificer's Orb", ["perfect-exalted"]="Perfect Exalted Orb", ["greater-exalted"]="Greater Exalted Orb",
}
local leagues = { All="全部", Standard="标准", Hardcore="专家", Conqueror="征服者",
	Conquerors="征服者", ["The Conquerors"]="征服者" }
function CN.leagueName(name)
	if not name then return end
	if name == "Standard" and CN.traditional() then return "標準" end
	local base = leagues[name] or CN.dict.league[name:lower()]
	if base then return base end
	for _, kind in ipairs({"HC SSF", "SSF Hardcore", "SSF", "Hardcore", "HC"}) do
		local rest = name:match("^"..kind.." (.+)")
		local league = rest and (leagues[rest] or CN.dict.league[rest:lower()])
		if league then
			local prefix = kind == "SSF" and "独狼" or kind:find("SSF") and "独狼专家" or "专家"
			return prefix .. league
		end
	end
end
function CN.tradeLeague(name)
	return CN.ui(name, CN.leagueName(name))
end
function CN.tradeCurrency(code)
	return CN.dict.currency[(currencies[code] or code):lower()] or code
end

local statNames = {["Full DPS"]="总秒伤",["Effective Hit Pool"]="有效生命池", ["Combined DPS"]="综合秒伤",
	["DoT DPS"]="持续秒伤", ["Average Hit"]="平均击中伤害", ["Attack/Cast Speed"]="攻击或施法速度",
	["Impale + Hit DPS"]="穿刺与击中秒伤", ["Eff. Maximum Hit Taken"]="有效最大承伤",
	["Recoverable ES"]="可恢复能量护盾", ["Runic Ward"]="符文守护", ["Total Attributes"]="总属性",
	["Life leech"]="生命偷取", ["Mana leech"]="魔力偷取", ["Energy Shield leech"]="能量护盾偷取",
	["Energy Shield regen"]="能量护盾再生", ["Life regen"]="生命再生", ["Mana regen"]="魔力再生",
	["Melee avoid chance"]="近战避免率", ["Projectile avoid chance"]="投射物避免率", ["Spell avoid chance"]="法术避免率",
	["Rarity of Items found"]="物品稀有度", ["Move speed"]="移动速度", ["Spell Suppression Chance"]="法术压制率",
	["Spell Block Chance"]="法术格挡率", ["Light Radius"]="照亮范围", ["Evasion"]="闪避值",
	["Bleed Chance"]="流血几率", ["Shock Chance"]="感电几率", ["Freeze Chance"]="冻结几率", ["Ignite Chance"]="点燃几率",
}
for key, element in pairs({Phys="物理", Lightning="闪电", Fire="火焰", Cold="冰霜", Chaos="混沌"}) do
	statNames["Taken " .. key .. " dmg"] = element .. "承伤"
end
local function statName(name)
	local sub = name:match("^Minion (.+)")
	if sub then
		local label = statName(sub)
		if label then return "召唤物" .. label end
	end
	local entry = CN.statLabels[name]
	return statNames[name] or entry and entry[1] or CN.dict.ui[name:lower()] or CN.dict.node[name:lower()]
end

local prices = {["Price:"]="价格：", ["Total Price:"]="总价：", ["Whisper for"]="复制密语 ", ["Search for"]="搜索 "}
function CN.tradeLine(key)
	local trade = CN.dict.trade
	local name = key:lower()
	local text = trade[name] or CN.dict.currency[name]
	if text then return text end
	local heading, cost = key:match("^(.-) (%d[%d.,]* [%w%-]+.*)$")
	if prices[heading] then
		local value = cost:gsub("(%d[%d.,]*) ([%w%-]+)", function(n, code)
			return n .. " " .. CN.tradeCurrency(code)
		end)
		return prices[heading] .. value:gsub(", ", "，")
	end
	local label, delta, weight = key:match("^(.+): ([+-][%d.]+%%) %(weight: ([%d.]+)%)$")
	if label then return (statName(label) or label) .. "：" .. delta .. "^7（权重 " .. weight .. "）" end
	local overall = key:match("^Overall: ([+-][%d.]+%%)$")
	if overall then return "综合评分：" .. overall end
	local factor, stat = key:match("^([%d.]+) ?: (.+)$")
	if stat and statName(stat) then return factor .. "：" .. statName(stat) end
	local field, n = key:match("^(.+): (%d+%.%d%d)$")
	if field and statName(field) then return statName(field) .. "：" .. n end
	local sort = name:match("^sorted by (.+)$")
	if sort and trade[sort] then return "排序：" .. trade[sort] end
	local secs = key:match("^Rate limited%. Retrying after ([%d.]+) seconds")
	if secs then return "请求过于频繁，" .. secs .. " 秒后重试" end
	local left = key:match("^URL copied %- Login %((%d+)%)$")
	if left then return "已复制链接，等待登录（" .. left .. " 秒）" end
end

local function drawRow(self, row, y, width, h)
	local text, detail
	if not row then
		if not self:IsSearchActive() then return end
		text = CN.ui("Search: ", "搜索：") .. self:GetSearchTermPretty()
	elseif type(row) == "string" then
		text = CN.tradeLeague(row)
		if CN.rawWidth(h,"VAR",text) > width and CN.bilingual() then
			text = CN.script(CN.leagueName(row) or row)
		end
	else
		detail = row.detail
		local item = CN.items(row.itemName)
		local code = CN.ui(row.currency, CN.tradeCurrency(row.currency))
		text = row.colour .. item .. " " .. colorCodes.CURRENCY .. "(" .. row.amount .. " " .. code .. ")"
		if CN.mode == "en" then text = row.label end
	end
	local size = h
	while size > 9 and CN.rawWidth(size,"VAR",text) + CN.rawWidth(size,"VAR",detail or "") + 5 > width do
		size = size - 1
	end
	local right = width - CN.rawWidth(size,"VAR",detail or "")
	y = y + (h-size)/2
	if detail and CN.rawWidth(size,"VAR",text) + 5 > right then
		-- 长名称可在悬停详情看全，当前栏始终给标价、评分保留空间。
		local base = row.baseName or row.itemName
		local short = CN.mode == "en" and base or CN.script(CN.dict.item[base:lower()] or base)
		text = row.colour .. short .. " " .. colorCodes.CURRENCY
			.. "(" .. row.amount .. " " .. (CN.mode == "en" and row.currency or CN.tradeCurrency(row.currency)) .. ")"
	end
	CN.rawDraw(0, y, "LEFT", size, "VAR", text)
	if detail then CN.rawDraw(right, y, "LEFT", size, "VAR", detail) end
end
CN.drawTradeRow = drawRow

-- 交易模板里的 # 代表任意数值，但「过去 8 秒」之类的常量须保留。借用同一套词缀语序规则。
local modCache = { zh={}, tw={} }
local function translateMod(raw)
	local cache = modCache[CN.mode]
	if cache[raw] then return cache[raw] end
	local name = raw:gsub("%s+", " "):lower()
	local text = CN.dict.trade_mods[name] or CN.dict.item[name]
	if not text then
		local templated = raw:gsub("#", "917321")
		local translated = CN.modLine(templated)
		text = translated:gsub("917321", "#")
	end
	if CN.traditional() then
		text = text:gsub("提速尾流","流順之風"):gsub("破碎姿態","卸防姿態"):gsub("符文結界","符文保護")
			:gsub("維金灌注","維裏西姆灌注"):gsub("冰霜抗性","冰冷抗性"):gsub("冰霜傷害","冰冷傷害")
			:gsub("怒火","盛怒"):gsub("創口","切割"):gsub("執政官增益狀態","統治者增益效果")
	end
	cache[raw] = CN.script(text)
	return cache[raw]
end
function CN.tradeMod(raw)
	return CN.withLanguage(CN.traditional() and "tw" or "zh", translateMod, raw)
end

local kinds = {Implicit="固定", Corrupted="腐化", Pseudo="汇总"}
function CN.tradeModRow(en, entry, kind)
	local raw = entry.text
	local zh, tw = CN.withLanguage("zh",translateMod,raw), CN.withLanguage("tw",translateMod,raw)
	local title = CN.traditional() and tw or zh
	local suffix = kinds[kind]
	local tag = suffix and (" ^7（" .. suffix .. "）") or ""
	local colour = en:match("^%^x%x%x%x%x%x%x") or "^7"
	return { label=CN.ui(en, colour .. title .. tag), tradeId=entry.id, aliases=raw .. " " .. zh .. " " .. tw }
end
