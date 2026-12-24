"""Windows 同路径升级和回退。调用方先校验候选包，并离开待切换目录。"""
import ctypes as C
import hashlib
import json
from pathlib import Path
import re
import shutil
import stat
import tempfile
import uuid


EXE = "PoB2 Bilingual.exe"
REQUIRED = (EXE, "Launch.lua", "SimpleGraphic.dll", "lua51.dll", "cn/language.lua", "cn/version.json")
LOCAL = ("update-local.json", "update-off")


class _ProcessEntry(C.Structure):
    # Win32 PROCESSENTRY32W。堆 ID 是指针宽度，其后五个 DWORD 不参与匹配。
    _fields_ = [("size", C.c_uint32), ("usage", C.c_uint32), ("pid", C.c_uint32),
                ("heap", C.c_size_t), ("details", C.c_uint32 * 5), ("exe", C.c_wchar * 260)]


def is_running(app: Path) -> bool:
    """仅查询同名进程的完整映像路径。其他目录中的副本可以继续运行。"""
    target = Path(app).resolve(strict=True) / EXE
    api = C.WinDLL("kernel32", use_last_error=True)
    api.CreateToolhelp32Snapshot.restype = api.OpenProcess.restype = C.c_void_p
    snapshot = C.c_void_p(api.CreateToolhelp32Snapshot(2, 0))  # TH32CS_SNAPPROCESS
    if snapshot.value == C.c_void_p(-1).value:
        raise C.WinError(C.get_last_error())
    try:
        entry = _ProcessEntry()
        entry.size = C.sizeof(entry)
        read = api.Process32FirstW
        while read(snapshot, C.byref(entry)):
            read = api.Process32NextW
            if entry.exe.casefold() != EXE.casefold():
                continue
            handle = C.c_void_p(api.OpenProcess(0x1000, False, entry.pid))  # 仅查询路径
            if not handle:
                if C.get_last_error() == 87:  # 创建快照后进程已退出
                    continue
                raise C.WinError(C.get_last_error())
            try:
                image = C.create_unicode_buffer(32768)
                length = C.c_uint32(len(image))
                if not api.QueryFullProcessImageNameW(handle, 0, image, C.byref(length)):
                    raise C.WinError(C.get_last_error())
                if Path(image.value).resolve() == target:
                    return True
            finally:
                api.CloseHandle(handle)
        if C.get_last_error() != 18:  # ERROR_NO_MORE_FILES
            raise C.WinError(C.get_last_error())
        return False
    finally:
        api.CloseHandle(snapshot)


def _directory(path):
    info = path.lstat()
    if (info.st_file_attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT or
            not (stat.S_ISDIR(info.st_mode) or stat.S_ISREG(info.st_mode) and info.st_nlink == 1)):
        raise ValueError(f"不允许链接或特殊文件 {path}")
    return stat.S_ISDIR(info.st_mode)


def _walk(folder):
    for path in folder.iterdir():
        directory = _directory(path)
        yield path, directory
        if directory:
            yield from _walk(path)


def _validate(root, fresh=False):
    for folder in (*reversed(root.parents), root):
        if not _directory(folder):
            raise ValueError(f"需要目录 {folder}")
    profile = root / "Profile"
    for path, directory in _walk(root):
        if fresh and path.is_relative_to(profile) and (not directory or path not in (profile, profile / "Builds")):
            raise ValueError("候选版本已含用户资料")
    for name in REQUIRED:
        path = root / name
        if not path.is_file() or not path.stat().st_size:
            raise ValueError(f"缺少程序文件 {path}")
    meta = json.loads((root / "cn/version.json").read_text("utf-8-sig"))
    if (not isinstance(meta, dict) or meta.get("channel") != "windows-private" or
            not isinstance(meta.get("version"), str) or not re.fullmatch(r"[0-9][0-9a-zA-Z.-]{0,63}", meta["version"])):
        raise ValueError(f"无效的 Windows 私有版信息 {root}")


def _snapshot(root):
    # 空目录也在清单中。绑定和停用标志跟随用户，不沿用其他版本的检查缓存。
    profile = root / "Profile"
    if not _directory(profile):
        raise ValueError("Profile 必须为普通目录")
    state = {}
    for path, directory in _walk(profile):
        state[path.relative_to(root)] = None if directory else _digest(path)
    for name in LOCAL:
        path = root / "cn" / name
        if path.exists():
            if _directory(path):
                raise ValueError(f"本地设置不能是目录 {path}")
            state[path.relative_to(root)] = _digest(path)
    return state


def _digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").digest()


def _switch(app, source, fresh):
    app, source = Path(app), Path(source)
    for path in (app, source):
        if (not path.is_absolute() or not path.name or path.drive.startswith("\\") or
                any(segment.endswith((" ", ".")) or ":" in segment for segment in path.parts[1:])):
            raise ValueError("需要本地绝对目录")
    if app.parent != source.parent or app == source:
        raise ValueError("版本目录必须为不同的同级目录")
    _validate(app)
    if is_running(app):
        raise RuntimeError("请关闭该目录中的 PoB2 双语版")
    _validate(source, fresh)
    if app.samefile(source):
        raise ValueError("版本目录不能相同")

    def omit(folder, names):
        if Path(folder) == source:
            return [name for name in names if name.casefold() == "profile"]
        if Path(folder) == source / "cn":
            return [name for name in names if name.casefold() in LOCAL or name.casefold().startswith("update-state")]
        return []

    backup = app.with_name(f"{app.name}.rollback-{uuid.uuid4().hex[:12]}")
    with tempfile.TemporaryDirectory(prefix=".pob-switch-", dir=app.parent) as tmp:
        stage = Path(tmp) / "next"
        shutil.copytree(source, stage, ignore=omit)
        before = _snapshot(app)
        shutil.copytree(app / "Profile", stage / "Profile")
        for name in LOCAL:
            relative = Path("cn") / name
            if relative in before:
                shutil.copy2(app / relative, stage / relative)
        _validate(stage)
        if _snapshot(stage) != before or _snapshot(app) != before:
            raise RuntimeError("用户资料有变化或复制校验失败，已取消切换")
        if is_running(app):
            raise RuntimeError("程序在升级期间重新打开，已取消切换")

        # 两次同盘改名间不做其他工作。Windows rename 不替换已有目录。
        app.rename(backup)
        try:
            stage.rename(app)
        except BaseException:
            try:
                backup.rename(app)
            except OSError as error:
                raise RuntimeError(f"原目录暂时无法恢复，完整快照保留在 {backup}") from error
            raise
    return backup


def activate(app: Path, candidate: Path) -> Path:
    """安装未使用的候选副本，返回旧版及其用户资料的快照路径。"""
    return _switch(app, candidate, fresh=True)


def rollback(app: Path, backup: Path) -> Path:
    """从保留的快照恢复程序，使用当前资料，返回回退前的完整快照。"""
    return _switch(app, backup, fresh=False)
