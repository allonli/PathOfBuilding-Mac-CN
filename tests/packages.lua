-- 使用真实的随包 Lua、假的正式发布响应。两个平台分别测试，绝不联网或安装。
local json = require("dkjson")
local config = assert(io.open("cn/release.json","r"))
local current = json.decode(config:read("*a"))
config:close()
local mac, win = "PoB2-Bilingual.zip", "PoB2-Bilingual-Windows-x64.zip"
local function feed()
	local tag = "cn-v99.0.1"
	return {tag_name=tag, version="99.0.1", core=current.core, build=current.build+2, localization=current.build+1,
		draft=false, prerelease=false, assets={
			{name=mac, size=6000, digest="sha256:"..("a"):rep(64), state="uploaded"},
			{name=win, size=7000, digest="sha256:"..("b"):rep(64), state="uploaded"},
		}}
end
local function encoded(r) return json.encode({r}) end
for _, windows in ipairs({false,true}) do
	local now, handler, action, stage, clock = 0, nil, nil, 0, 0
	function GetTime() return now end
	CN = { windows=windows, root="cn", poll=function() end, ui=function(_,zh) return zh end }
	CN.packagePath = "missing-archive-in-this-test"
	function CN.runPackageHelper(op, asset)
		action = op
		assert(asset.version == "99.0.1")
		assert(asset.sha == (windows and "b" or "a"):rep(64))
		return 4
	end
	function CN.packageFinished(pid) assert(pid==4) return stage > 0, stage == 2 end
	local fn
	function LaunchSubScript(script, _, _, address)
		assert(loadstring(script))
		assert(address == "https://github.com/" .. current.repository .. "/releases/latest/download/PoB2-Bilingual.json")
		clock = clock + 1
		return clock
	end
	launch={versionNumber=current.core,RegisterSubScript=function(self,id,callback) assert(id==clock) handler=callback end}
	main={OpenConfirmPopup=function(_,title,description,button,callback)
		fn=callback
		return {controls={{}}}
	end,OpenMessagePopup=function() end}
	dofile("cn/packages.lua")
	local function select(r) return CN.selectPackage(encoded(r), current.core) end
	local r = feed()
	assert(select(r).size == (windows and 7000 or 6000))
	r.localization = current.localization
	assert(not not select(r) == windows)
	r=feed()
	r.build, r.localization = current.build, current.localization
	assert(not select(r))
	r=feed()
	r.core="0.0.1"
	assert(not select(r))
	r=feed()
	r.version, r.tag_name = current.version, "cn-v"..current.version
	assert(not select(r))
	for _, key in ipairs({"draft","prerelease"}) do
		r=feed()
		r[key]=true
		assert(not pcall(select,r))
	end
	for _, bad in ipairs({"99.1", "99.0.2-beta", "../bad","99.0.1?x","99.00.1"}) do
		r=feed()
		r.version, r.tag_name=bad,"cn-v"..bad
		assert(not pcall(select,r))
	end
	local index=windows and 2 or 1
	r=feed()
	r.assets[3-index].name="unrelated.zip"
	assert(not pcall(select,r))
	r=feed()
	r.assets[3-index].name=r.assets[index].name
	assert(not pcall(select,r))
	for _, mutate in ipairs({
		function(a) a.digest="sha256:"..("a"):rep(63) end,
		function(a) a.size=-1 end, function(a) a.state="new" end, function(a) a.name="other.zip" end,
	}) do
		r=feed()
		mutate(r.assets[index])
		assert(not pcall(select,r))
	end
	r=feed()
	table.insert(r.assets,r.assets[index])
	assert(not pcall(select,r))
	assert(not pcall(CN.selectPackage,encoded(feed()).."garbage",current.core))
	assert(CN.checkPackage(true) == windows)
	assert(CN.checkPackage(true) == windows and clock == 1)
	handler("")
	assert(CN.packageLabel() == "重试更新")
	CN.checkPackage(false)
	local late = handler
	now=38000
	CN.poll()
	assert(CN.packageLabel()=="重试更新")
	CN.checkPackage(false)
	late("")
	handler(encoded(feed()))
	assert(action == "prepare" and CN.packageLabel():find("0%%"))
	stage=1
	CN.poll()
	assert(CN.packageLabel()=="重试更新" and not fn)
	CN.checkPackage(false)
	handler(encoded(feed()))
	stage=2
	CN.poll()
	assert(CN.packageLabel():find("更新就绪") and not fn)
	assert(CN.checkPackage(true) and not fn)
	assert(CN.checkPackage(false) and fn and action=="prepare")
	assert(CN.checkPackage(false) and action=="prepare")
	fn()
	assert(action=="install" and CN.packageLabel()=="退出后更新")
	print(windows and "Windows" or "macOS", "分包、版本、完整性、超时重试、无强弹窗和退出安装通过")
end
