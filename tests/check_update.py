"""测试更新计划和真实发布包。故意破坏临时副本，签名拒绝是预期行为。"""
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "macos"))
from cn.release import VERSION, plan

current = dict(version="1.0", core="0.28.0", build=12)
assert plan(current, "v0.28.0", "cn-v1.0") is None
assert plan(current, "v0.27.5", "cn-v1.0") is None
assert plan(current, "v0.28.1", "cn-v1.0") == dict(version="1.0.1", core="0.28.1", build=13)
for stable, latest in [("v0.29.0-beta", "cn-v1.0"), ("v0.29.0", "cn-v0.4.4")]:
    try:
        plan(current, stable, latest)
        raise AssertionError(f"错误的升级方案 {stable} {latest}")
    except ValueError:
        pass

release = json.loads(VERSION.read_text())
archive = ROOT / "build-cn/PoB2-Bilingual.zip"
digest = hashlib.sha256()
with archive.open("rb") as stream:
    for chunk in iter(lambda: stream.read(1048576), b""):
        digest.update(chunk)
with zipfile.ZipFile(archive) as package:
    for path in package.namelist():
        assert path.startswith("PoB2 Bilingual.app/") and ".." not in Path(path).parts, path
        assert not set(Path(path).parts).intersection({
            "Settings.xml", "Profile", "Builds", "poe_api_response.json", "build-data", "last-check", "Updates",
        }), path
        if path.lower().endswith(".xml"):
            assert path == "PoB2 Bilingual.app/Contents/Resources/src/manifest.xml", path
with tempfile.TemporaryDirectory() as tmp:
    test = Path(tmp) / "check"
    subprocess.run(["swiftc", "-DUPDATER_TESTS", "-parse-as-library", ROOT / "macos/cn/Updater.swift",
                    ROOT / "tests/updates.swift", "-o", test], check=True)
    subprocess.run([test, archive, tmp, release["version"], "sha256:" + digest.hexdigest(), release["core"]],
                   check=True, timeout=150)
    assert (Path(tmp) / "resumed").is_file(), "更新程序在等待退出时提前结束"
print(f"PoB2 Bilingual {release['version']} · PoB {release['core']} · SHA256 {digest.hexdigest()}")
