"""Windows 路径等外部标识不参与字形转换和离线翻译。"""


def apply(root):
    path = root / "cn/display.lua"
    text = path.read_text()
    start = text.index('\tif key:find("/BuildPlanner/"')
    end = text.index("\tlocal result = CN.items(text)", start)
    text = text[:start] + text[end:]
    old = 'function CN.display(text, measuring)\n\tif type(text) ~= "string" then return text end'
    if text.count(old) != 1:
        raise ValueError("无法定位绘制函数")
    text = text.replace(old, old + r'''
	-- 导出位置的前缀已由控件本身翻译。保留盘符、目录、文件名和链接。
	if text:find("%.%.%.[/\\]") or text:find("%a:[/\\]") or text:find("://",1,true) then return text end''')
    # 仅在中英文确实对应时折叠语言切换前生成的双语标签。
    start = text.index("\t\t-- 语言切换时")
    end = text.index('\t\tresult = result:gsub("([%a]', start)
    text = text[:start] + """		local lead, en, zh = result:match("^([%s%^%d]*)([%a /%-]+)  (.+)$")
		if en and static(en) == zh then result = lead .. zh end
""" + text[end:]
    text = text.replace("return p .. translate(s)", """local translated = translate(s)
	-- 离线推理未命中或被校验拒绝时，原样保留颜色、空格和数字。
	if translated == s then return text end
	return p .. translated""")
    path.write_text(text)
    main = root / "Modules/Main.lua"
    text = main.read_text().replace('CN.ui("Bilingual", "双语版") .. " " .. CN.version',
                                    'CN.ui("Bilingual", "双语版") .. " 1.0"')
    main.write_text(text)

    # 导入页的提示和选项在创建控件时就求值了，切换语言时只重建这些文字。
    page = root / "Classes/ImportTab.lua"
    text = page.read_text()
    draw = "function ImportTabClass:Draw(viewPort, inputEvents)"
    if text.count(draw) != 1:
        raise ValueError("找不到导入页的绘制函数")
    page.write_text(text.replace(draw, draw + """
	if self.cnMode ~= CN.mode then
		self.cnMode = CN.mode
		local c = self.controls
		c.generateCodeOut.prompt = CN.ui("Code", "代码", 62)
		c.buildPlannerBuildName.prompt = CN.ui("Build name", "构筑名称", 90)
		c.buildPlannerAuthorName.prompt = CN.ui("Author name", "作者", 90)
		c.importCodeMode:SetList({
			CN.ui("Import to this build", "导入当前构筑", 174),
			CN.ui("Import to a new build", "导入新构筑", 174),
			CN.ui("Import as comparison", "导入用于对比", 174),
		})
	end"""))
