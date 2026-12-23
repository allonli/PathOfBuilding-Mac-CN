"""让延迟到下一帧处理的输入保留按键当时的修饰键状态。"""


def patch_keys(src):
    def edit(file, changes):
        path = src / (file + ".lua")
        body = path.read_text()
        for old, new in changes:
            if body.count(old) != 1:
                raise ValueError(f"输入事件源码锚点已变化 {file} {old!r}")
            body = body.replace(old, new)
        path.write_text(body)

    # SimpleGraphic 已将左右 Command/Ctrl 合并到 CTRL、左右 Option 映射到 ALT。
    # 保留原生映射，只记录事件到达时的值，不重复派发，也不接管系统快捷键。
    edit("Modules/Main", [
        (f'{{ type = "{kind}", key = key',
         f'{{ type = "{kind}", CTRL = IsKeyDown("CTRL"), ALT = IsKeyDown("ALT"), SHIFT = IsKeyDown("SHIFT"), key = key')
        for kind in ("KeyDown", "KeyUp")
    ])

    # 这些页签直接遍历事件队列。启动、悬停及持续按住的检查仍读当前键盘状态。
    for name in ("Modules/Build", "Modules/BuildList", "Classes/CalcsTab", "Classes/CompareTab",
                 "Classes/ConfigTab", "Classes/ItemsTab", "Classes/NotesTab", "Classes/PartyTab",
                 "Classes/SkillsTab", "Classes/TreeTab"):
        path = src / (name + ".lua")
        path.write_text(path.read_text().replace('IsKeyDown("CTRL")', 'event.CTRL'))

    tree = src / "Classes/PassiveTreeView.lua"
    body = tree.read_text()
    start = body.index("local treeClick\n")
    end = body.index('if not IsKeyDown("LEFTBUTTON")', start)
    loop = body[start:end].replace("local treeClick", "local treeClick, clickEvent")
    for key in ("CTRL", "ALT", "SHIFT"):
        loop = loop.replace(f'IsKeyDown("{key}")', f"event.{key}")
    loop = loop.replace('treeClick = "', 'clickEvent, treeClick = event, "')
    body = body[:start] + loop + body[end:]
    tree.write_text(body.replace('if treeClick and IsKeyDown("CTRL") then\n\t\tif IsKeyDown("SHIFT") then',
                                 'if treeClick and clickEvent.CTRL then\n\t\tif clickEvent.SHIFT then'))

    # 控件回调只接收键名。分发期间共享事件，嵌套分发结束后恢复上一层。
    edit("Classes/ControlHost", [
        ('function ControlHostClass:ProcessControlsInput(inputEvents, viewPort)\n\tfor id, event in ipairs(inputEvents) do',
         '''local currentEvent
function CN.controlKey(key)
	if currentEvent and currentEvent[key] ~= nil then return currentEvent[key] end
	return IsKeyDown(key)
end

function ControlHostClass:ProcessControlsInput(inputEvents, viewPort)
	local previous = currentEvent
	for id, event in ipairs(inputEvents) do
		currentEvent = event'''),
        ('\nend\n\n-- A focused control', '\n\tcurrentEvent = previous\nend\n\n-- A focused control'),
    ])
    for name in ("EditControl", "ItemDBControl", "ItemListControl", "ListControl", "SkillListControl", "SliderControl"):
        path = src / "Classes" / (name + ".lua")
        body = path.read_text()
        for key in ("CTRL", "SHIFT"):
            body = body.replace(f'IsKeyDown("{key}")', f'CN.controlKey("{key}")')
        path.write_text(body)
