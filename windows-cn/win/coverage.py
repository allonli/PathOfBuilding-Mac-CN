"""补齐迅猛突刺侧栏的消耗、偷取与怒火条件，不改英文计算式。"""
from pathlib import Path


def apply(root: Path):
    # 保留公式原值和颜色，由已有的 breakdown 和词缀表格式化器负责渲染。
    for file, table, entries in (
        ("breakdown.lua", "notes", {
            "more/less cost": "消耗总增/总降",
            "per hit": "每次击中",
        }),
        ("modtable.lua", "terms", {
            "Have Maximum Rage": "怒火达到上限",
            "Not Have Maximum Rage": "怒火未达上限",
        }),
        ("modtable.lua", "traditional", {
            "Have Maximum Rage": "盛怒達到上限",
            "Not Have Maximum Rage": "盛怒未達上限",
        }),
    ):
        path = root / "cn" / file
        text = path.read_text("utf-8")
        marker = f"local {table} = {{\n"
        if text.count(marker) != 1:
            raise ValueError(f"找不到唯一的 {file} {table} 词表")
        rows = "".join(f'\t["{key}"]="{value}",\n' for key, value in entries.items())
        path.write_text(text.replace(marker, marker + rows), encoding="utf-8")
