-- SimpleGraphic 的字符回调会把中文降成单个问号。在原回调同步分发期间保留
-- GLFW 给出的码点，仍由原窗口决定焦点、按键顺序及是否将这个字符交给 PoB。
local ffi = require("ffi")
local utf8 = require("lua-utf8")
ffi.cdef[[
typedef void (*PoBCharCallback)(void*, unsigned int);
void* glfwGetCurrentContext(void);
PoBCharCallback glfwSetCharCallback(void*, PoBCharCallback);
]]
local sg, window, previous, callback, codepoint
local function forward(win, code)
	codepoint = code
	previous(win, code)
	codepoint = nil
end
-- 原回调会再次进入 Lua 的 OnChar，不能在 JIT 编译的 FFI 调用中回调。
jit.off(forward)

function CN.attachInput()
	if callback then return end
	sg = sg or ffi.load(CN.root .. "/../../MacOS/libSimpleGraphic.dylib")
	window = sg.glfwGetCurrentContext()
	if window == nil then return end
	callback = ffi.cast("PoBCharCallback", forward)
	previous = sg.glfwSetCharCallback(window, callback)
	assert(previous ~= nil, "找不到原窗口的字符回调")
end

function CN.inputChar(key)
	if codepoint and codepoint >= 128 then return utf8.char(codepoint) end
	return key
end

function CN.detachInput()
	if not callback then return end
	sg.glfwSetCharCallback(window, previous)
	callback:free()
	callback, previous, window = nil, nil, nil
end
