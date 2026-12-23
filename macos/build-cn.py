#!/usr/bin/env python3
"""用已安装的 mac-v0.1.4 运行库及 0.27.0 核心生成独立、离线的双语版。"""
import argparse
import hashlib
import tempfile
from pathlib import Path
import plistlib
import shutil
import subprocess
import xml.etree.ElementTree as ET

from cn.dictionary import generate
from cn.patch import patch
from cn.model import prepare_model

MAC = Path(__file__).resolve().parent
ROOT = MAC.parent
BUILD = ROOT / "build-cn"
APP = "PoB2 Bilingual"
SUPPORT = "PathOfBuildingMacPoE2CN"
VERSION = "0.27.0"


def run(*cmd):
    subprocess.run(cmd, check=True)


def stage_core(source, src):
    # 只取上游发布清单中的程序文件，绝不打包 OAuth 令牌、账号、缓存或用户存档。
    manifest = source / "manifest.xml"
    doc = ET.parse(manifest)
    if doc.find("Version").get("number") != VERSION:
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
        (src / path).parent.mkdir(exist_ok=True, parents=True)
        shutil.copyfile(source / path, src / path)
    patch(src)


def assemble(data, base, core, stage):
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
    for path in (MAC / "cn").glob("*.lua"):
        shutil.copyfile(path, cn / path.name)
    shutil.copyfile(MAC / "cn/tree.tsv", cn / "tree.tsv")
    shutil.copyfile(MAC / "cn/tree_tw.tsv", cn / "tree_tw.tsv")
    shutil.copytree(MAC / "cn/licenses", cn / "licenses")
    vocab = prepare_model(ROOT / "build-data/translation", cn / "model", exe)
    mcp = ["clang++", "-std=c++17", "-O2", "-arch", "arm64", "-mmacosx-version-min=13.3", MAC / "cn/mcp.mm"]
    run(*mcp, "-DPOB_MCP_STDIO", "-fobjc-arc", "-framework", "Foundation", "-o", exe / "pob2-mcp")
    run(*mcp, "-dynamiclib", "-install_name", "@rpath/pob2rpc.dylib", "-o", exe / "pob2rpc.dylib")
    for binary in ("pob2-mcp", "pob2rpc.dylib"):
        run("codesign", "--force", "--sign", "-", exe / binary)

    text = generate(data, cn)
    # 除词表外也要覆盖设置页和各面板里写死的中文。
    chars = stage / "characters.txt"
    chars.write_text(text + "".join(c for c in vocab if "\u3400" <= c <= "\u9fff")
                     + "".join(f.read_text() for f in (MAC / "cn").glob("*") if f.suffix in (".lua", ".py", ".tsv")))
    atlas = stage / "atlas"
    run("swiftc", MAC / "cn/atlas.swift", "-o", atlas)
    run(atlas, cn, chars)
    stamp = hashlib.sha256()
    for path in sorted([*src.glob("*.lua"), *src.glob("Classes/*.lua"), *src.glob("Modules/*.lua")]):
        stamp.update(path.read_bytes())
    run("clang++", "-std=c++17", "-O2", "-arch", "arm64", "-mmacosx-version-min=11.0",
        f'-DPOB_BUNDLE_VERSION_STRING="{VERSION}-cn-{stamp.hexdigest()[:12]}"',
        f'-DPOB_APP_SUPPORT_DIR="{SUPPORT}"', MAC / "launcher.cpp", "-o", exe / APP)
    info = plistlib.loads((MAC / "Info.plist.in").read_bytes())
    info.update(CFBundleExecutable=APP, CFBundleDisplayName=APP, CFBundleName=APP,
                CFBundleIdentifier="me.allon.PoB2Bilingual", CFBundleIconFile="AppIcon",
                LSMinimumSystemVersion="13.3", CFBundleVersion="10", CFBundleShortVersionString="0.4.3")
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))


def build(data, base, core):
    # 在同步目录中反复生成上千个文件会产生冲突副本，且 FinderInfo 会使签名失败。
    BUILD.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        stage = Path(tmp) / "stage"
        assemble(data, base, core, stage)
        app = Path(tmp) / (APP + ".app")
        run("ditto", "--noextattr", "--norsrc", stage / "Contents", app / "Contents")
        run("codesign", "--force", "--sign", "-", "--options", "runtime", "--entitlements",
            MAC / "entitlements.plist", app)
        run("codesign", "--verify", "--deep", "--strict", app)
        archive = BUILD / "PoB2-Bilingual.zip"
        packed = Path(tmp) / archive.name
        run("ditto", "-c", "-k", "--keepParent", "--norsrc", app, packed)
        shutil.move(packed, archive)
        print(archive)


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--data", type=Path, default=ROOT / "build-data")
    args.add_argument("--base", type=Path, default=Path("/Applications/Path of Building - PoE2.app"))
    args.add_argument("--core", type=Path, default=Path.home() / "Library/Application Support/PathOfBuildingMacPoE2/src")
    build(**vars(args.parse_args()))
