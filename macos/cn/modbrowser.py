"""配置页的词缀浏览器。翻译只用于显示和搜索，添加时保留核心识别的原文。"""
from pathlib import Path


def patch_modbrowser(src: Path):
    path = src / "Modules/ConfigModBrowser.lua"
    text = path.read_text()

    def replace(old, new):
        nonlocal text
        if text.count(old) != 1:
            raise ValueError(f"ConfigModBrowser 补丁位置已变更 {old!r}")
        text = text.replace(old, new)

    # 原有英文缩写匹配按字节试切单词，中文仅匹配全文及空格分隔的关键字。
    replace("if #words == 1 and #searchStr >= 3 then",
            'if #words == 1 and #searchStr >= 3 and searchStr:match("^%w+$") then')
    replace("local words = {}", r'''searchStr = searchStr:gsub("　", " ")
		local words = {}
		local chinese = searchStr:find("[\128-\255]")''')
    replace("local rank = fuzzyScore(mod.text, searchStr, words)", '''local candidate = mod.text
			if chinese then candidate = CN.modSearchText(mod.text) end
			local rank = fuzzyScore(candidate, searchStr, words)''')

    replace("local NO_MATCH_TEXT =", '''local sources = {
	["Item mod"] = "装备词缀", ["Crafted mod"] = "工艺词缀", ["Veiled mod"] = "隐匿词缀",
	["Normal Node"] = "普通天赋", ["Notable Node"] = "核心天赋",
	["Keystone Node"] = "基石天赋", ["Mastery Node"] = "专精天赋",
}
local function modSource(source)
	local prefix, node = source:match("^(%a+) (%a+ Node)$")
	if sources[node] and (prefix == "Ascendancy" or prefix == "Bloodline") then
		return CN.ui(source, (prefix == "Ascendancy" and "升华" or "血脉") .. sources[node])
	end
	return CN.ui(source, sources[source])
end

local NO_MATCH_TEXT =''')
    replace('tooltip:AddLine(14, "^7" .. source)', 'tooltip:AddLine(14, "^7" .. modSource(source))')
    replace('return (value.text == NO_MATCH_TEXT) and value.text or (colorCodes.MAGIC .. value.text)',
            '''if value.text == NO_MATCH_TEXT then return CN.ui(NO_MATCH_TEXT, "未找到匹配的词缀") end
			return colorCodes.MAGIC .. CN.modLine(value.text)''')
    replace('controls.searchLabel = new("LabelControl")', '''local searchX = CN.bilingual() and 124 or 70
	controls.searchLabel = new("LabelControl")''')
    replace('{ 65, 482, 0, 16 }, "^7Search:"',
            '{ searchX - 5, 482, 0, 16 }, "^7" .. CN.ui("Search:", "搜索：")')
    replace('{ 70, 482, 640, 18 }', '{ searchX, 482, 710 - searchX, 18 }')
    replace('controls.search.controls.buttonClear.shown =', '''controls.search.cnSearch = true
	controls.search.controls.buttonClear.shown =''')

    # 原来的英文帮助先按空格断行。中文和双语需保留段落并按字形宽度换行。
    replace('controls.whatDoesItDo.tooltipText = table.concat(\n\t\tmain:WrapString(\n\t\t\t[[This menu',
            'local help = [[This menu')
    replace(r'''parser accepts it.]],
			16, 270), "\n")''', r'''parser accepts it.]]
	if CN.mode == "en" then
		controls.whatDoesItDo.tooltipText = table.concat(main:WrapString(help, 16, 270), "\n")
	else
		local zh = CN.script([[这里只列出天赋和装备中可识别的部分词缀。

构筑助手还能识别其他词缀。有些词缀只对所在装备生效，填入自定义词缀后可能无效。

能识别词缀，并不代表计算时一定会计入其效果。]])
		local content = CN.bilingual() and (help .. "\n\n" .. zh) or zh
		controls.whatDoesItDo.tooltipText = table.concat(CN.wrap(content, 14, 420), "\n")
	end''')
    replace('80, 20 }, "Add", function()', '80, 20 }, CN.ui("Add", "添加"), function()')
    replace('80, 20 }, "Cancel", function()', '80, 20 }, CN.ui("Cancel", "取消"), function()')
    replace('popupHeight, "Mod Browser", controls', 'popupHeight, CN.ui("Mod Browser", "词缀浏览器"), controls')
    path.write_text(text)
