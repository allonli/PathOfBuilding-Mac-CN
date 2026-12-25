"""用新版本的实际签名 ZIP 检查换包、重开确认和启动失败回退。仅打开临时目录内的应用。"""
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

from compare_dps import ARCHIVE, ROOT

sys.path.insert(0, str(ROOT))
from shared.distribution import RELEASE, REPO, digest


def check():
    with tempfile.TemporaryDirectory() as temp:
        home = Path(temp).resolve() / "测试 安装"
        app = home / "PoB2 Bilingual.app"
        contents = app / "Contents"
        exe = contents / "MacOS"
        resources = contents / "Resources"
        profile = home / "Library/Application Support/PathOfBuildingMacPoE2CN"
        updates = profile / "Updates"
        updates.mkdir(parents=True)
        marker = profile / "Profile/Builds/保留样例.xml"
        marker.parent.mkdir(parents=True)
        marker.write_bytes(b"<fixture/>")
        (profile / "language").write_text("zh\n")
        env = dict(os.environ, HOME=str(home), POB_MAC_USER_DIR=str(profile), POB_SKIP_UPDATE="1")
        exe.mkdir(parents=True)
        (resources / "cn").mkdir(parents=True)
        with ZipFile(ARCHIVE) as z:
            current = plistlib.loads(z.read("PoB2 Bilingual.app/Contents/Info.plist"))
        current.update(CFBundleShortVersionString="1.0.2", CFBundleVersion="14", PoBCoreVersion="0.28.1")
        (contents / "Info.plist").write_bytes(plistlib.dumps(current))
        (resources / "cn/release.json").write_text(json.dumps(dict(repository=REPO)))
        empty = exe / "PoB2 Bilingual"
        subprocess.run(["cc", "-x", "c", "-", "-o", empty], input=b"int main(void){return 0;}", check=True)
        helper = exe / "pob2-update"
        subprocess.run(["swiftc", "-parse-as-library", "-D", "UPDATER_TESTS", ROOT / "macos/cn/Updater.swift",
                        ROOT / "tests/installer.swift", "-o", helper], check=True)
        subprocess.run(["codesign", "--force", "--deep", "--sign", "-", app], check=True)
        # 父应用先退出。单独的管道只等待安装器结果，不继承给被启动的新应用。
        def install(path, success):
            sha = digest(path)
            cache = updates / ("PoB2-" + sha + ".zip")
            shutil.copyfile(path, cache)
            args = [str(helper), "install", RELEASE["version"], sha, str(path.stat().st_size)]
            parent = ("import subprocess,sys,time; "
                      "subprocess.Popen(sys.argv[1:]); time.sleep(1)")
            result = subprocess.Popen([sys.executable, "-c", parent, *args], cwd=home, env=env,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            result.wait(timeout=10)
            out = result.communicate(timeout=150)[0].decode(errors="replace")
            if ("INSTALLED" if success else "ROLLBACK") not in out:
                raise AssertionError(out[-1200:])
            assert marker.read_bytes() == b"<fixture/>"
            assert (profile / "language").read_text().strip() == "zh"
            assert cache.exists() != success
            print(out.strip()[-180:])

        # 损坏场景通过签名、结构和摘要校验，启动时立即退出。必须恢复原来的程序。
        stage = home / "stage"
        broken = stage / app.name
        src = broken / "Contents/Resources"
        (src / "src").mkdir(parents=True)
        (src / "cn").mkdir()
        (src / "cn/dictionary.tsv").touch()
        (src / "src/manifest.xml").write_text(
            '<PoBVersion><Version platform="macos" number="' + RELEASE["core"] + '"/></PoBVersion>')
        meta = dict(current, CFBundleShortVersionString=RELEASE["version"],
                    CFBundleVersion=str(RELEASE["build"]), PoBCoreVersion=RELEASE["core"])
        (broken / "Contents/Info.plist").write_bytes(plistlib.dumps(meta))
        binaries = broken / "Contents/MacOS"
        binaries.mkdir()
        for name in ("PoB2 Bilingual", "pob2-update"):
            stub = binaries / name
            subprocess.run(["cc", "-x", "c", "-", "-o", stub], input=b"int main(void){return 3;}", check=True)
        subprocess.run(["codesign", "--force", "--deep", "--sign", "-", broken], check=True)
        bad = home / "failure.zip"
        subprocess.run(["ditto", "-c", "-k", "--keepParent", "--norsrc", broken, bad], check=True)
        install(bad, False)
        assert plistlib.loads((contents / "Info.plist").read_bytes()) == current
        install(ARCHIVE, True)
        assert plistlib.loads((contents / "Info.plist").read_bytes())["CFBundleShortVersionString"] == RELEASE["version"]
        assert plistlib.loads((updates / "Previous.app/Contents/Info.plist").read_bytes()) == current
        subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
        assert (profile / "src/manifest.xml").is_file()
        print("测试应用换包后正常启动并回传版本，备份、语言、构筑和签名一致。")


if __name__ == "__main__":
    check()
