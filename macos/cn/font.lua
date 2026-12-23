-- 英文仍交给 SimpleGraphic。字形编号从零开始，按行排列，每页按需加载。
local nativeDraw, nativeWidth, nativeCursor = DrawString, DrawStringWidth, DrawStringCursorIndex
local atlas = dofile(CN.root .. "/atlas.lua")
local side, glyphs, pages = atlas.side, atlas.glyphs, {}
local function drawGlyph(id, x, y, h)
	local page = math.floor(id / (side * side))
	local image = pages[page]
	if not image then
		image = NewImageHandle()
		image:Load(CN.root .. "/atlas-" .. page .. ".png", "CLAMP")
		pages[page] = image
	end
	local col, row = id % side, math.floor(id / side) % side
	DrawImage(image, x, y, h, h, col / side, row / side, (col + 1) / side, (row + 1) / side)
end

local nonASCII = "[\128-\255]"
local unicodeChar = "[\194-\244][\128-\191]*"

-- 测量与绘制共享同一分段。颜色转义由原生 DrawString 解析，其颜色也作用于随后的 DrawImage。
local function renderLine(text, height, font, x, y, cursorX)
	local offset, start = 0, 1
	for first, ch, after in text:gmatch("()(" .. unicodeChar .. ")()") do
		local id = glyphs[ch]
		if id then
			if first > start then
				local run = text:sub(start, first - 1)
				if x then nativeDraw(x + offset, y, "LEFT", height, font, run) end
				local width = nativeWidth(height, font, run)
				if cursorX and cursorX <= offset + width then
					return start - 1 + nativeCursor(height, font, run, cursorX - offset, 0)
				end
				offset = offset + width
			end
			if cursorX and cursorX <= offset + height then
				return cursorX < offset + height / 2 and first or after
			end
			if x then drawGlyph(id, x + offset, y, height) end
			offset = offset + height
			start = after
		end
	end
	if cursorX then
		return start - 1 + nativeCursor(height, font, text:sub(start), cursorX - offset, 0)
	end
	if start <= #text then
		local run = text:sub(start)
		if x then nativeDraw(x + offset, y, "LEFT", height, font, run) end
		offset = offset + nativeWidth(height, font, run)
	end
	return offset
end

-- EditControl 使用从 1 开始的 UTF-8 字节位置，光标不能落到多字节字符内部。
function DrawStringCursorIndex(height, font, text, cursorX, cursorY)
	if type(text) ~= "string" or not text:find(nonASCII) then
		return nativeCursor(height, font, text, cursorX, cursorY)
	end
	for first, line in (text .. "\n"):gmatch("()([^\n]*)\n") do
		if cursorY <= height or first + #line > #text then
			return first - 1 + renderLine(line, height, font, nil, nil, cursorX)
		end
		cursorY = cursorY - height
	end
	return #text + 1
end

function DrawStringWidth(height, font, text)
	if type(text) ~= "string" or not text:find(nonASCII) then
		return nativeWidth(height, font, text)
	end
	local width = 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		width = math.max(width, renderLine(line, height, font))
	end
	return width
end

function DrawString(x, y, align, height, font, text)
	if type(text) ~= "string" or not text:find(nonASCII) then
		return nativeDraw(x, y, align, height, font, text)
	end
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local left = x
		if align and align ~= "LEFT" then
			local width = renderLine(line, height, font)
			if align == "CENTER_X" then left = x - width / 2
			elseif align == "RIGHT_X" then left = x - width
			elseif align == "CENTER" then left = x + (GetScreenSize() - width) / 2
			elseif align == "RIGHT" then left = GetScreenSize() - x - width end
		end
		renderLine(line, height, font, left, y)
		y = y + height
	end
end

-- 中文可逐字断行，英文先尝试保留完整单词。颜色码不计宽，跨行继承颜色。
function CN.wrap(str, height, width, font)
	font = font or "VAR"
	local lines, line, used, colour = {}, "", 0, ""
	local function flush()
		lines[#lines + 1] = line
		line, used = colour, 0
	end
	local function append(chunk, size)
		if used > 0 and used + size > width then flush() end
		line, used = line .. chunk, used + size
	end
	local i = 1
	while i <= #str do
		local escape = str:match("^%^[xX]%x%x%x%x%x%x", i) or str:match("^%^%d", i)
		local ch = escape or str:match("^" .. unicodeChar, i) or str:match("^[!-\093\095-\126]+", i) or str:sub(i, i)
		if escape then
			colour, line = escape, line .. escape
		elseif ch == "\n" then
			flush()
		else
			local size = glyphs[ch] and height or nativeWidth(height, font, ch)
			if size > width and #ch > 1 and not ch:find(nonASCII) then
				for c in ch:gmatch(".") do append(c, nativeWidth(height, font, c)) end
			else
				append(ch, size)
			end
		end
		i = i + #ch
	end
	flush()
	return lines
end
