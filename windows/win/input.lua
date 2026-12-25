-- Windows 版 SimpleGraphic 把 128 以上的字符当作键名交给 OnChar。
-- 仅在当前窗口原回调同步分发期间取回码点，焦点、输入法和剪贴板仍由引擎处理。
local ffi = require("ffi")
local utf8 = require("lua-utf8")
ffi.cdef[[
typedef void (*PoBCharCallback)(void*, unsigned int);
void* glfwGetCurrentContext(void);
PoBCharCallback glfwSetCharCallback(void*, PoBCharCallback);
]]
local glfw = ffi.load("glfw3")
local window, previous, callback, codepoint

local function forward(win, code)
	local outer = codepoint
	codepoint = code
	previous(win, code)
	codepoint = outer
end
-- previous 会同步再次进入 Lua，不能让 JIT 编译这次 FFI 调用。
jit.off(forward)

function CN.attachInput()
	if callback then return end
	window = glfw.glfwGetCurrentContext()
	if window == nil then return end
	callback = ffi.cast("PoBCharCallback", forward)
	previous = glfw.glfwSetCharCallback(window, callback)
	if previous == nil then
		CN.detachInput()
		error("未找到 SimpleGraphic 字符回调")
	end
end

function CN.inputChar(key)
	if codepoint and codepoint >= 128 and codepoint <= 0x10FFFF and
			(codepoint < 0xD800 or codepoint > 0xDFFF) then
		return utf8.char(codepoint)
	end
	return key
end

function CN.detachInput()
	if not callback then return end
	glfw.glfwSetCharCallback(window, previous)
	callback:free()
	callback, previous, window = nil, nil, nil
end
