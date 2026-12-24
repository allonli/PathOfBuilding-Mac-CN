"""真实窗口配合本地模拟更新器。工作副本不含用户资料或既有绑定。"""
import json
from pathlib import Path
import shutil
import sys
import tempfile
import desktop

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
HELPER = r'''
import os, sys, time, json
from pathlib import Path
assert sys.flags.utf8_mode and sys.dont_write_bytecode
assert sys.argv[1:4] == ["--app", ".", "--action"]
assert sys.argv[5] == "--pid" and int(sys.argv[6]) == os.getppid()
action = sys.argv[4]
path = Path("actions.txt")
with path.open("a") as f:
    f.write(action + "\n")
def output(state):
    tmp = Path("cn/status.tmp")
    tmp.write_text(json.dumps(dict(state=state, version="0.28.1")))
    tmp.replace("cn/update-state.json")
if action == "auto":
    output("current")
elif action == "check" and path.read_text().count("check") == 1:
    output("error")
    sys.exit(1)
elif action == "check":
    output("building")
    time.sleep(0.85)
    output("testing")
    time.sleep(0.85)
    output("ready")
elif action == "install":
    output("waiting")
'''
DRIVER = r'''
local frame = launch.OnFrame
local log = assert(io.open("events.txt","w"))
local function write(s) log:write(s,"\n") log:flush() end
local function fail(s) write("FAIL "..s) Exit() end
function launch:ShowErrMsg(fmt,...) fail(string.format(fmt,...)) end
function launch:DownloadPage() error("禁止联网") end
local step, prior = 0
local function tick()
    local b=main and main.modes and main.modes.BUILD
    if not b or not b.controls or not b.controls.modeCalcs or main.rareDB.loading then return end
    local label = CN.updateLabel()
    if label ~= prior then write(label) prior = label end
    local button, popup = main.controls.checkUpdate, main.popups[1]
    if step == 0 and label == "已是最新" then
        assert(not popup)
        assert(io.open("cn/update-off", "w")):close()
        launch:CheckForUpdate(true)
        assert(CN.updateLabel() == label)
        assert(os.remove("cn/update-off"))
        button:Click()
        assert(main.popups[1])
        step = 1
    elseif step == 1 and label == "重试更新" then
        popup.controls.close:Click()
        button:Click()
        step = 2
    elseif step == 2 and label == "可以更新" then
        assert(popup.controls.confirm)
        assert(popup.controls[#popup.controls].label == "稍后")
        popup.controls[#popup.controls]:Click()
        assert(not main.popups[1])
        step = 3
    elseif step == 3 then
        button:Click()
        assert(main.popups[1].controls[1].label:find("0.28.1",1,true))
        main.popups[1].controls.confirm:Click()
        step = 4
    elseif step == 4 and label == "退出后更新" then
        assert(popup.controls[1].label:find("保存构筑"))
        popup.controls.close:Click()
        step = 5
    elseif step == 5 then
        assert(not popup)
        write("PASS")
        Exit()
    end
end
function launch:OnFrame()
    frame(self)
    local ok,err=xpcall(tick,debug.traceback)
    if not ok then fail(err) end
end
'''

def main():
    with tempfile.TemporaryDirectory(dir=HERE, prefix="update-window-") as tmp:
        root = Path(tmp) / "测试 空格"
        app = root / "双语版"
        source = Path(sys.argv[1]) if len(sys.argv)>1 else ROOT / "app"
        desktop.copy_clean(source, app)
        (app / "Profile/language").write_text("zh\n")
        helper = root / "auto_update.py"
        helper.write_text(HELPER, encoding="utf-8")
        cfg = {"python": sys.executable, "script": str(helper)}
        (app / "cn/update-local.json").write_text(json.dumps(cfg,ensure_ascii=False),encoding="utf-8")
        shutil.copyfile(ROOT / "win/update.lua", app / "cn/update.lua")
        with (app / "Launch.lua").open("a",encoding="utf-8") as file:
            file.write("\n"+DRIVER)
        events, actions = app / "events.txt", app / "actions.txt"
        try:
            desktop.run(app,timeout=35)
        finally:
            for path in [events, actions]:
                if path.exists():
                    print(path.name, path.read_text(encoding="utf-8"))
        assert events.read_text(encoding="utf-8").splitlines()[-1] == "PASS"
        assert actions.read_text().splitlines() == ["auto","check","check","install"]

if __name__ == "__main__":
    main()
