"""启动隔离的原生窗口，验证语言、快捷键、悬停明细、词缀和角色选择。"""
from pathlib import Path
import os
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def run(*args, **kwargs):
    subprocess.run(args, check=True, **kwargs)


def verify(report, build=None, *, windows=False):
    scenes = {}
    for row in report.read_text().splitlines():
        name, _, text = row.partition("\t")
        assert name != "Failure", report.read_text()[-1500:]
        scenes[name] = scenes.get(name, "") + text + "\n"
        if name not in ("English", "Both", "BothTW", "DualItems"):
            visible = re.sub(r"[⌃⌘][A-Z]|0x[0-9A-Fa-f]{6}", "", text)
            if windows:
                visible = re.sub(r"\b(?:Ctrl|Shift|Alt)(?:\+[A-Z])?", "", visible)
                visible = re.sub(r"\.\.\.[\\/]Path of Exile 2[\\/]BuildPlanner[\\/][^\n]*\.build", "", visible)
            if name == "Options":
                visible = visible.replace("MCP", "")
            assert not re.search(r"[a-zA-Z]|正在翻[译譯]|未通[过過]校[验驗]", visible), row
    for name, term in {
        "InputCalc": "暴击", "InputRare": "+4 混沌弓，狂热之弓",
        "InputMods": "深渊耗散还使冰霜抗性 -13%", "InputNotes": "简繁測試：暴击與閃電，龘",
        "Import": "已授权", "Reading": "正在读取角色列表", "NoCharacter": "此账号没有可导入的角色",
        "Character": "武器大师 81 级",
    }.items():
        assert term in scenes[name], (name, term, scenes[name][:300])
    assert scenes["Import"].count("流放之路 2") == 1
    assert scenes["Platform"].count("流放之路 2") == 2
    assert "暴击" in scenes["InputCalc"].splitlines()
    assert "狂热之弓" in scenes["InputRare"].splitlines()
    assert "深渊耗散 冰霜" in scenes["InputMods"].splitlines()
    keys = "GLFW 字符回调、退格、Ctrl+F、Ctrl+V" if windows else "输入法提交、退格、⌘F、⌘V"
    print(f"原生窗口的{keys}、计算高亮、装备及词缀检索、笔记通过。")
    if build:
        assert "账号资料未公开" in scenes["Private"] and "开始" in scenes["Private"]
        assert "无法解析角色数据" in scenes["InvalidData"]
        assert "已导入装备和技能" in scenes["Imported"]
        groups = [k for k in scenes if k.startswith("Group")]
        gems = [k for k in scenes if k.startswith("Gem")]
        assert groups and gems and "（当前）" in scenes["ManageSkills"]
        for prefix in ("", "Tw"):
            for key in groups:
                # 同一组的等级和品质在三个入口中应完全一致。
                rows = [s for s in scenes[prefix+key].splitlines() if "，品质 " in s or "，品質 " in s]
                assert rows, prefix + key
                for panel in ("Group", "Side", "Calc"):
                    name = prefix + key.replace("Group", panel)
                    lines = scenes[name]
                    assert any(text in lines for text in ("主动技能 1：", "主動技能 1：", "未生效的宝石", "未生效的寶石")), name
                    assert all(row in lines for row in rows), name
            for key in gems:
                tip = scenes[prefix + key]
                assert ("\n輔\n" if prefix else "\n辅\n") in tip and "\n主\n" in tip, prefix + key
                assert re.search(r"^ {4,}\S", tip, re.MULTILINE), prefix + key
                assert scenes[prefix + key.replace("Gem", "Quality")]
        for gem, zh, tw in (
            (b"Eviscerate", "打击次数 +1", "打擊次數 +1"),
            (b"Wind Dancer", "爆炸半径 +0.4 米", "爆炸半徑 +0.4 米"),
            (b"Sandblast", "沙盘持续时间 +3 秒", "沙盤持續時間 +3 秒"),
        ):
            if b'nameSpec="' + gem + b'"' in build:
                for prefix, term in (("Quality", zh), ("TwQuality", tw)):
                    assert any(term in value for k, value in scenes.items() if k.startswith(prefix)), term
        if b'Feasting Blade' in build and b'Cannibalism II' in build:
            for prefix, terms in {
                "": ["噬血之刃 等级", "吞灵二阶 等级", "品质 "],
                "Tw": ["狂宴之刃 等級", "食人二階 等級", "品質 "],
            }.items():
                assert any(all(word in scenes[prefix+k] for word in terms) for k in groups), terms
        print(f"原生窗口简繁各通过三个入口的 {len(groups)} 组、{len(gems)} 个宝石名称和品质框悬停，平台菜单及空列表重试通过。")
        return
    for name, expected in {
        "TradeLeague": ["瓦尔克拉斯征服者", "专家", "标准"],
        "TradeHelp": ["查找升级", "根据属性权重", "评估装备"],
        "TradeOptions": ["腐化词缀", "符文处理", "等值崇高石", "神圣石", "卡兰德的魔镜", "空插槽数量"],
        "TradeResult": ["2200 神圣石", "评分明细", "综合评分", "权重 1.00", "权重 0.50"],
        "Calcs": ["技能详情", "计算模式", "技能击中伤害", "所有类型", "主手暴击率", "主手命中值"],
        "Character": ["征服者", "试剑", "武器大师 81 级"],
        "ModeTip": ["本页的属性计算", "左侧属性栏", "城镇", "藏身处", "猛攻", "敌人抗性"],
        "Enemy": ["敌人修正", "基础 +50", "闪电抗性", "敌人配置", "总降 50%", "受到的诅咒效果", "传奇敌人"],
        "Mods": ["词缀浏览器", "深渊耗散", "每 2 点智慧使命中值 +4", "装备词缀"],
        "NoMods": ["未找到匹配的词缀"],
        "FindMods": ["深渊耗散还使冰霜抗性 -13%"],
        "Items": ["+4 混沌弓", "狂热之弓", "总秒伤：245.6", "等级 79，163 敏捷",
                  "附加 53 至 86 点火焰伤害", "攻击速度提高 9%", "+163 敏捷需求"],
        "Tree": ["感电几率提高 15%", "隐藏提示", "导出构筑时会一并保存"],
        "Crit": ["5 (基础)", "= 5.00% (暴击率)"],
        "Options": ["语言", "中文", "中英双语", "中文(繁)", "中(繁)英双语"],
        "Traditional": ["筆記", "組隊", "實際暴擊率"],
        "TwCalcs": ["技能詳情", "計算模式", "技能擊中傷害", "主手暴擊率"],
        "TwCrit": ["5 (基礎)", "= 5.00% (暴擊率)"],
        "TwItems": ["盲信之弓", "火焰傷害", "Ctrl+D" if windows else "⌘D / ⌃D", "等級 79，163 敏捷"],
        "TwTree": ["增加15%感電機率", "隱藏提示"],
        "BothTW": ["Notes 筆記", "Compare 對比"],
        "DualItems": ["Fanatic Bow", "盲信之弓"],
        "English": ["Notes", "Compare"],
        "Both": ["Notes 笔记", "Compare 对比"],
        **{page: ["笔记", "对比", "组队"] for page in
           ("Config", "Skills", "Notes", "Compare", "Import", "Party", "Cancel", "Chinese")},
    }.items():
        for term in expected:
            assert term in scenes.get(name, ""), (name, term, scenes.get(name, "")[:500])
    print("原生窗口通过。已核对五种显示、角色选择、计算模式、敌人修正、词缀搜索、侧栏、天赋、装备及组合键。")


def main(build=None):
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        run("ditto", "-x", "-k", ROOT / "build-cn/PoB2-Bilingual.zip", folder)
        app = folder / "PoB2 Visual QA.app"
        (folder / "PoB2 Bilingual.app").rename(app)
        run("codesign", "--verify", "--deep", "--strict", app)
        for prop, value in [("CFBundleIdentifier", "me.allon.PoB2VisualQA"), ("CFBundleDisplayName", app.stem)]:
            run("plutil", "-replace", prop, "-string", value, app / "Contents/Info.plist")
        home = folder / "home"
        language = home / "Library/Application Support/PathOfBuildingMacPoE2CN/language"
        language.parent.mkdir(parents=True)
        language.write_text("zh\n")
        if build:
            (home / "build.xml").write_bytes(build)
        with (app / "Contents/Resources/src/mac_entry.lua").open("a") as entry:
            entry.write((ROOT / "tests/keys.native.lua").read_text())
            entry.write((ROOT / "tests/window.lua").read_text())
        run("codesign", "--force", "--sign", "-", "--options", "runtime",
            "--entitlements", ROOT / "macos/entitlements.plist", app)
        with (folder / "run.log").open("w+") as log:
            try:
                run(app / "Contents/MacOS/PoB2 Bilingual", env=dict(os.environ, HOME=str(home), POB_SKIP_UPDATE="1"),
                    stdout=log, stderr=subprocess.STDOUT, timeout=360 if build else 150)
            except subprocess.SubprocessError:
                log.seek(0)
                print(log.read()[-1500:])
                raise
        assert language.read_text().strip() == "zh"
        verify(home / "observed.tsv", build)


if __name__ == "__main__":
    main()
