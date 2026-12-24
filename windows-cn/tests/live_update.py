"""联网核对真实窗口、更新器和退出后切换。仅供已构建官方当前版本时手动执行。"""
import argparse
import json
import msvcrt
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import uuid

import desktop
import matrix

sys.path.insert(0, str(matrix.ROOT))
import auto_update as updater
from win import switch

DRIVER = r'''
local frame = launch.OnFrame
local step = 0
local out = assert(io.open("../observed.txt", "a"))
local function write(s) out:write(s,"\n") out:flush() end
local function fail(s) write("FAIL "..s) Exit() end
function launch:ShowErrMsg(fmt,...) fail(string.format(fmt,...)) end
local last
local function tick()
    if not main or not main.modes or main.rareDB.loading then return end
    local label = CN.updateLabel()
    if last ~= label then write(label) last = label end
    if label == "重试更新" then fail(label) return end
    if step == 0 and label == "已是最新" then
        assert(not main.popups[1])
        write("CURRENT")
        Exit()
    elseif step == 0 and label == "可以更新" then
        main.controls.checkUpdate:Click()
        main.popups[1].controls.confirm:Click()
        step = 1
    elseif step == 1 and label == "退出后更新" then
        local close = main.popups[1].controls.close
        close:Click()
        local saved = assert(io.open("Profile/Builds/saved.txt","w"))
        assert(saved:write("before exit"))
        saved:close()
        write("WAITING")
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
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", type=Path, default=matrix.ROOT / "app")
    parser.add_argument("--handoff", type=Path, default=matrix.DEFAULT_HANDOFF)
    args = parser.parse_args()
    current = updater.meta(args.app)
    if updater.upstream.latest() != (current["core"], current["commit"]):
        raise RuntimeError("请使用上游当前版本的汉化构建测试")
    with tempfile.TemporaryDirectory(dir=matrix.HERE, prefix="live-") as tmp:
        root = Path(tmp)
        app = root / "汉化 版"
        store = root / ".汉化 版-updates"
        log = root / "observed.txt"
        def invoke(action):
            subprocess.run([sys.executable, "-X", "utf8", "-B", str(matrix.ROOT / "auto_update.py"),
                            "--app", str(app), "--handoff", str(args.handoff), "--action", action], check=True)
        def exercise(result):
            try:
                desktop.run(app, timeout=105)
            finally:
                # 窗口先退出，等更新子进程释放本次测试目录后再检查或清理。
                with (store / "run.lock").open("r+b") as lock:
                    for _ in range(180):
                        try:
                            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
                            break
                        except OSError:
                            time.sleep(.25)
                if (store / "error.log").exists():
                    print((store / "error.log").read_text("utf-8"))
                if log.exists():
                    print(log.read_text("utf-8"), flush=True)
            assert log.read_text("utf-8").splitlines()[-1] == result

        desktop.copy_clean(args.app, app)
        invoke("bind")
        (app / "Profile/language").write_text("zh\n", encoding="ascii")
        with (app / "Launch.lua").open("a",encoding="utf-8") as f:
            f.write("\n" + DRIVER)
        exercise("CURRENT")
        # 模拟已缓存同一构建、当前版本号偏旧。联网、确认及切换使用真实代码。
        updater.write(app / "cn/version.json", dict(current, core="0.28.0"))
        token = uuid.uuid4().hex
        candidate = root / (".pob2-ready-" + token)
        desktop.copy_clean(args.app, candidate)
        updater.write(store / "pending.json", dict(core=current["core"], commit=current["commit"],
                      id=token, sha256=updater.fingerprint(candidate)))
        exercise("WAITING")
        state = app / "cn/update-state.json"
        assert json.loads(state.read_bytes())["state"] == "installed"
        assert updater.meta(app) == current
        assert (app / "Profile/Builds/saved.txt").read_text() == "before exit"
        previous = root / json.loads((store / "rollback.json").read_bytes())["folder"]
        assert switch._snapshot(previous) == switch._snapshot(app)
        (app / "Profile/Builds/saved.txt").write_text("after install")
        latest = switch._snapshot(app)
        invoke("rollback")
        assert updater.meta(app)["core"] == "0.28.0" and latest == switch._snapshot(app)
        print("PASS 窗口联网检查、确认、正常退出、同路径切换、绑定及退出时资料保留、回退")


if __name__ == "__main__":
    main()
