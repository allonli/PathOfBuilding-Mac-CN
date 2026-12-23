"""给 PoB 新生成的词缀来源表加显示层翻译。"""
from pathlib import Path


def patch_modtable(src: Path):
    path = src / "Classes/CalcBreakdownControl.lua"
    text = path.read_text()
    anchor = "\nend\n\nfunction CalcBreakdownClass:FormatModName(modName)"
    changes = [
        (anchor, "\n\tCN.formatModSection(section)" + anchor),
        ('tooltip:AddLine(16, "Total from "..sourceType..":")',
         'tooltip:AddLine(16, CN.modTotal(sourceType))'),
        ('tooltip:AddLine(14, line)', 'tooltip:AddLine(14, CN.modValue(line))'),
        # 语言或译文更新时，已固定的弹窗也要重建表格并重新计算列宽。
        ('if displayData == self.sourceData then',
         'if displayData == self.sourceData and self.cnTableRevision == CN.revision then'),
        ('self.sourceData = displayData', 'self.cnTableRevision = CN.revision\n\tself.sourceData = displayData'),
        ('function CalcBreakdownClass:Draw(viewPort)', '''function CalcBreakdownClass:Draw(viewPort)
	if self.sourceData and self.cnTableRevision ~= CN.revision then
		self:SetBreakdownData(self.sourceData, self.pinned, self.forceActor)
	end'''),
    ]
    for old, new in changes:
        if text.count(old) != 1:
            raise ValueError(f"CalcBreakdownControl anchor changed: {old!r}")
        text = text.replace(old, new)
    path.write_text(text)
