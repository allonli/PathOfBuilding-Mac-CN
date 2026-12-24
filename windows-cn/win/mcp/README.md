# Windows 本机只读 MCP

打开构筑，按 F8 进入设置。默认不勾选“MCP 只读接口”。首次尝试可以勾选后取消，再打开设置核对状态。勾选、复制 MCP 配置并保存后，把生成的 `mcpServers.pob2` 条目加入可信客户端。程序位置变化时需要重新复制。关闭时取消勾选并保存，重启后沿用保存的选择。

`pob2-mcp.exe` 使用 .NET Framework 4.x，在 stdin、stdout 逐行交换 UTF-8 JSON-RPC。进程只连接本机当前用户的命名管道，不监听 TCP 端口。一次请求上限为 64 KiB。同一 Windows 用户的其他进程在开启期间也能访问此接口。工具返回的构筑、物品和自定义名称可能包含私人资料。客户端如何处理结果由它自己的设置决定。

从已解压的程序根目录运行以下 PowerShell 命令验证读取。应用需保持运行，且同时只能有一个实例启用接口。

```powershell
@'
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"check","version":"1"}}}
{"jsonrpc":"2.0","method":"notifications/initialized"}
{"jsonrpc":"2.0","id":2,"method":"tools/list"}
{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"get_build","arguments":{"section":"overview"}}}
'@ | .\pob2-mcp.exe
```

核对当前构筑的等级、主技能和生命。停用后重试应得到 `-32002`。开启时遇到该错误，先确认设置已保存、程序仍在运行，检查是否有其他副本占用管道。缺文件时请重新解压完整包。

- `get_build` 读取当前构筑，包括未保存变更。默认和 `all` 排除笔记，只有明确请求 `notes` 才会读取笔记。
- `trade_stats` 离线检索词缀。用 `tools/list` 核对支持的参数。
- `trade_leagues`、`trade_search` 复用 PoB 国际服授权和限速。指定 `slot` 时逐件试穿。只查询，不购买或发送私信。网络错误或授权失效时先在应用交易页确认状态。

在源码目录运行 `python -X utf8 -B tests/mcp.py --app app`。测试使用隔离的 05 构筑、真实 Windows 程序间通信和 PoB 核心。图形回调用 HeadlessWrapper 模拟，交易响应使用交接包离线样例，不依赖真实账号。
