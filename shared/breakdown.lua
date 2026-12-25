-- 计算明细沿用原式的运算符、数值精度、缩进和颜色，只替换说明文字。
local headers = {
	["Hits with both weapons"]="双手武器各击中一次",
	["Simultaneous hits from each weapon:"]="两把武器同时击中：",
	["Combined chance:"]="综合几率：", ["Enemy Accuracy"]="敌人命中值",
	["Enemy Hit"]="敌人击中", ["Enemy Shock Magnitude"]="敌人受到的感电强度",
	["Minimum Movement Speed while using this skill"]="使用此技能时的最低移动速度",
	["(This is the lowest movement speed you will reach while using this skill,"]="（这是使用此技能时能达到的最低移动速度，",
	["subject to acceleration and deceleration)"]="实际速度还受加速与减速过程影响。）",
	["Total life protected:"]="受保护的生命总量：",
	["Lowest Of Armour And Evasion On Helmet"]="头盔护甲与闪避值中的较小值",
	["Physical Damage Reduction"]="物理伤害减免",
	["Crit confirmation roll:"]="暴击确认判定：", ["Crit Chance is Lucky:"]="暴击率幸运：",
	["Critical Strike Bifurcates:"]="暴击分裂：", ["Inevitable Critical Hits:"]="必定暴击：",
	["Approximate hit chance at:"]="不同距离的预估命中率：",
	["Maximum hit is calculated in reverse -"]="单次最大承伤采用反向推算",
	["from health pools, via damage reductions, to the max hit:"]="从可用生命池出发，计入伤害减免，反推最大承伤：",
	["Such a hit would drain the following resources:"]="这次击中会消耗以下资源：",
	["Maximum hit damage breakdown:"]="单次最大承伤明细：",
	["Evasion to Armour conversion"]="闪避值转化为护甲", ["Evasion to Armour conversion:"]="闪避值转化为护甲：",
	["Evasion Gain As Deflection"]="按闪避值获得偏斜值", ["Armour Gain As Deflection"]="按护甲获得偏斜值",
	["Base damage:"]="基础伤害：", ["Hit damage:"]="击中伤害：",
	["Both weapons:"]="两把武器：", ["Alternating both weapons:"]="两把武器交替攻击：",
	["Overlapping Instances:"]="重叠的偷取效果：", ["Active Instances:"]="生效中的偷取效果：",
	["Non-Crit Base Leech:"]="非暴击基础偷取：", ["Crit Base Leech:"]="暴击基础偷取：",
	["Effective Base Leech:"]="实际基础偷取：", ["Final Leech Amount:"]="最终偷取量：",
	["Effective Base Leech (average hit; 100% instant):"]="实际基础偷取（平均击中，100% 瞬间偷取）：",
	["Over-Time Leech Rate:"]="持续偷取速率：", ["Over-Time Leech Amount:"]="持续偷取量：",
	["Combined Base Leech (alternating weapons):"]="合计基础偷取（交替攻击）：",
	["Combined Base Leech (alternating, non-overlapping):"]="合计基础偷取（交替攻击，效果不重叠）：",
	["Combined Base Leech (both weapons hit as one):"]="合计基础偷取（双手合为一次击中）：",
	["Combined Base Leech (both weapons hit separately):"]="合计基础偷取（双手分别击中）：",
	["Critical hits have no added effect due to damage cap"]="伤害已达上限，暴击不会额外增加偷取量",
	["Damage from Non-crits:"]="非暴击伤害：", ["Damage from Crits:"]="暴击伤害：",
	["Resulting ailment effect:"]="最终异常状态效果：",
	["DPS Range:"]="秒伤范围：", ["Average Roll:"]="平均取值：",
	["Non-Crit Dmg Derivation:"]="非暴击伤害计算：", ["Crit Dmg Derivation:"]="暴击伤害计算：",
	["Max Damage comes from Main Hand"]="最高伤害来自主手", ["Max Damage comes from Off Hand"]="最高伤害来自副手",
	["Contribution from Main Hand:"]="主手贡献：", ["Contribution from Off Hand:"]="副手贡献：",
	["min combined sources + (max combined sources - min combined sources) * average roll"] =
		"来源合计最小值 + (来源合计最大值 - 来源合计最小值) × 平均取值",
	["The percentage of your max stacks that are applied on average if you are attacking constantly"] =
		"连续攻击时，平均施加的异常状态层数占层数上限的比例",
	["This is the average roll of an ailment affecting the enemy if you are constantly attacking"] =
		"连续攻击时，敌人身上生效的异常状态的平均取值",
	["Uses a weighted average formula when stack potential is over 100%"]="可叠加层数超过上限的 100% 时，按加权平均值计算",
	["Recharge rate:"]="充能速率：", ["Effective Recharge rate:"]="实际充能速率：",
	["Energy Shield Regeneration:"]="能量护盾再生：", ["Ward Regeneration:"]="符文结界再生：",
	["rounded up to nearest server tick"]="向上取整至下一次服务器更新",
	["Total damage from the enemy:"]="敌人造成的总伤害：",
	["Total damage taken from the enemy after taken as:"]="转换承伤类型后承受的敌人总伤害：",
	["Total damage taken after mitigation:"]="减伤后承受的总伤害：",
	["This part of the hit drains the following resources:"]="这部分击中伤害会消耗以下资源：",
	["Taken:"]="承受伤害：", ["DoT Multiplier:"]="持续伤害倍率：",
	["Hit Dmg"]="击中伤害", ["Crit Dmg"]="暴击伤害", Mult="倍率", Crit="暴击", Final="最终值",
	Str="力量", Dex="敏捷", Int="智慧",
	Pool="生命池", Incoming="原始伤害", Multi="倍率", Taken="实际承伤", Global="全局",
}

local notes = {
	["more/less cost"]="消耗总增/总降",
	["per hit"]="每次击中",
	["skill hits once with each weapon"]="此技能用每把武器各击中一次",
	["hits twice per attack"]="每次攻击击中两次", ["skill use"]="技能使用次数",
	["dps multiplier for this skill"]="此技能的秒伤倍率", ["duration modifier"]="持续时间修正",
	["chance from crits"]="暴击贡献的几率", ["chance from non-crits"]="非暴击贡献的几率",
	["chance on crit"]="暴击时的几率", ["chance on non-crit"]="非暴击时的几率",
	["damage converted from other damage types"]="从其他伤害类型转化而来",
	["converted to other damage types"]="转化为其他伤害类型",
	["movement speed penalty from using skill"]="使用技能时的移动速度惩罚",
	["movement speed penalty"]="移动速度惩罚", ["movement speed while casting"]="施法时的移动速度",
	["increased/reduced penalty"]="惩罚提高或降低", ["more/less penalty"]="惩罚总增或总降",
	["average"]="平均值", ["main hand average"]="主手平均值", ["off hand average"]="副手平均值",
	["average hit"]="平均击中伤害", ["number of hits"]="击中次数", ["total burst damage"]="总爆发伤害",
	["degen"]="持续流失", ["overkill damage"]="溢出伤害",
	["base from main weapon"]="主手武器基础值", ["base from parent main weapon"]="来源角色的主手武器基础值",
	["increased/reduced"]="提高/降低", ["more/less"]="总增/总降", ["multiplier"]="倍率",
	["override"]="覆盖值", ["approximate"]="估算值", ["current config"]="当前配置",
	["critical weakness"]="暴击弱点", ["crit is overcapped by"]="暴击率超出上限",
	["increased critical hit chance"]="暴击率提高", ["pre-bifurcate crit chance"]="分裂前暴击率",
	["chance both crit rolls succeed"]="两次判定均暴击的几率", ["chance at least one crit roll succeeds"]="至少一次暴击的几率",
	["crit bifurcates effect"]="暴击分裂效果", ["additional extra damage"]="附加伤害加成",
	["increased/reduced extra crit damage taken by enemy"]="敌人承受的额外暴击伤害提高/降低",
	["extra crit damage"]="额外暴击伤害", ["enemy evasion"]="敌人闪避值",
	["enemy block chance"]="敌人格挡率", ["accuracy hit chance"]="基于命中值的命中率",
	["approximate hit chance"]="预估命中率", ["effective dps modifier"]="实际秒伤修正",
	["per second"]="每秒", ["attacks per second"]="每秒攻击次数", ["casts per second"]="每秒施法次数",
	["bolts per second"]="每秒弩箭数", ["hits per second"]="每秒击中次数", ["base damage per second"]="基础秒伤",
	["per level"]="每级", ["condition"]="条件", ["not no inherent mana regen"]="固有魔力再生生效",
	["not no inherent life regen"]="固有生命再生生效", ["remaining"]="剩余", ["used pool"]="消耗的生命池",
	["total average number of hits you can take"]="平均可承受的击中次数",
	["total incoming damage"]="总来袭伤害", ["total damage you can take"]="可承受的总伤害",
	["modifiers to damage taken"]="承受伤害修正", ["modifiers to enemy damage"]="敌人伤害修正",
	["maximum survivable enemy damage"]="可承受的敌人单次最大伤害",
	["number of mitigated hits"]="减伤后可承受的击中次数", ["chance to even be hit"]="被击中几率",
	["enemy attack/cast time"]="敌人攻击/施法时间", ["total time it would take to die"]="预计存活时间",
	["effective movement speed modifier"]="实际移动速度修正", ["action speed modifier"]="行动速度修正",
	["movement speed modifier"]="移动速度修正", ["increased/reduced damage taken"]="承受伤害提高/降低",
	["more/less damage taken"]="承受伤害总增/总降", ["resistance"]="抗性", ["penetration"]="穿透",
	["resistance ignored"]="无视抗性", ["base radius"]="基础半径", ["final radius modifier"]="最终半径修正",
	["square root of area of effect modifier"]="效果范围修正的平方根", ["aura effect modifier"]="光环效果修正",
	["rate modifier"]="频率修正", ["runic ward"]="符文结界", ["min"]="最小值", ["max"]="最大值", ["max - min"]="最大值 - 最小值",
	["to"]="至", ["damage from weapon"]="武器伤害", ["damage from skill"]="技能伤害",
	["damage gained from other damage types"]="从其他伤害类型额外获得的伤害",
	["added damage"]="附加伤害", ["added damage multiplier"]="附加伤害倍率",
	["base damage multiplier"]="基础伤害倍率", ["total damage"]="总伤害", ["portion of total damage"]="总伤害占比",
	["damage from non-crits"]="非暴击伤害", ["damage from crits"]="暴击伤害",
	["portion of damage from non-crits"]="非暴击伤害占比", ["portion of damage from crits"]="暴击伤害占比",
	["source damage from non-crits"]="非暴击来源伤害", ["source damage from crits"]="暴击来源伤害",
	["source damage"]="来源伤害", ["inflicting as though dealing more damage"]="按更高伤害施加异常状态",
	["portion of instances created by main hand"]="主手产生的效果占比", ["portion of instances created by off hand"]="副手产生的效果占比",
	["chance to apply"]="施加几率", ["max number of stacks"]="层数上限",
	["duration / attack time"]="持续时间 / 攻击时间", ["cast on death override"]="死亡时施放的指定值",
	["ailment stacks config override"]="配置中指定的异常状态层数", ["avg ailment stacks"]="平均异常状态层数",
	["ailment magnitude effect"]="异常状态强度系数", ["ailment effect modifier"]="异常状态效果修正",
	["effective dps modifier from enemy debuffs"]="敌人身上的减益对实际秒伤的修正",
	["ailment dps range"]="异常状态秒伤范围", ["uncapped raw ailment dps"]="未计上限的原始异常状态秒伤",
	["capped ailment dps"]="计入上限后的异常状态秒伤", ["uncapped ailment dps range"]="未计上限的异常状态秒伤范围",
	["capped ailment dps range"]="计入上限后的异常状态秒伤范围",
	["of ailment stacks use maximum damage"]="的异常状态层数采用较高伤害",
	["of ailment stacks use non-maximum damage"]="的异常状态层数采用较低伤害",
	["portion of instances created by non-crits"]="非暴击产生的效果占比", ["portion of instances created by crits"]="暴击产生的效果占比",
	["skill alternates weapons"]="技能交替使用两把武器", ["main hand"]="主手", ["off hand"]="副手",
	["seconds per attack"]="秒/次攻击", ["seconds per cast"]="秒/次施法", ["attack speed"]="攻击速度",
	["level from gem"]="宝石自身等级", ["level from items"]="装备提供的等级",
	["quality from gem"]="宝石自身品质", ["quality from supports"]="辅助宝石提供的品质",
	["quality from global modifiers"]="全局修正提供的品质", ["chance to avoid stun"]="避免晕眩几率",
	["faster start"]="提前开始", ["increased/reduced cooldown recovery"]="冷却恢复提高或降低",
	["skill cooldown"]="技能冷却时间", ["lower of cast rates"]="取较低的施法频率",
	["level from support"]="辅助宝石提供的等级", ["level from corruption"]="腐化提供的等级",
	["base mana cost"]="基础魔力消耗",
	["base life cost"]="基础生命消耗", ["base energy shield cost"]="基础能量护盾消耗",
	["cost multiplier"]="消耗倍率", ["mana cost conversion"]="魔力消耗转化", ["paid for with life"]="由生命支付",
	["base leech duration"]="基础偷取时长", ["leech duration"]="偷取时长", ["leech speed modifier"]="偷取速度修正",
	["active instances when no hit crits"]="均未暴击时生效的偷取次数", ["crit instances"]="暴击偷取次数",
	["expected roll"]="预期取值", ["x expected roll"]="× 预期取值", ["single use"]="单次使用",
	["non-crit portion"]="非暴击占比", ["strongest active instance applies"]="仅最强的偷取效果生效",
	["expected strongest simultaneous hit"]="同时击中时的预期最高值",
	["combined base leech"]="合计基础偷取", ["effective base leech"]="实际基础偷取",
	["leech amount modifier"]="偷取量修正", ["active instance over-time amount"]="生效中的持续偷取量",
	["over-time leech amount"]="持续偷取量", ["instant portion"]="瞬间偷取占比", ["non-instant portion"]="持续偷取占比",
	["of leech is instant"]="的偷取立即生效", ["leech uptime"]="偷取覆盖率", ["non-overlapping instances use average roll"]="不重叠时按平均值计算",
	["enemy poise"]="敌人韧性", ["enemy level"]="敌人等级", ["pinnacle"]="巅峰首领",
	["can be overridden in the configuration tab"]="可在配置页手动指定", ["overridden from the configuration tab"]="已在配置页手动指定",
	["minimum"]="最小值", ["maximum"]="最大值", ["avg"]="平均值",
	["crit min"]="暴击最小值", ["crit max"]="暴击最大值", ["crit avg"]="暴击平均值",
	["base from life"]="来自生命的基础值", ["increased threshold"]="阈值提高", ["stun multiplier"]="晕眩倍率",
	["base from item"]="来自装备的基础值", ["base from tree"]="来自天赋的基础值",
	["unreserved mana"]="未保留魔力",
	["portion taken from life"]="由生命承担的比例", ["portion taken from mana"]="由魔力承担的比例",
	["effective life"]="有效生命", ["mana through mom"]="由心灵升华分摊的魔力",
	["armour contributing to reduction"]="参与减伤的护甲值", ["percent of armour applies"]="的护甲值参与减伤",
	["effective enemy stun damage"]="敌人的实际晕眩伤害", ["stun threshold"]="晕眩阈值",
	["enemy physical damage reduction"]="敌人物理减伤", ["physical damage reduction"]="物理减伤",
	["enemy resistance"]="敌人抗性", ["enemy crit effect"]="敌人暴击效果", ["enemy pen"]="敌人穿透",
	["penetration cannot bring resistances below"]="穿透不能使抗性低于",
	["negative resistance unaffected by penetration"]="负抗性不受穿透影响",
	["enemy hit damage"]="敌人击中伤害", ["enemy hit damage after resistance"]="计入抗性后的敌人击中伤害",
	["from default"]="默认值", ["from config"]="来自配置", ["incoming damage"]="来袭伤害", ["damage mult"]="伤害倍率",
	["chance for evasion to fail"]="闪避失败几率", ["chance for block to fail"]="格挡失败几率",
	["chance for dodge to fail"]="躲避失败几率", ["chance for avoidance to fail"]="避免伤害失败几率",
	["block effect"]="格挡效果", ["deflect effect"]="偏斜效果", ["suppression effect"]="压制效果",
	["non-bypassed energy shield"]="未被绕过的能量护盾", ["total pool"]="总生命池",
	["dot damage taken modifier"]="承受持续伤害修正", ["total effective dot pool"]="持续伤害有效生命池",
	["per"]="每", ["m"]="米", ["s"]="秒", ["seconds"]="秒", ["x"]="×",
}
for _, name in ipairs({"Physical", "Fire", "Cold", "Lightning", "Chaos", "Elemental"}) do
	local zh = CN.calcs(name, "plain")
	notes["as " .. name:lower()] = "视为" .. zh
	headers["Final " .. name .. " Damage taken:"] = "最终承受的" .. zh .. "伤害："
	notes["base " .. name:lower() .. " damage taken"] = "基础" .. zh .. "承伤倍率"
	headers[name .. " Resist Max"] = zh .. "抗性上限"
	headers["Armour Applies To " .. name .. " Damage Taken"] = "护甲作用于承受的" .. zh .. "伤害"
	notes["base " .. name:lower() .. " damage reduction"] = "基础" .. zh .. "伤害减免"
	notes["total " .. name:lower() .. " damage reduction"] = zh .. "伤害减免合计"
end
-- 宝石爱好者按颜色计数，属性需求按力量、敏捷、智慧计数。
for colour, zh in pairs({Red="红色", Green="绿色", Blue="蓝色"}) do
	headers[colour .. " Support Gems"] = zh .. "辅助宝石"
end
for _, name in ipairs({"Base", "Total", "Life", "Mana", "Energy Shield", "Strength", "Dexterity",
	"Intelligence", "Crit Chance", "Chance to Hit", "Attack Rate", "Cast Rate", "Hit Rate", "Average Damage"}) do
	local stat = CN.statLabels[name]
	local zh = stat and stat[1] or CN.calcs(name, "plain")
	if zh ~= name then notes[name:lower()] = zh end
end

for name, zh in pairs({Freeze="冻结", HeavyStun="重度晕眩", Electrocute="触电", Pin="定身"}) do
	headers["Regular Hit " .. name .. " buildup"] = "普通击中的" .. zh .. "积累"
	headers["Crit " .. name .. " buildup"] = "暴击的" .. zh .. "积累"
	headers["Average " .. name .. " buildup"] = "平均" .. zh .. "积累"
end
for name, zh in pairs({Chill="冰缓", Shock="感电", Ignite="点燃", Bleed="流血", Poison="中毒"}) do
	headers["Total base DPS per " .. name .. ":"] = "每次" .. zh .. "的基础总秒伤："
	headers["Average DPS for all " .. name .. "s:"] = "所有" .. zh .. "的平均秒伤："
end
for name, zh in pairs({["an average"]="平均", ["an untyped"]="无类型", ["a melee"]="近战",
		["a projectile"]="投射物", ["a spell"]="法术", ["a spell projectile"]="法术投射物"}) do
	notes["of damage taken from " .. name .. " hit"] = zh .. "击中的承伤比例"
	notes["chance to be hit by " .. name .. " hit"] = "被" .. zh .. "击中的几率"
end
for mode, zh in pairs({["Average Damage"]="平均伤害", ["Crits Only"]="仅暴击"}) do
	for _, code in ipairs({"", "\1"}) do
		headers["Ailment mode: " .. mode .. " " .. code .. "(can be changed in the Configuration tab)"] =
			"异常状态计算方式：" .. zh .. " " .. code .. "（可在配置页更改）"
	end
end

-- 保持数字的原始字符串和顺序，处理中文需要调换词序的算式。
local function formula(key)
	if key:find("Reduction from Armour:", 1, true) then
		return (key:gsub("Reduction from Armour:", key:find("%%") and "护甲减伤比例：" or "护甲减伤后的伤害倍率："))
	end
	return (key:gsub("chance of >= (%d+) crit in ([%d.]+) instances", "暴击次数 >= %1 的几率，共 %2 次偷取")
		:gsub("^If hitting constantly, your average strongest ailment currently achieves (\1*[%d.]+%%\1*) of its max damage$", "持续命中时，最强异常状态的平均伤害达到其上限的 %1")
		:gsub("^([%d.]+%%) of Maximum ailment DPS$", "达到异常状态最高秒伤的 %1")
		:gsub("Raw Min ailment DPS is ", "原始异常状态最低秒伤")
		:gsub("Raw Max ailment DPS is ", "原始异常状态最高秒伤")
		:gsub("Raw ailment DPS is ", "原始异常状态秒伤")
		:gsub("overcapped (\1*)by", "超出%1上限")
		:gsub("ailment deals (%d+%%) per second", "异常状态每秒造成 %1 的伤害")
		:gsub("averaging <= (%d+) applications", "平均施加次数 <= %1")
		:gsub("Duration / max%(Cooldown, Cast Time%)", "持续时间 / 最大值(冷却时间, 施法时间)")
		:gsub("expected roll; <= (%d+) crit instance", "预期取值，暴击偷取次数 <= %1")
		:gsub("expected roll; <= (%d+) active instance", "预期取值，生效的偷取次数 <= %1")
		:gsub("level (%d+) enemy leech resistance", "%1 级敌人的偷取抗性")
		:gsub("Hit damage is capped at ([%d,]+) for leech", "计算偷取时，击中伤害上限为 %1")
		:gsub("Next 0%.1m breakpoint: (%d+)%% increased AoE / a (%d+)%% more AoE multiplier", "半径增加 0.1 米所需：效果范围提高 %1%% 或总增 %2%%")
		:gsub("Previous 0%.1m breakpoint: (%d+)%% reduced AoE / a (%d+)%% less AoE multiplier", "半径减少 0.1 米所需：效果范围降低 %1%% 或总降 %2%%"))
end

function CN.breakdown(text)
	if type(text) ~= "string" or not text:find("%a") or text:find("[\228-\233]") then return nil end
	local codes = {}
	-- 短色码和十六进制色码可能交错出现，按原顺序记录，保留短色码后紧跟的数值。
	local line = text:gsub("%^[xX%d]%x?%x?%x?%x?%x?%x?", function(part)
		local size = part:match("^%^%d") and 2 or 8
		if #part < size then return nil end
		codes[#codes+1] = part:sub(1, size)
		return "\1" .. part:sub(size + 1)
	end)
	local prefix, key, suffix = line:match("^([%s\1]*)(.-)([%s\1]*)$")
	local result = headers[key]
	local from, to = key:match("^Skill (%a+) Damage Convert To (%a+)$")
	if from then
		local types = {Physical="物理", Lightning="闪电", Cold="冰霜", Fire="火焰", Chaos="混沌"}
		if types[from] and types[to] then result = "技能" .. types[from] .. "伤害转化为" .. types[to] .. "伤害" end
	end
	-- 属性需求来源的宝石名、等级/品质和辅助数量由核心分别着色。
	local gem, level = key:match("^(.-)( \1*%d+/%d+)$")
	if gem and CN.dict.gem[gem:lower()] then
		result = CN.gemTier(CN.dict.gem[gem:lower()]) .. level
	end
	local count, color, attr = key:match("^(%d+ )(\1*)(%a+) Support Gems$")
	if count then
		local name = headers[attr .. " Support Gems"]
		if not name and notes[attr:lower()] then name = notes[attr:lower()] .. "辅助宝石" end
		if name then result = count .. "颗" .. color .. name end
	end
	if not result then
		if not key:find("%d") then return nil end
		-- 只接受整行公式均匹配的结果，避免未知说明中个别单词被误替换。
		result = formula(key):gsub("%a[%a /%-]*", function(run)
			local label, trailing = run:match("^(.-)([ %-/]*)$")
			local zh = notes[label:lower()]
			if zh then return zh .. trailing end
		end)
		if result:find("%a") or result == key then return nil end
	end
	local i = 0
	return ((prefix .. result .. suffix):gsub("\1", function() i = i + 1 return codes[i] end))
end
