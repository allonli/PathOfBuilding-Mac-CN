-- Check the Apple Silicon wrapper, the actual update script, its controls and the resulting manifest.
-- 在隔离的工作目录里执行 Mac 入口实际提交的更新脚本，包括下载、校验、通知和应用。
dofile(os.getenv("POB_TEST_CORE") .. "/_SimpleGraphic.def.lua")
arg = {}
package.path = "?.lua;lua/?.lua;lua/?/init.lua"
package.cpath = os.getenv("POB_LIBRARY_PATH") .. "/?.dylib"
local home, now, restarted = os.getenv("POB_MAC_USER_DIR"), 0, false
local expected = tonumber(os.getenv("EXPECTED_FILES"))
local pending, progress = nil, 0
function GetTime() return now end
function GetScriptPath() return home .. "/src" end
GetRuntimePath, GetUserPath = GetScriptPath, GetScriptPath
function MakeDir(path)
	-- 用例所需目录已由 Python 在临时目录内建立。
	assert(not path:find("..", 1, true), path)
end
function Restart() restarted = true end
function PCall(fn, ...) return nil, fn(...) end
function ConPrintf(fmt, ...)
	if fmt:find("PoB2 Bilingual",1,true) or fmt:find("failed",1,true) then print(string.format(fmt, ...)) end
end
function LaunchSubScript(text, _, callbacks, ...)
	assert(not pending and callbacks:find("UpdateProgress",1,true))
	assert(text:find("runtime_lua",1,true), "缺少原 Mac 入口的运行库过滤")
	pending = { fn = assert(loadstring(text, "@UpdateCheck.lua")), args = {...} }
	return 1
end
dofile("mac_entry.lua")
launch.DownloadPage = function() end
launch.ShowErrMsg = function(_, msg, ...) error(string.format(msg, ...)) end
launch:OnInit()
local function frame()
	now = now + 300
	launch:OnFrame()
	assert(not launch.promptMsg, launch.promptMsg)
end
frame()
if os.getenv("POB_UPDATE_BOOT") then
	local ffi = require("ffi")
	ffi.cdef[[int usleep(unsigned int usec);]]
	for _ = 1, 500 do
		if not CN.confirmUpgrade then break end
		ffi.C.usleep(10000)
		frame()
	end
	assert(not CN.confirmUpgrade, "旧版启动确认超时")
else
	assert(not CN.confirmUpgrade)
end
assert(launch.updateCheckRunning and launch.updateCheckBackground and pending)
assert(main.userPath == home .. "/Profile/")
local button = main.controls.checkUpdate
local function label() return button:GetProperty("label") end
assert(label() == "检查中")
local function run()
	local function update(fmt, n, total)
		launch:OnSubCall("UpdateProgress", fmt, n, total)
		progress = progress + 1
		assert(n == progress and total == expected, n .. "/" .. total)
		assert(label() == "下载中 " .. n .. "/" .. total, label())
		assert(not main.popups[1] and not button:IsEnabled())
		print(label())
	end
	-- 子线程拥有独立的 xml 模块，避免重复套用主线程过滤。
	local xml = package.loaded.xml
	package.loaded.xml = nil
	local fn = setfenv(pending.fn, setmetatable({UpdateProgress=update}, {__index=_G}))
	local mode, err = fn(unpack(pending.args, 1, 3))
	pending, package.loaded.xml = nil, xml
	launch:OnSubFinished(1, mode, err)
	frame()
	frame()
	assert(not main.popups[1] and not launch.updateCheckRunning)
	return mode, err
end
local mode, reason = run()
if os.getenv("EXPECT_FAILURE") then
	assert(not mode and reason and not launch.updateAvailable)
	assert(main.toastMessages[1]:find("检查失败") and button:IsEnabled())
	print("失败停留在左下角，支持重试")
elseif expected == 0 then
	assert(mode == "none", reason or mode)
	assert(not main.toastMessages[1] and label() == "检查更新")
	button:Click()
	assert(pending and not launch.updateCheckBackground)
	assert(run() == "none" and main.toastMessages[1]:find("最新版本"))
	print("重新打开核心", launch.versionNumber, "无重复下载，手动检查在左下角显示最新状态")
else
	assert(mode == "normal", reason or mode)
	assert(progress == expected)
	local apply = main.controls.applyUpdate
	assert(apply:IsShown() and not button:IsShown() and main.controls.dismissToast:IsShown())
	assert(main.toastMessages[1]:find("更新已下载"))
	for _, lang in ipairs({"en","zh","tw","both","both_tw"}) do
		assert(CN.setMode(lang))
		local caption = apply:GetProperty("label")
		assert(caption:find("^x50E050", 1, true))
		assert(caption:find(lang == "en" and "Update Ready" or CN.script("更新就绪")))
	end
	assert(CN.setMode("zh"))
	main.controls.dismissToast:Click()
	frame()
	assert(not main.toastMessages[1] and apply:IsShown())
	apply:Click()
	frame()
	main.popups[1].controls.cancel:Click()
	assert(apply:IsShown() and not restarted)
	-- 模拟有未保存的构筑拒绝重启，确认原版的退出保护仍生效。
	local callMode, checked = main.CallMode, false
	function main:CallMode(name, ...)
		if name == "CanExit" and (...) == "UPDATE" then
			checked = true
			return false
		end
		return callMode(self, name, ...)
	end
	apply:Click()
	main.popups[1].controls.update:Click()
	main.CallMode = callMode
	assert(checked and not restarted and apply:IsShown())
	apply:Click()
	main.popups[1].controls.update:Click()
	assert(restarted)
	print("关闭通知、保留绿色按钮、取消、重新确认、原版应用更新和请求重启通过")
end
CN.shutdown()
