"""核对正式包和旧版启动确认，再在隔离目录重放原生检查、下载、安装、失败恢复。"""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import uuid
import xml.etree.ElementTree as ET
import zipfile

from compare_dps import ARCHIVE, ORIGINAL, ROOT

release = json.loads((ROOT / "shared/version.json").read_text())


def verify_package(folder):
    tag = "cn-v" + release["version"]
    digest = hashlib.sha256()
    with ARCHIVE.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1048576), b""):
            digest.update(chunk)
    index, = json.loads(ARCHIVE.with_suffix(".json").read_bytes())
    assert index["tag_name"] == tag and not index["draft"] and not index["prerelease"]
    asset, = [a for a in index["assets"] if a["name"] == ARCHIVE.name]
    assert asset["size"] == ARCHIVE.stat().st_size and asset["digest"] == "sha256:" + digest.hexdigest()
    assert asset["name"] == ARCHIVE.name and asset["state"] == "uploaded"
    assert asset["browser_download_url"] == f"https://github.com/allonli/PathOfBuilding-Mac-CN/releases/download/{tag}/{ARCHIVE.name}"
    with zipfile.ZipFile(ARCHIVE) as package:
        for path in package.namelist():
            assert path.startswith("PoB2 Bilingual.app/") and ".." not in Path(path).parts, path
            assert not set(Path(path).parts).intersection({
                "Settings.xml", "Profile", "Builds", "poe_api_response.json", "build-data", "last-check", "Updates",
            }), path
            if path.lower().endswith(".xml"):
                assert path == "PoB2 Bilingual.app/Contents/Resources/src/manifest.xml", path
    subprocess.run(["ditto", "-x", "-k", ARCHIVE, folder], check=True)
    app = folder / "PoB2 Bilingual.app"
    subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
    src = app / "Contents/Resources/src"
    doc = ET.parse(src / "manifest.xml")
    assert doc.find("Version").get("number") == release["core"]
    for record in doc.findall("File"):
        path = record.get("name").replace("{space}", " ")
        original = (src / path).read_bytes()
        assert original == (ORIGINAL / path).read_bytes(), path
        assert record.get("sha1") in (hashlib.sha1(original).hexdigest(),
                                      hashlib.sha1(original.replace(b"\n", b"\r\n")).hexdigest()), path
    # 1.0 和 1.0.1 只接受保留启动确认协议的包。
    markers = folder / "Updates"
    markers.mkdir()
    subprocess.run([app / "Contents/MacOS/pob2-update"],
                   env=dict(os.environ, POB_MAC_USER_DIR=str(folder), POB_UPDATE_BOOT="../outside"),
                   check=True, timeout=10)
    assert not (folder / "outside").exists()
    print(f"正式包和签名通过，{len(doc.findall('File'))} 个官方文件原样保留。SHA256 {digest.hexdigest()}")
    return app / "Contents"


def run_update(app, home, count, failure=False, nonce=None):
    env = dict(POB_SKIP_PACKAGE="1", HOME=str(home), POB_MAC_USER_DIR=str(home), SG_BASE_PATH=str(app / "Resources"),
               POB_LIBRARY_PATH=str(app / "MacOS"), POB_TEST_CORE=str(ORIGINAL), EXPECTED_FILES=str(count))
    if failure:
        env["EXPECT_FAILURE"] = "1"
    if nonce:
        env["POB_UPDATE_BOOT"] = nonce
    subprocess.run([sys.executable, "-B", ROOT / "tests/compare_dps.py", "--lua"], cwd=home / "src",
                   input=(ROOT / "tests/updates.lua").read_text(), text=True, env=env, check=True, timeout=90)


def exercise(app, home):
    # 用本地 file:// 清单运行包里的原版更新脚本，不依赖 GitHub 在线状态。
    src, remote = home / "src", home / "repo"
    shutil.copytree(app / "Resources/src", src)
    (src / "Update").mkdir()
    (home / "Profile/Builds").mkdir(parents=True)
    (home / "language").write_text("zh\n")
    doc = ET.parse(src / "manifest.xml")
    root = doc.getroot()
    changed = {"Modules/Main.lua", "Classes/ImportTab.lua", "lua/xml.lua"}
    for node in doc.findall("Source"):
        node.set("url", remote.as_uri() + "/")
    for node in doc.findall("File"):
        name = node.get("name")
        if name not in changed and name != "changelog.txt":
            root.remove(node)
            continue
        (remote / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src / name, remote / name)
    remote_doc = ET.fromstring(ET.tostring(root))
    for node in remote_doc:
        if node.get("part") == "runtime_lua":
            node.set("part", "runtime")
            if node.tag == "Source":
                node.set("platform", "win32")
    ET.SubElement(remote_doc, "File", name="skip.dll", runtime="win32", part="runtime", sha1="0" * 40)
    ET.ElementTree(remote_doc).write(remote / "manifest.xml", encoding="UTF-8", xml_declaration=True)
    for node in doc.findall("File"):
        if node.get("name") in changed:
            node.set("sha1", "1" * 40)
    doc.find("Version").set("number", "0.0.1")
    doc.write(src / "manifest.xml", encoding="UTF-8", xml_declaration=True)
    broken = "Classes/ImportTab.lua"
    (remote / broken).write_bytes(b"bad download")
    run_update(app, home, len(changed), failure=True)
    assert not (src / "Update/opFile.txt").exists()
    assert ET.parse(src / "manifest.xml").find("Version").get("number") == "0.0.1"
    shutil.copyfile(src / broken, remote / broken)
    run_update(app, home, len(changed))
    assert ET.parse(src / "manifest.xml").find("Version").get("number") == release["core"]
    assert not (src / "skip.dll").exists() and not (src / "Update/opFile.txt").exists()
    for name in changed:
        assert (src / name).read_bytes() == (remote / name).read_bytes()
    # 官方可能只改文件，不另发版本号或标签。保留新源码，同时继续在内存中加载汉化。
    name = "Modules/Main.lua"
    hotfix = b"-- upstream hotfix\n" + (remote / name).read_bytes()
    (remote / name).write_bytes(hotfix)
    remote_doc.find(f"File[@name='{name}']").set("sha1", hashlib.sha1(hotfix).hexdigest())
    ET.ElementTree(remote_doc).write(remote / "manifest.xml", encoding="UTF-8", xml_declaration=True)
    run_update(app, home, 1)
    assert (src / name).read_bytes() == hotfix
    print("同版本热修复只下载一个变更文件。")
    # 完整运行 Lua 首帧到旧版等待的确认文件，单独执行辅助程序无法覆盖进程参数错误。
    (home / "Updates").mkdir()
    nonce = str(uuid.uuid4()).upper()
    run_update(app, home, 0, nonce=nonce)
    assert (home / "Updates" / nonce).read_text() == release["version"]
    print("旧版换包后收到新版本首帧确认。")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp)
        exercise(verify_package(path), path / "test profile")
