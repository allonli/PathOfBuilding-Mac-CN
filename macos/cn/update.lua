-- 只翻译原版的进度和通知，状态、文件数和安装时机都由 PoB 提供。
function CN.updateLabel(progress)
	if not progress then
		local package = CN.packageLabel()
		if package then return package end
		if CN.bilingual() then return CN.script("Update  检查更新") end
		return CN.ui("Check for Update", "检查更新")
	end
	if CN.mode == "en" then return progress end
	local count = progress:match("^Downloading (%d+/%d+)$")
	if count then return CN.script((CN.bilingual() and "DL 下载 " or "下载中 ") .. count) end
	if progress == "Checking..." then return CN.ui("Checking", "检查中", 134) end
	return progress
end

function CN.updateReady()
	if CN.bilingual() then return CN.script("Ready  更新就绪") end
	return CN.ui("Update Ready", "更新就绪")
end

function CN.updateNotice(state, reason)
	if state == "ready" then
		if CN.mode == "en" then return "Update Available\nAn update has been downloaded and is ready\nto be applied." end
		return CN.ui("Update Available", "有可用更新") .. "\n" ..
			CN.script("更新已下载，点击「更新就绪」即可安装。") ..
			(CN.bilingual() and "\nDownloaded and ready to install." or "")
	elseif state == "current" then
		if CN.mode == "en" then return "No update available\nYou are running the latest version." end
		return CN.ui("No update available", "暂无更新") .. "\n" .. CN.ui("Up to date.", "当前已是最新版本。")
	end
	if CN.mode == "en" then return "Update check failed!\n" .. reason end
	local message = "请检查网络和代理设置，然后重试。"
	if reason:find("Invalid local manifest", 1, true) then
		message = "本地清单无效，请重新安装双语版。"
	elseif reason:find("Invalid remote manifest", 1, true) then
		message = "官方清单暂时不可用，请稍后重试。"
	elseif reason:find("couldn't be downloaded", 1, true) then
		message = "部分文件下载失败，点击检查更新重试。"
	end
	return CN.ui("Check failed", "更新检查失败") .. "\n" .. CN.script(message) ..
		(CN.bilingual() and "\nCheck your connection and retry." or "")
end

local ffi = require("ffi")
ffi.cdef[[
char ***_NSGetEnviron(void);
int posix_spawn(int *, const char *, const void *, const void *, const char *const *, char *const *);
int waitpid(int, int *, int);
]]
local helper = CN.root:gsub("/Resources/cn$", "/MacOS/pob2-update")
function CN.runPackageHelper(action, selected)
	local child = ffi.new("int[1]")
	local argv = ffi.new("const char *[6]")
	argv[0] = helper
	local size
	if action then
		size = tostring(selected.size)
		argv[1], argv[2], argv[3], argv[4] = action, selected.version, selected.sha, size
		CN.packagePath = os.getenv("POB_MAC_USER_DIR") .. "/Updates/PoB2-" .. selected.sha .. ".zip"
	end
	if ffi.C.posix_spawn(child, helper, nil, nil, argv, ffi.C._NSGetEnviron()[0]) == 0 then return child[0] end
end

function CN.packageFinished(pid)
	local status = ffi.new("int[1]")
	local result = ffi.C.waitpid(pid, status, 1)
	return result ~= 0, result == pid and status[0] == 0
end

if os.getenv("POB_UPDATE_BOOT") then
	local child
	function CN.confirmUpgrade()
		if launch.promptMsg then return end
		if not child then
			child = CN.runPackageHelper()
		elseif CN.packageFinished(child) then
			CN.confirmUpgrade = nil
		end
	end
end
