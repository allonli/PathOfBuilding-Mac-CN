"""物品库、制作与词缀下拉共用本地中文索引。"""
from pathlib import Path


def patch_itemsearch(src: Path):
    def edit(file, changes):
        path = src / "Classes" / (file + ".lua")
        text = path.read_text()
        for old, new in changes:
            if text.count(old) != 1:
                raise ValueError(f"{file} 搜索补丁位置已变更 {old!r}")
            text = text.replace(old, new)
        path.write_text(text)

    edit("ItemDBControl", [
        ("if not found then\n\t\t\treturn false",
         "if not found and not CN.matchItem(item, self.controls.search.buf, mode) then\n\t\t\treturn false"),
        ("return colorCodes[item.rarity] .. item.name", "return colorCodes[item.rarity] .. CN.modLine(item.name)"),
    ])
    edit("ItemsTab", [
        ("controls.base.selIndex = self.lastCraftBaseSel or 1",
         "controls.base.cnSearchText = CN.itemSearchText\n\tcontrols.base.selIndex = self.lastCraftBaseSel or 1"),
        ("controls.modSelect.shown = function()",
         "controls.modSelect.cnSearchText = CN.itemSearchText\n\tcontrols.modSelect.shown = function()"),
        ("drop.y = function()\n\t\t\treturn i == 1 and 0 or 24\n",
         "drop.cnSearchText = CN.itemSearchText\n\t\tdrop.y = function()\n\t\t\treturn i == 1 and 0 or 24\n"),
        ("drop.getSliderHeight = function()", """drop.cnSearchText = function(entry)
			return CN.itemSearchText(entry, self.displayItem.affixes)
		end
		drop.getSliderHeight = function()"""),
        ("local function buildList(control, others, modType)",
         "local function buildList(control, others, modType)\n\t\tcontrol.cnSearchText = CN.itemSearchText"),
    ])
