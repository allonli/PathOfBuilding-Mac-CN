-- 搜索词在每帧内会被几百行重复使用。只拆分一次，空格连接的关键词须全部命中。
local lastQuery, words
function CN.matchPanel(index, query)
	if query ~= lastQuery then
		lastQuery, words = query, {}
		query = query:lower():gsub("　", " "):gsub("：", ":"):gsub(":%s*$", "")
		for word in query:gmatch("%S+") do words[#words+1] = word end
	end
	for _, word in ipairs(words) do
		if not index:find(word, 1, true) then return false end
	end
	return #words > 0
end

local tags = {
	["主动"]="grants_active_skill", ["主動"]="grants_active_skill",
	["辅助"]="support", ["輔助"]="support", ["冰霜"]="cold",
	["力量"]="strength", ["敏捷"]="dexterity", ["智慧"]="intelligence",
}
local function indexTags()
	for key, name in pairs(CN.dict.tag) do tags[name] = key == "aoe" and "area" or key end
end
CN.withLanguage("zh", indexTags)
CN.withLanguage("tw", indexTags)
function CN.gemTag(tag)
	return tags[tag] or tag
end

local configLabels = {}
function CN.searchConfig(label, query)
	if not label then return false end
	if not configLabels[label] then
		local key = StripEscapes(label):lower():gsub("%s+", " "):match("^%s*(.-)%s*$")
		local names = CN.aliasText("ui", key)
		configLabels[label] = table.concat({key, names, CN.toTraditional(names)}, "\n"):gsub("：", ":"):lower()
	end
	return CN.matchPanel(configLabels[label], query)
end
