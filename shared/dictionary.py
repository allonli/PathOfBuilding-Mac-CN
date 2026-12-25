"""从离线 PoE2Glossary 快照构建只供显示和查询的词库。"""
import csv
import hashlib
import json
import re
import subprocess
from pathlib import Path
from .panels import _CAPTIONS


def compact(value):
    return " ".join(value.split())


def original(data):
    def load(name):
        return json.loads((data / name).read_text(encoding="utf-8"))

    catalog = load("glossary-metadata.json")["entries"]
    rows = {}
    # 原词表将两个中文地区写在同一行，例如「狂热之弓（盲信之弓）」。
    tw = {}
    names = traditional_names()
    with (data / "glossary.csv").open(encoding="utf-8-sig", newline="") as f:
        for row in csv.DictReader(f):
            if row["tgt_lng"] != "zh-CN":
                continue
            name = row["source"].strip().casefold()
            zh, _, variant = row["target"].partition("（")
            zh = zh.strip()
            if variant and variant.endswith("）"):
                choices = variant[:-1].split("／")
                if names.get(name) not in choices:
                    names[name] = choices[0]
            if not re.search("[一-鿿]", zh):
                continue
            # 交易下拉框按英文全名取词，返回的价格用短代码，二者共用同一份地区文本。
            if name.endswith(" orb") or name.startswith("orb of ") or name in (
                    "mirror of kalandra", "conquerors of wraeclast", "artificer's orb"):
                rows["currency" if name != "conquerors of wraeclast" else "league", name] = zh
            # 涂油材料既有交易名称，也会出现在珠宝制作的物品检索中。
            if re.match(r"^(ancient )?(diluted |concentrated |potent )?liquid ", name):
                rows["currency", name] = rows["item", name] = zh
            # 与 Poe2Glossary/build_data.py 的英文词条标识一致，避免同名跨类别错配。
            key = "csv-" + hashlib.sha1(name.encode()).hexdigest()[:12]
            for entry in catalog.get(key, []):
                kind = {"技能": "gem", "辅助宝石": "gem", "装备": "item",
                        "天赋": "node", "职业": "class"}.get(entry["group"])
                if kind:
                    rows[kind, name] = zh
                for tag in entry.get("tags", []):
                    if tag.get("zh") and tag.get("en"):
                        rows["tag", tag["en"].casefold()] = tag["zh"]

    for skill in load("skills.json")["skills"]:
        name = skill["en"].casefold()
        if skill.get("zh"):
            rows["gem", name] = skill["zh"]
        if skill.get("descriptionZh"):
            rows["description", name] = compact(skill["descriptionZh"])

    for record in load("sentences.json"):
        en, zh = record["en"], record["zh"].rstrip(" 。")
        if en.count("#") == zh.count("#"):
            rows["stat", en.lower()] = zh
    return rows, tw, names


def traditional_names():
    names = Path(__file__).with_name("glossary_tw.tsv").read_text().splitlines()
    return {en.casefold(): value for en, value in (line.split("\t") for line in names)}


def generate(data, target, seed=None):
    if seed:
        # 公开构建复用已发布的词典，不需要开发机上的原始抓取数据。
        rows, tw, names = {}, {}, traditional_names()
        previous = {}
        for line in seed.read_text().splitlines():
            kind, word, zh, hant, _, _ = line.split("\t")
            rows[kind, word] = zh
            previous[kind, word] = (zh, hant)
        for line in Path(__file__).with_name("currencies.tsv").read_text().splitlines():
            kind, word, zh, hant = line.split("\t")
            rows[kind, word], tw[kind, word] = zh, hant
            if "liquid " in word:
                rows["item", word], tw["item", word] = zh, hant
    else:
        rows, tw, names = original(data)
    for line in Path(__file__).with_name("supplement.tsv").read_text().splitlines():
        name, zh = line.split("\t")
        if "#" in name:
            assert name.count("#") == zh.count("#"), name
            rows["stat", name.lower()] = zh
        else:
            alias = {"Oisin's Oath": "Oisín's Oath", "Morrigan's Insight": "Mórrigan's Insight"}.get(name)
            if alias:
                rows["gem", name.lower()] = zh
                rows["description", name.lower()] = rows["description", alias.casefold()]
            else:
                rows["node", name.lower()] = zh
    for name in ("tree.tsv", "catalog.tsv"):
        for line in Path(__file__).with_name(name).read_text().splitlines():
            kind, en, zh = line.split("\t")
            if name != "tree.tsv" or kind == "node":
                rows.setdefault((kind, en.lower()), zh)
    for name in ("unique.tsv", "modlines.tsv", "gemstats.tsv"):
        for line in Path(__file__).with_name(name).read_text().splitlines():
            en, zh = line.split("\t")
            refs = sorted(map(int, re.findall(r"\{(\d+)\}", zh)))
            if refs != list(range(1, en.count("#") + 1)):
                raise ValueError(f"{name} 词缀的数值引用不完整 {en}")
            rows["unique", en.lower()] = zh
    for en, spec in _CAPTIONS.items():
        rows["ui", en.lower()] = spec[0] if isinstance(spec, tuple) else spec
    for name in ("config.tsv", "config_tips.tsv", "hints.tsv", "ui.tsv", "buffs.tsv", "flavour.tsv"):
        for line in Path(__file__).with_name(name).read_text().splitlines():
            if not line.strip():
                continue
            en, zh = line.split("\t")
            rows["ui", compact(en).lower()] = zh
    for section in ("trade", "trade_mods"):
        for line in Path(__file__).with_name(section + ".tsv").read_text().splitlines():
            if not line.strip():
                continue
            en, zh = line.split("\t")
            if section == "trade_mods" and en.count("#") != zh.count("#"):
                raise ValueError(f"交易词缀占位符不匹配 {en}")
            rows[section, compact(en).lower()] = zh
    for line in Path(__file__).with_name("keywords.tsv").read_text().splitlines():
        word, zh, *variant = line.split("\t")
        rows["keyword", word] = zh
        if variant:
            tw["keyword", word] = variant[0]
    for source in ("tree_tw.tsv", "skills_tw.tsv"):
        for line in Path(__file__).with_name(source).read_text().splitlines():
            kind, name, value = line.split("\t")
            tw[kind, name.lower()] = value
    for name, alias in (("oisin's oath", "oisín's oath"), ("morrigan's insight", "mórrigan's insight")):
        for kind in ("gem", "description"):
            if (kind, alias) in tw:
                tw[kind, name] = tw[kind, alias]
    lines = []
    for (kind, name), zh in sorted(rows.items()):
        variant = tw.get((kind, name), "")
        if seed and not variant and (kind, name) in previous and previous[kind, name][0] == zh:
            variant = previous[kind, name][1]
        if not variant and kind in ("class", "gem", "node", "item", "monster", "tag", "currency", "league"):
            variant = names.get(name, "")
        lines.append("\t".join((kind, name, compact(zh), compact(variant))))
    dest = target / "dictionary.tsv"
    subprocess.run(["swift", str(Path(__file__).with_name("pinyin.swift")), str(dest)],
                   input="\n".join(lines) + "\n", text=True, check=True)
    return dest.read_text()
