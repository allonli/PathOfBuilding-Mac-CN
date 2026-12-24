"""从交付 ZIP 安装、首次打开、并列升级与回退，不在用户桌面上激活窗口。"""
import argparse
import os
import hashlib
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import ZipFile
import desktop
import matrix

p = argparse.ArgumentParser()
p.add_argument("--zip", type=Path, default=matrix.ROOT / "dist/PoB2-Bilingual-1.0-win.2-0.28.1-x64.zip")
p.add_argument("--handoff", type=Path, default=matrix.DEFAULT_HANDOFF)
args = p.parse_args()
pack = args.zip.resolve()
checksum = pack.with_suffix(".zip.sha256").read_text("ascii").split()[0]
assert matrix.digest(pack) == checksum


def opened(app, title):
    win = desktop.run(app, close_after=14, timeout=55)
    assert any(cls == "GLFW30" and title in text for _, cls, text in win), win
    assert ET.parse(app/"Profile/Settings.xml").find("Misc").get("mcpEnabled") == "false"


with tempfile.TemporaryDirectory(dir=matrix.HERE, prefix="package-") as tmp:
    old, new = Path(tmp)/"打开 ZIP", Path(tmp)/"更新 测试"
    with ZipFile(pack) as zip_file:
        assert not any(i.filename.startswith("Profile/") and not i.is_dir() for i in zip_file.infolist())
        zip_file.extractall(old)
    raw = old/"Profile/Builds/05.xml"
    opened(old, "PoB2 Bilingual")
    assert not (old/"Profile/language").exists()
    shutil.copyfile(args.handoff/"fixtures/05.xml", raw)
    (old/"Profile/language").write_text("tw\n")
    # 固定旧副本的测试设置，打开后可用繁体窗口标题确认继承。
    snapshot = {f.relative_to(old):matrix.digest(f) for f in (old/"Profile").rglob("*") if f.is_file()}
    command = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "RemoteSigned",
               "-File", str(old/"Install-Update.ps1"), "-ZipPath", str(pack), "-Sha256", checksum,
               "-TargetName", new.name]
    # Python 继承了宿主 pwsh 7 的模块搜索路径，让 Windows PowerShell 5.1 加载自己的内置模块。
    env = {k:v for k,v in os.environ.items() if k.upper() != "PSMODULEPATH"}
    subprocess.run(command, check=True, timeout=150, stdout=subprocess.PIPE, env=env)
    assert all(matrix.digest(old/p) == value == matrix.digest(new/p) for p,value in snapshot.items())
    with ZipFile(pack) as zip_file:
        for info in zip_file.infolist():
            if not info.is_dir():
                assert matrix.digest(new/info.filename) == hashlib.sha256(zip_file.read(info)).hexdigest(), info.filename
    print("PASS 完整交付包安装、用户目录副本及逐文件校验",flush=True)
    opened(new, "流亡黯道２構築助手")
    opened(old, "流亡黯道２構築助手")
    assert matrix.digest(raw) == matrix.digest(args.handoff/"fixtures/05.xml")
    print("PASS 未注入脚本的原包首次启动、更新后重开、回退后重开")
