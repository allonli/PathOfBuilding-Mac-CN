#!/usr/bin/env python3
"""从指定的 Mac 运行库和已校验的 PoB 2 核心生成独立双语版。"""
import argparse
import hashlib
import json
import tempfile
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET

from cn.dictionary import generate
from cn.overlay import build_overlay
from cn.model import prepare_model

MAC = Path(__file__).resolve().parent
ROOT = MAC.parent
BUILD = ROOT / "build-cn"
APP = "PoB2 Bilingual"
SUPPORT = "PathOfBuildingMacPoE2CN"
RELEASE = json.loads((MAC / "cn/version.json").read_text())
VERSION = RELEASE["core"]
if (not re.fullmatch(r"[0-9]+\.[0-9]+(?:\.[0-9]+)?", RELEASE["version"])
        or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", VERSION)
        or not isinstance(RELEASE["build"], int) or RELEASE["build"] < 1):
    raise ValueError("无效的双语版发布版本")


def run(*cmd):
    subprocess.run(cmd, check=True)


def stage_core(source, src):
    # 只取上游发布清单中的程序文件，绝不打包 OAuth 令牌、账号、缓存或用户存档。
    manifest = source / "manifest.xml"
    doc = ET.parse(manifest)
    if doc.find("Version").get("number") != VERSION or doc.find("Version").get("platform") != "macos":
        raise ValueError(f"需要 PoB 2 {VERSION} 的 macOS 核心")
    src.mkdir()
    shutil.copyfile(manifest, src / "manifest.xml")
    for record in doc.iter("File"):
        path = Path(record.get("name"))
        if (path.is_absolute() or ".." in path.parts or
                path.parts[0] not in ("Classes", "Modules", "Assets", "Data", "TreeData", "lua",
                    "Launch.lua", "LaunchServer.lua", "GameVersions.lua", "UpdateApply.lua",
                    "UpdateCheck.lua", "changelog.txt", "help.txt", "LICENSE.md")):
            raise ValueError(f"清单包含意外文件 {path}")
        contents = (source / path).read_bytes()
        # 上游有些清单按 Windows 换行计算校验值，和 UpdateCheck.lua 同时接受这两种格式。
        digest = record.get("sha1")
        if (hashlib.sha1(contents).hexdigest() != digest and
                hashlib.sha1(contents.replace(b"\n", b"\r\n")).hexdigest() != digest):
            raise ValueError(f"核心文件与清单不一致 {path}")
        (src / path).parent.mkdir(exist_ok=True, parents=True)
        (src / path).write_bytes(contents)


def assemble(data, base, core, stage, seed):
    contents = stage / "Contents"
    exe, res = contents / "MacOS", contents / "Resources"
    exe.mkdir(parents=True)
    res.mkdir()
    base = base / "Contents"
    for file in ("libSimpleGraphic", "libEGL", "libGLESv2", "lcurl", "lua-utf8", "lzip", "socket"):
        shutil.copy(base / "MacOS" / (file + ".dylib"), exe)
    for directory in ("SimpleGraphic", "lua"):
        shutil.copytree(base / "Resources" / directory, res / directory, copy_function=shutil.copyfile)
    shutil.copyfile(base / "Resources/cacert.pem", res / "cacert.pem")
    shutil.copyfile(MAC / "AppIcon.icns", res / "AppIcon.icns")
    src = res / "src"
    stage_core(core, src)
    cn = res / "cn"
    cn.mkdir()
    build_overlay(src, cn, RELEASE["version"])
    for path in (MAC / "cn").glob("*.lua"):
        shutil.copyfile(path, cn / path.name)
    shutil.copyfile(MAC / "cn/tree.tsv", cn / "tree.tsv")
    shutil.copyfile(MAC / "cn/tree_tw.tsv", cn / "tree_tw.tsv")
    shutil.copytree(MAC / "cn/licenses", cn / "licenses")
    if seed:
        model = base / "Resources/cn/model"
        shutil.copytree(model, cn / "model", copy_function=shutil.copyfile)
        vocab = (model / "vocab.tsv").read_text()
        for name in ("cntranslate.dylib", "libonnxruntime.1.22.1.dylib"):
            shutil.copy(base / "MacOS" / name, exe)
    else:
        vocab = prepare_model(ROOT / "build-data/translation", cn / "model", exe)
    mcp = ["clang++", "-std=c++17", "-O2", "-arch", "arm64", "-mmacosx-version-min=13.3", MAC / "cn/mcp.mm"]
    run(*mcp, "-DPOB_MCP_STDIO", "-fobjc-arc", "-framework", "Foundation", "-o", exe / "pob2-mcp")
    run(*mcp, "-dynamiclib", "-install_name", "@rpath/pob2rpc.dylib", "-o", exe / "pob2rpc.dylib")
    run("swiftc", "-target", "arm64-apple-macosx13.3", "-parse-as-library", "-O",
        MAC / "cn/Updater.swift", "-o", exe / "pob2-update")
    for binary in ("pob2-mcp", "pob2rpc.dylib", "pob2-update"):
        run("codesign", "--force", "--sign", "-", exe / binary)

    text = generate(data, cn, base / "Resources/cn/dictionary.tsv" if seed else None)
    # 除词表外也要覆盖设置页和各面板里写死的中文。
    chars = stage / "characters.txt"
    chars.write_text(text + "".join(c for c in vocab if "\u3400" <= c <= "\u9fff")
                     + "".join(f.read_text() for f in (MAC / "cn").glob("*") if f.suffix in (".lua", ".py", ".tsv")))
    atlas = stage / "atlas"
    run("swiftc", MAC / "cn/atlas.swift", "-o", atlas)
    run(atlas, cn, chars)
    stamp = hashlib.sha256()
    stamp.update((src / "manifest.xml").read_bytes())
    for path in sorted([*src.glob("*.lua"), *src.glob("Classes/*.lua"), *src.glob("Modules/*.lua")]):
        stamp.update(path.read_bytes())
    run("clang++", "-std=c++17", "-O2", "-arch", "arm64", "-mmacosx-version-min=11.0",
        f'-DPOB_BUNDLE_VERSION_STRING="{VERSION}-cn-{stamp.hexdigest()[:12]}"',
        f'-DPOB_MAC_VERSION_STRING="{RELEASE["version"]}"',
        f'-DPOB_APP_SUPPORT_DIR="{SUPPORT}"', MAC / "launcher.cpp", "-o", exe / APP)
    info = plistlib.loads((MAC / "Info.plist.in").read_bytes())
    info.update(CFBundleExecutable=APP, CFBundleDisplayName=APP, CFBundleName=APP,
                CFBundleIdentifier="me.allon.PoB2Bilingual", CFBundleIconFile="AppIcon",
                LSMinimumSystemVersion="13.3", CFBundleVersion=str(RELEASE["build"]),
                CFBundleShortVersionString=RELEASE["version"], PoBCoreVersion=VERSION)
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))


def write_feed(archive):
    # 与 GitHub Releases 保持相同的字段，只列出当前正式包，不依赖匿名 API 额度。
    tag = "cn-v" + RELEASE["version"]
    digest = hashlib.sha256()
    with archive.open("rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            digest.update(block)
    url = f"https://github.com/allonli/PathOfBuilding-Mac-CN/releases/download/{tag}/{archive.name}"
    asset = dict(name=archive.name, size=archive.stat().st_size, state="uploaded",
                 browser_download_url=url, digest="sha256:" + digest.hexdigest())
    feed = [dict(tag_name=tag, draft=False, prerelease=False, assets=[asset])]
    archive.with_suffix(".json").write_text(json.dumps(feed) + "\n")


def build(data, base, core, seed=None):
    # 在同步目录中反复生成上千个文件会产生冲突副本，且 FinderInfo 会使签名失败。
    BUILD.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        stage = Path(tmp) / "stage"
        assemble(data, seed or base, core, stage, seed)
        app = Path(tmp) / (APP + ".app")
        run("ditto", "--noextattr", "--norsrc", stage / "Contents", app / "Contents")
        run("codesign", "--force", "--sign", "-", "--options", "runtime", "--entitlements",
            MAC / "entitlements.plist", app)
        run("codesign", "--verify", "--deep", "--strict", app)
        archive = BUILD / "PoB2-Bilingual.zip"
        packed = Path(tmp) / archive.name
        run("ditto", "-c", "-k", "--keepParent", "--norsrc", app, packed)
        shutil.move(packed, archive)
        write_feed(archive)
        print(archive)


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--data", type=Path, default=ROOT / "build-data")
    args.add_argument("--seed", type=Path, help="从经校验的双语版 .app 复用运行库、翻译模型和基础词库")
    args.add_argument("--base", type=Path, default=Path("/Applications/Path of Building - PoE2.app"))
    args.add_argument("--core", type=Path, default=Path.home() / "Library/Application Support/PathOfBuildingMacPoE2/src")
    build(**vars(args.parse_args()))
