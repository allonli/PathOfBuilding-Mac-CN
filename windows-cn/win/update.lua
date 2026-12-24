-- 测试包只接受用户自行获取、核对摘要的完整压缩包。
function CN.updateLabel()
	return CN.ui("Manual update", "手动更新")
end
function CN.checkUpdate(background)
	if background then return end
	main:OpenMessagePopup(CN.ui("Manual update", "手动更新"),
		CN.ui("Verify the archive, then install it in a new folder.", "校验压缩包后，请将新版本安装到新目录。") .. "\n" ..
		CN.ui("Close both versions before copying the profile.", "关闭两个版本后再复制用户资料。") .. "\n" ..
		CN.ui("Keep the previous folder for rollback.", "保留旧目录，回退时重新打开旧版。"))
end
