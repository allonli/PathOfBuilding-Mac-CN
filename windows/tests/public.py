"""使用官方 Windows LuaJIT 跑合成构筑，CI 无需个人构筑、Mac 或私人交接目录。"""
import argparse
import sys
from pathlib import Path
import tempfile
from zipfile import ZipFile

import matrix
sys.path.insert(0, str(matrix.ROOT.parent / "tests"))
from compare_dps import CASE, CORE

def check(archive, baseline, core):
    wrapper = (core / "HeadlessWrapper.lua").read_text("utf-8")
    wrapper, start, _ = wrapper.partition('dofile("Launch.lua")')
    if not start or not wrapper.startswith("#@"):
        raise ValueError("请核对上游无窗口入口")
    wrapper = wrapper.split("\n", 1)[1].replace('dofile("_SimpleGraphic.def.lua")',
            (core / "_SimpleGraphic.def.lua").read_text("utf-8"))
    script = wrapper + matrix.BOOT
    with tempfile.TemporaryDirectory(dir=matrix.HERE) as folder:
        tmp = Path(folder)
        app = tmp / "双语版"
        with ZipFile(archive) as z:
            if any(p.filename.startswith("Profile/") and not p.is_dir() for p in z.infolist()):
                raise ValueError("压缩包包含用户资料")
            z.extractall(app)
        if matrix.version(app) != CORE or matrix.version(baseline) != CORE:
            raise ValueError("基线和发布核心版本不一致")
        for mode in ("original", "en", "zh", "tw", "both", "both_tw"):
            work = matrix.stage(baseline if mode == "original" else app, tmp, mode)
            print(matrix.run(work, script + CASE), flush=True)
            for key in ("plain", "magic", "dual"):
                for suffix in ("tsv", "xml"):
                    name = f"{key}.{suffix}"
                    if (work / name).read_bytes() != (tmp / "original" / name).read_bytes():
                        raise ValueError(f"数值或存档与英文基线不一致 {mode} {name}")
        # 使用发布版内的 Lua 再验证分包、失败恢复和用户确认时机。
        package_test = (matrix.ROOT.parent / "tests/packages.lua").read_text("utf-8")
        print(matrix.run(work, 'package.path="lua/?.lua"\n' + package_test), flush=True)
    print("Windows 交付包的五种语言、三套剔骨武器、数值与存档通过")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--zip", type=Path, default=matrix.ROOT / "dist/PoB2-Bilingual-Windows-x64.zip")
    p.add_argument("--base", type=Path, default=matrix.ROOT / ("base-" + CORE))
    p.add_argument("--core", type=Path, default=matrix.ROOT.parent / "build-cn/core")
    args = p.parse_args()
    check(args.zip.resolve(), args.base.resolve(), args.core.resolve())
