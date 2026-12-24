"""编译本机命名管道和 stdio 程序，沿用交接包的业务方法与设置协议。"""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


HERE = Path(__file__).resolve().parent


def _environment():
    if shutil.which("cl") and os.environ.get("VSCMD_ARG_TGT_ARCH") == "x64":
        return os.environ
    vswhere = Path(os.environ["ProgramFiles(x86)"]) / "Microsoft Visual Studio/Installer/vswhere.exe"
    src = subprocess.check_output([str(vswhere), "-latest", "-products", "*", "-utf8",
                                   "-requires", "Microsoft.VisualStudio.Component.VC.Tools.x86.x64",
                                   "-property", "installationPath"], encoding="utf-8").strip()
    vcvars = Path(src) / "VC/Auxiliary/Build/vcvars64.bat"
    if not src or not vcvars.is_file():
        raise RuntimeError("请安装 Visual Studio C++ x64 编译工具和 Windows SDK")
    values = subprocess.check_output(f'cmd.exe /d /u /c call "{vcvars}" >nul && set',
                                     env=dict(os.environ, VSCMD_SKIP_SENDTELEMETRY="1"), encoding="utf-16le")
    return dict(line.split("=", 1) for line in values.splitlines() if "=" in line and not line.startswith("="))


def _options(main: Path):
    text = main.read_text("utf-8")
    changes = [
        ("Copy(CN.mcpConfig())", """local ok, config = pcall(CN.mcpConfig)
			if not ok then
				main:OpenMessagePopup("MCP", CN.ui("MCP files missing. Extract the full package.",
					"只读接口文件缺失，请重新解压完整安装包。"))
				return
			end
			Copy(config)"""),
        ("""if not CN.enableMcp(controls.mcp.state == true) then
			main:OpenMessagePopup("MCP", CN.ui("Could not start MCP. Close other instances and try again.",
				"只读接口启动失败，请关闭其他双语版窗口后重试。"))
			return
		end
		self.mcpEnabled = controls.mcp.state == true""",
         """local mcpChanged = (self.mcpEnabled == true) ~= (controls.mcp.state == true)
		self.mcpEnabled = controls.mcp.state == true
		if not self.mcpEnabled then CN.enableMcp(false) end"""),
        ("""main:ClosePopup()
		main:SaveSettings()""",
         """main:ClosePopup()
		-- 保存成功后才允许客户端连接。停用时即使无法写入设置，也立即中断旧连接。
		local saveFailed = main:SaveSettings()
		if mcpChanged and (saveFailed or self.errorReadingSettings) then
			self.mcpEnabled = false
			main:OpenMessagePopup("MCP", CN.ui("MCP off for this session. Check permissions and save again before restarting.",
				"本次已关闭只读接口。请检查设置文件写入权限，在重启前重新保存。"))
		elseif self.mcpEnabled and not CN.enableMcp(true) then
			self.mcpEnabled = false
			main:SaveSettings()
			main:OpenMessagePopup("MCP", CN.ui("Could not start MCP. Check package files and close other instances.",
				"只读接口启动失败，请检查安装文件并关闭其他双语版窗口。"))
		end"""),
    ]
    for before, after in changes:
        if text.count(before) != 1:
            raise ValueError(f"MCP 设置接入点异常 {before!r}")
        text = text.replace(before, after)
    main.write_text(text, encoding="utf-8")


def apply(root: Path):
    root = root.resolve()
    lua = root / "cn/mcp.lua"
    text = lua.read_text("utf-8")
    changes = [
        ("同用户套接字", "当前用户的 Windows 命名管道"),
        ("int cn_mcp_start(void);", "int cn_mcp_start(void);\n\tconst char* cn_mcp_client_path(void);"),
        ('local binaries = os.getenv("SG_BASE_PATH"):gsub("/Resources/?$", "") .. "/MacOS/"',
         'local function library() return ffi.load("./pob2rpc.dll") end'),
        ('return require("dkjson").encode({mcpServers={pob2={command=binaries .. "pob2-mcp",args={}}}})',
         'rpc = rpc or library()\n\tlocal command = ffi.string(rpc.cn_mcp_client_path())\n'
         '\tassert(command ~= "" and io.open("pob2-mcp.exe", "rb")):close()\n'
         '\treturn require("dkjson").encode({mcpServers={pob2={command=command,args={}}}})'),
        ('ffi.load(binaries .. "pob2rpc.dylib")', 'library()'),
    ]
    for before, after in changes:
        if text.count(before) != 1:
            raise ValueError(f"MCP 迁移锚点异常 {before!r}")
        text = text.replace(before, after)
    csc = Path(os.environ["SystemRoot"]) / "Microsoft.NET/Framework64/v4.0.30319/csc.exe"
    with tempfile.TemporaryDirectory(dir=root) as temp:
        env = _environment()
        compiler = shutil.which("cl.exe", path=env["PATH"])
        subprocess.run([compiler, "/nologo", "/EHsc", "/std:c++17", "/O2", "/MT", "/W4", "/utf-8",
                        "/LD", str(HERE / "pipe.cpp"), "advapi32.lib", "/link", "/OUT:pob2rpc.dll",
                        "/Brepro"], cwd=temp, env=env, check=True)
        subprocess.run([str(csc), "/nologo", "/platform:x64", "/target:exe", "/optimize+",
                        "/r:System.Web.Extensions.dll", "/out:pob2-mcp.exe", str(HERE / "Client.cs")],
                       cwd=temp, check=True)
        for name in ("pob2rpc.dll", "pob2-mcp.exe"):
            shutil.copyfile(Path(temp) / name, root / name)
    lua.write_text(text, encoding="utf-8")
    _options(root / "Modules/Main.lua")
