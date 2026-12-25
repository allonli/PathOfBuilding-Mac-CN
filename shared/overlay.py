"""构建时只在副本上生成名称和界面改动，保持官方清单中的文件逐字节不变。"""
from difflib import SequenceMatcher
import json
from pathlib import Path
import shutil
import tempfile

from .patch import patch


def changes(source, translated, name):
    left, right = source.splitlines(True), translated.splitlines(True)
    # 连同少量未改动的相邻行定位，允许后续热修复在其它行增删代码。
    for group in SequenceMatcher(None, left, right, autojunk=False).get_grouped_opcodes(2):
        old = "".join(left[group[0][1]:group[-1][2]])
        new = "".join(right[group[0][3]:group[-1][4]])
        if not old or source.count(old) != 1:
            raise ValueError(f"{name} 的汉化片段无法唯一定位")
        yield old, new


def build_overlay(src, cn, version):
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        files = [src / "Launch.lua", *sorted(src.glob("Classes/*.lua")), *sorted(src.glob("Modules/*.lua"))]
        for path in files:
            target = work / path.relative_to(src)
            target.parent.mkdir(exist_ok=True)
            shutil.copyfile(path, target)
        patch(work)
        with (cn / "patches.lua").open("w", encoding="utf-8") as out:
            out.write("return {\n")
            for path in files:
                name = path.relative_to(src).as_posix()
                old, new = path.read_text(), (work / name).read_text()
                if old == new:
                    continue
                out.write(f'["{name}"] = {{\n')
                for before, after in changes(old, new, name):
                    out.write("{" + json.dumps(before, ensure_ascii=False) + ","
                              + json.dumps(after, ensure_ascii=False) + "},\n")
                out.write("},\n")
            out.write("}\n")

    # 沿用 Mac 原版的清单过滤、运行库分区及子线程初始化，仅替换加载入口。
    entry = (Path(__file__).resolve().parents[1] / "macos/mac_entry.lua").read_text()
    bootstrap, handoff, _ = entry.partition('dofile("Launch.lua")')
    if not handoff:
        raise ValueError("请核对 Mac 启动入口")
    init = ('dofile(os.getenv("SG_BASE_PATH") .. "/cn/language.lua")\n'
            f'CN.version = "{version}"\n'
            'dofile(CN.root .. "/update.lua")\n'
            'dofile(CN.root .. "/packages.lua")\n'
            'dofile(CN.root .. "/overlay.lua")')
    # 入口后半段是英文版 DMG 的弹窗提醒，不能让它给双语版推荐英文安装包。
    (src / "mac_entry.lua").write_text(bootstrap + init + "\n")
