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

-- 只向系统 PowerShell 传入受限参数，路径中的中文由 CreateProcessW 保留。
function CN.runPackageHelper(action, selected)
    local folder = ffi.new("wchar_t[32768]")
    local n = api.GetModuleFileNameW(nil, folder, 32768)
    assert(n > 0 and n < 32768)
    while n > 0 and folder[n-1] ~= 92 do n = n - 1 end
    assert(n > 0)
    folder[n] = 0
    CN.packagePath = "cn/package-" .. selected.sha .. ".zip"
    local exe = assert(os.getenv("SystemRoot")) .. "\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"
    local cmd = ('"%s" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File ".\\Update-Package.ps1" -Action %s -Version %s -Sha256 %s -Size %d -OwnerPid %d'):format(
        exe, action, selected.version, selected.sha, selected.size, api.GetCurrentProcessId())
    local si, pi = ffi.new("CNUpdateStartup"), ffi.new("CNUpdateProcess")
    si.cb, si.flags, si.show = ffi.sizeof(si), 1, 0
    assert(api.CreateProcessW(wide(exe), wide(cmd), nil, nil, 0, 0x08000000, nil, folder, si, pi) ~= 0)
    api.CloseHandle(pi.thread)
    return pi.process
end

function CN.packageFinished(handle)
    local code = ffi.new("unsigned long[1]")
    local ok = api.GetExitCodeProcess(handle, code) ~= 0
    if ok and code[0] == 259 then return false end
    api.CloseHandle(handle)
    return true, ok and code[0] == 0
end

function CN.updateLabel()
    return CN.packageLabel() or ui("Check", "检查更新")
end

local nonce = os.getenv("POB_UPDATE_BOOT")
if nonce and #nonce == 32 and nonce:match("^[0-9a-f]+$") then
    function CN.confirmUpgrade()
        if launch.promptMsg then return end
        local marker = io.open("cn/boot-" .. nonce, "wb")
        if not marker then return end
        local written = marker:write(CN.version)
        if marker:close() and written then CN.confirmUpgrade = nil end
    end
end
