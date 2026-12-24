"""从固定摘要的 Windows 便携包生成独立测试版。运行时不依赖 Python。"""
import argparse
import difflib
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED

from win import keys, display, coverage, upstream
from win.mcp import build as mcp

ROOT = Path(__file__).resolve().parent
WIN = ROOT / "win"
DEFAULT = Path.home() / "Documents/ChatGPT/PoB2-Windows-Handoff-Offline"
VERSION = "1.0-win.2"
CORE = upstream.PIN_VERSION
COMMIT = upstream.PIN_COMMIT
PORTABLE = "c16c5187a75c4ebab14875ec69bd3e67941423b14cc9077f838d424d90a71d60"
ORT = "855276cd4be3cda14fe636c69eb038d75bf5bcd552bda1193a5d79c51f436dfe"
EXE = "PoB2 Bilingual.exe"


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as file:
        for block in iter(lambda: file.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def archive(name, url, expected):
    path = ROOT / name
    if not path.exists():
        with tempfile.TemporaryDirectory(dir=ROOT) as tmp:
            part = Path(tmp) / name
            subprocess.run(["curl.exe", "-fsSL", "--retry", "2", "--max-time", "360",
                            "-o", str(part), url], check=True)
            if digest(part) != expected:
                raise ValueError("下载文件校验失败 " + name)
            part.rename(path)
    if digest(path) != expected:
        raise ValueError("缓存文件校验失败 " + name)
    return path


def verify_inputs(src):
    # 原包中只有任务说明与清单不一致。固定实收说明的摘要，禁止跳过任何构建输入。
    if digest(src / "SHA256SUMS.txt") != "8e5d374e8a4093eb3e1d4dcb234cd5cab4a312688d52bd145ff1f027d517dd0f":
        raise ValueError("需要重新核对交接清单")
    lines = (src / "SHA256SUMS.txt").read_text().splitlines()
    for row in lines:
        expected, name = row.split("  ", 1)
        path = (src / name).resolve()
        if src not in path.parents:
            raise ValueError(name)
        actual = digest(path)
        if actual == expected:
            continue
        if (name == "prompt.md" and expected == "e3b6d11a2941072a245dadbb372a4b8f1b1f3a491fc810094ef96117bc6237f5"
                and actual == "1444b5f2a806450b7e5c7d977df06762472499b5696d83466156142582c723ba"):
            print("WARN prompt.md 与原清单不符，未修改原件；该说明不参与编译")
        else:
            raise ValueError("交接包摘要不符 " + name)
    print("Checked", len(lines), "entries", flush=True)
    sys.path.insert(0, str(src))
    import verify
    info = json.loads((src / "reference/baseline.json").read_bytes())
    verify.dictionary(info)
    verify.fixtures()
    return verify, info


def change(path, before, after):
    s = path.read_text()
    if s.count(before) != 1:
        raise ValueError(f"Windows 接入点发生变化 {path} {before!r}")
    path.write_text(s.replace(before, after))


def offline(src, app):
    archive_path = archive("ort.zip", "https://github.com/microsoft/onnxruntime/releases/download/"
                           "v1.22.1/onnxruntime-win-x64-1.22.1.zip", ORT)
    with tempfile.TemporaryDirectory(dir=ROOT) as temp:
        tmp = Path(temp)
        with ZipFile(archive_path) as z:
            for member in z.namelist():
                if not member.endswith(".pdb"):
                    z.extract(member, tmp)
        ort = tmp / "onnxruntime-win-x64-1.22.1"
        for path in (ort / "lib").glob("*.dll"):
            shutil.copyfile(path, app / path.name)
        for name in ["LICENSE", "ThirdPartyNotices.txt"]:
            shutil.copyfile(ort / name, app / "cn/licenses" / ("onnxruntime-" + name))
        # Windows 版 ORT 接收宽字符路径。模型位置相对程序，避免依赖当前用户代码页。
        path = tmp / "translate.cpp"
        shutil.copyfile(src / "macos/cn/translate.cpp", path)
        change(path, "#include <fstream>", "#include <fstream>\n#include <filesystem>")
        change(path, "#include <onnxruntime_cxx_api.h>",
               "#define NOMINMAX\n#include <windows.h>\n#define ORT_API_MANUAL_INIT\n#include <onnxruntime_cxx_api.h>")
        change(path, "thread_local std::unique_ptr<Translator> model;", """// 通过绝对路径加载包内库，系统自带的同名 DLL 可能只支持旧版接口。
        static const auto module = LoadLibraryExW(std::filesystem::absolute(L"onnxruntime.dll").c_str(),
            nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
        if (!module) return -3;
        const auto base = reinterpret_cast<decltype(&OrtGetApiBase)>(GetProcAddress(module, "OrtGetApiBase"));
        if (!base) return -3;
        const auto api = base()->GetApi(ORT_API_VERSION);
        if (!api) return -3;
        Ort::InitApi(api);
        """)
        # 在工作线程正常返回前释放会话，避开 Windows 线程退出时的加载器锁。
        change(path, 'extern "C" int translate_local(', """static thread_local std::unique_ptr<Translator> model;
extern "C" void release_model() { model.reset(); }
extern "C" int translate_local(""")
        service = tmp / "service.cpp"
        shutil.copyfile(src / "macos/cn/service.cpp", service)
        change(service, 'extern "C" int translate_local', 'extern "C" void release_model();\nextern "C" int translate_local')
        change(service, '[] { worker.run(); }', '[] { worker.run(); release_model(); }')
        for name in ["encoder_model_quantized", "decoder_model_merged_quantized"]:
            expr = f'(root + "/{name}.onnx").c_str()'
            change(path, expr, "std::filesystem::u8path" + expr)
        env = mcp._environment()
        subprocess.run([shutil.which("cl.exe", path=env["PATH"]), "/nologo", "/EHsc", "/std:c++17", "/O2", "/MT", "/utf-8",
                        "/LD", "/I" + str(ort / "include"), str(path), str(service),
                        "/link", "/OUT:cntranslate.dll", "/Brepro",
                        "/EXPORT:cn_shutdown", "/EXPORT:cn_receive", "/EXPORT:cn_submit"],
                       cwd=tmp, env=env, check=True)
        shutil.copyfile(tmp / "cntranslate.dll", app / "cntranslate.dll")
    change(app / "cn/offline.lua", 'CN.root .. "/../../MacOS/cntranslate.dylib"', '"./cntranslate.dll"')
    change(app / "cn/offline.lua", "\ttable.sort(t)\n", "")
    # 等待推理或译文未通过时保留原始内容，不用提示文字遮盖数值。
    change(app / "cn/display.lua", '''		if out == nil then return "正在翻译…" end
		if out == false then return "【译文未通过校验，请切换双语查看原文】" end
		return out''', '''		return out or src''')


def windows(app, core):
    (app / "mac_entry.lua").unlink()
    for name in ("Update.exe", "UpdateApply.lua", "UpdateCheck.lua"):
        (app / name).unlink()
    (app / "Path of Building-PoE2.exe").rename(app / EXE)
    change(app / "Launch.lua", "#@ SimpleGraphic", f'''#@ SimpleGraphic
dofile("cn/language.lua")
CN.version, CN.coreVersion = "{VERSION}", "{core}"
dofile("cn/update.lua")''')
    lang = app / "cn/language.lua"
    change(lang, 'assert(os.getenv("SG_BASE_PATH")) .. "/cn"', '"cn"')
    change(lang, 'assert(os.getenv("POB_MAC_USER_DIR")) .. "/language"', '''"Profile/language"
-- Windows 的 os.rename 无法覆盖旧文件。相对路径仅含 ASCII，失败时保留原设置。
local ffi = require("ffi")
ffi.cdef[[int __stdcall MoveFileExA(const char*, const char*, unsigned long);]]''')
    change(lang, "not os.rename(tmp, path)", "ffi.C.MoveFileExA(tmp, path, 9) == 0")
    main = app / "Modules/Main.lua"
    change(main, 'os.getenv("POB_MAC_USER_DIR") .. "/Profile/"', '"Profile/"')
    # 移除 Mac 更新设置及轮询，Windows 使用独立本机更新程序。
    text = main.read_text()
    start = text.index("\tnextRow()\n\tcontrols.cnAutoUpdate =")
    text = text[:start] + text[text.index("\tnextRow()", start + 2):]
    text = re.sub(r"^\t+.*cnAutoUpdate.*\n", "", text, flags=re.M)
    main.write_text(text.replace("\n\tCN.pollUpdate()", ""))
    shutil.copyfile(WIN / "update.lua", app / "cn/update.lua")
    shutil.copyfile(WIN / "Install-Update.ps1", app / "Install-Update.ps1")
    shutil.copyfile(ROOT / "docs/UPDATE.md", app / "UPDATE.md")
    shutil.copyfile(WIN / "START.md", app / "START.md")
    shutil.copyfile(WIN / "mcp/README.md", app / "MCP.md")
    change(app / "cn/licenses/SOURCES.txt", "The arm64 library is extracted from\nthe macOS distribution. See ../model/LICENSE and ../model/ThirdPartyNotices.txt.",
           "Windows x64. See onnxruntime-LICENSE and onnxruntime-ThirdPartyNotices.txt.")
    change(app / "Classes/PoEAPI.lua", 'local filename = "poe_api_response.json"',
           'local filename = "Profile/poe_api_response.json"')
    keys.apply(app)
    display.apply(app)
    coverage.apply(app)
    mcp.apply(app)


def package(app, dest):
    # 只从本次刚构建的干净目录生成 ZIP，不接受用户使用过的文件夹。
    if (any(p.is_file() for p in (app / "Profile").rglob("*"))
            or any((app / "cn").glob("update-*"))):
        raise ValueError("拒绝打包用户资料")
    dest.parent.mkdir(exist_ok=True)
    with ZipFile(dest, "x") as z:
        for p in sorted(app.rglob("*")):
            name = p.relative_to(app).as_posix()
            if p.is_dir():
                z.write(p, name + "/")
            else:
                method = ZIP_STORED if p.suffix in {".jpg", ".png", ".zst"} else ZIP_DEFLATED
                z.write(p, name, compress_type=method, compresslevel=3)
    checksum = digest(dest)
    dest.with_suffix(".zip.sha256").write_text(f"{checksum}  {dest.name}\n", encoding="ascii")
    print(dest, checksum)


def changes(english, localized):
    before, after = english.splitlines(), localized.splitlines()
    diff = difflib.SequenceMatcher(None, before, after, autojunk=False)
    return [(before[i:j], after[k:l]) for op, i, j, k, l in diff.get_opcodes() if op != "equal"]


def localize(app, info, original, reference):
    # 在新英文源码上重放同一组补丁。逐处核对删除和新增内容，防止覆盖上游修复。
    from cn.patch import patch
    current = {name: (app / name).read_text() for name in original}
    patch(app, info["build"])
    for name, old in original.items():
        expected = (reference / name).read_text()
        actual = (app / name).read_text()
        if old == current[name]:
            ok = actual == expected
        else:
            ok = changes(old, expected) == changes(current[name], actual)
            print("Rebased", name, "matched", ok, flush=True)
        if not ok:
            raise ValueError(f"汉化差异需要人工复核 {name}")


def assemble(src, target, core, commit, baseline):
    if not sys.flags.utf8_mode or not sys.dont_write_bytecode:
        raise SystemExit("请用 python -X utf8 -B build.py")
    if target.exists():
        raise ValueError("目标目录已存在")
    verify, info = verify_inputs(src)
    portable = archive("portable.zip", "https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/"
                       "releases/download/v0.28.0/PathOfBuildingCommunity-PoE2-Portable.zip", PORTABLE)
    with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
        app = Path(tmp) / "stage"
        with ZipFile(portable) as z:
            z.extractall(app)
        out = Path(tmp) / "replay"
        verify.replay(info, app, out)
        original = {r["path"]: (app / r["path"]).read_text()
                    for r in info["files"] if r["originalSha256"] is not None}
        upstream.materialize(app, core, commit, ROOT / "upstream-cache")
        if not baseline.exists():
            shutil.copytree(app, baseline)
        localize(app, info, original, out / "src")
        shutil.copytree(out / "cn", app / "cn")
        shutil.copyfile(src / "LICENSE", app / "cn/licenses/Handoff-LICENSE")
        windows(app, core)
        offline(src, app)
        (app / "Profile/Builds").mkdir(parents=True)
        meta = {"version": VERSION, "core": core, "commit": commit, "channel": "windows-private"}
        (app / "cn/version.json").write_text(json.dumps(meta))
        app.rename(target)
    print("Built", target / EXE, flush=True)


def build(src, target, make_zip=False):
    if target.parent != ROOT or target.name in ("base", "win", "tests", "base-" + CORE):
        raise ValueError("输出须是项目内尚不存在的新目录")
    dest = ROOT / "dist" / f"PoB2-Bilingual-{VERSION}-{CORE}-x64.zip"
    if make_zip and dest.exists():
        raise ValueError(f"压缩包已存在 {dest}")
    assemble(src, target, CORE, COMMIT, ROOT / ("base-" + CORE))
    if make_zip:
        package(target, dest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--handoff", type=Path, default=DEFAULT)
    parser.add_argument("--out", default="app")
    parser.add_argument("--package", action="store_true")
    args = parser.parse_args()
    build(args.handoff.resolve(), (ROOT / args.out).resolve(), args.package)
