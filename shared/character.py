"""角色导入下拉框按字段排版，角色名和自定义赛季名按原文绘制。"""

from pathlib import Path


def patch_character(src):
    def edit(name, changes):
        path = src / "Classes" / (name + ".lua")
        text = path.read_text()
        for old, new, *count in changes:
            if text.count(old) != (count[0] if count else 1):
                raise ValueError(f"角色导入源码锚点已变化 {name} {old!r}")
            text = text.replace(old, new)
        path.write_text(text)

    rows = Path(__file__).with_suffix(".lua").read_text()
    # 仅在响应通过检查后记忆角色，否则一次失败的重试也会改变导出的 XML。
    remember = '''		self.lastCharacterHash = common.sha1(charData.name)
		if not self.lastLeague then
			self.lastLeague = charSelectLeague:GetSelValueByKey("league")
		end
'''
    edit("ImportTab", [
        ('function ImportTabClass:ImportTab(build)', rows + '\nfunction ImportTabClass:ImportTab(build)'),
        ('{ 0, 4, 60, 20 }, realmList)', '''{ 0, 4, 188, 20 }, realmList)
	self.controls.accountRealm.cnDrawRow = drawImportRow
	self.controls.accountRealm.cnSearchText = importAliases'''),
        # 原核心没有 GETSESSIONID 对应的控件。授权失效时可重新登录，资料未公开时保留重试入口。
        ('self.charImportMode = "GETSESSIONID"\n\t\t\treturn\n\t\telseif errMsg == "Response code: 403"',
         'self.charImportMode = "AUTHENTICATION"\n\t\t\treturn\n\t\telseif errMsg == "Response code: 403"'),
        ('self.charImportMode = "GETSESSIONID"', 'self.charImportMode = "GETACCOUNTNAME"'),
        ('local charList, _pos, errDecode = dkjson.decode(body)\n\t\tif errDecode then',
         'local charList, _pos, errDecode = dkjson.decode(body or "")\n\t\tif errDecode or not validCharacterList(charList) then'),
        ('function ImportTabClass:DownloadCharacter(callback)', 'function ImportTabClass:DownloadCharacter(callback, part)'),
        ('local fullCharData, _pos, errParsing = dkjson.decode(body)', 'local fullCharData, _pos, errParsing = dkjson.decode(body or "")'),
        ('if errParsing then', 'if errParsing or not validCharacter(fullCharData, part) then'),
        (remember, ''),
        ('\t\tfullCharData = fullCharData.character', remember + '\t\tfullCharData = fullCharData.character'),
        ('self:ImportPassiveTreeAndJewels(charData)\n\tend)', 'self:ImportPassiveTreeAndJewels(charData)\n\tend, "tree")'),
        ('self:ImportItemsAndSkills(charData)\n\tend)', 'self:ImportItemsAndSkills(charData)\n\tend, "items")'),
        ('self.charImportStatus = colorCodes.WARNING..s_format("Items and skills imported, but %d unrecognised gem%s skipped.", #unrecognisedGems, #unrecognisedGems == 1 and " was" or "s were")',
         '''local count = #unrecognisedGems
		self.charImportStatus = function()
			return colorCodes.WARNING..CN.ui(s_format("Items and skills imported, but %d unrecognised gem%s skipped.",
				count, count == 1 and " was" or "s were"), "已导入装备和技能，跳过 "..count.." 颗无法识别的宝石")
		end'''),
        ('function() return colorCodes.NEGATIVE.."Requests are being sent too fast, try again in " .. tostring(m_max(0, body - os.time())) .. " seconds." end',
         'rateLimitStatus(body)', 2),
        ('function() return "Logging in... (" .. m_max(0, (clickTime + 60) - os.time()) .. ") - URL copied to clipboard" end',
         '''function()
			local seconds = m_max(0, (clickTime + 60) - os.time())
			return CN.ui("Logging in... (" .. seconds .. ") - URL copied to clipboard",
				"等待授权（" .. seconds .. " 秒），链接已复制到剪贴板")
		end'''),
        ('colorCodes.NEGATIVE .. "Authentication failed: " .. errCode',
         'importError("Authentication failed: %s", "授权失败，请重试", errCode)'),
        (r'colorCodes.NEGATIVE.."Error retrieving character list, try again ("..errMsg:gsub("\n"," ")..")"',
         'importError("Error retrieving character list, try again (%s)", "读取角色列表失败，请重试", errMsg)'),
        (r'colorCodes.NEGATIVE.."Error importing character data, try again ("..errMsg:gsub("\n"," ")..")"',
         'importError("Error importing character data, try again (%s)", "导入角色数据失败，请重试", errMsg)'),
        ('{ 4, 0, 150, 18 }, nil, function(index, value)', '{ 4, 0, 340, 18 }, nil, function(index, value)'),
        ('{ 0, 24, 400, 18 })', '''{ 0, 24, 620, 18 })
	self.controls.charSelectLeague.cnDrawRow = drawImportRow
	self.controls.charSelect.cnDrawRow = drawImportRow
	self.controls.charSelectLeague.cnSearchText = importAliases
	self.controls.charSelect.cnSearchText = importAliases'''),
        # 下载完整角色后列表中的 char 会被替换，此时 class 可能又变为内部编号。
        ('searchFilter = charName.." "..charClass,', '''searchFilter = charName.." "..charClass,
				cnClass = charClass, cnColor = classColor, cnLevel = charLvl,
				cnLeague = not league and charLeague,'''),
    ])
    edit("DropDownControl", [
        ('local strippedLabel = StripEscapes(label)', '''local DrawStringWidth = self.cnDrawRow and CN.rawWidth or DrawStringWidth
		local strippedLabel = StripEscapes(label)'''),
        ('DrawString(0, 0, "LEFT", lineHeight, "VAR", selLabel or "")', '''if self.cnDrawRow then
		self:cnDrawRow(not self:IsSearchActive() and self.list[self.selIndex], 0, width - 22, lineHeight)
		selDetail = nil
	else
		DrawString(0, 0, "LEFT", lineHeight, "VAR", selLabel or "")
	end'''),
        ('DrawString(0, y, "LEFT", lineHeight, "VAR", label)', '''if self.cnDrawRow then
					self:cnDrawRow(listVal, y, listWidth - 2, lineHeight)
					detail = nil
				else
					DrawString(0, y, "LEFT", lineHeight, "VAR", label)
				end'''),
    ])
