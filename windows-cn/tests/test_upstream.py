"""验证官方核心的发现、下载校验、离线复用和错误处理。测试不运行下载的 Lua。"""
import hashlib
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest import mock
import xml.etree.ElementTree as ET
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT))
from win import upstream as u

ZIP_SHA = "c16c5187a75c4ebab14875ec69bd3e67941423b14cc9077f838d424d90a71d60"
NEXT = "0.28.2"
COMMIT = "a" * 40
CACHED = ROOT / "upstream-cache" / u.PIN_COMMIT
NEW = "Modules/New.lua"
PREVIOUS = "Classes/Obsolete.lua"
BODY = b'error("must not execute")\n'


def fixture(version, names):
    meta = ET.Element("PoBVersion")
    ET.SubElement(meta, "Version", number=version)
    for key, url in u.SOURCE.items():
        ET.SubElement(meta, "Source", part=key, url=url)
    for name in names:
        data = BODY.replace(b"\n", b"\r\n") if name == NEW else name.encode()
        part = "default" if name == "LICENSE.md" else "program"
        ET.SubElement(meta, "File", name=name, part=part, sha1=hashlib.sha1(data).hexdigest())
    return ET.tostring(meta)


class UpstreamTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="upstream-", dir=HERE)
        self.addCleanup(tmp.cleanup)
        self.stage = Path(tmp.name) / "stage"
        self.cache = Path(tmp.name) / "cache"
        required = ["Launch.lua", "Modules/Main.lua", "GameVersions.lua", "LICENSE.md"]
        self.before = fixture("0.28.0", required + [PREVIOUS])
        self.after = fixture(NEXT, required + [NEW])
        for name in required + [PREVIOUS]:
            path = self.stage / name
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_bytes(name.encode())
        (self.stage / "manifest.xml").write_bytes(self.before)
        self.enterContext(mock.patch.object(u, "BASE_MANIFEST", hashlib.sha256(self.before).hexdigest()))
        self.enterContext(mock.patch.object(u, "EXTRA", {}))
        self.enterContext(mock.patch.object(u, "_observed", {}))

    def fake(self, url, *args):
        return {u.HEAD: f"003f{COMMIT} refs/heads/master\n".encode(),
                u.RAW + COMMIT + "/manifest.xml": self.after,
                u.RAW + COMMIT + "/src/" + NEW: BODY}[url]

    def upgrade(self):
        u.materialize(self.stage, NEXT, COMMIT, self.cache)

    def test_future_change_delete_and_offline_rebuild(self):
        copy = self.stage.parent / "copy"
        shutil.copytree(self.stage, copy)
        with mock.patch.object(u, "_get", self.fake):
            self.assertEqual(u.latest(), (NEXT, COMMIT))
            self.upgrade()
        u._observed.clear()
        with mock.patch.object(u, "_get", side_effect=AssertionError("不应联网")):
            u.materialize(copy, NEXT, COMMIT, self.cache)
        for root in (self.stage, copy):
            self.assertEqual((root / NEW).read_bytes(), BODY)
            self.assertFalse((root / PREVIOUS).exists())
            meta, _ = u._parse((root / "manifest.xml").read_bytes())
            self.assertEqual(meta.find("Version").attrib, dict(number=NEXT, platform="win32", branch="master"))

    def test_reject_unsafe_input(self):
        for danger in ("../a.lua", "C:/a.lua", "Data/aux.lua", r"Data\a.lua", "Data/evil.exe",
                       "Data/../a.lua", "Data/a.lua:stream", "Data/a.lua.", "Profile/key.lua", "Modules/MAIN.lua"):
            with self.subTest(danger), self.assertRaises(ValueError):
                u._parse(self.after.replace(NEW.encode(), danger.encode()))
        with self.assertRaises(ValueError):
            u._parse(self.after.replace(u.RAW.encode(), b"https://example.invalid/"))
        with self.assertRaises(ValueError):
            u._get(u.RAW + "master/src/Launch.lua")
        with self.assertRaises(ValueError):
            u.materialize(self.stage, u.PIN_VERSION, COMMIT, self.cache)
        with self.assertRaises(ValueError):
            u.materialize(self.stage, NEXT, "../other", self.cache)
        with self.assertRaises(ValueError):
            u._plan({}, {"update.dll": ("runtime", "0" * 40)})

    def test_reject_mismatched_revision(self):
        with mock.patch.object(u, "_get", self.fake):
            for version, commit in (("0.28.3", COMMIT), (NEXT, "b" * 40)):
                with self.assertRaises(ValueError):
                    u.materialize(self.stage, version, commit, self.cache)

    def test_reject_bad_cache_before_any_changes(self):
        folder = self.cache / COMMIT
        folder.mkdir(parents=True)
        digest = hashlib.sha1(BODY.replace(b"\n", b"\r\n")).hexdigest()
        (folder / digest).write_bytes(b"corrupt")
        with mock.patch.object(u, "_get", self.fake), self.assertRaisesRegex(ValueError, "校验失败"):
            self.upgrade()
        (folder / "manifest.xml").write_bytes(self.before)
        with self.assertRaisesRegex(ValueError, "摘要不符"):
            self.upgrade()
        self.assertEqual((self.stage / "manifest.xml").read_bytes(), self.before)
        self.assertTrue((self.stage / PREVIOUS).is_file())
        self.assertFalse((self.stage / NEW).exists())

    def test_online_check_binds_cached_manifest(self):
        folder = self.cache / COMMIT
        folder.mkdir(parents=True)
        changed = self.after.replace(b"New.lua", b"Other.lua")
        (folder / "manifest.xml").write_bytes(changed)
        (folder / "manifest.sha256").write_text(hashlib.sha256(changed).hexdigest(), "ascii")
        with mock.patch.object(u, "_get", self.fake):
            self.assertEqual(u.latest(), (NEXT, COMMIT))
            with self.assertRaisesRegex(ValueError, "摘要不符"):
                self.upgrade()

    def test_dirty_working_copy(self):
        with mock.patch.object(u, "_get", side_effect=AssertionError("不应联网")):
            (self.stage / "Profile").mkdir()
            with self.assertRaises(ValueError):
                self.upgrade()
            (self.stage / "Profile").rmdir()
            (self.stage / "Launch.lua").write_bytes(b"modified")
            with self.assertRaises(ValueError):
                self.upgrade()


@unittest.skipUnless((ROOT / "portable.zip").is_file() and (CACHED / "manifest.xml").is_file(),
                     "需要本地官方便携 ZIP 及固定提交缓存")
class OfficialTests(unittest.TestCase):
    def test_real_portable_offline(self):
        with (ROOT / "portable.zip").open("rb") as source:
            self.assertEqual(hashlib.file_digest(source, "sha256").hexdigest(), ZIP_SHA)
        with tempfile.TemporaryDirectory(prefix="upstream-", dir=HERE) as tmp:
            stage = Path(tmp) / "stage"
            with ZipFile(ROOT / "portable.zip") as archive:
                archive.extractall(stage)
            _, before = u._parse((stage / "manifest.xml").read_bytes())
            with mock.patch.object(u, "_get", side_effect=AssertionError("离线复现不应联网")):
                u.materialize(stage, u.PIN_VERSION, u.PIN_COMMIT, CACHED.parent)
            meta, after = u._parse((stage / "manifest.xml").read_bytes())
            self.assertEqual(meta.find("Version").attrib,
                             dict(number=u.PIN_VERSION, platform="win32", branch="master"))
            changed, removed = u._plan(before, after)
            self.assertEqual((len(after), len(changed), len(removed)), (2116, 11, 0))
            for name, (_, digest) in after.items():
                data = (stage / name).read_bytes()
                self.assertTrue(u._valid(name, data, digest), name)
                if name in changed:
                    self.assertEqual(data, (CACHED / digest).read_bytes(), name)


if __name__ == "__main__":
    unittest.main(verbosity=2)
