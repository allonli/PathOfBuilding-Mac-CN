"""真实窗口首次设置、读档、另存、重启、MCP 与本地更新入口。"""
import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path
import desktop
import matrix

parser = argparse.ArgumentParser()
parser.add_argument("--app", type=Path, default=matrix.ROOT / "app")
parser.add_argument("--handoff", type=Path, default=matrix.DEFAULT_HANDOFF)
args = parser.parse_args()
level, life, group = matrix.sample_expectations(args.handoff)


def rpc(app):
    packet = dict(jsonrpc="2.0", id=1, method="tools/call",params={"name":"get_build","arguments":{}})
    out = subprocess.check_output([str(app/"pob2-mcp.exe")], input=(json.dumps(packet)+"\n").encode(), cwd=app, timeout=10)
    return json.loads(out)


def drive(app):
    for marker in ["enabled", "restored", "disabled"]:
        passed = app / (marker+".ok")
        if (app/marker).exists() and not passed.exists():
            reply = rpc(app)
            if marker == "disabled":
                assert reply["error"]["code"] == -32002
            else:
                data = reply["result"]["structuredContent"]
                assert data["name"] == "剔骨 測試" and data["summary"]["Life"] == life
                assert data["mainSkill"] == "Eviscerate" and "notes" not in data
            passed.touch()


with tempfile.TemporaryDirectory(dir=matrix.HERE, prefix="reopen-") as tmp:
    app = Path(tmp) / "测试 包"
    desktop.copy_clean(args.app, app)
    saves = app / "Profile/Builds"
    saves.mkdir(exist_ok=True, parents=True)
    original = args.handoff / "fixtures/05.xml"
    shutil.copyfile(original, saves / "05.xml")
    test = (matrix.HERE / "restart.lua").read_text()
    (app / "test.lua").write_text(f"local level, life, group = {level}, {life}, {group}\n" + test)
    launch = app / "Launch.lua"
    entry = launch.read_text()
    try:
        for restart in ("false", "true"):
            launch.write_text(entry + '\nrestart='+restart+'\ndofile("test.lua")\n')
            desktop.run(app, timeout=60, step=drive)
            assert "FAIL" not in (app / "reopen.log").read_text()
            assert (saves / "剔骨 測試.xml").exists(), list(saves.iterdir())
            assert matrix.digest(saves / "05.xml") == matrix.digest(original)
        assert "PASS restart" in (app/"reopen.log").read_text()
        assert 'mcpEnabled="false"' in (app/"Profile/Settings.xml").read_text()
        screenshots = list((app / "SimpleGraphic/Screenshots").glob("*.jpg"))
        if screenshots:
            shutil.copyfile(screenshots[-1], matrix.HERE / "05-calcs.jpg")
    finally:
        if (app/"reopen.log").exists():
            print((app/"reopen.log").read_text())
            shutil.copyfile(app / "reopen.log", matrix.HERE / "restart.log")
