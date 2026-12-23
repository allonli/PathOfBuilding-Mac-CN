"""技能列表、主技能和计算页共用整组提示，按字段本地化后再拼接数值。"""


def patch_groups(src):
    path = src / "Classes/SkillsTab.lua"
    text = path.read_text()
    for old, new in [
        ('"^7Source: " .. colorCodes[source.rarity or "NORMAL"] .. (source.name or source.dn or "???")',
         '"^7" .. CN.ui("Source: ", "来源：") .. CN.groupSource(source)'),
        ('"^7Source: " .. colorCodes[sourceSingle.rarity or "NORMAL"] .. sourceSingle.name',
         '"^7" .. CN.ui("Source: ", "来源：") .. CN.groupSource(sourceSingle)'),
        ('"^7Active Skill #"..index..":"',
         '"^7" .. CN.ui("Active Skill #"..index..":", "主动技能 "..index.."：")'),
        ('''"^7Active Skill #" .. index .. "'s Main Minion Skill:"''',
         '''"^7" .. CN.ui("Active Skill #" .. index .. "'s Main Minion Skill:", "主动技能 "..index.." 的召唤物主技能：")'''),
        ('string.format("%s%s ^7%d%s/%d%s%s",', 'CN.groupGem('),
        ('skillEffect.srcInstance.nameSpec or skillEffect.grantedEffect.name,',
         'skillEffect.srcInstance and skillEffect.srcInstance.nameSpec or skillEffect.grantedEffect.name,'),
        ('colorCodes.NEGATIVE.." C"..', 'colorCodes.NEGATIVE.." "..CN.ui("C", "腐化")..'),
        ('string.format("%s%s ^7%d/%d",', 'CN.groupGem('),
        ('activeEffect.level,\n\t\t\t\tactiveEffect.quality', 'activeEffect.level, "",\n\t\t\t\tactiveEffect.quality, ""'),
        ('"^7Inactive Gems:"', '"^7" .. CN.ui("Inactive Gems:", "未生效的宝石：")'),
        ('string.format("%s%s ^7%d%s/%d%s %s",', 'CN.groupGem('),
        ('\n\t\t\t\treason\n\t\t\t))', '\n\t\t\t\t" " .. CN.ui(reason, CN.inactiveReasons[reason])\n\t\t\t))'),
    ]:
        if text.count(old) != 1:
            raise ValueError(f"技能组提示源码已变更 {old!r}")
        text = text.replace(old, new)
    path.write_text(text)
