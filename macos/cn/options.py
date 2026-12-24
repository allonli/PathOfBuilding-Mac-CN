"""为 PoB 2 的原生设置页加语言选择，保留原有保存和取消流程。"""


_LABELS = {
    "Connection Protocol:": "连接协议",
    "Proxy server:": "代理服务器",
    "UI scaling override:": "界面缩放",
    "Build save path:": "构筑保存位置",
    "Node Power colours:": "天赋收益配色",
    "Hex colour for positive values:": "正值颜色（十六进制）",
    "Hex colour for negative values:": "负值颜色（十六进制）",
    "Hex colour for highlight nodes:": "节点高亮颜色（十六进制）",
    "Auto-check for updates:": "自动检查双语版更新",
    "Show search circles at viewport edge": "在视野边缘标记搜索结果",
    "Styled Tooltips with Flavour Text:": "显示带背景故事的样式提示",
    "Show Animations:": "显示动画",
    "Show all item affixes sliders:": "显示全部物品词缀滑块",
    "Disable control scroll interaction:": "禁止用滚轮调整控件数值",
    "Show thousands separators:": "显示千位分隔符",
    "Thousands separator:": "千位分隔符",
    "Decimal separator:": "小数点",
    "Show build name in window title:": "标题栏显示构筑名称",
    "Default gem quality:": "默认宝石品质",
    "Default item quality:": "默认物品品质",
    "Default character level:": "默认角色等级",
    "Default item affix quality:": "默认词缀数值比例",
    "Show build warnings:": "显示构筑警告",
    "Show tooltips only for affected slots:": "只比较当前装备栏位",
    "Copy augments onto display item:": "比较装备时沿用镶嵌物与涂油",
    "Show tooltip for unsupported mods :": "标记不支持的词缀",
    "Invert slider scroll direction:": "反转滑块滚动方向",
    "Disable Dev AutoSave:": "开发模式禁用自动保存",
}


# 双语栏只有 240 像素，给较长的选项使用短标题。单语模式保留完整说明。
_SHORT = {
    "Node Power colours:": "Node colours  天赋收益配色",
    "Hex colour for positive values:": "Positive hex  正值颜色",
    "Hex colour for negative values:": "Negative hex  负值颜色",
    "Hex colour for highlight nodes:": "Highlight hex  高亮颜色",
    "Auto-check for updates:": "Auto-check  自动检查更新",
    "Show search circles at viewport edge": "Search markers  边缘搜索标记",
    "Styled Tooltips with Flavour Text:": "Flavour text  背景故事",
    "Show all item affixes sliders:": "Affix sliders  全部词缀滑块",
    "Disable control scroll interaction:": "Disable scroll  禁用滚轮调整",
    "Show thousands separators:": "Group digits  显示千位分隔符",
    "Show build name in window title:": "Title bar  标题显示构筑名称",
    "Default character level:": "Default level  默认角色等级",
    "Default item affix quality:": "Affix roll  默认词缀数值比例",
    "Show tooltips only for affected slots:": "Compare slot  只比较当前栏位",
    "Copy augments onto display item:": "Copy augments  沿用镶嵌涂油",
    "Show tooltip for unsupported mods :": "Unsupported  标记未支持词缀",
    "Invert slider scroll direction:": "Invert scroll  反转滑块滚动",
}


_LANGUAGE_ROW = '''	controls.language = new("DropDownControl"):DropDownControl({ "TOPLEFT", controls.sectionAnchor, "TOPLEFT" }, { currentX + defaultLabelPlacementX, currentY, 200, 20 }, {
		{ label = CN.mode == "en" and "中文 / Chinese" or "中文", mode = "zh" },
		{ label = CN.mode == "en" and "英文 / English" or "英文", mode = "en" },
		{ label = CN.mode == "en" and "中英双语 / Bilingual" or "中英双语", mode = "both" },
		{ label = CN.mode == "en" and "中文(繁) / Traditional" or "中文(繁)", mode = "tw" },
		{ label = CN.mode == "en" and "中(繁)英雙語 / Bilingual" or "中(繁)英双语", mode = "both_tw" },
	}, function(_, value)
		-- 调整界面缩放会重建弹窗，暂存选择，直到点击保存。
		savedState.pendingLanguage = value.mode
	end)
	controls.language:SelByValue(savedState.pendingLanguage or CN.mode or "both", "mode")
	controls.languageLabel = new("LabelControl"):LabelControl({ "RIGHT", controls.language, "LEFT" }, { defaultLabelSpacingPx, 0, 0, 16 }, "^7" .. CN.ui("Language", "语言"))
	nextRow()
	if savedState.pendingMcp == nil then savedState.pendingMcp = self.mcpEnabled or false end
	controls.mcp = new("CheckBoxControl"):CheckBoxControl({ "TOPLEFT", controls.sectionAnchor, "TOPLEFT" },
		{ currentX + defaultLabelPlacementX, currentY, 20 }, CN.ui("MCP read-only", "MCP 只读接口"),
		function(checked) savedState.pendingMcp = checked end,
		CN.ui("After saving, local clients can read the open build and search trade using your PoB login. No purchases.",
			"保存后，本机客户端可读取当前构筑，并用现有授权查询交易网站。不会购买物品。"), savedState.pendingMcp)
	controls.mcpCopy = new("ButtonControl"):ButtonControl({ "LEFT", controls.mcp, "RIGHT" }, { 8, 0, 233, 20 },
		CN.ui("Copy config", "复制 MCP 配置"), function()
			Copy(CN.mcpConfig())
			controls.mcpCopy.label = CN.ui("Copied", "配置已复制")
		end)
	nextRow()
'''


def _replace(text: str, before: str, after: str) -> str:
    if text.count(before) != 1:
        raise ValueError(f"PoB 2 设置页结构变化，请检查标记 {before!r}")
    return text.replace(before, after)


def patch_options(source: str) -> str:
    start = source.index("function main:OpenOptionsPopup(savedState)")
    end = source.index("function main:SetManifestBranch(", start)
    header, body = source[:start], source[start:end]
    for en, zh in (("Options", "设置"), ("About", "关于")):
        header = _replace(header, f'68, 20 }}, "{en}", function()',
                          f'68, 20 }}, function() return CN.ui("{en}", "{zh}", 62) end, function()')

    header = _replace(header, "if node.attrib.showAnimations then",
                      'self.mcpEnabled = node.attrib.mcpEnabled == "true"\n\t\t\t\tif node.attrib.showAnimations then')
    header = _replace(header, "showTitlebarName = tostring(self.showTitlebarName),",
                      "mcpEnabled = tostring(self.mcpEnabled == true),\n\t\tshowTitlebarName = tostring(self.showTitlebarName),")
    # 用双语稳定版检查替代上游每周测试版，沿用原有设置的保存和取消流程。
    header = _replace(header, '''if node.attrib.betaTest then
					self.betaTest = node.attrib.betaTest == "true"
				end''', 'self.cnAutoUpdate = node.attrib.cnAutoUpdate ~= "false"')
    header = _replace(header, 'betaTest = tostring(self.betaTest),', 'cnAutoUpdate = tostring(self.cnAutoUpdate ~= false),')
    body = _replace(body, '''if not launch.devMode then
			main:SetManifestBranch(self.betaTest and "beta" or "master")
		end''', '')
    body = _replace(body, '"^7Opt-in to weekly beta test builds:"', '"^7Auto-check for updates:"')
    body = _replace(body, 'controls.betaTest.state = self.betaTest', 'controls.betaTest.state = self.betaTest ~= false')
    body = body.replace("betaTest", "cnAutoUpdate")
    # 每增加一个控件行，单列和双列触发滚动条的高度也要增加 26 像素。
    body = _replace(body, "local oneColumnHeightReq = 850", "local oneColumnHeightReq = launch.devMode and 956 or 930")
    body = _replace(body, "and self.screenW >= columnWidth * 2", "and self.screenH >= 576 and self.screenW >= columnWidth * 2")
    body = _replace(body, '"TOPLEFT", controls.sectionAnchor, "TOPLEFT" }, { currentX + columnWidth / 2 - 60',
                    '"TOP", controls.sectionAnchor, "TOPLEFT" }, { currentX + columnWidth / 2')
    body = _replace(body, 'drawSectionHeader("app", "Application options")',
                    'drawSectionHeader("app", CN.ui("Application options", "应用设置"))\n\n' + _LANGUAGE_ROW)
    body = _replace(body, 'drawSectionHeader("build", "Build-related options")',
                    'drawSectionHeader("build", CN.ui("Build-related options", "构筑设置"))')
    for en, zh in _LABELS.items():
        label = f'CN.ui("{en}", "{zh}", 240)'
        if en in _SHORT:
            label = f'(CN.bilingual() and "{_SHORT[en]}" or {label})'
        body = _replace(body, f'"^7{en}"', f'"^7" .. {label}')
    for en, zh, width in (("Auto", "自动", 76), ("Use system default", "系统默认", 126),
                          ("Red & Blue", "红蓝", 76), ("Red & Green", "红绿", 76), ("Green & Blue", "绿蓝", 76)):
        body = _replace(body, f'label = "{en}"', f'label = CN.ui("{en}", "{zh}", {width})')

    body = _replace(body, 'popupHeight, "Options", controls', 'popupHeight, CN.ui("Options", "设置"), controls')
    body = _replace(body, '{ -45, -10, 80, 20 }, "Save", function()',
                    '''{ -66, -10, 120, 20 }, CN.ui("Save", "保存", 112), function()
		local mode = controls.language:GetSelValueByKey("mode")
		if mode ~= CN.mode and CN.setMode(mode) == false then
			return
		end
		if not CN.enableMcp(controls.mcp.state == true) then
			main:OpenMessagePopup("MCP", CN.ui("Could not start MCP. Close other instances and try again.",
				"只读接口启动失败，请关闭其他双语版窗口后重试。"))
			return
		end
		self.mcpEnabled = controls.mcp.state == true''')
    body = _replace(body, '{ 45, -10, 80, 20 }, "Cancel"', '{ 66, -10, 120, 20 }, CN.ui("Cancel", "取消", 112)')
    return header + body + source[end:]
