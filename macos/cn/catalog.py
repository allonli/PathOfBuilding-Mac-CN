"""用 python3 macos/cn/catalog.py <WebPoB 仓库> 从离线快照重新生成 catalog.tsv。"""
import argparse
from collections import Counter
import json
from pathlib import Path
import re

# 对齐 CN.stat。包括符号的一整个范围是一个数值，例如 +(5-8)。
NUMBER = r"\d+(?:\.\d+)?"
TOKEN = re.compile(rf"[+-]?(?:\{{\d+\}}|\(-?{NUMBER}--?{NUMBER}\)|{NUMBER})")


def template(en, zh):
    # {0}、{1} 交换顺序时不能线性回填。范围端点、正负号也必须同时匹配。
    if TOKEN.findall(en) != TOKEN.findall(zh) or "#" in en + zh:
        return None
    key, value = TOKEN.sub("#", en), TOKEN.sub("#", zh)
    if re.search(r"[{}\[\]<>]", key + value):
        return None
    return key, value


def extract(source):
    data = source / "apps/web/public/data"

    def load(category):
        return json.loads((data / f"poe2-{category}.json").read_text(encoding="utf-8"))

    rows = {}

    def add(kind, en, zh):
        if not en or not zh or not re.search("[一-鿿]", zh) or re.search("[a-zA-Z]", zh):
            return
        if not re.search("[a-zA-Z]", en) or "\n" in en + zh:
            return
        if kind == "stat":
            pair = template(en, zh)
            if pair is None:
                return
            en, zh = pair
        rows.setdefault((kind, en.strip().lower()), zh.strip())

    def stats(row, source_key, target_key):
        source_lines = row.get(source_key, [])
        translated = row.get(target_key, [])
        if len(source_lines) != len(translated):
            return
        for en, zh in zip(source_lines, translated):
            add("stat", en, zh)

    mods = load("item-mods")
    for mod in mods["mods"]:
        stats(mod, "s", "sz")
    for essence in mods["essences"]:
        add("item", essence["en"], essence.get("zh"))
    gems = load("gems")
    for gem in gems["gems"] + gems.get("pre1Gems", []):
        add("gem", gem["en"], gem.get("zh"))
        stats(gem, "st", "stZh")
    for monster in load("spectres")["monsters"]:
        add("monster", monster["en"], monster.get("zh"))
    for name, base in load("bases")["bases"].items():
        add("item", name, base.get("zh"))
    for item in load("uniques")["uniques"]:
        add("item", item["en"], item.get("zh"))
        add("item", item["b"], item.get("bz"))
    templates = source / "packages/i18n/src/officialItemTemplates.json"
    for en, zh, *_ in json.loads(templates.read_text(encoding="utf-8")):
        add("stat", en, zh)
    return rows


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    args = parser.parse_args()
    rows = extract(args.source)
    output = "".join(f"{kind}\t{name}\t{value}\n" for (kind, name), value in sorted(rows.items()))
    Path(__file__).with_suffix(".tsv").write_text(output, encoding="utf-8")
    print(dict(Counter(kind for kind, key in rows)))
