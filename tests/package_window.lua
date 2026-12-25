-- 在原生窗口替换清单响应，校验过程仍由随包辅助程序完成。只在测试副本加载。
local frame, script = launch.OnFrame, LaunchSubScript
local realHelper = CN.runPackageHelper
local log = assert(io.open(os.getenv("HOME") .. "/events.txt", "w"))
local function record(text) log:write(text, "\n") log:flush() end
local function fail(text) record("FAIL " .. text) Exit() end
function launch:ShowErrMsg(fmt,...) fail(string.format(fmt,...)) end
function launch:DownloadPage() error("禁止联网") end
local replies, sequence, checks = {}, 2000, 0
local old = require("dkjson").decode(assert(io.open(CN.root .. "/release.json")):read("*a"))
function LaunchSubScript(code, functions, callbacks, url, ...)
	local packageCheck = type(url)=="string" and url:find("PoB2-Bilingual.json",1,true)
	if packageCheck then
		assert(code:find("setopt_ssl_verifypeer(1)",1,true))
		checks = checks + 1
		assert(checks <= 3)
		sequence = sequence + 1
		local feed = {tag_name="cn-v99.0.1",version="99.0.1",core=old.core,
			build=old.build+1,localization=old.build+1,draft=false,prerelease=false,assets={}}
		if checks == 1 then feed.version, feed.tag_name = old.version, "cn-v" .. old.version end
		for _,name in ipairs({"PoB2-Bilingual.zip","PoB2-Bilingual-Windows-x64.zip"}) do
			table.insert(feed.assets,{name=name,state="uploaded",size=5,digest="sha256:" .. QAsha})
		end
		replies[sequence] = require("dkjson").encode({feed})
		return sequence
	elseif callbacks and callbacks:find("UpdateProgress",1,true) then
		sequence = sequence + 1
		replies[sequence] = "none"
		return sequence
	end
	return script(code,functions,callbacks,url,...)
end
local path = CN.windows and "cn/package-" .. QAsha .. ".zip" or os.getenv("POB_MAC_USER_DIR") .. "/Updates/PoB2-" .. QAsha .. ".zip"
local install, step, prior = false, 0, nil
function CN.runPackageHelper(action, item)
	if action == "install" then
		assert(step==4 and item.sha==QAsha)
		install=true
		return "test"
	end
	local f=assert(io.open(path, "wb"))
	f:write(checks == 2 and "error" or "ready")
	f:close()
	return realHelper(action, item)
end
local check=CN.packageFinished
function CN.packageFinished(proc)
	if proc=="test" then return false end
	return check(proc)
end
local function tick()
	local b=main and main.modes and main.modes.BUILD
	if not b or not b.controls or not b.controls.modeCalcs or main.rareDB.loading then return end
	for id,body in pairs(replies) do
		replies[id]=nil
		launch:OnSubFinished(id,body)
	end
	local button, popup = main.controls.checkUpdate, main.popups[1]
	local label = button.label()
	if label ~= prior then record(label) prior=label end
	if step == 0 and checks==1 then
		assert(not popup and button:IsShown())
		main.cnAutoUpdate = false
		launch:CheckForUpdate(true)
		assert(checks==1)
		main.cnAutoUpdate = true
		button:Click()
		assert(not main.popups[1])
		step=1
	elseif step == 1 and label=="重试更新" then
		assert(not popup and not io.open(path, "rb"))
		button:Click()
		step=2
	elseif step == 2 and label=="重试更新" then
		error("正确包重试失败")
	elseif step == 2 and label:find("更新就绪") then
		assert(not popup and not install)
		button:Click()
		popup=assert(main.popups[1])
		assert(popup.controls.confirm and popup.controls[#popup.controls].label=="稍后")
		popup.controls[#popup.controls]:Click()
		assert(not main.popups[1] and not install)
		step=3
	elseif step == 3 then
		button:Click()
		popup=assert(main.popups[1])
		assert(popup.controls[1].label:find("99.0.1",1,true))
		step=4
		popup.controls.confirm:Click()
	elseif step == 4 and label=="退出后更新" then
		assert(install and popup.controls[1].label:find("保存构筑"))
		popup.controls.close:Click()
		assert(not main.popups[1] and checks==3)
		record("PASS")
		Exit()
	end
end
function launch:OnFrame()
	frame(self)
	local ok,err=xpcall(tick,debug.traceback)
	if not ok then fail(err) end
end
