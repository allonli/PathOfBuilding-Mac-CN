"""在专用 Win32 桌面检查当前输入法能否经目标窗口消息产生候选并提交。"""
from pathlib import Path
import shutil
import tempfile
import desktop
import argparse

HERE = Path(__file__).resolve().parent
CHECK = r'''
local ffi = require("ffi")
ffi.cdef[[
void *glfwGetWin32Window(void*);
unsigned long GetCurrentThreadId(void);
unsigned long GetCurrentProcessId(void);
unsigned long GetWindowThreadProcessId(void*, unsigned long*);
void *GetThreadDesktop(unsigned long);
int GetUserObjectInformationA(void*,int,void*,unsigned long,unsigned long*);
void *GetFocus(void);
void *GetKeyboardLayout(unsigned long);
unsigned int MapVirtualKeyW(unsigned int,unsigned int);
int PostMessageW(void*,unsigned int,uintptr_t,intptr_t);
int ImmIsIME(void*);
void *ImmCreateContext(void);
void *ImmAssociateContext(void*,void*);
int ImmDestroyContext(void*);
int ImmSetOpenStatus(void*,int);
void *ImmGetContext(void*);
int ImmReleaseContext(void*,void*);
int ImmGetOpenStatus(void*);
long ImmGetCompositionStringW(void*,unsigned long,void*,unsigned long);
unsigned long ImmGetCandidateListW(void*,unsigned long,void*,unsigned long);
]]
local glfw, user, imm = ffi.load("glfw3"), ffi.load("user32"), ffi.load("imm32")
local file = assert(io.open("ime-result.txt","w"))
local function log(...) file:write(table.concat({...}," "),"\n") file:flush() end
local function checkedWindow()
	local context = glfw.glfwGetCurrentContext()
	assert(context ~= nil)
	local win = glfw.glfwGetWin32Window(context)
	local pid = ffi.new("unsigned long[1]")
	local tid = user.GetWindowThreadProcessId(win,pid)
	assert(tid == ffi.C.GetCurrentThreadId() and pid[0] == ffi.C.GetCurrentProcessId())
	local desk = user.GetThreadDesktop(tid)
	local buf, size = ffi.new("char[256]"), ffi.new("unsigned long[1]")
	assert(user.GetUserObjectInformationA(desk,2,buf,256,size) ~= 0)
	assert(ffi.string(buf):match("^PoB2_QA_%x+$"), "非隔离桌面")
	return win
end
local function post(msg, key, flags)
	assert(user.PostMessageW(checkedWindow(),msg,key,flags) ~= 0)
end
local function press(vk)
	local scan = user.MapVirtualKeyW(vk,0)*65536
	post(256,vk,scan+1)
	post(257,vk,scan+0xc0000001)
end
local function inspect()
	local win = checkedWindow()
	local hkl = user.GetKeyboardLayout(0)
	local ctx = imm.ImmGetContext(win)
	local opened, composing, candidates = 0,0,0
	if ctx ~= nil then
		opened = imm.ImmGetOpenStatus(ctx)
		composing = imm.ImmGetCompositionStringW(ctx,8,nil,0)
		candidates = imm.ImmGetCandidateListW(ctx,0,nil,0)
		imm.ImmReleaseContext(win,ctx)
	end
	log("focused",tostring(win == user.GetFocus()),"layout",tostring(hkl),
		"ImmIsIME",imm.ImmIsIME(hkl),"ImmOpen",opened,"preeditBytes",composing,"candidateBytes",candidates)
	return candidates > 0
end
local private, old
local frame, step, choosing = launch.OnFrame, 0, false
function launch:DownloadPage() error("禁止联网") end
local function test(b)
	step = step + 1
	local tab, edit = b.calcsTab, b.calcsTab.controls.search
	if step == 1 then
		b.controls.modeCalcs:Click()
	elseif step == 2 then
		tab:SelectControl(edit)
		assert(edit.hasFocus)
		inspect()
		-- 仅为专用桌面的测试窗口创建临时输入上下文，不改系统布局。
		local win = checkedWindow()
		private = imm.ImmCreateContext()
		if private ~= nil then
			old = imm.ImmAssociateContext(win,private)
			log("private IMC", imm.ImmSetOpenStatus(private,1))
			inspect()
		end
	elseif step >= 3 and step <= 7 then
		press(("BAOJI"):byte(step - 2))
	elseif step == 20 then
		choosing = inspect()
		log("afterKeys", edit.buf)
		if choosing then press(32) end
	elseif step == 32 then
		if private ~= nil then
			imm.ImmAssociateContext(checkedWindow(),old)
			imm.ImmDestroyContext(private)
		end
		local verified = choosing and edit.buf == "暴击"
		log("candidateSelection", verified and "PASS" or "UNVERIFIED")
		if not verified then
			edit:SetText("",true)
			for _, cp in require("lua-utf8").codes("暴击錯") do post(258,cp,1) end
		else
			post(258,0x932F,1)
		end
	elseif step == 38 then
		log("WM_CHAR",edit.buf)
		assert(edit.buf == "暴击錯")
		press(8)
	elseif step == 44 then
		assert(edit.buf == "暴击" and tab:SearchMatch("MH Crit Chance:"))
		log("WM_CHAR_BACKSPACE",edit.buf,"PASS")
		Exit()
	end
end
function launch:OnFrame()
	local b = self.main and self.main.modes and self.main.modes.BUILD
	if b and b.controls and b.controls.modeCalcs and b.spec and not main.rareDB.loading then
		local ok,msg = pcall(test,b)
		if not ok then log("failure",tostring(msg)) Exit() return end
	end
	frame(self)
end
'''


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--app", type=Path, default=HERE.parent / "app")
    source = parser.parse_args().app
    with tempfile.TemporaryDirectory(prefix="ime-", dir=HERE) as temp:
        app = Path(temp) / "PoB"
        desktop.copy_clean(source, app)
        (app / "Profile/language").write_text("zh\n", encoding="utf-8")
        (app / "ime.lua").write_text(CHECK, encoding="utf-8")
        with (app / "Launch.lua").open("a", encoding="utf-8") as f:
            f.write('\ndofile("ime.lua")\n')
        result = app / "ime-result.txt"
        try:
            desktop.run(app, timeout=25)
        finally:
            if result.exists():
                shutil.copyfile(result, HERE / "ime-result.txt")
                print(result.read_text(encoding="utf-8"))
        assert "WM_CHAR_BACKSPACE 暴击 PASS" in result.read_text(encoding="utf-8")


if __name__ == "__main__":
    main()
