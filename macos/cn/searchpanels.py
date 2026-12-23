"""复用各面板自己的筛选和排序逻辑，只扩展可搜索的文本。"""


def patch_searchpanels(src):
    def edit(name, changes):
        path = src / "Classes" / (name + ".lua")
        text = path.read_text()
        for old, new in changes:
            if text.count(old) != 1:
                raise ValueError(f"无法匹配搜索控件 {name} 源码 {old!r}")
            text = text.replace(old, new)
        path.write_text(text)

    edit("ConfigTab", [
        ('self.controls.toggleConfigs = new(', 'self.controls.search.cnSearch = true\n\tself.controls.toggleConfigs = new('),
        ('local label = StripEscapes(varData.label or ""):lower()',
         '''if CN.searchConfig(varData.label, self.controls.search.buf) then return true end
			local label = StripEscapes(varData.label or ""):lower()'''),
    ])
    edit("CompareTab", [
        *[(f'self.controls.{key}.shown =', f'self.controls.{key}.cnSearch = true\n\tself.controls.{key}.shown =')
          for key in ("configSearchEdit", "overlayTreeSearch", "leftTreeSearch", "rightTreeSearch")],
        ('local err, match = PCall(string.matchOrPattern, (varData.label or ""):lower(), searchStr)',
         '''if CN.searchConfig(varData.label, self.controls.configSearchEdit.buf) then return true end
		local err, match = PCall(string.matchOrPattern, (varData.label or ""):lower(), searchStr)'''),
    ])
    edit("GemSelectControl", [
        ('tagsList = self.searchStr:split(":")', 'tagsList = self.searchStr:gsub("：", ":"):split(":")'),
        ('if tagName == "active" then', 'tagName = CN.gemTag(tagName)\n\t\t\t\t\t\t\tif tagName == "active" then'),
        ('gemData.tags[searchTerm:lower()] == true', 'gemData.tags[CN.gemTag(searchTerm:lower())] == true'),
    ])
    edit("NotableDBControl", [
        ('self.controls.searchMode = new(', 'self.controls.search.cnSearch = true\n\tself.controls.searchMode = new('),
        ('local err, match = PCall(string.matchOrPattern, node.dn:lower(), searchStr)',
         '''if CN.searchTreeName(node.dn, self.controls.search.buf:lower()) then return true end
			local err, match = PCall(string.matchOrPattern, node.dn:lower(), searchStr)'''),
        ('local err, match = PCall(string.matchOrPattern, line:lower(), searchStr)',
         '''if CN.searchTreeText(line, self.controls.search.buf) then return true end
				local err, match = PCall(string.matchOrPattern, line:lower(), searchStr)'''),
    ])
    edit("MinionSearchListControl", [
        ('self.controls.searchModeDropDown = new(',
         'self.controls.searchText.cnSearch = true\n\tself.controls.searchModeDropDown = new('),
        *[(f'local err, match = PCall(string.matchOrPattern, {name}:lower(), searchStr)',
           f'if CN.search("{kind}", {name}, searchStr) then return true end\n{indent}'
           f'local err, match = PCall(string.matchOrPattern, {name}:lower(), searchStr)')
          for kind, name, indent in (("monster", "self.data.minions[minionId].name", "\t\t"),
                                     ("gem", "self.data.skills[skillId].name", "\t\t\t\t"))],
    ])
