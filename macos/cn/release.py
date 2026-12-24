"""生成双语版发布计划，按 Mac 运行库的分发规则整理上游正式版源码。"""
import argparse
import json
from pathlib import Path
import re
import shutil
import xml.etree.ElementTree as ET

VERSION = Path(__file__).with_name("version.json")


def components(text):
    if not re.fullmatch(r"(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){1,2}", text):
        raise ValueError(f"非稳定版本 {text!r}")
    values = tuple(map(int, text.split(".")))
    return values + (0,) * (3 - len(values))


def plan(current, stable, latest):
    """只在上一个双语包已发布且上游核心严格更新时递增补丁号。"""
    if not re.fullmatch(r"v\d+\.\d+\.\d+", stable):
        raise ValueError(f"上游发布标签不符合预期 {stable!r}")
    core = stable[1:]
    if components(core) <= components(current["core"]):
        return None
    if latest != "cn-v" + current["version"]:
        raise ValueError("双语版源码与正式发布记录不一致，请核实上次发布")
    major, minor, patch = components(current["version"])
    return dict(version=f"{major}.{minor}.{patch + 1}", build=current["build"] + 1, core=core)


def stage(repo, seed, target, expected):
    # 仅接收上游清单可下发给 Mac 的文件。只读处理上游目录，忽略 Windows 二进制。
    manifest = ET.parse(repo / "manifest.xml")
    doc = manifest.getroot()
    version = doc.find("Version")
    if doc.tag != "PoBVersion" or version.get("number") != expected:
        raise ValueError(f"发布标签与核心清单不符，期望 {expected}")
    version.attrib.update(platform="macos", branch="master")
    for source in doc.findall("Source"):
        if source.get("part") == "runtime":
            source.attrib.update(part="runtime_lua", platform="macos")
    target.mkdir(parents=True, exist_ok=False)
    seen = set()
    for entry in doc.findall("File"):
        name, part = entry.get("name"), entry.get("part")
        path = Path(name)
        if path.is_absolute() or ".." in path.parts or not path.parts:
            raise ValueError(f"非法清单路径 {name}")
        if entry.get("runtime") == "win32" or entry.get("platform") == "win32":
            doc.remove(entry)
            continue
        if entry.get("runtime", "macos") != "macos" or entry.get("platform", "macos") != "macos":
            raise ValueError(f"未知平台 {entry.attrib}")
        if part == "runtime":
            if path.parts[0] != "lua" or path.suffix != ".lua":
                if not (seed / "Contents/Resources" / path).is_file():
                    raise ValueError(f"Mac 运行库缺少 {name}，必须手动适配")
                doc.remove(entry)
                continue
            entry.set("part", "runtime_lua")
            source = repo / "runtime" / path
        elif part in ("program", "tree"):
            source = repo / "src" / path
        elif part == "default":
            source = repo / path
        else:
            raise ValueError(f"未知清单分区 {part}")
        if name.casefold() in seen or source.is_symlink() or repo.resolve() not in source.resolve().parents:
            raise ValueError(f"重复条目或意外链接 {name}")
        seen.add(name.casefold())
        (target / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target / path)
    # 两个测试入口不属于发布清单，build-cn.py 不会把它们放进应用。
    for name in ("HeadlessWrapper.lua", "_SimpleGraphic.def.lua"):
        shutil.copyfile(repo / "src" / name, target / name)
    manifest.write(target / "manifest.xml", encoding="utf-8", xml_declaration=True)
    print(f"已整理 {len(seen)} 个 macOS 文件，核心 {expected}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    cmd = parser.add_subparsers(dest="cmd", required=True)
    auto = cmd.add_parser("plan")
    auto.add_argument("stable")
    auto.add_argument("latest")
    prepare = cmd.add_parser("stage")
    for arg in ("repo", "seed", "target"):
        prepare.add_argument(arg, type=Path)
    args = parser.parse_args()
    current = json.loads(VERSION.read_text())
    if args.cmd == "plan":
        new = plan(current, args.stable, args.latest)
        if new:
            VERSION.write_text(json.dumps(new) + "\n")
            print(f'新双语版 {new["version"]}，核心 {new["core"]}')
        else:
            print("核心已是当前正式版或更新版本")
    else:
        stage(args.repo, args.seed, args.target, current["core"])
