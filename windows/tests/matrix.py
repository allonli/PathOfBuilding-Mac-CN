"""Windows PoB2 实核离线回归。图形与操作系统回调由交接包的 HeadlessWrapper 模拟。"""
import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
SOURCE = ROOT.parent
CORE = json.loads((SOURCE / "shared/version.json").read_bytes())["core"]
DEFAULT_HANDOFF = Path.home() / "Documents/ChatGPT/PoB2-Windows-Handoff-Offline"
CHECKS = ("language tree items screens character keys sidebar modtable buffs formulas "
          "modbrowser groups editing dropdown itemsearch searchpanels trade").split()
BOOT = r"""
arg = {}
ConPrintf = function() end
package.path = "?.lua;lua/?.lua;lua/?/init.lua"
package.cpath = "./?.dll"
GetScriptPath = function() return os.getenv("HOME") end
GetRuntimePath, GetUserPath, GetWorkDir = GetScriptPath, GetScriptPath, GetScriptPath
io.read = function() error("headless prompt") end
local mode = os.getenv("MODE")
dofile("Launch.lua")
launch.CheckForUpdate = function() end
launch.DownloadPage = function() error("unexpected network access") end
launch.ShowErrMsg = function(_, msg, ...) error(string.format(msg, ...)) end
function PCall(fn, ...) return nil, fn(...) end
if mode == "original" then
    assert(CN == nil, "English baseline must not load CN")
else
    assert(CN.mode == mode, "unexpected language: " .. tostring(CN.mode))
end
runCallback("OnInit")
function frame()
    runCallback("OnFrame")
    assert(not launch.promptMsg, launch.promptMsg)
end
frame()
build = (mainObject or __mainObject__ or launch).main.modes["BUILD"]
"""


def lua(script):
    """子进程只加载当前测试副本自己的 Windows LuaJIT。"""
    lib = ctypes.CDLL(str(Path.cwd() / "lua51.dll"))
    ptr, string, num = ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int

    def bind(name, result, *args):
        fn = getattr(lib, name)
        fn.restype, fn.argtypes = result, args
        return fn

    state = bind("luaL_newstate", ptr)()
    if not state:
        raise MemoryError("luaL_newstate")
    bind("luaL_openlibs", None, ptr)(state)
    try:
        if (bind("luaL_loadstring", num, ptr, string)(state, script) or
                bind("lua_pcall", num, ptr, num, num, num)(state, 0, 0, 0)):
            raise RuntimeError(bind("lua_tolstring", string, ptr, num, ptr)(state, -1, None).decode("utf-8", "replace"))
    finally:
        bind("lua_close", None, ptr)(state)


def version(src):
    return ET.parse(src / "manifest.xml").find("Version").attrib["number"]


def stage(src, folder, mode):
    work = folder / mode
    (work / "Profile/Builds").mkdir(parents=True)
    (work / "Builds").mkdir()
    for name in ("Launch.lua", "GameVersions.lua", "manifest.xml", "lua51.dll", "lua-utf8.dll", "glfw3.dll"):
        shutil.copyfile(src / name, work / name)
    for name in ["Data", "TreeData", "Classes", "Modules", "lua"] + (["cn"] if mode != "original" else []):
        for path in (src / name).rglob("*"):
            if (path.suffix not in (".lua", ".tsv") and path.name != "release.json") or not path.is_file() or path.parent.name == "model":
                continue
            dst = work / path.relative_to(src)
            dst.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(path, dst)
    return work


def bootstrap(handoff):
    wrapper = (handoff / "reference/HeadlessWrapper.lua").read_text("utf-8")
    body, anchor, _ = wrapper.partition('dofile("Launch.lua")')
    if not anchor or not body.startswith("#@"):
        raise ValueError("HeadlessWrapper.lua 入口不符")
    return body.split("\n", 1)[1] + BOOT


def run(work, script):
    mode = work.name
    if mode != "original":
        (work / "Profile/language").write_text(mode + "\n", encoding="ascii")
    env = dict(SystemRoot=os.environ["SystemRoot"], PATH=os.environ["SystemRoot"] + r"\System32",
               MODE=mode, HOME=work.as_posix(), APPDATA=str(work), LOCALAPPDATA=str(work),
               USERPROFILE=str(work), TEMP=str(work), TMP=str(work))
    task = subprocess.run([sys.executable, "-X", "utf8", "-B", str(Path(__file__).resolve()), "--lua"],
                          input=(script + "\nif CN and CN.shutdown then CN.shutdown() end\n").encode(),
                          cwd=work, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=180,
                          creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS)
    output = task.stdout.decode("utf-8", "replace").strip()
    if task.returncode:
        raise RuntimeError(f"{mode} 退出码 {task.returncode}\n{output}")
    return output


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def snapshot(root):
    return {p.name: digest(p) for p in sorted(root.glob("*.xml"))}


def sample_expectations(handoff):
    # 从本机验收资料读取角色数值，仓库无需携带构筑。
    fixtures = handoff / "fixtures"
    cases = json.loads((fixtures / "expected.json").read_bytes())["cases"]
    case = next(c for c in cases if c["file"] == "05.xml" and c["skill"] == "Eviscerate")
    level = int(ET.parse(fixtures / case["file"]).find("Build").get("level"))
    return level, int(case["stats"]["Life"]), int(case["mainSocketGroup"])


def fixture(handoff, folder, case):
    # 只改副本 Build 标签上的组序号，保留其它 XML 字节。
    raw = (handoff / "fixtures" / case["file"]).read_bytes()
    changed, count = re.subn(rb'(<Build\s[^>]*?\bmainSocketGroup=")\d+(")',
                             lambda m: m[1] + str(case["mainSocketGroup"]).encode() + m[2], raw)
    if count != 1:
        raise ValueError("mainSocketGroup 数量不符")
    (folder / "build.xml").write_bytes(changed)


def values(raw):
    return dict(row.split("\t", 1) for row in raw.decode().splitlines())


def measure(work, script):
    for name in ("effect.txt", "stats.tsv", "saved.xml"):
        (work / name).unlink(missing_ok=True)
    run(work, script)
    effect = (work / "effect.txt").read_text("utf-8")
    raw = (work / "stats.tsv").read_bytes()
    xml = (work / "saved.xml").read_bytes()
    if ET.fromstring(xml).tag != "PathOfBuilding2" or not values(raw):
        raise ValueError("重存 XML 或数值输出无效")
    return effect, raw, xml


def compare(english, other):
    a, b = values(english[1]), values(other[1])
    result = {"skill": other[0], "stats_identical": english[1] == other[1],
              "xml_identical": english[2] == other[2]}
    if not result["stats_identical"]:
        result["different_fields"] = {k: [a.get(k), b.get(k)] for k in sorted(a.keys() | b.keys())
                                      if a.get(k) != b.get(k)}
    if not result["xml_identical"]:
        x, y = english[2], other[2]
        result["xml_first_byte"] = next((i for i, (xx, yy) in enumerate(zip(x, y)) if xx != yy), min(len(x), len(y)))
    return result


def matrix(args, folder, cases, modes, report):
    script = bootstrap(args.handoff) + (args.handoff / "fixtures/measure.lua").read_text("utf-8")
    fields, pairs, failures = 0, 0, 0
    # 各模式独占一个工作副本，每项重新起一个低优先级 LuaJIT 进程。
    with ThreadPoolExecutor(max_workers=6) as pool:
        workers = list(pool.map(lambda m: stage(args.base if m == "original" else args.app, folder, m),
                                ["original"] + modes))
        for case in cases:
            fixture(args.handoff, folder, case)
            ref, *actual = pool.map(lambda w: measure(w, script), workers)
            if ref[0] != case["skill"]:
                raise ValueError((case["file"], ref[0], case["skill"]))
            stats = values(ref[1])
            results = {}
            for mode, result in zip(modes, actual):
                comparison = compare(ref, result)
                results[mode] = comparison
                fields += len(stats)
                pairs += 1
                if result != ref:
                    failures += 1
            entry = dict(file=case["file"], skill=ref[0], mainSocketGroup=case["mainSocketGroup"], rows=len(stats),
                         stats={k: float(stats[k]) for k in case["stats"] if k in stats},
                         stats_sha256=hashlib.sha256(ref[1]).hexdigest(), xml_sha256=hashlib.sha256(ref[2]).hexdigest(),
                         comparisons=results)
            report["cases"].append(entry)
            print(case["file"], ref[0], len(stats), "DPS", stats.get("TotalDPS"), "累计差异", failures, flush=True)
    report.update(fields_compared=fields, comparisons=pairs, failed_comparisons=failures)
    return not failures


def checks(handoff):
    # 只适配 Windows 的真实路径和按键名称，原用例的匹配、数值及错误检查保持不变。
    parts = []
    for name in CHECKS:
        code = (SOURCE / "tests" / (name + ".lua")).read_text("utf-8")
        if name == "language":
            code = code.replace('os.getenv("POB_MAC_USER_DIR") .. "/language"', '"Profile/language"')
        if name == "items":
            code = code.replace('gsub("⌘D / ⌃D"', 'gsub("Ctrl%+D"').replace("⌘D / ⌃D", "Ctrl+D")
        if name == "screens":
            code = code.replace(':gsub("⌃%u",""):gsub("⌘%u","")',
                                ':gsub("%f[%a]Ctrl%f[%A]",""):gsub("%f[%a]Shift%f[%A]",""):gsub("%f[%a]Alt%f[%A]","")')
            # 导出位置须逐字等于控件中的真实路径。
            code = code.replace('if view == "设置" then', '''if view == "IMPORT" then
                local path = require("Modules.BuildExportPoE2").DisplayPath(build.importTab.controls.poe2ExportPath.buf)
                if s == "保存位置：" .. path then s = "" end
            end
            if view == "设置" then''')
        parts.append(f'print("RUN {name}")\nassert(loadstring([====[{code}]====], "@{name}.lua"))()\nprint("PASS {name}")\n')
    return "".join(parts) + (HERE / "matrix-notes.lua").read_text("utf-8")


def suite(args, folder, cases, report):
    script = bootstrap(args.handoff)
    report["controls"] = run(stage(args.app, folder, "both"), script + checks(args.handoff))
    print(report["controls"], flush=True)
    scan = (SOURCE / "tests/build.lua").read_text("utf-8")
    anchor = "CN.offline = function(text)"
    if scan.count(anchor) != 1:
        raise ValueError("无法定位交接用例的译文覆盖检查")
    scan = script + scan.replace(anchor, (HERE / "matrix-draw.lua").read_text("utf-8") + "\n" + anchor)
    failures = 0
    def check(work):
        try:
            return True, run(work, scan)
        except RuntimeError as exc:
            return False, str(exc)

    with ThreadPoolExecutor(max_workers=6) as pool:
        tasks = [(folder / str(i), mode) for i in range(min(3, len(cases))) for mode in ("zh", "tw")]
        workers = list(pool.map(lambda task: stage(args.app, *task), tasks))
        for start in range(0, len(cases), 3):
            batch = cases[start:start + 3]
            for i, case in enumerate(batch):
                fixture(args.handoff, folder / str(i), case)
            scans = pool.map(check, workers[:2 * len(batch)])
            for case in batch:
                logs = {}
                for mode in ("zh", "tw"):
                    passed, logs[mode] = next(scans)
                    failures += not passed
                report["cases"].append(dict(file=case["file"], skill=case["skill"], scans=logs))
                print(case["file"], case["skill"], *logs.values(), sep="\n", flush=True)
    report["failed_scans"] = failures
    return not failures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--handoff", type=Path, default=DEFAULT_HANDOFF)
    parser.add_argument("--base", type=Path, default=ROOT / ("base-" + CORE))
    parser.add_argument("--app", type=Path, default=ROOT / "app")
    parser.add_argument("--only", help="仅跑一个样例，例如 05")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--english", action="store_true", help="仅生成英文实测数据")
    group.add_argument("--suite", action="store_true", help="运行交接包 17 项控件测试和简繁界面扫描")
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    before = snapshot(args.handoff / "fixtures")
    expected = json.loads((args.handoff / "fixtures/expected.json").read_text("utf-8"))
    cases = [c for c in expected["cases"] if not args.only or Path(c["file"]).stem == args.only]
    cases.sort(key=lambda c: c["file"] != "05.xml")
    if not cases:
        parser.error("--only 未找到指定样例")
    modes = [] if args.english else ["both", "zh", "tw"] if args.suite else expected["modes"]
    core = version(args.base)
    if modes and core != version(args.app):
        parser.error("两套 Windows 核心版本不同")
    report = dict(core=core, modes=modes, source_sha256=before, cases=[])
    suffix = "suite" if args.suite else "english" if args.english else "results"
    target = args.report or HERE / f"matrix-{suffix}{'-'+args.only if args.only else ''}.json"
    try:
        with tempfile.TemporaryDirectory(prefix="matrix-", dir=HERE) as temp:
            success = (suite(args, Path(temp), cases, report) if args.suite
                       else matrix(args, Path(temp), cases, modes, report))
    except Exception as exc:
        success = False
        report["error"] = str(exc)
        print(exc, file=sys.stderr)
    report["fixtures_unchanged"] = before == snapshot(args.handoff / "fixtures")
    report["passed"] = success and report["fixtures_unchanged"]
    target.write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    if "comparisons" in report:
        print("数值对照", report["fields_compared"], "XML 对照", report["comparisons"], "失败", report["failed_comparisons"])
    print("Windows", core, "原样例摘要不变", report["fixtures_unchanged"], target)
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    if sys.argv[1:] == ["--lua"]:
        lua(sys.stdin.buffer.read())
    else:
        sys.exit(main())
