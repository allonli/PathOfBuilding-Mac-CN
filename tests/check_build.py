"""用已有构筑的临时副本对照英文核心，并启动隔离的原生窗口。"""
from pathlib import Path
import argparse
import subprocess
import tempfile
import xml.etree.ElementTree as ET

import check_window
import compare_dps as core


def fixture(path):
    root = ET.parse(path).getroot()
    assert root.tag == "PathOfBuilding2" and root.find(".//Skills/SkillSet/Skill/Gem") is not None
    # 不传递授权、角色名、笔记及队友数据。只测试当前角色自身的构筑。
    for name in ("Import", "Notes", "Party"):
        for node in root.findall(name):
            root.remove(node)
    for node in root.findall("TreeView"):
        for key in ("searchStr", "title"):
            node.attrib.pop(key, None)
    return ET.tostring(root, encoding="utf-8")


def compare(root, app):
    case = (core.ROOT / "tests/build.lua").read_text()
    base = core.run(core.ORIGINAL, core.EN_APP, root, "original", case)
    for mode in ("en", "both", "both_tw", "zh", "tw"):
        result = core.run(app / "Resources/src", app, root, mode, case)
        for name in ("stats.tsv", "saved.xml"):
            assert (base / name).read_bytes() == (result / name).read_bytes(), (mode, name)
    print("构筑在五种模式下的数值和存档均与原版一致。")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path, help="本地构筑 XML 路径")
    path = parser.parse_args().build
    before = path.read_bytes()
    xml = fixture(path)
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        (root / "build.xml").write_bytes(xml)
        subprocess.run(["ditto", "-x", "-k", core.ARCHIVE, root], check=True)
        compare(root, root / "PoB2 Bilingual.app/Contents")
    check_window.main(xml)
    assert path.read_bytes() == before, "原构筑在验收期间发生了变化"


if __name__ == "__main__":
    main()
