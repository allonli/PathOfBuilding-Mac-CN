-- 通过明细的显示入口核对颜色、缩进、数值精度和运算符，未识别的说明不做局部替换。
do
	local cases = {
		["Base Physical Damage Reduction: 7%"] = "基础物理伤害减免: 7%",
		["Total Physical Damage Reduction: 57%"] = "物理伤害减免合计: 57%",
		["Armour contributing to reduction: 4,963"] = "参与减伤的护甲值: 4,963",
		["49% percent of Armour applies"] = "49% 的护甲值参与减伤",
		["Mana through MoM: 228"] = "由心灵升华分摊的魔力: 228",
		["x 0.92 (portion taken from life)"] = "× 0.92 (由生命承担的比例)",
		["/ 0.08 (portion taken from mana)"] = "/ 0.08 (由魔力承担的比例)",
		["from Config: 962"] = "来自配置: 962",
		["67,478.3 ^8(average hit)"] = "67,478.3 ^8(平均击中伤害)",
		["x 9.00 ^8(number of hits)"] = "× 9.00 ^8(击中次数)",
		["= 607,304.9 ^8(total burst damage)"] = "= 607,304.9 ^8(总爆发伤害)",
		["- 15.8 ^8(degen)"] = "- 15.8 ^8(持续流失)",
		["\t1,049 ^1Overkill damage"] = "\t1,049 ^1溢出伤害",
		["Hit damage is capped at 40,000 for leech"] = "计算偷取时，击中伤害上限为 40,000",
		["^7+ 2616 x 7.2% ^8(chance of >= 1 crit in 1.46 instances)"] =
			"^7+ 2616 × 7.2% ^8(暴击次数 >= 1 的几率，共 1.46 次偷取)",
		["887 + (2208 - 887) x 59.4% ^8(min + (max - min) x expected roll)"] =
			"887 + (2208 - 887) × 59.4% ^8(最小值 + (最大值 - 最小值) × 预期取值)",
		["  = 1.02 ^8(Penetration cannot bring resistances below 0)"] =
			"  = 1.02 ^8(穿透不能使抗性低于 0)",
		["x 0.0684 ^8(level 82 enemy leech resistance: 93.16%)"] =
			"× 0.0684 ^8(82 级敌人的偷取抗性: 93.16%)",
		["= 0.0 to 135.0"] = "= 0.0 至 135.0",
		["Avg: 0.4%"] = "平均值: 0.4%",
		["27 ^xFF0000Strength Support Gems"] = "27 颗^xFF0000力量辅助宝石",
		["Red Support Gems"] = "红色辅助宝石",
		["^2Green Support Gems"] = "^2绿色辅助宝石",
		["12 ^x8888FFBlue Support Gems"] = "12 颗^x8888FF蓝色辅助宝石",
		["+ 632 (base from Tree)"] = "+ 632 (来自天赋的基础值)",
		["Average DPS for all Ignites:"] = "所有点燃的平均秒伤：",
		["Max Damage comes from Off Hand"] = "最高伤害来自副手",
		["* (5.00 / 0.09) ^8(Duration / Attack Time)"] = "* (5.00 / 0.09) ^8(持续时间 / 攻击时间)",
		["* 0.40 ^8(chance to apply)"] = "* 0.40 ^8(施加几率)",
		["/ 1 ^8(max number of stacks)"] = "/ 1 ^8(层数上限)",
		["5 to 218 ^8(ailment DPS Range)"] = "5 至 218 ^8(异常状态秒伤范围)",
		["x 0.20 ^8(ailment deals 20% per second)"] = "× 0.20 ^8(异常状态每秒造成 20% 的伤害)",
		["x 0.500 ^8(effective DPS modifier from enemy debuffs)"] = "× 0.500 ^8(敌人身上的减益对实际秒伤的修正)",
		["94.31% of Maximum ailment DPS"] = "达到异常状态最高秒伤的 94.31%",
		["100.00% of ailment stacks use maximum damage"] = "100.00% 的异常状态层数采用较高伤害",
		["13.75% of ailment stacks use non-maximum damage"] = "13.75% 的异常状态层数采用较低伤害",
		["^xAADDFFIf hitting constantly, your average strongest ailment currently achieves ^797.89%^xAADDFF of its max damage"] =
			"^xAADDFF持续命中时，最强异常状态的平均伤害达到其上限的 ^797.89%^xAADDFF",
		["50% (averaging <= 3 applications)"] = "50% (平均施加次数 <= 3)",
		["^8(Raw Min ailment DPS is ^xFF0000overcapped ^8by^7 500 ^8:^7 10.0%^8)"] =
			"^8(原始异常状态最低秒伤^xFF0000超出^8上限^7 500 ^8:^7 10.0%^8)",
		["Evasion to Armour conversion"] = "闪避值转化为护甲",
		["Evasion Gain As Deflection"] = "按闪避值获得偏斜值",
		["Armour Gain As Deflection"] = "按护甲获得偏斜值",
		["= 5.00% ^8(average)"] = "= 5.00% ^8(平均值)",
		["^8Evasion to Armour conversion:"] = "^8闪避值转化为护甲：",
		["Reduction from Armour: 38%"] = "护甲减伤比例： 38%",
		["Reduction from Armour: 0.62"] = "护甲减伤后的伤害倍率： 0.62",
		["Ailment mode: Average Damage ^8(can be changed in the Configuration tab)"] =
			"异常状态计算方式：平均伤害 ^8（可在配置页更改）",
	}
	local before = CN.mode
	for _, mode in ipairs({"zh", "tw", "both", "both_tw", "en"}) do
		assert(CN.setMode(mode))
		for line, expected in pairs(cases) do
			local text = CN.display(CN.ui(line, CN.breakdown(line)))
			assert(text == CN.ui(line, expected), line .. " -> " .. text)
		end
	end
	assert(CN.breakdown("x 1.23 (unknown multiplier)") == nil)
	assert(CN.setMode(before))
	print("计算明细的公式、分段标题、精度及颜色通过。")
end
