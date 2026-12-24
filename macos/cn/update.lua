-- 独立进程负责联网和换包，绝不从 Lua 里拼接 shell 命令或传递构筑数据。
local ffi = require("ffi")
ffi.cdef[[
char ***_NSGetEnviron(void);
int posix_spawn(int *, const char *, const void *, const void *, const char *const *, char *const *);
int waitpid(int, int *, int);
]]
local helper = CN.root:gsub("/Resources/cn$", "/MacOS/pob2-update")
local pid, nextPoll, manual
local nonce = os.getenv("POB_UPDATE_BOOT")
local function problem()
	main:OpenMessagePopup("PoB2 Bilingual", CN.ui("Could not start the updater. Reinstall the bilingual app.",
		"更新程序启动失败，请重新安装双语版。"))
end

function CN.updateLabel()
	if pid then return CN.ui("Updating…", "检查更新中", 134) end
	if CN.bilingual() then return CN.script("Update  检查更新") end
	return CN.ui("Check for Update", "检查更新")
end

function CN.checkUpdate(background)
	if pid or (background and (main.cnAutoUpdate == false or os.getenv("POB_SKIP_UPDATE") == "1" or nonce)) then return end
	local child = ffi.new("int[1]")
	local argv = ffi.new("const char *[4]", {helper, background and "--background" or "--manual", CN.mode, nil})
	if ffi.C.posix_spawn(child, helper, nil, nil, argv, ffi.C._NSGetEnviron()[0]) ~= 0 then
		if not background then problem() end
		return
	end
	pid, nextPoll, manual = child[0], 0, not background
	launch.updateCheckRunning = true
end

function CN.pollUpdate()
	-- 首帧已画出才确认升级成功。只接受更新器生成的临时标记名。
	if nonce and not launch.promptMsg then
		if #nonce == 36 and not nonce:find("[^%x%-]") then
			local f = io.open(os.getenv("POB_MAC_USER_DIR") .. "/Updates/" .. nonce, "w")
			if f then f:write(CN.version) f:close() end
		end
		nonce = nil
	end
	if not pid or GetTime() < nextPoll then return end
	nextPoll = GetTime() + 300
	local status = ffi.new("int[1]")
	local result = ffi.C.waitpid(pid, status, 1) -- WNOHANG
	if result == 0 or (result < 0 and ffi.errno() == 4) then return end
	pid, launch.updateCheckRunning = nil, false
	if result > 0 and status[0] ~= 0 and manual then problem() end
end
