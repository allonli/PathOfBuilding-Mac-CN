"""在隔离桌面从空白构筑列表刷新并打开与脱敏对照完全一致的本地存档。"""
import argparse
import json
from pathlib import Path
import shutil
import tempfile
import xml.etree.ElementTree as ET

import desktop
import matrix

DRIVER = r'''
local frame = launch.OnFrame
local input = assert(io.open("qa.json","rb"))
local qa = assert(require("dkjson").decode(input:read("*a")))
input:close()
local out = assert(io.open("observed.txt","w"))
local function log(s) out:write(s,"\n") out:flush() end
local function fail(s) log("FAIL "..s) Exit() end
function launch:ShowErrMsg(fmt,...) fail(string.format(fmt,...)) end
function launch:DownloadPage() error("验证副本禁止联网") end
local step, index = 0, 1
local function run()
    if not main or not main.modes or main.rareDB.loading then return end
    local b, listMode = main.modes.BUILD, main.modes.LIST
    local c = listMode.controls
    local list, search = c and c.buildList, c and c.searchText
    step = step + 1
    if step == 1 then
        assert(launch.versionNumber == qa.version and CN.coreVersion == qa.version)
        assert(not main.mcpEnabled and main.buildPath == "Profile/Builds/")
        log("Windows "..qa.version)
        b.controls.back:Click()
    elseif step == 4 then
        assert(main.mode == "LIST" and #list.list == 0)
        log("PASS empty")
        assert(io.open("empty","w")):close()
    elseif step == 5 then
        local ready = io.open("ready")
        if not ready then step = 4 return end
        ready:close()
        assert(#list.list == 0)
        launch:OnKeyDown("F8")
    elseif step == 7 then
        local options = main.popups[1].controls
        assert(options.buildPath.buf == "" and not options.mcp.state)
        options.save:Click()
    elseif step == 10 then
        assert(not main.popups[1] and #list.list == #qa.cases)
        log("PASS F8 refresh "..#list.list)
        listMode:SelectControl(search)
        search:OnChar("没有匹配的构筑987654")
        assert(#list.list == 0)
        search:SelectAll()
        search:OnChar(qa.cases[1].name:gsub("[()]", " "))
        assert(#list.list == 1 and list.list[1].buildName == qa.cases[1].name)
    elseif step == 12 then
        local clear = search.controls.buttonClear
        local x,y = clear:GetPos()
        GetCursorPos = function() return x+4,y+4 end
        clear:Click()
        GetCursorPos = function() return -20,-20 end
        listMode:SelectControl(list)
        assert(search.buf == "" and #list.list == #qa.cases)
        log("PASS search zero, single, clear")
    elseif step == 18 then
        TakeScreenshot()
    elseif step == 23 then
        assert(main.mode == "LIST" and #list.list == #qa.cases)
        local case = qa.cases[index]
        if not case then log("PASS all "..#qa.cases) Exit() return end
        for id, row in ipairs(list.list) do
            if row.buildName == case.name then
                assert(list:SelectIndex(id))
                c.open:Click()
                return
            end
        end
        error("未找到样例 "..case.id)
    elseif step == 30 then
        local case = qa.cases[index]
        assert(main.mode == "BUILD" and b.buildName == case.name)
        local ct = b.calcsTab
        local skill = ct.mainEnv.player.mainSkill.activeEffect.grantedEffect.name
        local life, damage = ct.mainOutput.Life, ct.mainOutput.TotalDPS
        assert(skill == case.skill and b.mainSocketGroup == case.group, case.id.." 技能不符")
        assert(life == case.life and damage == case.damage, case.id.." 计算不符")
        log(("PASS %s %s Life=%.17g TotalDPS=%.17g"):format(case.id,skill,life,damage))
        b.controls.back:Click()
        if main.popups[1] then main.popups[1].controls.noSave:Click() end
        index, step = index + 1, 20
    end
end
function launch:OnFrame()
    frame(self)
    local ok,err = xpcall(run,debug.traceback)
    if not ok then fail(err) end
end
'''


def select_saves(args):
    fixtures = args.handoff / "fixtures"
    originals = {matrix.digest(p): p for p in (args.app / "Profile/Builds").glob("*.xml")
                 if p.is_file() and not p.is_symlink()}
    matched = []
    for path in sorted(fixtures.glob("[0][05-9].xml")):
        sha = matrix.digest(path)
        if sha in originals:
            matched.append((path, originals[sha], sha))
        else:
            print("SKIP", path.name, "本地存档目录无完全相同的 XML")
    if len(matched) < 6:
        print("SKIP 未找到全部六份对照，只验证已匹配文件", len(matched))
    return matched


def reference(args, temp, version, saves):
    for path in (matrix.HERE/f"matrix-results-{version}.json", matrix.HERE/"matrix-results.json",
                 args.handoff/"fixtures/expected.json"):
        if path.is_file():
            report = json.loads(path.read_bytes())
            if report["core"] == version and not report.get("failed_comparisons"):
                print("对照", path.name)
                break
    else:
        report = None
        base = args.base or matrix.ROOT/f"base-{version}"
        if matrix.version(base) != version:
            raise ValueError("没有同版数值文件，请用 --base 指定相同版本英文目录")
        print("同版英文重算", version)
        work = matrix.stage(base,temp,"original")
        script = matrix.bootstrap(args.handoff) + (args.handoff/"fixtures/measure.lua").read_text("utf-8")

    cases = []
    for path, original, sha in saves:
        group = int(ET.parse(path).find("Build").get("mainSocketGroup"))
        if report:
            assert report.get("source_sha256",{}).get(path.name,sha) == sha
            case = next(row for row in report["cases"] if row["file"] == path.name and row["mainSocketGroup"] == group)
            skill, stats = case["skill"], case["stats"]
        else:
            shutil.copyfile(path, temp/"build.xml")
            skill, raw, _ = matrix.measure(work, script)
            stats = matrix.values(raw)
        cases.append(dict(id=path.stem, name=original.stem, group=group, skill=skill,
                          life=float(stats["Life"]), damage=float(stats["TotalDPS"])))
    return cases


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app", type=Path, default=matrix.ROOT/"app")
    parser.add_argument("--base", type=Path)
    parser.add_argument("--handoff", type=Path, default=matrix.DEFAULT_HANDOFF)
    args = parser.parse_args()
    version = matrix.version(args.app)
    saves = select_saves(args)
    if not saves:
        return
    with tempfile.TemporaryDirectory(prefix="build-list-", dir=matrix.HERE) as tmp:
        root = Path(tmp)
        cases = reference(args, root, version, saves)
        app = root / "测试 副本"
        # 先建空白资料目录，授权信息、账号缓存、本机绑定与其它构筑均不进入测试副本。
        desktop.copy_clean(args.app, app)
        target = app/"Profile/Builds"
        (app/"Profile/language").write_text("zh\n",encoding="ascii")
        (app/"qa.json").write_text(json.dumps(dict(version=version,cases=cases),ensure_ascii=False),encoding="utf-8")
        with (app/"Launch.lua").open("a",encoding="utf-8") as f:
            f.write("\n" + DRIVER)

        def drive(folder):
            if (folder/"empty").exists() and not (folder/"ready").exists():
                for _, source, sha in saves:
                    dest = target/source.name
                    shutil.copyfile(source,dest)
                    assert matrix.digest(dest) == sha
                (folder/"ready").touch()

        observed = app/"observed.txt"
        try:
            desktop.run(app,timeout=100,step=drive)
        finally:
            if observed.exists():
                print(observed.read_text(encoding="utf-8"))
        assert observed.read_text(encoding="utf-8").splitlines()[-1] == f"PASS all {len(saves)}"
        for _, source, sha in saves:
            assert matrix.digest(source) == matrix.digest(target/source.name) == sha
        shots = list((app/"SimpleGraphic/Screenshots").glob("*.jpg"))
        assert len(shots) == 1
        shutil.copyfile(shots[0],matrix.HERE/f"BD-list-{version}.jpg")
        print("PASS 源文件和全部测试副本 XML 摘要未变化")


if __name__ == "__main__":
    main()
