"""无需 Mac 运行库即可验证正式清单与发布重试。"""
from pathlib import Path
import sys
import unittest
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from shared.release import plan


def manifest(number, branch="master"):
    doc = ET.Element("PoBVersion")
    ET.SubElement(doc, "Version", number=number, branch=branch)
    return doc


class ReleaseTests(unittest.TestCase):
    old = dict(version="1.0", core="0.28.0", build=12, upstream="a" * 40)
    hotfix = dict(version="1.0.1", core="0.28.1", build=13, upstream="b" * 40)

    def test_untagged_hotfix(self):
        doc = ET.fromstring('<PoBVersion><Version number="0.28.1"/></PoBVersion>')
        self.assertEqual(plan(self.old, doc, "b" * 40, "cn-v1.0"), self.hotfix)
        self.assertEqual(plan(self.hotfix, manifest("0.28.2"), "c" * 40, "cn-v1.0.1"),
                         dict(version="1.0.2", core="0.28.2", build=14, upstream="c" * 40))

    def test_core_only_preserves_localization(self):
        current = dict(self.hotfix, localization=12)
        planned = plan(current, manifest("0.28.2"), "c" * 40, "cn-v1.0.1")
        self.assertEqual(planned["localization"], 12)
        self.assertEqual((planned["version"], planned["build"]), ("1.0.2", 14))

    def test_no_repeat_or_downgrade(self):
        for core in ("0.28.1", "0.28.0", "0.27.5"):
            self.assertIsNone(plan(self.hotfix, manifest(core), "c" * 40, "cn-v1.0.1"))

    def test_interrupted_upload(self):
        for core in ("0.28.1", "0.28.2"):
            self.assertEqual(plan(self.hotfix, manifest(core), "c" * 40, "cn-v1.0"), self.hotfix)
        for latest in ("cn-v0.4.4", "cn-v1.0.2", "mac-v1.0"):
            with self.assertRaises(ValueError):
                plan(self.hotfix, manifest("0.28.2"), "c" * 40, latest)

    def test_reject_unstable_or_ambiguous_sources(self):
        duplicate = manifest("0.28.1")
        ET.SubElement(duplicate, "Version", number="0.28.2")
        for doc in (manifest("0.29.0-beta"), manifest("0.29"), manifest("0.29.0", "beta"),
                    manifest("0.29.0", "dev"), ET.Element("PoBVersion"), duplicate):
            with self.assertRaises(ValueError):
                plan(self.old, doc, "b" * 40, "cn-v1.0")
        with self.assertRaises(ValueError):
            plan(self.old, manifest("0.28.1"), "master", "cn-v1.0")


if __name__ == "__main__":
    unittest.main()
