-- 按列解释词缀表的内部标识符。数值、来源引用、节点定位与提示回调仍由原版维护。
local headers = {
	displayValue="数值", name="属性", flags="技能类型", tags="条件与效果", source="来源", sourceName="来源名称",
}
local sources = {
	Base="基础", Tree="天赋", Item="装备", Skill="技能", Gem="宝石", ["Support Gems"]="辅助宝石",
	["Many Sources"]="多个来源", Pantheon="万神殿", Spectre="灵体", Custom="自定义", Rune="符文",
	["Weapon Set"]="武器组", Config="配置", EnemyConfig="敌人配置", Boss="首领", Unique="传奇敌人",
	Blind="致盲", ["Max Level"]="等级上限", ["Map Boss"]="地图首领",
	["Eviscerate Strikes"]="剔骨连击", ["Eviscerate damage per strike"]="剔骨每次打击的伤害加成",
	Default="默认", ["Default Attack"]="默认攻击", Global="全局", ManaRegen="魔力再生",
}
-- 与 Global.lua 中的 ModFlag / KeywordFlag 对应，通用技能标签从当前简繁词表读取。
local terms = {
	["Have Maximum Rage"]="怒火达到上限",
	["Not Have Maximum Rage"]="怒火未达上限",
	Xesht="薛斯", Hit="击中", Dot="持续伤害", Cast="施法", Thorns="荆棘", Area="范围", Ailment="异常状态",
	MeleeHit="近战击中", Weapon="武器", Axe="斧", Bow="弓", Claw="爪", Dagger="匕首", Mace="锤",
	Staff="长杖", Wand="法杖", Unarmed="空手", Fishing="鱼竿", Crossbow="弩", Flail="连枷",
	Spear="长矛", Quarterstaff="节杖", Talisman="护符", WeaponMelee="近战武器", WeaponRanged="远程武器",
	Weapon1H="单手武器", Weapon2H="双手武器", SourceMask="范围与投射物", WeaponMask="全部武器类型",
	Movement="移动", Vaal="瓦尔", Arrow="箭矢", Mine="地雷", Brand="烙印", Poison="中毒",
	Bleed="流血", Ignite="点燃", MatchAll="全部满足", Debuff="减益", Level="等级",
	Str="力量", Dex="敏捷", Int="智慧", Life="生命", Mana="魔力", ["Mana Regen"]="魔力再生",
	["Life Regen"]="生命再生", ["Life Regen Rate"]="生命再生速率", ["Mana Regen Rate"]="魔力再生速率",
	["Gem Global Level"]="全局宝石等级", ["Global Weapon Attribute Requirements"]="武器属性需求",
	["Enemy Curse Limit"]="敌人诅咒上限", ["Curse Effect On Self"]="受到的诅咒效果",
	["Enemy Freeze Buildup"]="对敌人造成的冻结积蓄", ["Enemy Heavy Stun Buildup"]="对敌人的重度晕眩积蓄",
	["Physical Heavy Stun Buildup"]="物理重度晕眩积蓄", ["Poise Threshold"]="韧性阈值",
	["Flask Life Recovery"]="药剂生命回复", ["Life Regen Percent"]="生命再生百分比",
	["Life Degen Percent"]="每秒流失生命百分比", Rage="怒火",
	["Physical Damage Life Leech"]="物理伤害生命偷取", ["Spell Dodge Chance Max"]="法术躲避率上限",
	["Elemental Resist"]="元素抗性",
	["Ward Regen Percent"]="符文结界再生百分比", ["Can Gain Rage"]="可获得怒火", Cold="冰霜",
	["Using Two Handed Weapon"]="使用双手武器", ["Using One Handed Weapon"]="使用单手武器",
	["Using Melee Weapon"]="使用近战武器", ["Not Ignore Movement Penalties"]="移动速度惩罚生效",
	["Distance Ramp"]="随距离变化", Global="全局", Leeching="偷取中",
	["Dual Wielding"]="双持", ["Using Shield"]="持盾", ["Can Gain Buffs"]="可获得增益",
	["Can Gain Mana"]="可获得魔力", ["Can Gain Life"]="可获得生命", ["Can Sprint"]="可冲刺",
	["Not Cannot Sprint"]="可冲刺", ["Not No Inherent Mana Regen"]="固有魔力再生生效",
	["Not No Inherent Life Regen"]="固有生命再生生效", ["Low Life"]="低生命", ["Full Life"]="满生命",
	["Low Mana"]="低魔力",
	["Main Hand Attack"]="主手攻击", ["Off Hand Attack"]="副手攻击", ["Weapon Set"]="武器组",
	["Blood Stance"]="血姿态", ["Sand Stance"]="沙姿态", ["Pride Max Effect"]="骄傲效果最大",
	Combat="战斗中", Effective="实际秒伤模式", ["Enemy Condition"]="敌人条件", ["Parent Condition"]="主体条件",
	Condition="条件", Multiplier="计数", Skill="技能", ["Skill type"]="技能类型", ["Base flag"]="基础标记",
	["Gem tag"]="宝石标签", ["Monster Tag"]="怪物标签", True="是", False="否", Modifier="词缀", Override="覆盖值",
}
local traditional = {
	["Have Maximum Rage"]="盛怒達到上限",
	["Not Have Maximum Rage"]="盛怒未達上限",
	Quarterstaff="細杖",
	Xesht="烈許", Rage="盛怒", ["Enemy Heavy Stun Buildup"]="對敵人的沉重暈眩累積",
	["Physical Heavy Stun Buildup"]="物理沉重暈眩累積", ["Rage Effect"]="盛怒效果",
	["Ward Regen Percent"]="符文保護再生百分比", ["Can Gain Rage"]="可獲得盛怒", Cold="冰冷",
}
local function term(name)
	if CN.traditional() and traditional[name] then return traditional[name] end
	local key = name:lower()
	local value = terms[name] or CN.dict.tag[key] or CN.dict.gem[key] or CN.breakdown(name)
	if value then return value end
	local stat = CN.statLabels[name]
	if stat then return stat[1] end
	local label = CN.calcs(name, "plain")
	if label ~= name then return label end
	local affinity = name:match("^Affinity Item(.+)$")
	if affinity then return "带" .. term(affinity:sub(1,1):upper() .. affinity:sub(2)) .. "词缀的装备数" end
	local kind = name:match("^(%a+) Resist Max$")
	if kind then return term(kind .. " Resist") .. "上限" end
	local extra = name:match("^Damage Gain As (.+)$")
	if extra then return "额外" .. term(extra) .. "伤害" end
	local set = name:match("^Weapon Set (%d+)$")
	if set then return "武器组 " .. set end
	local damage = name:match("^(%a+)Dot$")
	if damage then return term(damage) .. "持续伤害" end
	local gem, limit = name:match("^(.-) Stacks(.*)$")
	if gem and (limit == "" or limit == " Limit") then
		return term(gem) .. "层数" .. (limit == "" and "" or "上限")
	end
	local neg = name:match("^Not (.+)$")
	if neg then return "非" .. term(neg) end
	local prefix, rest = name:match("^([^:]+):%s*(.+)$")
	if prefix then return term(prefix) .. "：" .. term(rest) end
	if name:find(" / ", 1, true) then
		return (name:gsub("[^/]+", function(s) return term(s:match("^%s*(.-)%s*$")) end))
	end
	return CN.dict.node[key] or CN.dict.ui[key] or name
end

local function note(text)
	local base, step, stat = text:match("^(.-)per ([%d%.]*)(.-)$")
	if base then
		stat = stat:gsub("^%s+", "")
		local flat, amount = base:match("^(.-) %+ (.-) $")
		local per = "每" .. (step ~= "" and " " .. step .. " " or "") .. (stat == "Level" and "级" or term(stat))
		if stat == "Rage" then per = "每" .. (step ~= "" and " " .. step .. " " or "") .. "点" .. term(stat) end
		if flat then return flat .. " + " .. per .. " " .. amount end
		return per .. (base ~= "" and "：" .. base:gsub("%s+$", "") or "")
	end
	local amount, of = text:match("^(.-%%) of (.+)$")
	if amount then return term(of) .. "的 " .. amount end
	local name, op, threshold = text:match("^If (.+) ([<>]=) (.+)$")
	if name then return term(name) .. " " .. op .. " " .. term(threshold) end
	local slot = text:match("^When in slot #(%d+)$")
	if slot then return "位于插槽 " .. slot end
	local limit = text:match("^Limited to (.+)$")
	if limit then return "上限：" .. term(limit) end
	return term(text)
end

local values = {base="基础", increased="提高", reduced="降低", more="总增", less="总降"}
function CN.modValue(text)
	if CN.mode == "en" or type(text) ~= "string" or not text:find("%a") then return text end
	local amount, op, stat = text:match("^([%+%-%.%d]+%%?) (%a+)%s*(.*)$")
	if values[op] then return CN.ui(text, term(stat) .. values[op] .. " " .. amount) end
	return CN.ui(text, term(text))
end

function CN.modTotal(source)
	return CN.ui("Total from "..source..":", (sources[source] or term(source)) .. "合计：")
end

function CN.formatModSection(section)
	if CN.mode == "en" then return end
	for _, col in ipairs(section.colList) do
		col.label = CN.ui(col.label, headers[col.key])
	end
	for _, row in ipairs(section.rowList) do
		row.displayValue = CN.modValue(row.displayValue)
		if row.name then row.name = CN.ui(row.name, term(row.name)) end
		if row.flags then row.flags = CN.ui(row.flags, (row.flags:gsub("[%w]+", term):gsub(", ", "、"))) end
		if row.tags then
			local notes = {}
			for desc in row.tags:gmatch("[^,]+") do notes[#notes+1] = note(desc:gsub("^%s+", "")) end
			row.tags = CN.ui(row.tags, table.concat(notes, "，"))
		end
		if row.sourceName then
			if row.source == "Tree" then row.sourceName = CN.tree(row.sourceName)
			elseif row.source == "Item" or row.source == "Rune" then row.sourceName = CN.items(row.sourceName)
			elseif row.source == "Skill" then row.sourceName = CN.formatBuffList(row.sourceName)
			elseif row.source == "Spectre" then row.sourceName = CN.name("monster", row.sourceName) end
		end
		row.source = CN.ui(row.source, sources[row.source] or term(row.source))
	end
end
