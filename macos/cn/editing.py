"""保留 PoB 的字节下标约定，在完整 UTF-8 字符的边界上编辑。"""


def patch_editing(src):
    path = src / "Classes/EditControl.lua"
    body = path.read_text()

    def replace(old, new, count=1):
        nonlocal body
        if body.count(old) != count:
            raise ValueError(f"{path.name}: expected {count} occurrences of {old!r}")
        body = body.replace(old, new)

    # lua-utf8 由控件直接加载，不依赖启动器的全局 unicode 标记。保留字段自身的过滤器。
    replace('filter or (main.unicode and "%c" or "^%w%p ")', 'filter or "%c"')
    replace('\t\t\t' + r'text = text:gsub("[\128-\255]","?")' + '\n', '')
    replace('if text:match(self.filterPattern) then', 'if not utf8.isvalid(text) or text:match(self.filterPattern) then')
    replace('if text == "" then', 'if text == "" or not utf8.isvalid(text) then')
    replace('if self.limit and #newBuf > self.limit then',
            'if self.limit and (utf8.len(newBuf) or #newBuf) > self.limit then', 2)
    replace('DrawStringWidth(textHeight, self.font, self.buf)', 'CN.rawWidth(textHeight, self.font, self.buf)')

    # 点击、拖选和上下换行时原生控件返回的字节位置可能落在汉字中间。
    replace('self.caret = DrawStringCursorIndex(', 'self.caret = cursorIndex(', 3)
    replace('function EditClass:MoveCaretVertically(offset)', r'''local function cursorIndex(height, font, buf, x, y)
	local pos = DrawStringCursorIndex(height, font, buf, x, y)
	return utf8.offset(buf, 0, m_max(1, m_min(pos, #buf + 1)))
end

-- 从光标往前匹配，避免粘贴长导入码时对每个后缀重试一次。
local function previousLength(buf, caret, pattern)
	return #utf8.match(utf8.reverse(buf:sub(1, caret - 1)), pattern)
end

local function deleteLength(buf, caret, step, ctrl)
	if ctrl then
		local pattern = "^[ \t]*%w*"
		local length = step < 0 and previousLength(buf, caret, pattern) or #utf8.match(buf:sub(caret), pattern)
		if length > 0 then return length end
	end
	local pos = utf8.next(buf, caret, step) or (step < 0 and 1 or #buf + 1)
	return math.abs(pos - caret)
end

function EditClass:MoveCaretVertically(offset)''')
    for direction in (-1, 1):
        first = body.index('\t\t\tlocal len = 1\n\t\t\tif CN.controlKey("CTRL") then')
        last = body.index('\t\t\tself.buf =', first)
        body = body[:first] + f'\t\t\tlocal len = deleteLength(self.buf, self.caret, {direction}, ctrl)\n' + body[last:]

    replace('''self.caret = self.caret - #utf8.match(self.buf:sub(1, self.caret-1), "[%s%p]*$")
				self.caret = self.caret - #utf8.match(self.buf:sub(1, self.caret-1), "%w*$")''',
            'self.caret = self.caret - previousLength(self.buf, self.caret, "^[%s%p]*%w*")')
    replace('utf8.next(self.buf, self.caret, -1) or 0', 'utf8.next(self.buf, self.caret, -1) or 1')
    replace('self.caret = self.caret - 1\n', 'self.caret = utf8.next(self.buf, self.caret, -1) or 1\n', 2)
    first = body.index('local caretChar = self.buf:sub(self.caret, self.caret)')
    last = body.index('\n\t\t\telse\n\t\t\t\tself.sel = 1', first)
    body = body[:first] + r'''local caretChar = utf8.match(self.buf:sub(self.caret), "^%S")
				if caretChar and utf8.match(caretChar, "%w") then
					self.sel = self.caret - previousLength(self.buf, self.caret, "^%w*")
					self.caret = self.caret + #utf8.match(self.buf:sub(self.caret), "^%w*")
				elseif caretChar then
					self.sel = self.caret
					while self.sel > #caretChar and self.buf:sub(self.sel - #caretChar, self.sel - 1) == caretChar do
						self.sel = self.sel - #caretChar
					end
					while self.buf:sub(self.caret, self.caret + #caretChar - 1) == caretChar do
						self.caret = self.caret + #caretChar
					end
				end''' + body[last:]
    path.write_text(body)

    # 笔记切换颜色代码时会在控制码内增删下划线，同时重算选区，避免光标落进后面的汉字。
    path = src / "Classes/NotesTab.lua"
    body = path.read_text()
    replace('self.showColorCodes = setting', '''self.showColorCodes = setting
	local function convert(transform)
		local edit = self.controls.edit
		local buf = transform(edit.buf)
		if buf == edit.buf then return end
		if edit.sel then edit.sel = #transform(edit.buf:sub(1, edit.sel - 1)) + 1 end
		edit.caret = #transform(edit.buf:sub(1, edit.caret - 1)) + 1
		edit.buf = buf
		edit.lastUndoState.buf, edit.lastUndoState.caret = buf, edit.caret
	end''')
    for transform in ('gsub("%^x(%x%x%x%x%x%x)","^_x%1"):gsub("%^(%d)","^_%1")',
                      'gsub("%^_x(%x%x%x%x%x%x)","^x%1"):gsub("%^_(%d)","^%1")'):
        replace('self.controls.edit.buf = self.controls.edit.buf:' + transform,
                'convert(function(buf) return buf:' + transform + ' end)')
    path.write_text(body)

    # 英文导入文本仍统一破折号、重音和标签。仅对非法 UTF-8 套用原来的单字节兼容表。
    path = src / "Modules/Common.lua"
    body = path.read_text()
    replace(r'return text:find("[\128-\255<]") and text', r'''if not text:find("[\128-\255<]") then return text end
	local valid = utf8.isvalid(text)
	text = text''')
    replace('\t\t-- single-byte: Windows-1252 and similar', '''	if valid then return text end
	return (text
		-- single-byte: Windows-1252 and similar''')
    replace(r'''		:gsub("[\128-\255]", "?")
		or text''', r'''		:gsub("[\128-\255]", "?"))''')
    path.write_text(body)

    # 技能组标签是用户自定义文本，正常的中文标点和尖括号应原样往返。
    path = src / "Classes/SkillsTab.lua"
    body = path.read_text()
    replace('local skillText = sanitiseText(Paste() or testInput)', '''local input = Paste() or testInput
	local skillText = sanitiseText(input)''')
    replace('local label = skillText:match("Label: (%C+)")',
            'local label = (require("lua-utf8").isvalid(input) and input or skillText):match("Label: (%C+)")')
    path.write_text(body)
