"""独立更新调度回归。下载和昂贵的编译由替身提供，文件切换使用真实代码。"""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

from test_switch import make_program, snapshot
import auto_update as updates


class UpdateTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(dir=Path(__file__).parent)
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.app = self.root / "旧 版本"
        self.store = self.root / ".旧 版本-updates"
        make_program(self.app, "1.0-win.1")
        (self.app / "Profile/Builds").mkdir(exist_ok=True)
        (self.app / "Profile/Builds/测试.xml").write_text("old")
        self.profile = self.app / "Profile"
        self.release = ("0.28.1", "a" * 40)
        def compile_sample(handoff, stage, core, commit, base):
            make_program(stage, "1.0-win.2")
            updates.write(stage / "cn/version.json", dict(core=core, commit=commit,
                          version="1.0-win.2", channel="windows-private"))
        self.compile = self.enterContext(patch.object(updates.build, "assemble", side_effect=compile_sample))
        self.latest = self.enterContext(patch.object(updates.upstream, "latest", return_value=self.release))
        self.gate = self.enterContext(patch.object(updates, "verify"))

    def invoke(self, action, *more):
        with patch.object(sys, "argv", ["auto_update.py", "--app", str(self.app), "--action", action, *more]):
            updates.main()

    def state(self):
        return json.loads((self.app / "cn/update-state.json").read_bytes())["state"]

    def test_confirm_wait_install_then_rollback(self):
        self.invoke("auto")
        self.assertEqual(self.state(), "ready")
        self.assertEqual(updates.meta(self.app)["core"], "0.28.0")
        self.invoke("check")
        self.assertEqual(self.compile.call_count, 1)
        self.assertEqual(self.gate.call_count, 1)
        def edit_before_exit(_):
            self.assertEqual(self.state(), "waiting")
            (self.profile / "Settings.xml").write_text("saved on exit")
        with patch("win.switch.is_running", side_effect=[True, False, False, False]), \
             patch.object(updates.time, "sleep", side_effect=edit_before_exit):
            self.invoke("install", "--pid", "123")
        self.assertEqual(self.state(), "installed")
        self.assertFalse(list(self.root.glob(".pob2-ready-*")))
        self.assertEqual(updates.meta(self.app)["core"], "0.28.1")
        self.assertEqual((self.profile / "Settings.xml").read_text(), "saved on exit")
        (self.profile / "Builds/测试.xml").write_text("after")
        self.invoke("rollback")
        self.assertEqual(updates.meta(self.app)["core"], "0.28.0")
        self.assertEqual((self.profile / "Builds/测试.xml").read_text(), "after")

    def test_failed_checks_and_retry(self):
        before = snapshot(self.profile)
        self.latest.side_effect = TimeoutError("no network")
        with self.assertRaises(TimeoutError):
            self.invoke("auto")
        self.assertEqual(self.state(), "error")
        self.latest.side_effect = None
        self.gate.side_effect = RuntimeError("tests failed")
        with self.assertRaises(RuntimeError):
            self.invoke("check")
        self.assertEqual(self.state(), "error")
        self.assertFalse((self.store / "pending.json").exists())
        self.assertFalse(list(self.root.glob(".pob2-ready-*")))
        self.assertEqual(snapshot(self.profile), before)
        self.gate.side_effect = None
        self.invoke("check")
        self.assertEqual(self.state(), "ready")

    def test_tampered_build_does_not_install(self):
        self.invoke("auto")
        next(self.root.glob(".pob2-ready-*/Launch.lua")).write_text("tampered")
        with self.assertRaises(ValueError):
            self.invoke("install")
        self.assertEqual(self.state(), "error")
        self.assertEqual(updates.meta(self.app)["core"], "0.28.0")
        self.invoke("check")
        self.assertEqual(self.compile.call_count, 2)
        self.assertEqual(self.state(), "ready")

    def test_disable_and_no_downgrade(self):
        (self.app / "cn/update-off").touch()
        self.invoke("auto")
        self.latest.assert_not_called()
        self.latest.return_value = ("0.27.9", "0" * 40)
        self.invoke("check")
        self.assertEqual(self.state(), "current")
        self.compile.assert_not_called()


if __name__ == "__main__":
    unittest.main()
