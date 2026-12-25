"""离线对照英文原版和双语包的单手、双持剔骨构筑。"""
import ctypes
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
CORE = json.loads((ROOT / "shared/version.json").read_text())["core"]
ORIGINAL = Path(os.environ.get("POB_TEST_CORE", Path.home() / "Library/Application Support/PathOfBuildingMacPoE2/src"))
ARCHIVE = ROOT / "build-cn/PoB2-Bilingual.zip"
EN_APP = Path(os.environ.get("POB_TEST_CONTENTS", "/Applications/Path of Building - PoE2.app/Contents"))


def lua(script):
    # 只使用应用自带的 LuaJIT，不运行图形启动器。
    dll = Path(os.environ["POB_LIBRARY_PATH"])
    for name in ("libEGL", "libGLESv2", "libSimpleGraphic"):
        lib = ctypes.CDLL(str(dll / (name + ".dylib")))

    def bind(name, result, *args):
        fn = getattr(lib, name)
        fn.restype, fn.argtypes = result, args
        return fn

    ptr, text, num = ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int
    state = bind("luaL_newstate", ptr)()
    bind("luaL_openlibs", None, ptr)(state)
    try:
        if (bind("luaL_loadstring", num, ptr, text)(state, script.encode()) or
                bind("lua_pcall", num, ptr, num, num, num)(state, 0, 0, 0)):
            raise RuntimeError(bind("lua_tolstring", text, ptr, num, ptr)(state, -1, None).decode())
    finally:
        bind("lua_close", None, ptr)(state)


def run(src, app, temp, mode, case=None):
    work = temp / mode
    (work / "Profile/Builds").mkdir(parents=True)
    (work / "Builds").mkdir()
    for name in ("Data", "TreeData", "Classes", "Modules", "lua"):
        for path in (src / name).rglob("*.lua"):
            target = work / path.relative_to(src)
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(path, target)
    for name in ("Launch.lua", "GameVersions.lua", "manifest.xml", "UpdateCheck.lua", "UpdateApply.lua"):
        shutil.copyfile(src / name, work / name)
    if mode != "original":
        shutil.copyfile(src / "mac_entry.lua", work / "mac_entry.lua")
    if mode in ("tw", "both_tw"):
        (work / "language").write_text(mode + "\n")
    assert ET.parse(work / "manifest.xml").find("Version").get("number") == CORE
    # 使用同一份离线封装，禁止版本检查，不触碰日常使用的设置或存档。
    wrapper = (ORIGINAL / "HeadlessWrapper.lua").read_text()
    wrapper, entry, _ = wrapper.partition('dofile("Launch.lua")')
    assert entry and wrapper.startswith("#@")
    wrapper = wrapper.split("\n", 1)[1]
    if 'dofile("_SimpleGraphic.def.lua")' in wrapper:
        shutil.copyfile(ORIGINAL / "_SimpleGraphic.def.lua", work / "_SimpleGraphic.def.lua")
    script = wrapper + BOOT
    if mode == "both" and case is None:
        for check in ("language", "tree", "items", "screens", "character", "keys", "sidebar",
                      "modtable", "buffs", "formulas", "modbrowser", "groups",
                      "editing", "dropdown", "itemsearch", "searchpanels", "trade"):
            script += (ROOT / "tests" / (check + ".lua")).read_text() + "\n"
    script += CASE if case is None else case
    if mode == "both" and case is None:
        script += (ROOT / "tests/offline.lua").read_text()
    subprocess.run([sys.executable, "-B", str(Path(__file__).resolve()), "--lua"],
                   input=script + "\nif CN then CN.shutdown() end\n", text=True, cwd=work, env={
                       "HOME": str(work), "POB_MAC_USER_DIR": str(work),
                       "SG_BASE_PATH": str(app / "Resources"),
                       "POB_LIBRARY_PATH": str(app / "MacOS"),
                       "MODE": mode, "TMPDIR": str(work), "POB_SKIP_PACKAGE": "1",
                   }, check=True, timeout=120 if case is not None else 45)
    return work


BOOT = r"""
arg = {}
ConPrintf = function() end
package.path = "?.lua;lua/?.lua;lua/?/init.lua"
package.cpath = os.getenv("POB_LIBRARY_PATH").."/?.dylib"
GetScriptPath = function() return os.getenv("HOME") end
GetRuntimePath = GetScriptPath
GetUserPath = GetScriptPath
io.read = function() error("headless prompt") end
local mode = os.getenv("MODE")
dofile(mode == "original" and "Launch.lua" or "mac_entry.lua")
local backgroundChecks = 0
if CN then
    LaunchSubScript = function(script, _, callbacks)
        assert(script:find("Checking for update", 1, true) and callbacks:find("UpdateProgress", 1, true))
        backgroundChecks = backgroundChecks + 1
        return backgroundChecks
    end
else
    launch.CheckForUpdate = function() end
end
launch.DownloadPage = function() error("unexpected network access") end
launch.ShowErrMsg = function(_, msg, ...) error(string.format(msg, ...)) end
function PCall(fn, ...) return nil, fn(...) end
if mode == "tw" or mode == "both_tw" then
    assert(CN.mode == mode and CN.name("item", "Fanatic Bow"):find("盲信之弓"))
elseif mode ~= "original" then
    assert(CN.setMode(mode))
end
runCallback("OnInit")
if CN then
    assert(launch.updateCheckRunning and launch.updateCheckBackground)
    launch:OnSubFinished(1, "none")
end
runCallback("OnFrame")
if mode == "both" then
    assert(backgroundChecks == 1, "启动时应检查一次")
    local clock = GetTime
    GetTime = function() return 3600000 end
    launch.lastUpdateCheck = 1
    runCallback("OnFrame")
    assert(backgroundChecks == 1, "未满一小时不重复检查")
    launch.lastUpdateCheck = 0
    runCallback("OnFrame")
    runCallback("OnFrame")
    assert(backgroundChecks == 2, "满一小时应只检查一次")
    launch:OnSubFinished(2, "none")
    main.cnAutoUpdate = false
    launch:CheckForUpdate(true)
    assert(backgroundChecks == 2, "自动检查开关未生效")
    launch:CheckForUpdate()
    assert(backgroundChecks == 3 and not launch.updateCheckBackground)
    launch:OnSubFinished(3, "none")
    main.cnAutoUpdate, launch.updateAvailable = true, nil
    GetTime = clock
    launch.lastUpdateCheck = GetTime()
end
local mainObject = mainObject or __mainObject__
build = mainObject.main.modes["BUILD"]
"""

CASE = r"""
local xml = [[<PathOfBuilding2>
<Build level="70" targetVersion="0_1" mainSocketGroup="1" characterLevelAutoMode="false"/>
<Skills activeSkillSet="1">
<SkillSet id="1">
<Skill enabled="true" includeInFullDPS="true" mainActiveSkill="1" mainActiveSkillCalcs="1">
<Gem nameSpec="Eviscerate" gemId="Metadata/Items/Gems/SkillGemSwordEviscerate" level="15" quality="0" enabled="true"/>
</Skill>
</SkillSet>
</Skills>
</PathOfBuilding2>]]
local function check(label, raw)
    main:SetMode("BUILD", false, "test", xml)
    runCallback("OnFrame")
    local weapon = new("Item"):Item(raw)
    assert(weapon.base)
    build.itemsTab:AddItem(weapon)
    if label == "dual" then
        local second = new("Item"):Item("Rarity: NORMAL\nShortsword")
        build.itemsTab:AddItem(second, true)
        build.itemsTab.slots["Weapon 2"]:SetSelItemId(second.id)
    end
    build.mainSocketGroup = 1
    build.calcsTab:BuildOutput()
    local out = build.calcsTab.mainOutput
    assert(build.calcsTab.mainEnv.player.mainSkill.activeEffect.grantedEffect.name == "Eviscerate")
    assert(out.TotalDPS > 0 and out.CombinedDPS > 0)
    local hands = label == "dual" and 2 or 1
    assert(math.abs(out.TotalDPS - out.AverageDamage * out.Speed * hands) < 0.00001, "剔骨双手命中计数错误")
    assert(math.abs(out.AverageBurstDamage - out.AverageDamage * out.AverageBurstHits) < 0.00001)
    local tooltip = new("Tooltip"):Tooltip()
    LoadModule("Classes/GemTooltip").AddGemTooltip(tooltip, build, build.skillsTab.socketGroupList[1].gemList[1])
    local title = StripEscapes(tooltip.lines[1].text):match("^%s*(.-)%s*$")
    assert((title:find("Eviscerate") ~= nil) == (mode ~= "zh" and mode ~= "tw"), title)
    assert((title:find("剔骨") ~= nil) == (mode ~= "en" and mode ~= "original"), title)
    local hint = new("Tooltip"):Tooltip()
    build.itemsTab:AddItemTooltip(hint, weapon)
    local text = {}
    for _, line in ipairs(hint.lines) do text[#text+1] = line.text or "" end
    local itemText = table.concat(text, "\n")
    if mode == "both" or mode == "zh" then
        assert(itemText:find("短剑"), itemText)
        if label == "magic" then assert(itemText:find("物理伤害提高 50%%"), itemText) end
    elseif mode == "tw" or mode == "both_tw" then
        assert(itemText:find(CN.dict.item.shortsword, 1, true), itemText)
        if label == "magic" then assert(itemText:find("物理傷害") and itemText:find("50%%"), itemText) end
    end
    print(mode, label, title, out.TotalDPS, out.CombinedDPS, out.Life)
    local stats = assert(io.open(label..".tsv", "w"))
    for _, k in ipairs({"AverageDamage", "AverageBurstDamage", "AverageBurstHits", "Speed", "TotalDPS", "CombinedDPS", "Life", "Mana"}) do
        stats:write(k, "\t", string.format("%.17g", assert(out[k])), "\n")
    end
    stats:close()
    local f = assert(io.open(label..".xml", "w"))
    f:write(assert(build:SaveDB("fixture")))
    f:close()
    return out.TotalDPS, out.AverageBurstHits
end
local plain, hits = check("plain", "Rarity: NORMAL\nShortsword")
local magic = check("magic", "Rarity: MAGIC\nShortsword\nImplicits: 0\n50% increased Physical Damage")
assert(magic > plain, "weapon modifier did not apply")
local _, dualHits = check("dual", "Rarity: NORMAL\nShortsword")
assert(dualHits == hits * 2, "剔骨整轮命中次数未包含副手")
"""

def main():
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        subprocess.run(["ditto", "-x", "-k", ARCHIVE, root], check=True)
        app = root / "PoB2 Bilingual.app/Contents"
        base = run(ORIGINAL, EN_APP, root, "original")
        for mode in ("both", "zh", "en", "tw", "both_tw"):
            cn = run(app / "Resources/src", app, root, mode)
            for label in ("plain", "magic", "dual"):
                for ext in ("tsv", "xml"):
                    name = f"{label}.{ext}"
                    assert (base / name).read_bytes() == (cn / name).read_bytes(), (mode, name)
    print("剔骨三套武器、五种显示模式的数值及存档 XML 与英文版完全一致。")


if __name__ == "__main__":
    if sys.argv[1:] == ["--lua"]:
        lua(sys.stdin.read())
    else:
        main()
