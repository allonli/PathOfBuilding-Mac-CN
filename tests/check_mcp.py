"""从原生设置启动和关闭 MCP，通过包内 stdio 客户端测试。可传一份本机已保存的构筑。"""
import json
import os
import plistlib
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET

from check_build import fixture
from check_window import ROOT, run


def check(app, home, build):
    env = dict(os.environ, HOME=str(home), POB_SKIP_UPDATE="1")
    helper = app / "Contents/MacOS/pob2-mcp"
    profile = home / "Library/Application Support/PathOfBuildingMacPoE2CN"
    profile.mkdir(parents=True)
    (profile / "language").write_text("zh\n")
    if build:
        (home / "build.xml").write_bytes(build)
    with (app / "Contents/Resources/src/mac_entry.lua").open("a") as f:
        f.write("\n" + (ROOT / "tests/mcp.native.lua").read_text())
    run("codesign", "--force", "--sign", "-", "--options", "runtime",
        "--entitlements", ROOT / "macos/entitlements.plist", app)

    def rpc(*lines):
        msg = "\n".join(line if isinstance(line, str) else json.dumps(line) for line in lines) + "\n"
        out = subprocess.check_output([helper], input=msg, text=True, env=env, timeout=60)
        for forbidden in ("fixture-only-secret", "private-whisper", "private-seller", "Unique ID:", "lastToken", "lastRefreshToken"):
            assert forbidden not in out, forbidden
        return [json.loads(line) for line in out.splitlines()]

    def request(i, method, **params):
        return dict(jsonrpc="2.0", id=i, method=method, params=params)

    def tool(i, name, **args):
        return request(i, "tools/call", name=name, arguments=args)

    def content(r):
        assert "result" in r and not r["result"]["isError"], r.get("error") or r["result"]["content"][0]["text"][:150]
        data = r["result"]["structuredContent"]
        assert data == json.loads(r["result"]["content"][0]["text"])
        return data

    def wait(name):
        start = time.monotonic()
        while not (home / name).exists():
            if (home / "failure").exists():
                raise AssertionError((home / "failure").read_text())
            assert process.poll() is None and time.monotonic() - start < 70, name
            time.sleep(0.1)

    ping = request("ping", "ping")
    assert rpc(ping)[0]["error"]["code"] == -32002
    for restart in (False, True):
        if restart:
            (home / "restart").touch()
        with (home / "run.log").open("w+") as log:
            process = subprocess.Popen([app / "Contents/MacOS/PoB2 Bilingual"], env=env, stdout=log, stderr=log)
            try:
                if not restart:
                    wait("enabled")
                    config = json.loads((home / "config.json").read_text())
                    assert Path(config["mcpServers"]["pob2"]["command"]).samefile(helper)
                    init, pong, info, bad, invalid, unknown, all_data, stats, denied = rpc(
                        request(0, "initialize", protocolVersion="2025-06-18"),
                        dict(jsonrpc="2.0", method="notifications/initialized"), ping,
                        request(1, "tools/list"), "{", tool(2, "get_build", section="import"),
                        request(3, "arbitrary"), tool(4, "get_build", section="all"),
                        tool(5, "trade_stats", text="最大生命", type="explicit"), tool(6, "trade_leagues"))
                    assert init["id"] == 0 and init["result"]["protocolVersion"] == "2025-06-18"
                    package = plistlib.loads((app / "Contents/Info.plist").read_bytes())
                    assert init["result"]["serverInfo"]["version"] == package["CFBundleShortVersionString"]
                    assert pong["result"] == {} and pong["id"] == "ping"
                    assert {t["name"] for t in info["result"]["tools"]} == {"get_build","trade_stats","trade_search","trade_leagues"}
                    assert [r["error"]["code"] for r in (bad, invalid, unknown)] == [-32700, -32602, -32601]
                    bd = content(all_data)
                    assert "Life" in bd["stats"] and set(bd) >= {"tree","items","skills","config","calcs","party"}
                    assert "warnings" in bd and "SpiritUnreserved" in bd["summary"]
                    assert "notes" not in bd
                    if build:
                        xml = ET.fromstring(build)
                        assert "calculationWeaponSet" in bd and "ReqStr" in bd["summary"]
                        assert len(bd["items"]["Item"]) == len(xml.findall("./Items/Item"))
                        assert bd["level"] == int(xml.find("Build").get("level"))
                    assert content(stats)["total"] and denied["result"]["isError"]
                    (home / "auth").touch()
                    wait("signed")
                    query = dict(status={"option":"online"}, stats=[])
                    args = dict(league="Conquerors of Wraeclast", query=query, slot="Ring 1", limit=2, offset=1)
                    leagues, over, empty, listing = rpc(tool(7, "trade_leagues"),
                        tool(8,"trade_search",league="Standard",query=query,limit=11),
                        tool(9,"trade_search",league=args["league"],query=dict(query,name="empty")),
                        tool(10,"trade_search",**args))
                    assert content(leagues)["leagues"][0]["zh"] == "瓦尔克拉斯征服者"
                    assert over["error"]["code"] == -32602 and content(empty)["items"] == []
                    result = content(listing)
                    assert result["total"] == 3 and len(result["items"]) == 1
                    item = result["items"][0]
                    assert item["price"]["zh"] == "神圣石" and item["preview"]["compatible"]
                    assert item["properties"][1] == {"name":"Level","values":["18"]}
                    assert "Implicits: 2\nGrants Skill: Raise Shield\nGrants Skill: Level 18 Cast on Block\n+50 to maximum Life" in item["item"]
                    assert "Life" in item["preview"]["summary"]
                    (home / "finish").touch()
                    wait("verified")
                else:
                    wait("restored")
                    assert rpc(ping)[0]["result"] == {}
                    (home / "disable").touch()
                    wait("disabled")
                    assert rpc(ping)[0]["error"]["code"] == -32002
                    (home / "quit").touch()
                assert process.wait(15) == 0
                assert not (home / "failure").exists()
            except Exception:
                log.seek(0)
                print(log.read()[-1000:])
                raise
            finally:
                if process.poll() is None:
                    process.terminate()
                    process.wait(10)
    print("MCP 原生设置、取消、保存、复制、重启、停用、构筑只读、词条查询、授权失败、交易和单件试穿通过。")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir="/tmp") as tmp:
        folder = Path(tmp)
        run("ditto", "-x", "-k", ROOT / "build-cn/PoB2-Bilingual.zip", folder)
        app = folder / "PoB2 Bilingual.app"
        run("codesign", "--verify", "--deep", "--strict", app)
        check(app, folder / "home", fixture(Path(sys.argv[1])) if len(sys.argv) > 1 else None)
