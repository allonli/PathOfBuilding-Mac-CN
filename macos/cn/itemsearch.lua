-- 以原文为键，装备库与配置页共用词缀索引。只查本地词表，避免逐帧翻译或提交机翻任务。
local index = {}
local keywords = {
	affinity="亲和", legacy="遗泽", souls="灵魂", ignite="点燃", ignited="点燃",
	chill="冰缓", chilled="冰缓", shocked="感电", bleeding="流血", presence="周围",
	corpse="尸体", sprinting="冲刺", ["critical weakness"]="暴击弱点", ["smoke cloud"]="烟雾",
	alternating="交替", blood="鲜血", ["dodge roll"]="翻滚闪避",
}
local function translatedTerms(text)
	local line = CN.modLine(text)
	if line ~= text then return line end
	-- 传奇专属长句可能没有整句模板。只将词表中的连续术语作为搜索别名，不用来展示。
	local dict, words, terms = CN.dict, {}, {}
	text = text:lower()
	-- 有些传奇词条在原始数据里分成数值前后两段。
	for fragment in text:gmatch("[%a' ]+") do
		local phrase = fragment:match("^%s*(.-)%s*$")
		terms[#terms+1] = dict.unique[phrase]
	end
	for word in text:gmatch("%a+") do
		words[#words+1] = word
		for first = math.max(1, #words-2), #words do
			local phrase = table.concat(words, " ", first)
			local term = dict.node[phrase] or dict.tag[phrase] or dict.ui[phrase] or dict.gem[phrase]
				or dict.ui[phrase .. "s"] or keywords[phrase]
			if not term and phrase:sub(-1) == "s" then
				local singular = phrase:sub(1, -2)
				term = dict.tag[singular] or dict.node[singular] or dict.ui[singular]
			end
			if term then terms[#terms+1] = term end
		end
	end
	return CN.script(table.concat(terms, "\n"))
end

function CN.modSearchText(text)
	if not index[text] then
		local zh = CN.withLanguage("zh", translatedTerms, text)
		local tw = CN.withLanguage("tw", translatedTerms, text)
		index[text] = (text .. "\n" .. zh .. "\n" .. tw):lower()
	end
	return index[text]
end

-- 物品库只在原有英文匹配失败后尝试中文，仍沿用名称、词缀两种范围。
local modGroups = { "enchantModLines", "runeModLines", "implicitModLines", "explicitModLines" }
local function matchWord(item, word, mode)
	-- 括号内的或条件仍交给原版处理，例如「(火焰|冰霜)伤害」。
	local pattern = word:find("%b()") and word:gsub("[%-%.%+%[%]%$%^%%%?%*]", "%%%0")
	local function matches(text)
		local value = CN.modSearchText(text)
		if not pattern then return value:find(word, 1, true) end
		local err, found = PCall(string.matchOrPattern, value, pattern)
		return not err and found
	end
	if mode ~= 3 and (CN.search("item", item.title, word) or CN.search("item", item.baseName, word)
			or matches(item.name)) then
		return true
	end
	if mode ~= 2 then
		for _, group in ipairs(modGroups) do
			for _, line in pairs(item[group]) do
				if matches(line.line) then return true end
			end
		end
		for _, mod in ipairs(item.baseModList) do
			if matches((mod.name:gsub("(%l)(%u)", "%1 %2"))) then return true end
		end
	end
	return false
end

function CN.matchItem(item, query, mode)
	query = query:lower():gsub("　", " "):gsub("｜", "|"):gsub("（", "("):gsub("）", ")")
	if not query:find("[\128-\255]") then
		return mode ~= 3 and (CN.search("item", item.title, query) or CN.search("item", item.baseName, query))
	end
	for alternative in query:gmatch(query:find("%b()") and ".+" or "[^|]+") do
		local found = false
		for word in alternative:gmatch("%S+") do
			found = matchWord(item, word, mode)
			if not found then break end
		end
		if found then return true end
	end
	return false
end

-- 制作前后缀的标签将数值范围折叠为 #，直接索引对应的原始词缀。
function CN.itemSearchText(entry, affixes)
	local parts = {}
	local function add(text)
		if text then parts[#parts+1] = CN.modSearchText(text) end
	end
	local name = (entry.essence or entry.emotion or entry).name
	if name then
		parts[#parts+1] = CN.aliasText("item", name)
		add(name)
	end
	local lines = entry.mod or entry.lines
	if entry.base then
		add(entry.base.implicit)
		local consumable = entry.base.flask or entry.base.charm
		lines = consumable and consumable.buff
	elseif affixes and entry.modList then
		lines = affixes[entry.modId or entry.modList[1]]
	end
	if lines then
		add(lines.affix)
		for _, line in ipairs(lines) do add(line) end
	end
	return table.concat(parts, "\n")
end
