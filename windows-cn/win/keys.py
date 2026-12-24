"""在已打补丁的 Windows 副本中保留 Ctrl、Alt、Shift 和 UTF-8 输入。"""
from pathlib import Path
import re


def apply(root: Path):
    cn = root / "cn"
    (cn / "input.lua").write_bytes(Path(__file__).with_name("input.lua").read_bytes())
    # 只改副本里的按键说明，保留英文索引、拼音和原始交接包。
    for name in ("dictionary.tsv", "tree.lua", "trade.tsv", "ui.tsv", "hints.tsv"):
        path = cn / name
        if not path.exists() and name not in ("dictionary.tsv", "tree.lua"):
            continue
        text = path.read_bytes().decode("utf-8")
        text = re.sub("⌃([A-Z0-9])", r"Ctrl+\1", text)
        text = text.replace("⌘ 或 ⌃", "Ctrl").replace("⌃", "Ctrl")
        path.write_bytes(text.replace("⇧", "Shift").replace("⌥", "Alt").encode("utf-8"))

    path = cn / "display.lua"
    text = path.read_text(encoding="utf-8")
    start = text.index('return (text:gsub("Ctrl%s*%+%s*"')
    end = text.index(':gsub("Esc%s"', start)
    text = text[:start] + "return (text" + text[end:]
    start = text.index("-- 按键说明只处理一次")
    end = text.index("local cache, used, revision", start)
    text = text[:start] + text[end:]
    for arg in ("CN.script(text)", "CN.script(translated)", "text", "CN.script(line(text,true))"):
        text = text.replace(f"shortcuts({arg})", arg)
    # 仅把 Windows 修饰键视作已知名称。其他英文单词仍须匹配翻译规则。
    check = 'if not plain(result):find("%a%a") then return result end'
    if text.count(check) != 1 or "shortcuts(" in text:
        raise ValueError("按键提示的显示逻辑已变更")
    text = text.replace(check, '''local words = plain(result):gsub("%f[%a]Ctrl%f[%A]", "")
			:gsub("%f[%a]Shift%f[%A]", ""):gsub("%f[%a]Alt%f[%A]", "")
		if not words:find("%a%a") then return result end''')
    path.write_text(text, encoding="utf-8")

    # 获得焦点的 EditControl 会处理 Ctrl+Z/Y，笔记页不能再撤销或重做一次。
    path = root / "Classes/NotesTab.lua"
    text = path.read_text(encoding="utf-8")
    condition = 'if event.type == "KeyDown" then'
    if text.count(condition) != 1:
        raise ValueError("笔记页按键处理逻辑已变更")
    text = text.replace(condition, 'if event.type == "KeyDown" and self.selControl ~= self.controls.edit then')
    path.write_text(text, encoding="utf-8")
