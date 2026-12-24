"""本机独立更新。只在隔离目录构建和验收，用户确认并正常退出后才切换。"""
import argparse
import json
import hashlib
import msvcrt
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import traceback
import uuid

import build
from win import upstream

ROOT = build.ROOT


def version(value):
    if not isinstance(value, str) or not re.fullmatch(r"[0-9]{1,5}\.[0-9]{1,5}\.[0-9]{1,5}", value):
        raise ValueError("版本格式异常")
    return tuple(map(int, value.split(".")))


def meta(folder):
    data = json.loads((folder / "cn/version.json").read_bytes())
    if data["channel"] != "windows-private":
        raise ValueError("仅支持 Windows 汉化版")
    version(data["core"])
    return data


def write(path, data):
    temp = path.with_suffix("." + uuid.uuid4().hex + ".tmp")
    try:
        temp.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
        # Lua 短暂读取文件时 Windows 可能拒绝原子替换。
        for attempt in range(10):
            try:
                temp.replace(path)
                return
            except PermissionError:
                if attempt == 9:
                    raise
                time.sleep(.05)
    finally:
        temp.unlink(missing_ok=True)


def state(app, stage, core):
    write(app / "cn/update-state.json", {"state": stage, "version": core})
    print(stage, core, flush=True)


def fingerprint(folder):
    # 后台验收与确认安装之间可能隔几天，安装前再次检查整个目录。
    result = hashlib.sha256()
    for p in sorted(folder.rglob("*")):
        if p.lstat().st_file_attributes & 0x400:
            raise ValueError("候选目录中存在重解析点")
        if p.is_file():
            result.update(p.relative_to(folder).as_posix().encode() + b"\0")
            result.update(bytes.fromhex(build.digest(p)))
    return result.hexdigest()


def verify(candidate, baseline, handoff, reports):
    reports.mkdir()
    def run(test, *options):
        cmd = [sys.executable, "-E", "-X", "utf8", "-B", str(ROOT / "tests" / test),
               "--app", str(candidate), "--handoff", str(handoff), *map(str, options)]
        with (reports / "run.log").open("ab") as log:
            subprocess.run(cmd, cwd=ROOT, check=True, timeout=1200, stdout=log,
                           stderr=subprocess.STDOUT, creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS)
    for name, flags in [("matrix", ()), ("suite", ("--suite",))]:
        report = reports / (name + ".json")
        run("matrix.py", "--base", baseline, "--report", report, *flags)
        data = json.loads(report.read_bytes())
        if (not data["passed"] or not data["fixtures_unchanged"] or len(data["cases"]) != 14
                or data["core"] != meta(candidate)["core"]):
            raise ValueError("回归结果不完整")
        if name == "matrix" and (data["comparisons"] != 70 or data["failed_comparisons"]):
            raise ValueError("五种语言数值或重存 XML 不一致")
    run("offline.py")
    # 真实窗口仅在隔离桌面和临时 Profile 中运行。
    run("window.py", "--report", reports / "window")
    run("window.py", "--fixture", "--report", reports / "window05")


def validate(app, record):
    token = record["id"]
    if not re.fullmatch("[0-9a-f]{32}", token):
        raise ValueError("候选标识无效")
    folder = app.parent / (".pob2-ready-" + token)
    if folder.lstat().st_file_attributes & 0x400:
        raise ValueError("候选目录链接无效")
    core = record["core"]
    info = meta(folder)
    if (info["core"] != core or info["commit"] != record["commit"]
            or version(core) <= version(meta(app)["core"])
            or fingerprint(folder) != record["sha256"]):
        raise ValueError("候选版本不符或文件已更改，需重新检查")
    return folder


def prepare(app, store, handoff):
    current = meta(app)["core"]
    state(app, "checking", current)
    core, commit = upstream.latest()
    if version(core) <= version(current):
        state(app, "current", current)
        return
    if not re.fullmatch("[0-9a-f]{40}", commit):
        raise ValueError("上游提交标识异常")
    pending = store / "pending.json"
    if pending.exists():
        try:
            old = json.loads(pending.read_bytes())
            if old["core"] == core and old["commit"] == commit:
                validate(app, old)
                state(app, "ready", core)
                return
        except (OSError, KeyError, TypeError, ValueError):
            print("旧候选未通过校验，准备重新构建。", flush=True)
    state(app, "building", core)
    token = uuid.uuid4().hex
    with tempfile.TemporaryDirectory(dir=store, prefix="build-") as temp:
        stage = Path(temp) / "cn"
        base = Path(temp) / "english"
        build.assemble(handoff, stage, core, commit, base)
        state(app, "testing", core)
        reports = store / ("tests-" + token)
        digest = fingerprint(stage)
        verify(stage, base, handoff, reports)
        if fingerprint(stage) != digest:
            raise ValueError("测试期间候选文件发生变化")
        dest = app.parent / (".pob2-ready-" + token)
        stage.rename(dest)
        write(pending, dict(core=core, commit=commit, sha256=digest, id=token))
    state(app, "ready", core)


def install(app, store, wait):
    from win import switch
    pending = store / "pending.json"
    record = json.loads(pending.read_bytes())
    if wait:
        state(app, "waiting", record["core"])
        while switch.is_running(app):
            time.sleep(1)
    candidate = validate(app, record)
    backup = switch.activate(app, candidate)
    write(store / "rollback.json", {"folder": backup.name})
    pending.unlink()
    state(app, "installed", record["core"])
    print("Backup", backup, flush=True)
    # 仅回收本次已安装且内容未变的临时副本。回退目录和用户存档永不清理。
    try:
        if (candidate.resolve(strict=True) == app.parent / (".pob2-ready-" + record["id"])
                and fingerprint(candidate) == record["sha256"]):
            shutil.rmtree(candidate)
    except (OSError, ValueError):
        print("未能清理临时副本", candidate, flush=True)


def rollback(app, store):
    from win import switch
    backup = json.loads((store / "rollback.json").read_bytes())["folder"]
    if not backup or backup in (".", "..") or Path(backup).name != backup:
        raise ValueError("回退目录无效")
    previous = switch.rollback(app, app.parent / backup)
    write(store / "rollback.json", {"folder": previous.name})
    state(app, "installed", meta(app)["core"])
    print("Backup", previous, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", type=Path, default=ROOT / "app")
    parser.add_argument("--action", required=True, choices=["bind", "auto", "check", "install", "rollback"])
    parser.add_argument("--handoff", type=Path)
    parser.add_argument("--pid", type=int, default=0)
    args = parser.parse_args()
    app = args.app.absolute()
    if app.resolve() != app or not app.is_dir():
        raise ValueError("请选择实际的本机程序目录")
    current = meta(app)["core"]
    binding = app / "cn/update-local.json"
    handoff = args.handoff
    if not handoff:
        saved = json.loads(binding.read_bytes()) if binding.exists() else {}
        handoff = Path(saved.get("handoff", build.DEFAULT))
    handoff = handoff.resolve()
    # GUI 从 app 启动子进程。必须先释放当前目录，否则 Windows 无法改名。
    os.chdir(ROOT)
    store = app.parent / ("." + app.name + "-updates")
    store.mkdir(exist_ok=True)
    if store.resolve() != store:
        raise ValueError("更新目录不能是链接")
    if args.action == "auto" and (app / "cn/update-off").exists():
        return
    with (store / "run.lock").open("a+b") as lock:
        lock.seek(0)
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError:
            raise SystemExit("更新任务正在运行")
        try:
            if args.action == "bind":
                build.verify_inputs(handoff)
                write(binding, dict(python=sys.executable, script=str(Path(__file__).resolve()),
                                    handoff=str(handoff)))
                print("已绑定本机更新器", app)
            elif args.action in ("check", "auto"):
                prepare(app, store, handoff)
            elif args.action == "install":
                install(app, store, args.pid > 0)
            else:
                rollback(app, store)
        except Exception:
            with (store / "error.log").open("a", encoding="utf-8") as log:
                traceback.print_exc(file=log)
            state(app, "error", current)
            raise


if __name__ == "__main__":
    main()
