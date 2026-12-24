"""复用交接剧本，在独立的 Win32 桌面操作 Windows PoB 控件和真实 GLFW 回调。"""
import argparse
from pathlib import Path
import shutil
import tempfile
import desktop

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
DEFAULT = Path.home() / "Documents/ChatGPT/PoB2-Windows-Handoff-Offline"


def script(src, fixture):
    raw = (src / "tests/window.lua").read_text()

    raw = raw.replace('if counter == 0 then enter(b, scene) end', '''if counter == 0 then
        report:write("Scene\\t",scene,"\\n")
        report:flush()
        enter(b, scene)
        if scene == "Cancel" then assert(CN.mode == "zh") end
        if modes[scene] then
            assert(CN.mode == ({"zh","en","both","tw","both_tw"})[modes[scene]], "语言保存失败 " .. scene)
        end
    end''')
    raw = raw.replace('capture = counter == (hover and 4 or 12)', '''capture = counter == (hover and 4 or 12)
        if shots[scene] and counter == (hover and 3 or 10) then
            report:write("Shot\\t",scene,"\\n")
            local ffi=require("ffi")
            ffi.cdef[[void __stdcall Sleep(unsigned long ms);]]
            ffi.C.Sleep(1050)
            TakeScreenshot()
        end
''')
    raw = raw.replace("local ok, err = pcall(tick, self)",
                      "local ok, err = xpcall(function() tick(self) end,debug.traceback)")
    raw = raw.replace('if not pages[page] then Exit() end', '''if not pages[page] then
            report:write("Success\\t", tostring(page-1),"\\n")
            report:flush()
            Exit()
        end''')
    shots = ("Group7", "TwGroup7", "InputCalc", "InputNotes") if fixture else (
        "Calcs", "Tree", "FindMods", "Options", "TwItems", "BothTW", "InputNotes", "TradeResult")
    return ('local shots = {' + ','.join(s + '=true' for s in shots) + '}\n' +
            'function launch:DownloadPage() error("验收禁止联网") end\n' + raw)


def verify(src, report, build):
    # 复用原各场景断言。白名单只允许原样展示的 Windows 按键和真实路径。
    code = (src / "tests/check_window.py").read_text().split("def main(")[0]
    code = code.replace("⌘D / ⌃D", "Ctrl+D")
    code = code.replace('if name == "Options":',r'''visible = re.sub(r"\b(?:Ctrl|Shift|Alt)(?:\+[A-Z])?", "", visible)
            visible = re.sub(r"\.\.\.[\\/]Path of Exile 2[\\/]BuildPlanner[\\/][^\n]*\.build", "", visible)
            if name == "Options":''')
    code = code.replace("输入法提交、退格、⌘F、⌘V", "GLFW 字符回调、退格、Ctrl+F、Ctrl+V")
    scope = {"__file__": str(src / "tests/check_window.py")}
    exec(code, scope)
    scope["verify"](report, build)


def test(args):
    build = (args.handoff / "fixtures/05.xml").read_bytes() if args.fixture else None
    out = HERE / args.report
    out.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="pob-gui-", dir=HERE) as tmp:
        dest = Path(tmp) / "PoB 测试 Windows"
        shutil.copytree(args.app, dest)
        (dest / "Profile/Builds").mkdir(exist_ok=True, parents=True)
        (dest / "Profile/language").write_text("zh\n")
        if build:
            (dest / "build.xml").write_bytes(build)
        shutil.copyfile(HERE / "input.lua", dest / "input.qa.lua")
        (dest / "window.qa.lua").write_text(script(args.handoff, args.fixture))
        with (dest / "Launch.lua").open("a") as file:
            file.write('\ndofile("input.qa.lua")\ndofile("window.qa.lua")\n')
        try:
            windows = desktop.run(dest, timeout=320 if build else 160)
            assert any(cls == "GLFW30" for _, cls, _ in windows)
        finally:
            report = dest / "observed.tsv"
            if report.exists():
                rows = report.read_text().splitlines()
                print("Last scene", [s for s in rows if s.startswith("Scene\t")][-1:])
                if "Failure\t" in report.read_text():
                    print(report.read_text().split("Failure\t")[-1][:1500])
                shots = [s.split("\t")[1] for s in rows if s.startswith("Shot\t")]
                paths = sorted((dest / "SimpleGraphic/Screenshots").glob("*.jpg"), key=lambda f:f.stat().st_mtime)
                for i, path in enumerate(paths):
                    name = shots[i] if len(paths) == len(shots) else path.stem
                    shutil.copyfile(path, out / (name + ".jpg"))
                shutil.copyfile(report, out / "observed.tsv")
                visible = [row for row in rows if not row.startswith(("Scene\t","Shot\t","Success\t"))]
                (out / "visible.tsv").write_text("\n".join(visible))
        assert report.exists() and rows[-1].startswith("Success\t"), "控件剧本未完成"
        assert (dest / "Profile/language").read_text().strip() == "zh"
        print("Completed", rows[-1])
        if not args.no_verify:
            verify(args.handoff, out / "visible.tsv", build)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--app", type=Path, default=ROOT / "app")
    parser.add_argument("--handoff", type=Path, default=DEFAULT)
    parser.add_argument("--fixture", action="store_true")
    parser.add_argument("--report", default="window")
    parser.add_argument("--no-verify", action="store_true")
    args = parser.parse_args()
    test(args)
