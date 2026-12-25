"""只在新建的非交互 Win32 桌面启动目标，不切换用户桌面，不发送全局按键。"""
import ctypes as c
from ctypes import wintypes as w
import os
import shutil
import time
import uuid
from pathlib import Path

u = c.WinDLL("user32", use_last_error=True)
k = c.WinDLL("kernel32", use_last_error=True)
u.CreateDesktopW.restype = w.HANDLE
u.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, c.c_void_p, w.DWORD, w.DWORD, c.c_void_p]
u.CloseDesktop.argtypes = [w.HANDLE]
k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
k.CloseHandle.argtypes = [w.HANDLE]
k.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
k.GetExitCodeProcess.argtypes = [w.HANDLE, c.POINTER(w.DWORD)]
enumproc = c.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
u.EnumDesktopWindows.argtypes = [w.HANDLE, enumproc, w.LPARAM]
u.GetWindowThreadProcessId.argtypes = [w.HWND, c.POINTER(w.DWORD)]
u.GetWindowTextW.argtypes = [w.HWND, w.LPWSTR, c.c_int]
u.GetClassNameW.argtypes = [w.HWND, w.LPWSTR, c.c_int]
u.PostMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
u.IsWindowVisible.argtypes = [w.HWND]
u.SetWindowPos.argtypes = [w.HWND, w.HWND, c.c_int,c.c_int,c.c_int,c.c_int,w.UINT]


class Startup(c.Structure):
    _fields_ = [("size", w.DWORD), ("reserved", w.LPWSTR), ("desktop", w.LPWSTR), ("title", w.LPWSTR),
                ("values",w.DWORD*8), ("show",w.WORD), ("extra",w.WORD), ("handles",w.HANDLE*4)]


class Process(c.Structure):
    _fields_ = [("process",w.HANDLE), ("thread",w.HANDLE), ("pid",w.DWORD), ("tid",w.DWORD)]


def copy_clean(source, dest):
    # 不带入真实存档、账号缓存或更新器绑定，防止测试副本触发后台更新。
    shutil.copytree(source, dest, ignore=shutil.ignore_patterns(
        "Profile", "Builds", "Settings.xml", "poe_api_response.json", "update-local.json",
        "update-state.json", "update-off", "Screenshots", "SimpleGraphic.cfg", "imgui.ini"))
    (dest / "Profile/Builds").mkdir(parents=True)


def run(folder, timeout=90, close_after=None, width=1910, height=1070, exe="PoB2 Bilingual.exe", step=None, check_update=False):
    name = "PoB2_QA_" + uuid.uuid4().hex
    desktop = u.CreateDesktopW(name, None, None, 0, 0x1ff, None)
    if not desktop:
        raise c.WinError(c.get_last_error())
    si, pi = Startup(), Process()
    si.size = c.sizeof(si)
    si.desktop = name
    folder = Path(folder).resolve()
    path = str(folder / exe)
    os.environ["HOME"] = "."
    # 默认不允许验收副本访问真实发布页。更新用例单独替换清单传输层。
    if check_update:
        os.environ.pop("POB_SKIP_UPDATE", None)
    else:
        os.environ["POB_SKIP_UPDATE"] = "1"
    try:
        if not k.CreateProcessW(path, c.create_unicode_buffer('"' + path + '"'), None, None, False,
                                0, None, str(folder), c.byref(si), c.byref(pi)):
            raise c.WinError(c.get_last_error())
        k.CloseHandle(pi.thread)
        print("Private desktop", pi.pid, path, flush=True)
        started = time.monotonic()
        seen, sized, closed = set(), set(), set()

        @enumproc
        def collect(hwnd, _):
            pid = w.DWORD()
            u.GetWindowThreadProcessId(hwnd, c.byref(pid))
            if pid.value != pi.pid or not u.IsWindowVisible(hwnd):
                return True
            title, name = c.create_unicode_buffer(250), c.create_unicode_buffer(128)
            u.GetWindowTextW(hwnd, title, 250)
            u.GetClassNameW(hwnd, name, 128)
            item = (hwnd, name.value, title.value)
            if item not in seen:
                seen.add(item)
                print("Window", *item, flush=True)
            if name.value == "GLFW30" and hwnd not in sized:
                u.SetWindowPos(hwnd, None, 0, 0, width, height, 0x14)
                sized.add(hwnd)
            if name.value == "GLFW30" and close_after and time.monotonic()-started >= close_after and hwnd not in closed:
                u.PostMessageW(hwnd, 0x10, 0, 0)
                closed.add(hwnd)
            return True

        while k.WaitForSingleObject(pi.process, 150) == 258:
            u.EnumDesktopWindows(desktop, collect, 0)
            if step:
                step(folder)
            if time.monotonic() - started > timeout:
                raise TimeoutError("测试实例未自动结束")
        status = w.DWORD()
        k.GetExitCodeProcess(pi.process, c.byref(status))
        print("Exit", status.value, "in", round(time.monotonic()-started, 2), "s", flush=True)
        if status.value != 0 or not seen:
            raise RuntimeError("测试窗口未正常运行")
        return seen
    finally:
        if pi.process:
            if k.WaitForSingleObject(pi.process, 0) == 258:
                k.TerminateProcess(pi.process, 1)
                k.WaitForSingleObject(pi.process, 5000)
            k.CloseHandle(pi.process)
        u.CloseDesktop(desktop)
