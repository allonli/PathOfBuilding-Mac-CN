"""用真实 Windows stdio、命名管道与隔离核心验证只读接口。交易响应离线回放。"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import xml.etree.ElementTree as ET

import matrix


def request(number, method, **params):
    return dict(jsonrpc="2.0", id=number, method=method, params=params)


def tool(number, name, **args):
    return request(number, "tools/call", name=name, arguments=args)


def content(reply):
    assert "result" in reply and not reply["result"]["isError"], str(reply)[:180]
    value = reply["result"]["structuredContent"]
    assert value == json.loads(reply["result"]["content"][0]["text"])
    return value


def check(app, handoff, folder):
    work = matrix.stage(app, folder, "both")
    for name in ("pob2rpc.dll", "pob2-mcp.exe"):
        shutil.copyfile(app / name, work / name)
    client = work / "pob2-mcp.exe"
    fixture = handoff / "fixtures/05.xml"
    level, life, _ = matrix.sample_expectations(handoff)
    source_hash = matrix.digest(fixture)
    shutil.copyfile(fixture, folder / "build.xml")
    # 复用原生测试中同一批交互、赛季和挂牌响应，只替换宿主事件循环。
    original = (matrix.SOURCE / "tests/mcp.native.lua").read_text("utf-8")
    helpers = original[:original.index("local frame, state, before")]
    script = "\n".join((matrix.bootstrap(handoff),
                        (handoff / "fixtures/measure.lua").read_text("utf-8"),
                        helpers.replace('os.getenv("HOME") .. "/"', '"./"'),
                        (matrix.HERE / "mcp/host.lua").read_text("utf-8")))

    def rpc(*requests):
        lines = "".join((r if isinstance(r, str) else json.dumps(r, ensure_ascii=False)) + "\n" for r in requests)
        raw = subprocess.check_output([str(client)], input=lines.encode(), cwd=work, timeout=55).decode()
        for term in ("fixture-only-secret", "private-seller", "private-whisper", "Unique ID:",
                     "lastRefreshToken", "lastToken"):
            assert term not in raw, term
        return [json.loads(line) for line in raw.splitlines()]

    def wait(marker):
        start = time.monotonic()
        while not (work / marker).exists():
            if host.done():
                raise RuntimeError(f"{marker} 前宿主已退出 {host.result()}")
            if time.monotonic() - start > 65:
                raise TimeoutError(marker)
            time.sleep(0.04)

    def saved():
        return ET.parse(work / "Profile/Settings.xml").find("Misc").attrib["mcpEnabled"]

    ping = request("ping", "ping")
    assert rpc(ping)[0]["error"]["code"] == -32002, "请先关闭其他双语版的 MCP"
    with ThreadPoolExecutor(max_workers=1) as pool:
        try:
            host = pool.submit(matrix.run, work, script)
            wait("cancelled")
            assert rpc(ping)[0]["error"]["code"] == -32002
            (work / "enable").touch()
            wait("enabled")
            config = json.loads((work / "config.json").read_text("utf-8"))
            assert Path(config["mcpServers"]["pob2"]["command"]).samefile(client)
            assert saved() == "true"
            init, pong, info, bad, invalid, unknown, all_data, stats, denied, big = rpc(
                request(0, "initialize", protocolVersion="2025-06-18"),
                dict(jsonrpc="2.0", method="notifications/initialized"), ping, request(1, "tools/list"),
                "{", tool(2, "get_build", section="import"), request(3, "arbitrary"),
                tool(4, "get_build", section="all"), tool(5, "trade_stats", text="最大生命", type="explicit"),
                tool(6, "trade_leagues"), "X"*65537)
            assert init["result"]["protocolVersion"] == "2025-06-18"
            assert pong["id"] == "ping" and pong["result"] == {}
            assert {x["name"] for x in info["result"]["tools"]} == {
                "get_build", "trade_stats", "trade_search", "trade_leagues"}
            assert [x["error"]["code"] for x in (bad, invalid, unknown, big)] == [-32700, -32602, -32601, -32002]
            data = content(all_data)
            assert {"tree", "items", "skills", "config", "calcs", "party"} <= set(data)
            assert data["name"] == "试剑" and data["level"] == level
            assert len(data["items"]["Item"]) == len(ET.parse(fixture).findall("./Items/Item"))
            assert "notes" not in data and data["summary"]["Life"] == life
            assert content(stats)["total"] and denied["result"]["isError"]
            print("PASS 默认关闭、取消、保存、复制配置、协议及参数校验、构筑只读、词条和未授权错误",
                  data["mainSkill"], data["summary"]["Life"], flush=True)
            (work / "auth").touch()
            wait("signed")
            errors = rpc(*(tool(f"recovery-{i}", "trade_leagues") for i in range(3)))
            assert len(errors) == 3
            for reply, part in zip(errors, ("Sign in", "rate limited", "failed")):
                assert reply["result"]["isError"] and part in reply["result"]["content"][0]["text"]
            query = dict(status={"option": "online"}, stats=[])
            league = "Conquerors of Wraeclast"
            leagues, over, empty, listing = rpc(
                tool(7, "trade_leagues"), tool(8, "trade_search", league="Standard", query=query, limit=11),
                tool(9, "trade_search", league=league, query=dict(query, name="empty")),
                tool(10, "trade_search", league=league, query=query, slot="Ring 1", limit=2, offset=1))
            assert content(leagues)["leagues"][0]["zh"] == "瓦尔克拉斯征服者"
            assert over["error"]["code"] == -32602 and content(empty)["items"] == []
            result = content(listing)
            assert result["total"] == 3 and len(result["items"]) == 1
            item = result["items"][0]
            assert item["price"]["zh"] == "神圣石" and item["price"]["tw"] == "神聖石"
            assert item["preview"]["compatible"] and "Life" in item["preview"]["summary"]
            assert item["properties"][1] == {"name": "Level", "values": ["18"]}
            assert "Implicits: 2\nGrants Skill: Raise Shield\nGrants Skill: Level 18 Cast on Block\n+50 to maximum Life" in item["item"]
            (work / "finish").touch()
            host.result(timeout=10)
            assert (work / "verified").exists()
            print("PASS 401、429、异常响应后恢复，赛季、空结果、交易列表、下架、单件试穿和 XML 一致性，交易使用离线响应", flush=True)
            (work / "restart").touch()
            host = pool.submit(matrix.run, work, script)
            wait("restored")
            assert rpc(ping)[0]["result"] == {}
            (work / "disable").touch()
            wait("disabled")
            assert saved() == "false"
            assert rpc(tool(11, "get_build"))[0]["error"]["code"] == -32002
            (work / "quit").touch()
            host.result(timeout=10)
        finally:
            (work / "abort").touch()
    assert matrix.digest(fixture) == source_hash
    print("PASS 重启恢复、停用后拒绝读档、原始 05.xml 未改，图形回调使用 HeadlessWrapper")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", type=Path, default=matrix.ROOT / "app")
    parser.add_argument("--handoff", type=Path, default=matrix.DEFAULT_HANDOFF)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(dir=matrix.HERE, prefix="mcp-") as tmp:
        check(args.app.resolve(), args.handoff.resolve(), Path(tmp))
