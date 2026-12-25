-- 通过应用事件队列测试编辑器和笔记页同时收到 Ctrl+Z/Y 时只处理一次。
local before, keys = build.viewMode, IsKeyDown
build.viewMode = "NOTES"
frame()
local notes, edit = build.notesTab, build.notesTab.controls.edit
notes:SelectControl(edit)
edit:SetText("")
local function chord(key, expected)
    IsKeyDown = function(k) return k == "CTRL" end
    main:OnKeyDown(key)
    main:OnKeyUp(key)
    IsKeyDown = keys
    frame()
    assert(edit.buf == expected, key .. " -> " .. edit.buf)
end
local first = "简繁測試：暴击與閃電，龘"
main:OnChar(first)
main:OnKeyDown("RETURN")
main:OnKeyUp("RETURN")
main:OnChar("剔骨")
frame()
assert(edit.buf == first .. "\n剔骨", edit.buf)
chord("z", first .. "\n")
chord("z", first)
chord("y", first .. "\n")
chord("y", first .. "\n剔骨")
build.viewMode = before
print("PASS Windows 笔记换行、连续两次撤销与重做")
