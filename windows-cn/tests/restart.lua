-- 只在解压后的测试副本执行。两次启动共享同一个临时 Profile。
local frame, step, tries = launch.OnFrame, 0, 0
local note = "简繁測試：暴击與閃電，龘\nDo not translate: Eviscerate"
local name = "剔骨 測試"
local file = assert(io.open("reopen.log", "a"))
local function log(text) file:write(text,"\n") file:flush() end
local function fail(err) log("FAIL "..err) Exit() end
function launch:ShowErrMsg(fmt, ...) fail(string.format(fmt,...)) end
function launch:DownloadPage() error("验证副本禁止联网") end
local function options()
    launch:OnKeyDown("F8")
    return assert(main.popups[1]).controls
end
local function toggle(c)
    local x,y = c:GetPos()
    GetCursorPos = function() return x+8,y+8 end
    c:OnKeyDown("LEFTBUTTON")
    c:OnKeyUp("LEFTBUTTON")
    GetCursorPos = function() return -1,-1 end
end
local function mark(stage)
    local flag=assert(io.open(stage, "w"))
    flag:close()
    log(stage)
end
local function wait(stage)
    local f=io.open(stage, "r")
    if f then f:close() return false end
    step=step-1
    return true
end
local function run()
    local b=main and main.modes and main.modes.BUILD
    if not b or not b.controls or not b.controls.modeCalcs or main.rareDB.loading then return end
    step=step+1
    if step==1 then
        log("boot "..CN.mode.." "..tostring(main.mcpEnabled))
        if restart then
            assert(CN.mode=="zh" and main.mcpEnabled and b.buildName==name, "重启后设置或构筑名称异常")
            assert(b.notesTab.controls.edit.buf==note,"笔记保存失败")
            assert(b.calcsTab.mainOutput.Life == life)
            mark("restored")
        else
            assert(CN.mode=="both" and not main.mcpEnabled)
            local c=options()
            assert(#c.language.list==5 and not c.mcp.state)
            c.language:SetSel(4)
            toggle(c.mcp)
            assert(c.mcp.state)
            c.cancel:Click()
            assert(CN.mode=="both" and not main.mcpEnabled)
            log("PASS cancel")
        end
    elseif restart then
        if step==2 then
            if wait("restored.ok") then return end
            local c=options()
            assert(c.mcp.state)
            toggle(c.mcp)
            assert(not c.mcp.state)
            c.save:Click()
            assert(not main.mcpEnabled)
            mark("disabled")
        elseif step==3 then
            if wait("disabled.ok") then return end
            main.controls.checkUpdate:Click()
            assert(main.popups[1].title=="手动更新")
            log("PASS manual update")
        elseif step==5 then
            main.popups[1].controls.close:Click()
            b.controls.modeCalcs:Click()
        elseif step==15 then
            TakeScreenshot()
        elseif step==20 then
            log("PASS restart")
            Exit()
        end
    elseif step==3 then
        local c=options()
        assert(not c.mcp.state)
        c.language:SetSel(1)
        c.save:Click()
        assert(CN.mode=="zh")
        b.controls.modeImport:Click()
    elseif step==4 then
        local c=b.importTab.controls
        assert(c.generateCodeOut.prompt=="代码" and c.importCodeMode.list[1]=="导入当前构筑")
        assert(c.buildPlannerBuildName.prompt=="构筑名称" and c.buildPlannerAuthorName.prompt=="作者")
        assert(c.importCodeMode.list[2]=="导入新构筑" and c.importCodeMode.list[3]=="导入用于对比")
        log("PASS import labels both -> zh")
        b.controls.back:Click()
    elseif step==7 then
        local list=main.modes.LIST.controls.buildList
        assert(main.mode=="LIST" and list.list[1], "找不到构筑")
        assert(list.list[1].buildName=="05")
        list:SelectIndex(1)
        main.modes.LIST.controls.open:Click()
    elseif step==14 then
        assert(main.mode=="BUILD" and b.characterLevel==level)
        assert(b.calcsTab.mainOutput.Life==life)
        b.controls.modeSkills:Click()
        b.skillsTab.controls.groupList:SelectIndex(group)
    elseif step==16 then
        local gem=b.skillsTab.gemSlots[1].nameSpec
        assert(gem.buf=="Eviscerate")
        b.skillsTab:SelectControl(gem)
        for _, term in ipairs({"剔骨","tigu","tg","Eviscerate"}) do
            gem:SetText(term,true)
            assert(gem.gems[gem.list[1]].name=="Eviscerate",term)
        end
        gem:OnKeyDown("ESCAPE")
        b.skillsTab:SelectControl(nil)
        log("PASS 05.xml Eviscerate 剔骨 tigu tg")
        b.controls.modeNotes:Click()
    elseif step==19 then
        b.notesTab.controls.edit:SetText(note,true)
        b.controls.saveAs:Click()
        local c=main.popups[1].controls
        c.edit:SetText("05",true)
        assert(not c.save:IsEnabled(),"拒绝重名")
        c.edit:SetText(name,true)
        assert(c.save:IsEnabled(),"修正重名")
        c.save:Click()
        log("PASS save as "..name)
    elseif step==24 then
        local c=options()
        toggle(c.mcp)
        assert(c.mcp.state)
        c.save:Click()
        assert(main.mcpEnabled and CN.mode=="zh")
        mark("enabled")
    elseif step==25 then
        if wait("enabled.ok") then return end
        log("PASS fresh")
        Exit()
    end
end
function launch:OnFrame()
    frame(self)
    local ok,err=xpcall(run,debug.traceback)
    if not ok then fail(err) end
end
