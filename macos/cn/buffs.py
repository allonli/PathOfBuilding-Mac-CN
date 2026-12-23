"""只在计算面板格式化三行效果列表时翻译，保留原始输出及明细索引。"""
from pathlib import Path


def patch_buffs(src: Path):
    path = src / "Modules/CalcFormat.lua"
    text = path.read_text()
    anchor = 'return actor.output[c] or ""'
    if text.count(anchor) != 1:
        raise ValueError("CalcFormat 列表输出位置已变更")
    path.write_text(text.replace(anchor, '''if c == "BuffList" or c == "CombatList" or c == "CurseList" then
				return CN.formatBuffList(actor.output[c] or "")
			end
			return actor.output[c] or ""'''))
