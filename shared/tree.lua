-- 1.0 天赋树的中英文名称、词缀、背景文字。词缀使用 PoB 当前数值，按中文语序回填。
local function loadTree(file)
	local tree = {node = {}, tree = {}, flavour = {}}
	for row in io.lines(CN.root .. "/" .. file) do
		local kind, key, value = row:match("^([^\t]+)\t([^\t]+)\t(.+)$")
		tree[kind][key] = value
		if file == "tree_tw.tsv" then CN.keepTraditional(value) end
	end
	return tree
end
local cn, tw = loadTree("tree.tsv"), loadTree("tree_tw.tsv")

local oils
function CN.oil(name)
	-- 天赋配方只存末尾的情感名，按普通涂油材料补回浓度，避开远古珠宝材料。
	if not oils and data and data.emotions then
		oils = {}
		for _, entry in pairs(data.emotions) do
			local key = entry.name:match("Liquid (%a+)$")
			if key and not entry.radiusJewel then oils[key] = entry.name:lower() end
		end
	end
	return CN.ui(name, oils and CN.dict.currency[oils[name]])
end

local tips = {
	["Type"]="类型", ["Points"]="点数", ["Anoint"]="涂油", ["Normal"]="普通", ["Notable"]="核心天赋", ["Keystone"]="基石天赋",
	["You can switch attributes quicker by holding hotkeys while allocating:"]="分配时按住以下快捷键可快速切换属性：",
	['"1" or "I" for Intelligence, ']='“1”或“I”选智慧，',
	["unallocated node to your last used attribute"]="可直接分配上一次选择的属性。",
	["Compared build:"]="对比构筑：",
	["Available node options are:"]="可选天赋效果：",
	["Tip: Right click this socket to go to the items page and choose the jewel for this socket."]="右键点击插槽，前往装备页选择珠宝。",
	["Tip: Hold Shift or Ctrl to hide this tooltip."]="按住 Shift 或 Ctrl 隐藏提示。",
	["Tip: Hold Ctrl to hide this tooltip."]="按住 Ctrl 隐藏提示。",
	["Tip: Hold Alt and hover an underlined keyword to see what it means."]=(CN.windows and "按住 Alt" or "按住 ⌥") .. "，将鼠标移到带下划线的关键词上查看说明。",
	["Tip: Press Ctrl+C to copy this node's text."]="按 Ctrl+C 复制该天赋的文字。",
	["Tip: Press Ctrl+D to disable the display of stat differences."]="按 Ctrl+D 隐藏属性差异。",
	["Tip: Press Ctrl+D to enable the display of stat differences."]="按 Ctrl+D 显示属性差异。",
	["Tip: To reach this node by a different path, hold Shift, then trace the path and click this node"]="按住 Shift，沿另一条路径移动鼠标，再点击该天赋。",
	["Tip: Right click to select a different effect"]="右键点击可更换效果。",
	["Shift + Right-Click to add a build note (PoE2 .build export)"]="按住 Shift 并右键点击添加构筑笔记（随 .build 文件导出）。",
	["Allocating this node will give you:"]="分配此天赋后的变化：",
	["Reallocating this node will give you:"]="重新分配此天赋后的变化：",
	["Unallocating this node will give you:"]="退还此天赋后的变化：",
	["Allocating this node and all nodes leading to it will give you:"]="分配此天赋及路径上所有天赋后的变化：",
	["Unallocating this node and all nodes depending on it will give you:"]="退还此天赋及所有依赖天赋后的变化：",
	["This node is granted by an item. Removing it will give you:"]="此天赋来自装备。移除后的变化：",
	["This node is granted by an item. Removing it will cause no changes"]="此天赋来自装备，移除后属性不变。",
	["This node can only be allocated to a weapon set, but you are not in weapon set allocation mode."]="此天赋只能分配给武器组。请先切换到武器组分配模式。",
	["No changes from allocating this node."]="分配此天赋后属性不变。",
	["No changes from unallocating this node."]="退还此天赋后属性不变。",
	["No changes from allocating this node or the nodes leading to it."]="分配此天赋或路径上的天赋后属性不变。",
	["No changes from unallocating this node or the nodes leading to it."]="退还此天赋或路径上的天赋后属性不变。",
	["Tip: Deallocate weapon set nodes in the connection path to allow allocation"]="先退还路径上属于武器组的天赋，即可分配。",
	["Switching to this tree will give you:"]="切换到这套天赋后的变化：",
	["Minion:"]="召唤物：", ["Player:"]="玩家：",
	["Uses Lua pattern matching for complex searches."]="支持使用 Lua 模式进行复杂搜索。",
	['Prefix your search with "oil:" to search by anoint recipe.']='搜索词前输入“oil:”即可按涂油配方搜索。',
	["To search for multiple terms: (increased.fire.damage|increased.area.of.effect|etc)"]="多词搜索示例：(increased.fire.damage|increased.area.of.effect|etc)",
	["Limit of Node distance to search (lower = faster)"]="最大搜索距离，点数越少搜索越快。",
	["When enabled, an estimate of the offensive and defensive strength of"]="开启后，以颜色展示每个未分配天赋",
	["each unallocated passive is calculated and displayed visually."]="预计带来的攻击和防御收益。",
	["Building Tree..."]="正在生成天赋树…", ["Click to focus node on tree"]="点击定位到天赋树中的节点",
	["Show Unallocated"]="显示未分配天赋", ["Show Unallocated & Clusters"]="显示未分配天赋和星团天赋",
	["Show Allocated"]="显示已分配天赋", ["Node Name"]="天赋名称", ["Per Point"]="每点收益",
	["Offence/Defence"]="攻击与防御", ["Impale + Hit DPS"]="穿刺与击中秒伤", ["Attack/Cast Speed"]="攻击与施法速度",
	["Life regen"]="生命再生", ["Life leech"]="生命偷取", ["Energy Shield regen"]="能量护盾再生",
	["Energy Shield leech"]="能量护盾偷取", ["Mana regen"]="魔力再生", ["Mana leech"]="魔力偷取",
	["Total Attributes"]="总属性", ["Melee avoid chance"]="近战避免几率", ["Spell avoid chance"]="法术避免几率",
	["Projectile avoid chance"]="投射物避免几率", ["Eff. Maximum Hit Taken"]="有效最大承伤", ["Move speed"]="移动速度",
	["Rarity of Items found"]="物品稀有度", ["Spell Suppression Chance"]="法术压制几率",
}
local colours = {red="红色", blue="蓝色", green="绿色", purple="紫色", orange="橙色", yellow="黄色", cyan="青色"}
local globals = {keystones="基石天赋", ["jewel sockets"]="珠宝插槽"}
for en, zh in pairs(globals) do
	tips["Cannot allocate "..en.." - connected to weapon set nodes"] = "与武器组天赋相连，无法分配"..zh
	tips["Tip: Switch to main tree (Alt+scroll) to allocate "..en] = "按住 Alt 并滚动切换到主天赋树，再分配"..zh
	tips["Tip: Switch to main tree (Alt+scroll) to deallocate "..en] = "按住 Alt 并滚动切换到主天赋树，再退还"..zh
end
for en, zh in pairs({Phys="物理", Fire="火焰", Cold="冰霜", Lightning="闪电", Chaos="混沌"}) do
	tips["Taken "..en.." dmg"] = zh.."承伤"
end

local function lookup(text)
	local tree = CN.traditional() and tw or cn
	local key = text:lower():gsub("<i>{(.-)}", "%1"):gsub("%s+", " ")
	local label = CN.statLabels and CN.statLabels[text]
	local direct = tips[text] or (label and label[1]) or tree.node[key] or tree.flavour[key] or tree.tree[key]
	if direct then return direct end
	if key:find("%d") then
		local values = {}
		key = key:gsub("%d+%.?%d*", function(value)
			values[#values + 1] = value
			return "#"
		end)
		local pattern = tree.tree[key]
		if pattern then
			return (pattern:gsub("{(%d+)}", function(id) return values[tonumber(id)] end))
		end
	end
end

-- 原始键和 ID 仍由上游持有。只在命中测试时补充当前语言的显示名。
function CN.keywordNames(keywords)
	if CN.mode == "en" then return keywords end
	local names = {}
	for word, id in pairs(keywords) do
		local popup = data.keywordPopups[id]
		names[word] = id
		for _, key in ipairs({word, popup and popup.name or nil}) do
			local name = CN.dict.keyword[key:lower()] or lookup(key)
			if name and name ~= "" then names[name] = id end
		end
	end
	return names
end

function CN.keywordTitle(name)
	return CN.ui(name, CN.dict.keyword[name:lower()])
end

local function detail(text)
	if text:match("^[%+%-]%d") then
		local number, unit, label = text:match("^([%+%-][%d.,' %%]+)([sm]?) (.+)$")
		if number then
			local name, suffix = label:match("^(.-)( %([%+%-].*)$")
			if not name then name, suffix = label:match("^(.-)( %^8%[.*)$") end
			local stat = lookup(name or label)
			if stat then
				local units = {s = "秒", m = "米"}
				local tail = (suffix or ""):gsub(" per point%]", " 每点]"):gsub("(%d)([sm])", function(n, u) return n .. units[u] end)
				return number .. (units[unit] or "") .. " " .. stat .. tail
			end
		end
	end
	local name = text:match("^Requires allocation of node: (.+)$")
	if name then return "需要先分配天赋：" .. (lookup(name) or name) end
	local key, value = text:match("^([^:]+): (.+)$")
	if key then
		local prefix = ({Class="职业", Ascendancy="升华职业", ["Points used"]="已用点数", ["Jewel sockets"]="珠宝插槽",
			["Distance to start"]="距起点", ["Game Version"]="游戏版本"})[key]
		if prefix then
			local class = CN.dict and CN.dict.class and CN.dict.class[value:lower()]
			return prefix .. "：" .. (class or lookup(value) or value)
		end
	end
	local color, attr = text:match("^Can support (%^x%x%x%x%x%x%x)(%a+) %^7threshold jewels$")
	if attr then return "可使用" .. color .. (lookup(attr) or attr) .. "^7门槛珠宝" end
	local n, rest = text:match("^(%d+) (.+)$")
	if n then
		if rest == "points to node" then return "分配此天赋需要 " .. n .. " 点" end
		if rest == "points to node ^8(Can be allocated without pathing to it)" then return "距此天赋 " .. n .. " 点 ^8（可跳过路径直接分配）" end
		if rest == "nodes in trace path" then return "所选路径共 " .. n .. " 个天赋" end
		if rest == "points gained from unallocating these nodes" then return "退还这些天赋可收回 " .. n .. " 点" end
		if rest:match("^Passive nodes? to be refunded%.$") then return "退还 " .. n .. " 个天赋。" end
		if rest:match("^Ascendancy nodes? to be refunded%.$") then return "退还 " .. n .. " 个升华天赋。" end
	end
	local gold, action = text:match("^(.+) Gold %^7required to (.+)$")
	if gold then
		local why = ({["unallocate this node"]="退还此天赋", ["unallocate these nodes"]="退还这些天赋", ["switch to this tree."]="切换天赋树"})[action]
		if why then return gold .. " 金币 ^7用于" .. why end
	end
	local kind, group = text:match("^Cannot allocate (.-) while weapon set (%d+) is selected$")
	if globals[kind] then return "选中武器组 " .. group .. " 时无法分配" .. globals[kind] end
	kind, group = text:match("^Cannot deallocate global (.-) from weapon set (%d+)$")
	if globals[kind] then return "无法从武器组 " .. group .. " 退还全局" .. globals[kind] end
	local groupID = text:match("^Allocating Weapon set (%d+) Mode$")
	if groupID then return "正在为武器组 " .. groupID .. " 分配天赋" end
	local off, def = text:match("^Offensive power shows as (%a+), defensive power as (%a+)%.$")
	if off then return "攻击收益为" .. (colours[off] or off) .. "，防御收益为" .. (colours[def] or def) .. "。" end
	local stat = text:match("^Minion (.+)$")
	if stat and lookup(stat) then return "召唤物" .. lookup(stat) end
end

function CN.tree(text)
	if CN.mode == "en" or type(text) ~= "string" or not text:find("%a") then return text end
	if text:find("\n", 1, true) then
		return (text:gsub("[^\n]+", CN.tree))
	end
	if text:find("[\228-\233]") then return text end
	local leading, line, trailing = text:match("^(%s*)(.-)(%s*)$")
	while true do
		local colour = line:match("^%^[xX]%x%x%x%x%x%x%s*") or line:match("^%^%d%s*")
		if not colour then break end
		leading, line = leading .. colour, line:sub(#colour + 1)
	end
	local base = line:match("^(.-) %^8%(Not supported in PoB yet%)$")
	local zh = lookup(base or line) or detail(base or line)
	if base then
		zh = (zh or base) .. " ^8（PoB 暂不支持）"
	end
	if not zh then return text end
	return leading .. CN.ui(line, zh) .. trailing
end

-- 节点反复使用同一条描述，只在首次中文检索时生成两服对应词条。
local searchText = {}
function CN.searchTreeText(line, term)
	if not term:find("[\128-\255]") then return false end
	if not searchText[line] then
		searchText[line] = CN.withLanguage("zh", CN.tree, line) .. "\n" .. CN.withLanguage("tw", CN.tree, line)
	end
	return searchText[line]:find(term, 1, true) ~= nil
end

function CN.searchTreeName(name, term)
	-- 较早版本的节点含重复空格或尾随空格，依照悬停提示补查天赋专用词表。
	return CN.search("node", name, term) or CN.searchTreeText(name, term)
end
