"""在临时 Mac 应用里验证底部更新按钮、错误重试、稍后安装和确认行为。"""
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile

from compare_dps import ARCHIVE, ROOT


def driver():
    digest = hashlib.sha256(b"ready").hexdigest()
    return '\nlocal QAsha="' + digest + '"\n' + (ROOT / "tests/package_window.lua").read_text("utf-8")


def check():
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp)
        subprocess.run(["ditto", "-x", "-k", "--norsrc", "--noextattr", ARCHIVE, directory], check=True)
        app = directory / "PoB2 Bilingual.app"
        subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
        home = directory / "测试 升级"
        profile = home / "Library/Application Support/PathOfBuildingMacPoE2CN"
        (profile / "Updates").mkdir(parents=True)
        (profile / "language").write_text("zh\n")
        with (app / "Contents/Resources/src/mac_entry.lua").open("a") as f:
            f.write(driver())
        subprocess.run(["codesign", "--force", "--sign", "-", "--options", "runtime", "--entitlements",
                        ROOT / "macos/entitlements.plist", app], check=True)
        events = home / "events.txt"
        try:
            subprocess.run([app / "Contents/MacOS/PoB2 Bilingual"], env=dict(os.environ, HOME=str(home)),
                           timeout=60, check=True)
        finally:
            if events.exists():
                print(events.read_text())
        assert events.read_text().splitlines()[-1] == "PASS"


if __name__ == "__main__":
    check()
