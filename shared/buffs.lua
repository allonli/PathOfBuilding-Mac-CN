-- 部分效果在核心中使用内部名或省略了辅助宝石的等阶。
local dict = CN.dict
local aliases = {
	["Alchemists Boon"] = "alchemist's boon", ["Breachlords Rift"] = "breachlord's rift",
	ArmourBreak = "armour break", BlackenedHeart = "blackened heart",
	EternalRage = "eternal rage", ImplodingImpacts = "imploding impacts",
	["Corrupted Cry"] = "corrupting cry",
}

local function effect(name)
	local key = aliases[name] or name:lower()
	local zh = dict.gem[key] or dict.ui[key] or dict.node[key] or dict.monster[key]
	if zh then return CN.gemTier(zh) end
	local first = dict.gem[key .. " i"]
	if first then return (first:gsub(" I$", "")) end
	local base = name:match("^Totem (.+)$")
	if base then return "图腾：" .. effect(base) end
	local kind, monster = name:match("^(%a+): (.+)$")
	local template = kind and dict.gem[kind:lower() .. ": {0}"]
	if template then return (template:gsub("{0}", effect(monster))) end
	return CN.display(name)
end

function CN.formatBuffList(text)
	if CN.mode == "en" or text == "" then return text end
	local out, start = {}, 1
	local source = text .. ", "
	while start < #source do
		local stop = source:find(", ", start, true)
		-- 如「Ruzhan, the Blazing Sword」，技能和灵体名称也可能自带逗号。
		local nextStop = source:find(", ", stop + 2, true)
		if nextStop then
			local pair = source:sub(start, nextStop-1):lower():gsub("^%a+: ", "")
			if dict.gem[pair] or dict.monster[pair] then stop = nextStop end
		end
		local entry = source:sub(start, stop-1)
		start = stop + 2
		local count, charge = entry:match("^(%d+) (.+)$")
		local name, stacks = entry:match("^(.+) %((%d+) stacks?%)$")
		if count then
			out[#out+1] = effect(charge) .. " × " .. count
		elseif stacks then
			out[#out+1] = effect(name) .. "（" .. stacks .. " 层）"
		else
			out[#out+1] = effect(entry)
		end
	end
	return CN.ui(text, table.concat(out, "、"))
end
