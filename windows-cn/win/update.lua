-- 只启用本机明确绑定的更新器。英文核心的更新通道保持关闭。
local ffi, ui = require("ffi"), CN.ui
ffi.cdef[[
typedef struct {
    unsigned long cb;
    void *reserved, *desktop, *title;
    unsigned long coords[7], flags;
    unsigned short show, reserved2;
    void *reserved3, *inHandle, *outHandle, *errHandle;
} CNUpdateStartup;
typedef struct { void *process, *thread; unsigned long pid, tid; } CNUpdateProcess;
int __stdcall CreateProcessW(const wchar_t*, wchar_t*, void*, void*, int, unsigned long,
    void*, const wchar_t*, CNUpdateStartup*, CNUpdateProcess*);
int __stdcall MultiByteToWideChar(unsigned int, unsigned long, const char*, int, wchar_t*, int);
unsigned long __stdcall GetModuleFileNameW(void*, wchar_t*, unsigned long);
unsigned long __stdcall GetCurrentProcessId(void);
int __stdcall GetExitCodeProcess(void*, unsigned long*);
int __stdcall CloseHandle(void*);
]]
local api = ffi.C
local function wide(text)
    local buf = ffi.new("wchar_t[?]", #text + 1)
    assert(api.MultiByteToWideChar(65001, 8, text, #text, buf, #text) > 0)
    return buf
end

local function read(name)
    local f = io.open("cn/update-" .. name, "rb")
    if not f then return end
    local data = f:read(65537)
    f:close()
    return data or ""
end

local function decode(raw)
    if raw and #raw <= 65536 then
        local ok, data, pos, err = pcall(require("dkjson").decode, raw)
        if ok and not err and type(data) == "table" and not raw:find("%S", pos) then return data end
    end
end

local function launchHelper(binding, action)
    local cfg = assert(decode(binding))
    -- 路径必须是本机绝对路径。直接传给 CreateProcessW，不交给命令解释器。
    for field, name in pairs({ python="python.exe", script="auto_update.py" }) do
        local path = cfg[field]
        assert(type(path) == "string" and path:match("^%a:[/\\]") and not path:find('[%c"]'))
        assert(path:match("([^/\\]+)$"):lower() == name)
    end
    local folder = ffi.new("wchar_t[32768]")
    local n = api.GetModuleFileNameW(nil, folder, 32768)
    assert(n > 0 and n < 32768)
    while n > 0 and folder[n-1] ~= 92 do n = n - 1 end
    assert(n > 0)
    folder[n] = 0
    local cmd = ('"%s" -X utf8 -B "%s" --app . --action %s --pid %d'):format(
        cfg.python, cfg.script, action, api.GetCurrentProcessId())
    local si, pi = ffi.new("CNUpdateStartup"), ffi.new("CNUpdateProcess")
    si.cb, si.flags, si.show = ffi.sizeof(si), 1, 0
    assert(api.CreateProcessW(wide(cfg.python), wide(cmd), nil, nil, 0,
        0x08000000, nil, folder, si, pi) ~= 0)
    api.CloseHandle(pi.thread)
    return pi.process
end

local labels = {
    missing={"Manual update","手动更新"}, idle={"Check","检查更新"},
    checking={"Checking","检查中"}, building={"Building","构建中"}, testing={"Testing","测试中"},
    current={"Up to date","已是最新"}, ready={"Ready","可以更新"}, error={"Retry","重试更新"},
    waiting={"Exit to update","退出后更新"}, installed={"Updated","已更新"},
}
local state, version, process, operation, snapshot, popup = read("local.json") and "idle" or "missing", ""
local nextPoll = 0
function CN.updateLabel()
    return ui(unpack(labels[state]))
end

local function start(binding, action)
    snapshot = read("state.json")
    local ok, handle = pcall(launchHelper, binding, action)
    if not ok then state = "error" return end
    process, operation, state, nextPoll = handle, action, "checking", 0
end

local function details()
    local title = ui("Update","更新")
    if state == "missing" then
        main:OpenMessagePopup(CN.updateLabel(),
            ui("Verify the package before installing.", "请先核对完整压缩包的摘要。") .. "\n" ..
            ui("Save and close the app before updating.", "保存构筑并退出，再进行更新。") .. "\n" ..
            ui("See the guide for local setup and rollback.", "本机绑定、手动更新和回退步骤见程序目录。") ..
            "\n...\\UPDATE.md")
    elseif state == "ready" then
        local dialog = main:OpenConfirmPopup(title,
            ui("Version ready","版本已就绪") .. " " .. version .. "\n" ..
            ui("Install after saving and quitting?", "保存并正常退出后安装更新吗？"),
            ui("Install","确认安装"),function()
                start(read("local.json"), "install")
                details()
            end)
        dialog.controls[#dialog.controls].label = ui("Later","稍后")
        dialog.enterControl = nil
    elseif state == "waiting" then
        main:OpenMessagePopup(title, ui("Save your build and quit normally.", "请保存构筑并正常退出。") .. "\n" ..
            ui("The updater will keep a rollback copy.", "更新器将在退出后安装，并保留回退副本。"))
    elseif state == "error" then
        main:OpenMessagePopup(title, ui("Update failed. Check the connection and local setup.",
            "更新失败，请检查网络和本机绑定，再点击左下角重试。"))
    elseif process then
        popup = main:OpenMessagePopup(title, CN.updateLabel() .. "\n" ..
            ui("You can close this window and continue.", "可关闭此窗口，更新检查将在后台继续。"))
    else
        main:OpenMessagePopup(title, CN.updateLabel() .. " " .. version)
    end
end

function CN.checkUpdate(background)
    local binding = read("local.json")
    if background and (not binding or read("off")) then return end
    if not process and state ~= "waiting" then
        if not binding then state = "missing"
        elseif state ~= "ready" then start(binding, background and "auto" or "check") end
    end
    if not background then details() end
end

-- 沿用主界面的逐帧回调。后台检查只改变按钮，用户关掉进度框后不再弹窗。
local poll = CN.poll
function CN.poll()
    poll()
    if not process or GetTime() < nextPoll then return end
    nextPoll = GetTime() + 350
    local exitCode = ffi.new("unsigned long[1]")
    local running = api.GetExitCodeProcess(process, exitCode) ~= 0 and exitCode[0] == 259
    local raw = read("state.json")
    local data = decode(raw)
    local prior = state
    if not running then
        api.CloseHandle(process)
        process = nil
    end
    if data and labels[data.state] and (not running or raw ~= snapshot) then
        if not running or data.state ~= "ready" then
            state = data.state
            version = type(data.version) == "string" and data.version:match("^%d+%.%d+%.%d+$") or ""
        end
    end
    if not running and (exitCode[0] ~= 0 or state == "checking" or state == "testing" or state == "building"
            or (operation == "install" and state == "ready")) then state = "error" end
    if popup and (state ~= prior or not running) then
        if main.popups[1] == popup then
            main:ClosePopup()
            popup = nil
            details()
        else popup = nil end
    end
end
