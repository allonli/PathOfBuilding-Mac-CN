CN.inactiveReasons = {
	["(Unsupported)"] = "（暂不支持）",
	["(Disabled)"] = "（已禁用）",
	["(Superseded)"] = "（已被其他宝石替代）",
	["(Cannot apply to any of the active skills)"] = "（无法辅助此组中的任何主动技能）",
}

function CN.groupSource(source)
	local name = source.name or source.dn or "???"
	local label = source.rarity and CN.items(name) or CN.name("node", name)
	return colorCodes[source.rarity or "NORMAL"] .. label
end

-- 从实际效果取等级、品质和加成。名称单独查词表，避免把“宝石名 1/0”当成整句翻译。
function CN.groupGem(color, name, level, levelBonus, quality, qualityBonus, suffix)
	if CN.mode == "en" then
		return string.format("%s%s ^7%d%s/%d%s%s", color, name, level, levelBonus, quality, qualityBonus, suffix or "")
	end
	local title = CN.name("gem", name)
	if title == name then title = CN.formatBuffList(name) end
	return string.format("%s%s ^7%s %d%s，%s %d%s%%%s", color, title, CN.ui("Lvl", "等级"), level, levelBonus,
		CN.ui("Quality", "品质"), quality, qualityBonus, suffix or "")
end
