-- 运行在独立 PoB LuaJIT 进程。只调用 PoB 的控件方法，不向桌面发送输入。
local ffi = require("ffi")
ffi.cdef[[void Sleep(unsigned long millis);]]
local function wait(name)
    for i = 1, 12000 do
        if ready(name) then return end
        if ready("abort") then error("客户端测试中断") end
        CN.pollMcp(main)
        ffi.C.Sleep(5)
    end
    error("超时 " .. name)
end
if ready("restart") then
    local c = options()
    assert(main.mcpEnabled and c.mcp.state, "设置未恢复")
    c.cancel:Click()
    marker("restored")
    wait("disable")
    c = options()
    toggle(c.mcp)
    c.save:Click()
    assert(not main.mcpEnabled)
    marker("disabled")
    wait("quit")
else
    local c = options()
    assert(not c.mcp.state and not main.mcpEnabled, "默认状态应为关闭")
    toggle(c.mcp)
    assert(c.mcp.state and not main.mcpEnabled)
    c.cancel:Click()
    c = options()
    assert(not c.mcp.state and not main.mcpEnabled)
    -- 模拟复制时缺少客户端，以及保存设置失败。两次操作均应回到关闭状态。
    local config = CN.mcpConfig
    CN.mcpConfig = function() error("missing client") end
    c.mcpCopy:Click()
    CN.mcpConfig = config
    main.popups[1].controls.close:Click()
    toggle(c.mcp)
    local save = main.SaveSettings
    main.SaveSettings = function() return true end
    c.save:Click()
    main.SaveSettings = save
    assert(not main.mcpEnabled)
    main.popups[1].controls.close:Click()
    c = options()
    assert(not c.mcp.state)
    marker("cancelled")
    wait("enable")
    toggle(c.mcp)
    Copy = function(value) marker("config.json", value) end
    c.mcpCopy:Click()
    c.save:Click()
    assert(main.mcpEnabled and not main.popups[1])
    local before = b:SaveDB("fixture")
    marker("enabled")
    wait("auth")
    offlineTrade()
    -- 先回放过期、限流和异常正文，再恢复成功响应，确认错误不会阻塞下一次请求。
    local download = launch.DownloadPage
    local failures = 0
    function launch:DownloadPage(url, callback, params)
        if url:find("data/leagues", 1, true) then
            failures = failures + 1
            if failures == 1 then return callback({}, "Response code: 401") end
            if failures == 2 then return callback({}, "Response code: 429") end
            if failures == 3 then return callback({body="{"}) end
        end
        return download(self, url, callback, params)
    end
    marker("signed")
    wait("finish")
    main.api.authToken = nil
    assert(before == b:SaveDB("fixture"), "读取或估价修改了构筑")
    marker("verified")
end
CN.enableMcp(false)
