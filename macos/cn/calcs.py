"""Keep upstream calculation keys intact, translating only visible controls."""
from pathlib import Path


def patch_calcs(src: Path):
    def edit(name, changes):
        path = src / "Classes" / (name + ".lua")
        text = path.read_text()
        for old, new in changes:
            if text.count(old) != 1:
                raise ValueError(f"Calcs anchor changed in {name}: {old!r}")
            text = text.replace(old, new)
        path.write_text(text)

    # 明细中完整的算式只替换文字。测量和绘制走相同路径，数字不交给机器翻译。
    edit("CalcBreakdownControl", [
        ('local band = AND64', '''local draw = DrawString
local function detail(text)
	if CN.mode == "en" or type(text) ~= "string" then return text end
	return CN.ui(text, CN.breakdown(text))
end
local function DrawStringWidth(size, font, text)
	-- 明细会缓存列宽，待翻译的单元格也要按当前实际显示的文字测量。
	return CN.rawWidth(size, font, CN.display(detail(text)))
end
local function DrawString(x, y, align, size, font, text)
	return draw(x, y, align, size, font, detail(text))
end

local band = AND64'''),
    ])
    edit("CalcsTab", [
        ('t_insert(self.controls, self.controls.search)',
         'self.controls.search.cnSearch = true\n\tt_insert(self.controls, self.controls.search)'),
        ("self.controls.search.y = 4 - self.controls.scrollBar.offset",
         '''if self.cnCalcMode ~= CN.mode then
		self.cnCalcMode = CN.mode
		self.controls.search.prompt = CN.calcs("Search")
		for i, name in ipairs({ "Unbuffed", "Buffed", "In Combat", "Effective DPS" }) do
			buffModeDropList[i].label = CN.calcs(name)
		end
	end
	self.controls.search.y = 4 - self.controls.scrollBar.offset'''),
        ('{ 0, 0, 100, 16 }, buffModeDropList', '{ 0, 0, 200, 16 }, buffModeDropList'),
        ('return string.len(searchStr) > 0 and txt:lower():find(searchStr)',
         '''if not txt or searchStr == "" then return false end
	if CN.searchCalc(txt, searchStr) then return true end
	local valid, found = pcall(string.find, txt:lower(), searchStr)
	return valid and found'''),
    ])
    edit("CalcSectionControl", [
        ('DrawString(lx, lineY + 3, "LEFT", 16, "VAR BOLD", "^8"..(subSec.label or ""))',
         'CN.drawCalc(lx, lineY + 3, "LEFT", 16, "VAR BOLD", "^8"..(subSec.label or ""), drawWidth - 40)'),
        ('''DrawString(lx, lineY + 3, "LEFT", 16, "VAR BOLD", textColor..(subSec.label or "")..":")
			if subSec.data.extra then
				local ex = lx + DrawStringWidth(16, "VAR BOLD", subSec.label) + (isOverlay and 12 or 10)
				DrawString(ex, lineY + 3, "LEFT", 16, "VAR", "^7"..formatCalcStr(subSec.data.extra, actor))
			end''',
         '''local extra = subSec.data.extra and formatCalcStr(subSec.data.extra, actor)
			if extra and CN.chinese() then extra = CN.calcs(extra) end
			local extraW = extra and DrawStringWidth(16, "VAR", extra) + 6 or 0
			local titleW = CN.drawCalc(lx, lineY + 3, "LEFT", 16, "VAR BOLD", textColor..(subSec.label or "")..":", drawWidth - 42 - extraW)
			if extra then
				DrawString(lx + titleW + (isOverlay and 8 or 6), lineY + 3, "LEFT", 16, "VAR", "^7"..extra)
			end'''),
        *[('DrawString(drawX + 132, lineY + 2, "RIGHT_X", 16, "VAR", ' + color + '..rowData.label.."^7:")',
           'CN.drawCalc(drawX + 132, lineY + 2, "RIGHT_X", 16, "VAR", ' + color + '..rowData.label.."^7:", 128)')
          for color in ('textColor', '"^7"')],
        # 物理、闪电等列标题保存在 format 中，原版搜索只检查行标题。
        ('if rowData.label and self.calcsTab:SearchMatch(rowData.label)',
         '''if not rowData.label and self.calcsTab.controls.search.buf ~= "" then
				for _, col in ipairs(rowData) do
					if col.format and col.format:sub(-1) == ":" and self.calcsTab:SearchMatch(col.format) then return true end
				end
			end
			if rowData.label and self.calcsTab:SearchMatch(rowData.label)'''),
        ('DrawString(1, 9 - textSize / 2, "LEFT", textSize, "VAR", "^7"..formatCalcStr(colData.format, actor, colData))',
         '''local text = "^7"..formatCalcStr(colData.format, actor, colData)
								if not isOverlay and not rowData.label and colData.format:sub(-1) == ":" and self.calcsTab:SearchMatch(colData.format) then
									text = colorCodes.HIGHLIGHT .. StripEscapes(text)
								end
								CN.drawCalc(1, 9 - textSize / 2, "LEFT", textSize, "VAR", text, cellW - 6)'''),
    ])
