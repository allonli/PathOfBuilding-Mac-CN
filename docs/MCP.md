# 从 AI 客户端读取 PoB2 Bilingual

适用于统一版的 Windows x64 和 Mac Apple Silicon 安装包。支持国际服。内置客户端走 [MCP stdio](https://modelcontextprotocol.io/specification/2025-11-25/basic/transports)，按行收发 UTF-8 JSON-RPC 2.0 消息。无需另装 Python、Node 或配置服务密钥。

## 连接

1. 在本机打开双语版和要分析的构筑。按 F8 打开设置，勾选「MCP 只读接口」，点击「复制 MCP 配置」并保存。取消不生效。
2. 在可信客户端的 MCP 配置中合并刚复制的 `pob2` 条目。已有其他服务时保留它们。程序路径取决于安装位置，移动应用后请重新复制。
3. 保持应用运行，重新连接客户端。让它调用 `get_build`，对照构筑标题、等级、主技能、武器组、生命和抗性。要查价格，先在装备页的交易搜索窗口完成国际服授权。
4. 用完可取消勾选并保存。关闭接口会断开当前连接，重启应用沿用保存的状态。

```json
{
  "mcpServers": {
    "pob2": {
      "command": "/Applications/PoB2 Bilingual.app/Contents/MacOS/pob2-mcp",
      "args": []
    }
  }
}
```

ChatGPT 云端无法直接启动本机路径。适用的工作区可按 [OpenAI 连接指南](https://developers.openai.com/apps-sdk/deploy/connect-chatgpt/) 配置 Secure MCP Tunnel 并指向本地 stdio 命令。应用不会自动开隧道或上传构筑。

Windows 请使用程序复制出的 `pob2-mcp.exe` 完整路径。PowerShell 命令见 [Windows 连接说明](../windows/win/mcp/README.md)。上面的配置示例适用于 Mac。

**访问范围**　默认关闭。开启后，同一系统用户下的本地进程可通过私有 Unix 套接字（Mac）或命名管道（Windows）读取当前构筑，发起使用现有 PoB 授权的交易查询。没有对外监听的 TCP 端口。构筑标题、技能标签、装备及自定义词缀可能含个人信息。连接到模型后，客户端可能将工具结果发往其模型服务，请只连接可信工具。授权信息、账号导入记录、卖家账号、密语和交易链接历史均不作为返回字段。没有改档、下单、发密语、执行脚本或任意网络请求的工具。第三方物品文本只作为数据处理。

## 工具与数据

每个工具成功时都返回相同的 `structuredContent` 和可独立解析的 `content[0].text` JSON 文本。数字沿用 PoB 单位。物品和技能使用核心的英文标识，便于不同语言下比对。

| 工具 | 参数 | 返回 |
| --- | --- | --- |
| `get_build` | 可选 `section` | 当前构筑、主技能、主面板摘要和指定数据，包含已计算的未保存更改 |
| `trade_stats` | `text`，可选 `type`、`limit` 1–50、`offset` | 本地词条 ID、原文、类别及可用简繁译文。可按 ID、英文或已收录的中文词条片段查询 |
| `trade_leagues` | 空对象 | 当前国际服交易赛季 ID 及本地名称 |
| `trade_search` | `league`、`query`，可选 `sort`、`limit` 1–10、`offset` 0–90、`slot` | 查询编号、网站链接、总数和一页挂牌。指定部位时附单件替换前后摘要 |

| `section` | 说明 |
| --- | --- |
| `overview` | 默认。等级、职业、升华、主技能组、有效等级、武器组、主要伤害、生存、精魂、属性需求和构筑警告 |
| `stats` | 主面板输出，包括主副手、召唤物及可用的技能秒伤条目 |
| `items` | 所有装备组、部位、镶嵌物、物品文本、变体和交易评分权重。用 `ItemSet[].Slot[].itemId` 对应 `Item[].id` |
| `skills` | 所有技能组、启用状态、武器组、宝石等级、品质及辅助 |
| `tree` | 天赋方案、专精、珠宝、当前已分配节点及其武器组 |
| `config` | 各配置组、条件、敌人、占位数值和自定义词缀 |
| `calcs` | 计算页的独立输入、选中的技能计算结果。可能与主面板配置不同 |
| `party` | 组队页的队友与敌人效果输入 |
| `all` | 上述全部，适合本地存档分析。客户端限制单次结果大小时按分区请求 |
| `notes` | 单独请求当前笔记，汇总默认排除 |

分区复用 PoB 的存档字段名，子节点按类型分组为数组，存档属性通常是字符串。摘要和计算值直接取自引擎，非有限值可能是 `null` 或无穷标记。不要把缺少的值当成零。对多次读取，先核对构筑名、武器组和计算修订号 `revision`。

0.4.1 起，`weaponSet` 是装备页选择，`calculationWeaponSet` 是主技能实际用于计算的武器组。技能限定在某一组时两者可能不同。核对 `effectiveGemLevel`、`warnings`、`SpiritUnreserved` 以及 `ReqStr`、`ReqDex`、`ReqInt`，再比较 `AverageBurstHits`、`AverageBurstDamage` 与 `CombinedDPS`。技能按序列消耗资源时，面板的每秒消耗可能按单次打击频率计算。

## 交易查询格式

双语版 1.0.2 内置 PoB 0.28.1。核心增量更新后，交易请求以当前运行版本的 `TradeQueryRequests`、`TradeQueryGenerator`、`TradeHelpers` 和 `Data/TradeSiteStats` 为准。交易站内部格式可能变化，详见 [GGG 开发者文档与使用限制](https://www.pathofexile.com/developer/docs)。这里复用 PoB 的交易集成，不提供可独立调用的外部凭据。

以下为 PoB 访问 `https://www.pathofexile.com` 时的请求和字段映射。AI 客户端只需调用上面的 MCP 工具。授权和限流由 PoB 处理。

| PoB 操作 | 方法与相对路径 | 站点输入与响应 | MCP 映射 |
| --- | --- | --- | --- |
| `FetchLeagues` | `GET /api/trade2/data/leagues` | 取 `result[]` 中 `realm` 为 `poe2` 的赛季 | `trade_leagues` 返回的 `leagues[].id` 是查询用的英文原值 |
| `PerformSearch` | `POST /api/trade2/search/poe2/{league}` | 请求体为 `{"query":{…},"sort":{…}}`，返回 `id`、`total` 和按排序排列的挂牌 ID 数组 `result[]` | `trade_search` 使用独立的 `league` 参数，默认按标价升序，按 `offset`、`limit` 选取 ID |
| `FetchResults` | `GET /api/trade2/fetch/{ids}?query={id}` | `ids` 为逗号分隔的挂牌 ID，每批最多 10 件。`id` 为上一步的查询编号。取 `result[].item` 与 `result[].listing.price` 等字段 | `trade_search` 一次返回查询编号、网站链接、总数及 `items[]`，含 `id`、`indexed`、`price`、PoB 物品文本 `item` 及可选的单件试穿 `preview` |

赛季名在 URL 路径中按 UTF-8 百分号编码，空格写成 `%20`。浏览器链接格式为 `/trade2/search/poe2/{league}/{id}`。链接指向筛选结果，商品下架后同一链接的结果会改变。MCP 不返回卖家或密语。

0.4.1 起，有数据时还返回 `properties`、`requirements` 和 `stackSize`。宝石请按 `properties` 中的等级和品质核对，另查 `requirements` 的角色需求等级与物品文本内的辅助孔。成堆标价要结合数量判断。

0.4.2 起，`item` 文本的固定词缀包含交易站 `grantedSkills` 中的技能和等级，例如 `Grants Skill: Level 18 Feasting Blade`。没有等级的技能也会保留。试穿属于单件计算，切换武器组和重新链接辅助后的结果仍需在副本中核对。

先用 `trade_leagues` 确认赛季，再用 `trade_stats` 确认词条。以下示例在指定赛季搜索需求等级不超过 81、最大生命至少 100、混沌抗性至少 20%、标价不超过 5 神圣石的非传奇胸甲。示例只是筛选条件，不代表有货。按需替换赛季。

```json
{
  "jsonrpc": "2.0",
  "id": 5,
  "method": "tools/call",
  "params": {
    "name": "trade_search",
    "arguments": {
      "league": "Conquerors of Wraeclast",
      "slot": "Body Armour",
      "limit": 5,
      "offset": 0,
      "query": {
        "status": {"option": "securable"},
        "filters": {
          "type_filters": {"filters": {"category": {"option": "armour.chest"}, "rarity": {"option": "nonunique"}}},
          "req_filters": {"filters": {"lvl": {"max": 81}}},
          "trade_filters": {"filters": {"price": {"option": "divine", "max": 5}}}
        },
        "stats": [{"type": "and", "filters": [
          {"id": "explicit.stat_3299347043", "value": {"min": 100}},
          {"id": "explicit.stat_2923486259", "value": {"min": 20}}
        ]}]
      },
      "sort": {"price": "asc"}
    }
  }
}
```

`slot` 取自当前装备组中的英文部位名，仅控制本地试穿。网站搜索部位仍由 `category` 控制。服务端返回的标价以 `price.amount` 和 `price.currency` 为准，`zh`、`tw` 仅用于显示。不要直接相加不同通货。挂牌可能随时失效，`total` 包含未取回的条目，已下架或无价格的条目可能缺失。返回链接可重新核对。单件预览使用 PoB 现有替换计算器，`compatible` 表示部位适配，仍须检查等级、属性需求、精魂、插槽、条件覆盖和多件联动。比较多个物品时应在构筑副本中完整复算。

## 终端自检与恢复

先按上文开启并保存。每条请求单独一行，单行上限 64 KiB。普通 MCP 客户端自行完成初始化。

```sh
"/Applications/PoB2 Bilingual.app/Contents/MacOS/pob2-mcp" <<'JSON'
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","capabilities":{},"clientInfo":{"name":"check","version":"1"}}}
{"jsonrpc":"2.0","method":"notifications/initialized"}
{"jsonrpc":"2.0","id":2,"method":"tools/list"}
{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"get_build","arguments":{"section":"overview"}}}
{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"trade_stats","arguments":{"text":"混沌抗性","type":"explicit","limit":3}}}
JSON
```

- 出现 `-32002` 时检查双语版是否运行、设置是否已保存，关闭重复实例后重试。切换构筑途中请等计算结束。
- 出现 `-32602` 时根据 `tools/list` 修正工具名和参数。工具执行失败会返回 `isError: true`，未授权请回交易窗口重新登录。
- 查询期间切换构筑会使当前请求失效。遵守 PoB 的速率限制和返回的等待时间。单次交易等待约 35 秒，超时后稍后重试。结果为空时先核对赛季、物品类型、词条与价格单位。
