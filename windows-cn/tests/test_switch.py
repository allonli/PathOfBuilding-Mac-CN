"""只用临时程序目录验证同路径切换。不会启动、终止或修改真实 PoB。"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from win import switch


def make_program(root, version):
    for relative in switch.REQUIRED:
        path = root / relative
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_bytes(version.encode())
    (root / "cn/version.json").write_text(json.dumps(
        {"version": version, "channel": "windows-private", "core": "0.28.0"}), "utf-8")
    (root / "Profile/Builds").mkdir(parents=True)


def snapshot(root):
    return {p.relative_to(root): p.read_bytes() if p.is_file() else None for p in root.rglob("*")}


@unittest.skipUnless(sys.platform == "win32", "仅验证 Windows 版")
class SwitchTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="switch-", dir=HERE)
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.app = self.root / "测试 旧版"
        self.new = self.root / "候选"
        make_program(self.app, "1.0-win.1")
        make_program(self.new, "1.0-win.2")
        self.build = self.app / "Profile/Builds/测试.xml"
        self.build.write_bytes(b"<sample/>")
        (self.app / "Profile/Builds/空目录").mkdir()
        (self.app / "Profile/language").write_bytes(b"both_tw")
        (self.app / "cn/update-local.json").write_bytes(b'{"source":"local"}')
        (self.app / "cn/update-off").touch()
        (self.app / "cn/update-state.json").write_bytes(b"old")
        (self.new / "cn/update-state.json").write_bytes(b"unused")

    def test_switch_and_rollback(self):
        previous, source = snapshot(self.app), snapshot(self.new)
        backup = switch.activate(self.app, self.new)
        self.assertEqual(backup.parent, self.app.parent)
        self.assertEqual(snapshot(backup), previous)
        self.assertEqual(snapshot(self.new), source)
        self.assertEqual(snapshot(self.app / "Profile"), snapshot(backup / "Profile"))
        self.assertEqual((self.app / switch.EXE).read_bytes(), b"1.0-win.2")
        self.assertEqual((self.app / "cn/update-local.json").read_bytes(), b'{"source":"local"}')
        self.assertTrue((self.app / "cn/update-off").exists())
        self.assertFalse((self.app / "cn/update-state.json").exists())
        self.build.write_bytes(b"<changed/>")
        (self.app / "cn/update-off").unlink()
        (self.app / "cn/update-local.json").write_bytes(b'{"source":"latest"}')
        latest = snapshot(self.app)
        other = switch.rollback(self.app, backup)
        self.assertEqual(snapshot(backup), previous)
        self.assertEqual(snapshot(other), latest)
        self.assertEqual((self.app / switch.EXE).read_bytes(), b"1.0-win.1")
        self.assertEqual(self.build.read_bytes(), b"<changed/>")
        self.assertFalse((self.app / "cn/update-off").exists())
        self.assertFalse((self.app / "cn/update-state.json").exists())
        self.assertEqual((self.app / "cn/update-local.json").read_bytes(), b'{"source":"latest"}')

    def test_reject_invalid_sources(self):
        before = snapshot(self.app)
        for path in [self.app, Path("relative"), self.root / "nested/sub", self.root / "../outside"]:
            with self.subTest(path=path), self.assertRaises(ValueError):
                switch.activate(self.app, path)
        used = self.new / "Profile/Settings.xml"
        used.write_bytes(b"<settings/>")
        with self.assertRaises(ValueError):
            switch.activate(self.app, self.new)
        used.unlink()
        info = self.new / "cn/version.json"
        saved = info.read_bytes()
        info.write_text('{"version":"1","channel":"other"}', "utf-8")
        with self.assertRaises(ValueError):
            switch.activate(self.app, self.new)
        info.write_bytes(saved)
        (self.new / "Launch.lua").unlink()
        with self.assertRaises(ValueError):
            switch.activate(self.app, self.new)
        self.assertEqual(snapshot(self.app), before)

    def test_reject_link(self):
        local = self.root / "file.txt"
        local.write_bytes(b"test")
        (self.new / "cn/link.txt").hardlink_to(local)
        with self.assertRaises(ValueError):
            switch.activate(self.app, self.new)
        self.assertEqual(local.read_bytes(), b"test")

    def test_real_process_only_in_target(self):
        # 在临时副本运行无窗口的命令解释器，读到一行后自然退出。
        path = self.app / switch.EXE
        shutil.copyfile(Path(os.environ["SystemRoot"]) / "System32/cmd.exe", path)
        process = subprocess.Popen([str(path), "/d", "/q", "/c", "set /p ready="],
                                   stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                   creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            self.assertTrue(switch.is_running(self.app))
            self.assertFalse(switch.is_running(self.new))
            with self.assertRaises(RuntimeError):
                switch.activate(self.app, self.new)
            self.assertIsNone(process.poll())
        finally:
            process.communicate(b"ok\r\n", timeout=5)
        self.assertFalse(switch.is_running(self.app))

    def test_running_at_commit(self):
        before = snapshot(self.app)
        with mock.patch.object(switch, "is_running", side_effect=[False, True]), self.assertRaises(RuntimeError):
            switch.activate(self.app, self.new)
        self.assertEqual(snapshot(self.app), before)

    def test_copy_verification_and_user_edit(self):
        original = shutil.copytree
        for side in ("source", "copy"):
            def edit(src, dst, *args, **kwargs):
                result = original(src, dst, *args, **kwargs)
                if Path(src) == self.app / "Profile":
                    folder = Path(src) if side == "source" else Path(dst)
                    (folder / "new.txt").write_bytes(b"not in source snapshot")
                return result

            with self.subTest(side=side), mock.patch.object(switch.shutil, "copytree", edit):
                with self.assertRaises(RuntimeError):
                    switch.activate(self.app, self.new)
                self.assertEqual((self.app / switch.EXE).read_bytes(), b"1.0-win.1")
                self.assertEqual((self.app / "Profile/new.txt").exists(), side == "source")
                (self.app / "Profile/new.txt").unlink(missing_ok=True)

    def test_restore_after_second_rename_failure(self):
        before = snapshot(self.root)
        rename = Path.rename

        def deny_stage(path, target):
            if path.name == "next" and target == self.app:
                raise PermissionError("模拟占用")
            return rename(path, target)

        with mock.patch.object(Path, "rename", deny_stage), self.assertRaises(PermissionError):
            switch.activate(self.app, self.new)
        self.assertEqual(snapshot(self.root), before)


if __name__ == "__main__":
    unittest.main()
