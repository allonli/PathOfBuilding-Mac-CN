do
	local ffi = require("ffi")
	ffi.cdef[[int usleep(unsigned int);]]
	local old = CN.mode
	CN.mode = "zh"
	local sentence = "This option allows you to change the default settings."
	local tip = new("Tooltip"):Tooltip()
	local function observe(text)
		if tip:CheckForUpdate(text) then tip:AddLine(14, text) end
		return tip.lines[1].text
	end
	assert(observe(sentence) == "正在翻译…")
	local value
	for i=1,500 do
		ffi.C.usleep(10000)
		CN.poll()
		value = CN.offline(sentence)
		if value ~= nil then break end
	end
	assert(value and value:find("设置") and not value:find("%a"),tostring(value))
	assert(CN.offline(sentence) == value)
	assert(observe(sentence) == value)
	-- 超过模型分词上限时拒绝残句，能切双语核对，切回中文后缓存仍可用。
	local long = ("This is a long description. "):rep(150)
	assert(observe(long) == "正在翻译…")
	for i=1,500 do
		ffi.C.usleep(10000)
		CN.poll()
		if CN.offline(long) ~= nil then break end
	end
	assert(observe(long):find("未通过校验"))
	CN.mode = "both"
	assert(observe(long) == long)
	CN.mode = "zh"
	assert(observe(sentence) == value)
	CN.mode = old
	print("离线翻译、悬停刷新、缓存及校验失败后切回双语查看原文通过。")
	-- 模拟用户悬停后立即退出，确认等待翻译线程结束后再卸载运行库。
	CN.offline("This character has a new item.")
	CN.shutdown()
end
