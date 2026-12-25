"""从固定摘要的 Windows 便携包和共享资源构建双语版。运行时不依赖 Python。"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED

ROOT = Path(__file__).resolve().parent
WIN = ROOT / "win"
SHARED = ROOT.parent / "shared"
sys.path.insert(0, str(ROOT.parent))
from shared.assets import copy_sources, import_assets
from shared.patch import patch
from win import upstream
from win.mcp import build as mcp

DEFAULT = ROOT.parent / "build-cn/PoB2-Resources.zip"
RELEASE = json.loads((SHARED / "version.json").read_bytes())
VERSION = RELEASE["version"]
CORE = RELEASE["core"]
COMMIT = RELEASE["upstream"]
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


def change(path, before, after):
    s = path.read_text()
    if s.count(before) != 1:
        raise ValueError(f"Windows 接入点发生变化 {path} {before!r}")
    path.write_text(s.replace(before, after))


def offline(app):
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
        path, service = SHARED / "translate.cpp", SHARED / "service.cpp"
        env = mcp._environment()
        subprocess.run([shutil.which("cl.exe", path=env["PATH"]), "/nologo", "/EHsc", "/std:c++17", "/O2", "/MT", "/utf-8",
                        "/LD", "/I" + str(ort / "include"), str(path), str(service),
                        "/link", "/OUT:cntranslate.dll", "/Brepro",
                        "/EXPORT:cn_shutdown", "/EXPORT:cn_receive", "/EXPORT:cn_submit"],
                       cwd=tmp, env=env, check=True)
        shutil.copyfile(tmp / "cntranslate.dll", app / "cntranslate.dll")


def windows_controls(root):
    shutil.copyfile(WIN / "input.lua", root / "cn/input.lua")
    # 获得焦点的 EditControl 会处理 Ctrl+Z/Y，笔记页不能再撤销或重做一次。
    path = root / "Classes/NotesTab.lua"
    text = path.read_text(encoding="utf-8")
    condition = 'if event.type == "KeyDown" then'
    if text.count(condition) != 1:
        raise ValueError("笔记页按键处理逻辑已变更")
    text = text.replace(condition, 'if event.type == "KeyDown" and self.selControl ~= self.controls.edit then')
    path.write_text(text, encoding="utf-8")

    # 导入页的提示和选项在创建控件时就求值了，切换语言时只重建这些文字。
    page = root / "Classes/ImportTab.lua"
    text = page.read_text()
    draw = "function ImportTabClass:Draw(viewPort, inputEvents)"
    if text.count(draw) != 1:
        raise ValueError("找不到导入页的绘制函数")
    page.write_text(text.replace(draw, draw + """
	if self.cnMode ~= CN.mode then
		self.cnMode = CN.mode
		local c = self.controls
		c.generateCodeOut.prompt = CN.ui("Code", "代码", 62)
		c.buildPlannerBuildName.prompt = CN.ui("Build name", "构筑名称", 90)
		c.buildPlannerAuthorName.prompt = CN.ui("Author name", "作者", 90)
		c.importCodeMode:SetList({
			CN.ui("Import to this build", "导入当前构筑", 174),
			CN.ui("Import to a new build", "导入新构筑", 174),
			CN.ui("Import as comparison", "导入用于对比", 174),
		})
	end"""))


def windows(app, core):
    for name in ("Update.exe", "UpdateApply.lua", "UpdateCheck.lua"):
        (app / name).unlink()
    (app / "Path of Building-PoE2.exe").rename(app / EXE)
    # 便携版的官方首次安装分支会调用已经移除的 UpdateCheck.lua。
    change(app / "Launch.lua", 'local firstRunFile = io.open("first.run", "r")', 'local firstRunFile = nil')
    change(app / "Launch.lua", "#@ SimpleGraphic", f'''#@ SimpleGraphic
dofile("cn/language.lua")
CN.version, CN.coreVersion = "{VERSION}", "{core}"
dofile("cn/update.lua")
dofile("cn/packages.lua")''')
    shutil.copyfile(WIN / "Update-Package.ps1", app / "Update-Package.ps1")
    shutil.copyfile(WIN / "update.lua", app / "cn/update.lua")
    shutil.copyfile(WIN / "Install-Update.ps1", app / "Install-Update.ps1")
    shutil.copyfile(ROOT / "docs/UPDATE.md", app / "UPDATE.md")
    shutil.copyfile(WIN / "START.md", app / "START.md")
    shutil.copyfile(WIN / "mcp/README.md", app / "MCP.md")
    change(app / "cn/licenses/SOURCES.txt", "The arm64 library is extracted from\nthe macOS distribution. See ../model/LICENSE and ../model/ThirdPartyNotices.txt.",
           "Windows x64. See onnxruntime-LICENSE and onnxruntime-ThirdPartyNotices.txt.")
    change(app / "Classes/PoEAPI.lua", 'local filename = "poe_api_response.json"',
           'local filename = "Profile/poe_api_response.json"')
    windows_controls(app)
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


def localize(app, resources, core):
    cn = app / "cn"
    cn.mkdir()
    import_assets(resources, cn)
    copy_sources(cn)
    shutil.copyfile(ROOT.parent / "LICENSE", cn / "licenses/PoB2-Bilingual-LICENSE")
    shutil.copyfile(ROOT / "LICENSE", cn / "licenses/Windows-LICENSE")
    patch(app)
    windows(app, core)
    offline(app)


def assemble(resources, target, core, commit, baseline):
    if not sys.flags.utf8_mode or not sys.dont_write_bytecode:
        raise SystemExit("请用 python -X utf8 -B build.py")
    if target.exists():
        raise ValueError("目标目录已存在")
    portable = archive("portable.zip", "https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2/"
                       "releases/download/v0.28.0/PathOfBuildingCommunity-PoE2-Portable.zip", PORTABLE)
    with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
        app = Path(tmp) / "stage"
        with ZipFile(portable) as z:
            z.extractall(app)
        upstream.materialize(app, core, commit, ROOT / "upstream-cache", resources.parent / "core")
        if not baseline.exists():
            shutil.copytree(app, baseline)
        localize(app, resources, core)
        (app / "Profile/Builds").mkdir(parents=True)
        # 旧便携版安装器只接受这个通道标识，首次迁移仍需保留。
        meta = {"version": VERSION, "build": RELEASE["build"], "core": core, "commit": commit, "channel": "windows-private"}
        (app / "cn/version.json").write_text(json.dumps(meta))
        app.rename(target)
    print("Built", target / EXE, flush=True)


def build(resources, target, make_zip=False):
    if target.parent != ROOT or target.name in ("base", "win", "tests", "base-" + CORE):
        raise ValueError("输出须是项目内尚不存在的新目录")
    dest = ROOT / "dist" / "PoB2-Bilingual-Windows-x64.zip"
    if make_zip and dest.exists():
        raise ValueError(f"压缩包已存在 {dest}")
    assemble(resources, target, CORE, COMMIT, ROOT / ("base-" + CORE))
    if make_zip:
        package(target, dest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--resources", type=Path, default=DEFAULT, help="同一提交生成的 PoB2-Resources.zip")
    parser.add_argument("--out", default="app")
    parser.add_argument("--package", action="store_true")
    args = parser.parse_args()
    build(args.resources.resolve(), (ROOT / args.out).resolve(), args.package)
