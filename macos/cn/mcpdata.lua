-- 仅从当前构筑的业务字段生成快照。不能序列化整个 build（包含账号、控件、上下文和循环引用）。
local M = {}
local object = { __jsontype = "object" }
local function scalars(source)
	local out = setmetatable({}, object)
	for k, v in pairs(source or {}) do
		if type(k) == "string" then
			if type(v) == "number" then
				if v == math.huge then v = "Infinity" elseif v == -math.huge then v = "-Infinity" end
				out[k] = v
			elseif type(v) == "boolean" or type(v) == "string" then
				out[k] = v
			end
		end
	end
	return out
end

local function stats(source)
	local result = scalars(source)
	for _, k in ipairs({"MainHand", "OffHand", "Minion"}) do
		if type(source[k]) == "table" then result[k] = scalars(source[k]) end
	end
	if source.SkillDPS then
		result.SkillDPS = {}
		for i, entry in ipairs(source.SkillDPS) do result.SkillDPS[i] = scalars(entry) end
	end
	return result
end

-- 复用 PoB 的集合和变体存档格式。同类节点始终是数组，保留原始顺序。
local function encodeNode(node)
	local result = scalars(node.attrib)
	result.itemPbURL = nil
	result.note = nil
	for _, child in ipairs(node) do
		if type(child) == "string" then
			if node.elem == "Item" then child = child:gsub("\nUnique ID: [^\r\n]*","") end
			result.text = child
		elseif child.elem and child.elem ~= "SocketIdURL" then
			local key = child.elem
			result[key] = result[key] or {}
			table.insert(result[key], encodeNode(child))
		end
	end
	return result
end

local function readTab(b, name)
	local node = {elem=name, cnSnapshot=true}
	b.savers[name]:Save(node)
	return encodeNode(node)
end

local metrics = {
	"Life", "LifeUnreserved", "LifeRecoverable", "LifeRegen", "LifeLeechGainRate", "LifeCost", "LifePerSecondCost",
	"LifeDegen", "LifeRegenRecovery", "Mana", "ManaUnreserved", "ManaCost", "ManaRegen", "EnergyShield",
	"Spirit", "SpiritUnreserved", "Ward", "Armour", "Evasion", "EvadeChance", "DeflectChance", "DeflectEffect",
	"BlockChance", "SpellBlockChance", "PhysicalDamageReduction", "TotalEHP", "PhysicalMaximumHitTaken",
	"FireMaximumHitTaken", "ColdMaximumHitTaken", "LightningMaximumHitTaken", "ChaosMaximumHitTaken",
	"FireResist", "ColdResist", "LightningResist", "ChaosResist", "Str", "Dex", "Int", "ReqStr", "ReqDex", "ReqInt",
	"AverageBurstDamage", "AverageBurstHits", "FrenzyCharges", "Rage", "MovementSpeedMod",
	"AverageHit", "HitChance", "CritChance", "Speed", "TotalDPS", "CombinedDPS", "FullDPS", "BleedDPS", "TotalDotDPS",
}
function M.summary(output)
	local result = {}
	for _, key in ipairs(metrics) do result[key] = output[key] end
	return scalars(result)
end

function M.read(b, section)
	local group = b.skillsTab.socketGroupList[b.mainSocketGroup]
	local active = b.calcsTab.mainEnv.player.mainSkill
	local result = {
		name=b.buildName, level=b.characterLevel, class=b.spec.curClassName, ascendancy=b.spec.curAscendClassName,
		importedLeague=b.importTab.lastLeague,
		weaponSet=b.itemsTab.activeItemSet.weaponSet, mainSocketGroup=b.mainSocketGroup,
		calculationWeaponSet=b.calcsTab.mainEnv.weaponSet,
		effectiveGemLevel=active and active.activeEffect and active.activeEffect.level,
		mainSkill=active and active.activeEffect and active.activeEffect.grantedEffect.name or
			(group and group.gemList[1] and group.gemList[1].nameSpec),
		revision=b.outputRevision, summary=M.summary(b.calcsTab.mainOutput),
		warnings=b.controls.warnings.lines,
	}
	local function include(name) return section == "all" or section == name end
	if include("stats") then result.stats = stats(b.calcsTab.mainOutput) end
	for _, name in ipairs({"Skills", "Items", "Tree", "Config", "Calcs"}) do
		if include(name:lower()) then result[name:lower()] = readTab(b, name) end
	end
	if include("calcs") then
		result.calcs.output = stats(b.calcsTab.calcsOutput)
		result.calcs.weaponSet = b.calcsTab.calcsEnv.weaponSet
	end
	if include("config") then result.config.activeInputs = scalars(b.configTab.input) end
	if include("party") then
		result.party = setmetatable({}, object)
		for _, name in ipairs({"editPartyMemberStats","editAuras","editCurses","editWarcries","editLinks","enemyCond","enemyMods"}) do
			result.party[name] = b.partyTab.controls[name].buf
		end
	end
	if include("tree") then
		local allocated = {}
		for id, node in pairs(b.spec.allocNodes) do
			allocated[#allocated+1] = {id=id, name=node.dn or node.name, stats=node.sd or node.stats,
				type=node.type, weaponSet=node.allocMode or 0}
		end
		table.sort(allocated, function(a,b) return a.id < b.id end)
		result.tree.allocated = allocated
	end
	-- 自由文本只响应明确的 notes 请求，避免自动汇总带走私人备注。
	if section == "notes" then result.notes = b.notesTab.controls.edit.buf end
	return result
end
return M
