-- 仅在脱敏样例上检查实际传到字体层的文字。路径与 Windows 快捷键保留原文。
local raw = CN.rawDraw
local path = require("Modules.BuildExportPoE2").DisplayPath(build.importTab.controls.poe2ExportPath.buf)
local allowedPath = CN.script("保存位置：") .. path
CN.rawDraw = function(x, y, align, size, font, text)
    if type(text) == "string" then
        local s = StripEscapes(text)
        if s ~= allowedPath then
            local words = s:gsub("%f[%a]Ctrl%f[%A]", ""):gsub("%f[%a]Shift%f[%A]", ""):gsub("%f[%a]Alt%f[%A]", "")
            if words:match("%a%a") or s:find("正在翻译") or s:find("未通过校验") then
                problems["绘制 " .. s] = scene
            end
        end
    end
    return raw(x, y, align, size, font, text)
end
