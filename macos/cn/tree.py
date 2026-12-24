"""天赋汉化只更改显示和搜索，不修改节点、选择值、导出或计算数据。"""


def patch_tree(src):
    def patch(file, pairs):
        path = src / "Classes" / (file + ".lua")
        text = path.read_text()
        for old, new in pairs:
            if text.count(old) != 1:
                raise ValueError(f"无法匹配天赋界面 {file} 源码 {old!r}")
            text = text.replace(old, new)
        path.write_text(text)

    # 节点悬停有“未支持词缀”、普通词缀、变体名称三条独立路径。
    patch("PassiveTreeView", [
        ('tooltip:AddLine(16, colorCodes.MAGIC .. popup.name)',
         'tooltip:AddLine(16, colorCodes.MAGIC .. CN.keywordTitle(popup.name))'),
        ('local nodeName = CN.name("node", node.dn)', 'local nodeName = CN.tree(CN.name("node", node.dn))'),
        ('CN.search("node", node.dn, needMatches[i])', 'CN.searchTreeName(node.dn, needMatches[i])'),
        ('colorCodes.MAGIC..CN.stat(line)', 'colorCodes.MAGIC..CN.stat(CN.tree(line))'),
        ('tooltip:AddLine(fontSizeBig, line, "FONTIN SC")', 'tooltip:AddLine(fontSizeBig, CN.tree(line), "FONTIN SC")'),
        ('"^xF8E6CA" .. line, "FONTIN"', '"^xF8E6CA" .. CN.tree(line), "FONTIN"'),
        ('colorCodes.UNIQUE..node.flavourText', 'colorCodes.UNIQUE..CN.tree(node.flavourText)'),
        ('"^7Note: "', '"^7" .. CN.ui("Note: ", "笔记：")'),
        ('-- Check display text first', r'''-- 汉字按字面搜索，原有英文和模式搜索仍走上游逻辑。
			for i = #needMatches, 1, -1 do
				if CN.searchTreeText(line, needMatches[i]) then table.remove(needMatches, i) end
			end
			-- Check display text first'''),
    ])
    patch("TreeTab", [
        ('local label = option.name\n\t\tif nameCounts[label] > 1 then',
         'local label = CN.tree(option.name)\n\t\tif nameCounts[option.name] > 1 then'),
        ('label = label .. ": " .. table.concat(option.stats, "; ")', '''local lines = {}
			for i, stat in ipairs(option.stats) do lines[i] = CN.tree(stat) end
			label = label .. ": " .. table.concat(lines, "; ")'''),
        ('"Choose " .. node.name, controls', 'CN.ui("Choose ", "选择") .. CN.tree(node.name), controls'),
        ('t_insert(effects, {label = t_concat(effect.stats, " / "), id = effect.effect})',
         '''local lines = {}
			for i, stat in ipairs(effect.stats) do lines[i] = CN.tree(stat) end
			t_insert(effects, {label = t_concat(lines, " / "), id = effect.effect})'''),
        ('controls.effect.height + 60, node.name, controls', 'controls.effect.height + 60, CN.tree(node.name), controls'),
        ('controls.hotkeyTooltip = new("LabelControl"):LabelControl(nil, { 0, 100, 0, 16 },',
         '''controls.hotkeyTooltip = new("LabelControl"):LabelControl(nil, { 0, 100, 0, 16 },
		CN.chinese() and ("^8分配天赋时，按住快捷键可快速选择属性：\\n"
		..colorCodes.INTELLIGENCE.."1 或 I 选择智慧，"..colorCodes.STRENGTH.."2 或 S 选择力量，"
		..colorCodes.DEXTERITY.."3 或 D 选择敏捷。\\n\\n"
		..colorCodes.RARE.."右键点击^8已分配的天赋可切换属性。\\n右键点击未分配的天赋可沿用上次选择的属性。") or'''),
    ])
    # 标题旁的涂油名称由 Tooltip 另外绘制，测量与绘制必须使用一致的文字。
    patch("Tooltip", [
        ('local recipeName = recipeInfo.name', 'local recipeName = CN.oil(recipeInfo.name)'),
        ('local rn = r.name', 'local rn = CN.oil(r.name)'),
    ])
    patch("PowerReportListControl", [
        ('column == 1 and report.type', 'column == 1 and CN.tree(report.type)'),
        ('column == 2 and report.name', 'column == 2 and CN.tree(report.name)'),
    ])
