-- 官方核心和双语版分开检查。只有通过发布检查的双平台清单才能选出本机安装包。
local json = require("dkjson")
local f = assert(io.open(CN.root .. "/release.json", "rb"))
local current = assert(json.decode(f:read("*a")))
f:close()
local base = "https://github.com/" .. current.repository .. "/releases/"
local filename = CN.windows and "PoB2-Bilingual-Windows-x64.zip" or "PoB2-Bilingual.zip"
local state, selected, process, deadline, pollAt = "idle", nil, nil, 0, 0
local generation = 0
local function number(text)
	if type(text) ~= "string" then return end
	local a,b,c = text:match("^(%d+)%.(%d+)%.(%d+)$")
	if not a or #a > 4 or #b > 4 or #c > 4 or text ~= ("%d.%d.%d"):format(a,b,c) then return end
	return tonumber(a)*100000000 + tonumber(b)*10000 + tonumber(c)
end

function CN.selectPackage(body, core)
	assert(type(body) == "string" and #body <= 65536)
	local feed, pos, err = json.decode(body)
	assert(not err and not body:find("%S",pos) and #feed == 1)
	local r = feed[1]
	assert(r.draft == false and r.prerelease == false and r.tag_name == "cn-v" .. r.version)
	assert(type(r.build) == "number" and r.build % 1 == 0 and r.build > 0)
	assert(type(r.localization) == "number" and r.localization % 1 == 0 and r.localization > 0 and r.localization <= r.build)
	if assert(number(r.version)) <= number(current.version) or r.build <= current.build then return end
	-- Mac 的核心更新由原版完成。只升核心时无需再下载几百兆的应用。
	if assert(number(r.core)) < assert(number(core)) then return end
	if not CN.windows and r.localization <= current.localization then return end
	assert(#r.assets == 2)
	local packages = {}
	for _, a in ipairs(r.assets) do
		assert(a.name == "PoB2-Bilingual.zip" or a.name == "PoB2-Bilingual-Windows-x64.zip")
		assert(not packages[a.name] and a.state == "uploaded" and a.size > 0 and a.size < 2^31 and a.size == math.floor(a.size))
		local sha = assert(a.digest:match("^sha256:([0-9a-f]+)$"))
		assert(#sha == 64)
		-- 远端字段不能指定下载位置。安装器只用内置仓库名、文件名和校验过的版本号。
		packages[a.name] = {version=r.version, sha=sha, size=a.size}
	end
	return assert(packages[filename])
end

local fetch = [[
	local url, proxy = ...
	local curl = require("lcurl.safe")
	local h = assert(curl.easy())
	assert(h:setopt_url(url))
	assert(h:setopt_followlocation(1))
	assert(h:setopt_maxredirs(6))
	assert(h:setopt_connecttimeout(10))
	assert(h:setopt_timeout(30))
	assert(h:setopt_useragent("PoB2-Bilingual"))
	-- 即使用户为交易服务关闭过验证，安装包清单也始终使用经过验证的 HTTPS。
	assert(h:setopt_ssl_verifypeer(1))
	assert(h:setopt_ssl_verifyhost(2))
	assert(h:setopt(curl.OPT_REDIR_PROTOCOLS, 2)) -- CURLPROTO_HTTPS
	if proxy and proxy ~= "" then h:setopt_proxy(proxy) end
	local body = ""
	h:setopt_writefunction(function(s)
		if #s + #body > 65536 then return false end
		body = body .. s
		return true
	end)
	local ok = h:perform()
	local code = h:getinfo(curl.INFO_RESPONSE_CODE)
	h:close()
	return ok and code == 200 and body or ""
]]
local function start(action)
	local ok, token = pcall(CN.runPackageHelper, action, selected)
	if not ok or not token then state = "error" return end
	process, state, pollAt = token, action, 0
end

local function offer()
	local dialog = main:OpenConfirmPopup(CN.ui("Bilingual update", "更新双语版"),
		CN.ui("Install after saving and quitting?", "保存并正常退出后安装更新吗？") .. " " .. selected.version,
		CN.ui("Install", "确认安装"), function()
			start("install")
			if state == "install" then
				main:OpenMessagePopup(CN.ui("Update","更新"),CN.ui("Save and quit normally to finish.", "请保存构筑并正常退出，安装完成后会自动重开。"))
			end
		end)
	dialog.controls[#dialog.controls].label = CN.ui("Later", "稍后")
	dialog.enterControl = nil
end

function CN.checkPackage(background)
	if CN.windows and background then
		local disabled = io.open("cn/update-off", "r")
		if disabled then disabled:close() return true end
	end
	if os.getenv("POB_SKIP_PACKAGE") == "1" then return CN.windows end
	if state == "ready" then
		if not background then offer() end
		return true
	end
	if process or state == "checking" then return CN.windows end
	generation = generation + 1
	local request = generation
	state, deadline = "checking", GetTime() + 35000
	local ok, id = pcall(LaunchSubScript, fetch, "", "", base .. "latest/download/PoB2-Bilingual.json", launch.proxyURL or "")
	if not ok or not id then state = "error" return CN.windows end
	launch:RegisterSubScript(id, function(body)
		if state ~= "checking" or request ~= generation then return end
		local valid, asset = pcall(CN.selectPackage, body, launch.versionNumber)
		if not valid then state = "error" return end
		if not asset then state = "current" return end
		selected = asset
		start("prepare")
	end)
	return CN.windows
end

local poll = CN.poll
function CN.poll()
	poll()
	if state == "checking" and GetTime() >= deadline then state = "error" end
	if not process or GetTime() < pollAt then return end
	pollAt = GetTime() + 350
	local done, ok = CN.packageFinished(process)
	if done then
		process = nil
		state = ok and state == "prepare" and "ready" or "error"
	end
end

function CN.packageLabel()
	if state == "ready" then return "^x50E050" .. CN.ui("Ready", "更新就绪", 133) end
	if state == "install" then return CN.ui("Quit to install", "退出后更新", 133) end
	if state == "prepare" then
		local file = io.open(CN.packagePath, "rb")
		local bytes = file and file:seek("end") or 0
		if file then file:close() end
		local percent = math.min(100, math.floor(bytes * 100 / selected.size))
		if percent == 100 then return CN.ui("Verifying", "校验中", 133) end
		return CN.ui("Downloading", "下载中", 96) .. " " .. percent .. "%"
	end
	if state == "error" then return CN.ui("Retry", "重试更新", 133) end
	if CN.windows then
		if state == "checking" then return CN.ui("Checking", "检查中", 133) end
		if state == "current" then return CN.ui("Up to date", "已是最新", 133) end
	end
end
