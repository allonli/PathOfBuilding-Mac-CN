-- 在原生字形绘制前检查可见文案，能发现模板、动态拼接及切换语言后的残留。
do
	local from, raw, offline = CN.mode, CN.rawDraw, CN.offline
	local view, failures, seen = "", {}, {}
	CN.mode = "zh"
	CN.revision = CN.revision + 1
	CN.offline = function(str)
		failures[view .. " 缺少本地词条 " .. str] = true
		return nil
	end
	CN.rawDraw = function(x, y, align, size, font, text)
		if type(text) == "string" then
			local s = StripEscapes(text):gsub("⌃%u",""):gsub("⌘%u",""):gsub("0x%x%x%x%x%x%x","")
			if view == "设置" then s = s:gsub("MCP","") end
			if s:match("%a%a") or s:find("正在翻译") or s:find("未通过校验") then failures[view .. " " .. s] = true end
			if view == "CALCS" then seen[#seen+1] = s end
		end
		return raw(x,y,align,size,font,text)
	end
	for _, page in ipairs({"TREE","SKILLS","ITEMS","CALCS","CONFIG","IMPORT","NOTES","PARTY","COMPARE"}) do
		view, build.viewMode = page, page
		frame()
		frame()
	end
	view = "设置"
	main.controls.options:Click()
	frame()
	main.popups[1].controls.cancel:Click()
	frame()
	CN.rawDraw, CN.offline, CN.mode = raw, offline, from
	local errors = {}
	for str in pairs(failures) do errors[#errors+1] = str end
	assert(#errors==0, table.concat(errors,"\n"))
	local content = table.concat(seen, "\n")
	assert(content:find("技能") and content:find("秒伤") and content:find("命中"), content:sub(1,800))
	print("九页及设置页均无残留英文单词，也没有进入机器翻译。")
end
