"""发布前拒绝版本混搭、平台缺包、私有文件和错误资源。只用临时测试包。"""
import json
from pathlib import Path
import plistlib
import sys
import tempfile
import unittest
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from shared import distribution as d, assets


class DistributionTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.cn = self.root / "cn"
        self.cn.mkdir()
        assets.copy_sources(self.cn)
        for name in assets.ASSETS | {"atlas-0.png"}:
            path = self.cn / name
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(b"fixture")

    def package(self, mac, extra=None, overrides=None):
        file = self.root / (d.MAC if mac else d.WIN)
        root = "PoB2 Bilingual.app/Contents/" if mac else ""
        prefix = root + "Resources/cn/" if mac else "cn/"
        data = {prefix + path.relative_to(self.cn).as_posix(): path.read_bytes()
                for path in self.cn.rglob("*") if path.is_file()}
        r = d.RELEASE
        if mac:
            data[root + "Info.plist"] = plistlib.dumps(dict(
                CFBundleIdentifier="me.allon.PoB2Bilingual", CFBundleShortVersionString=r["version"],
                CFBundleVersion=str(r["build"]), PoBCoreVersion=r["core"]))
            for name in ("PoB2 Bilingual", "pob2-mcp", "pob2rpc.dylib", "pob2-update"):
                data[root + "MacOS/" + name] = b"fixture"
        else:
            data["cn/version.json"] = json.dumps(dict(channel="windows-private", version=r["version"],
                                                      core=r["core"], commit=r["upstream"], build=r["build"]))
            for name in ("PoB2 Bilingual.exe", "pob2-mcp.exe", "pob2rpc.dll", "cntranslate.dll",
                         "Update-Package.ps1", "Install-Update.ps1", "lua51.dll", "SimpleGraphic.dll"):
                data[name] = b"fixture"
            data["Profile/Builds/"] = b""
        if extra:
            data[root + extra] = b"forbidden"
        with ZipFile(file, "w") as archive:
            for name, content in {**data, **(overrides or {})}.items():
                archive.writestr(name, content)
        return file

    def test_feed_and_retry(self):
        self.package(True)
        with self.assertRaises(FileNotFoundError):
            d.write_feed(self.root)
        self.assertFalse((self.root / d.FEED).exists())
        self.package(False)
        d.write_feed(self.root)
        feed = (self.root / d.FEED).read_bytes()
        item, = json.loads(feed)
        self.assertEqual(item["tag_name"], "cn-v" + d.RELEASE["version"])
        self.assertEqual([a["name"] for a in item["assets"]], [d.MAC, d.WIN])
        for asset in item["assets"]:
            file = self.root / asset["name"]
            self.assertEqual(asset["digest"], "sha256:" + d.digest(file))
            self.assertEqual(asset["size"], file.stat().st_size)
        lines = (self.root / "SHA256SUMS").read_text().splitlines()
        self.assertEqual(lines, [d.digest(self.root / f) + "  " + f for f in (d.MAC, d.WIN, d.FEED)])
        for change in ({"cn/release.json": "{}"}, {"cn/dictionary.tsv": "mismatch"},
                       {"cn/packages.lua": "outdated"}, {"cn/atlas-1.png": "wrong"},
                       {"Update-Package.ps1": ""}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.package(False, overrides=change)
                d.write_feed(self.root)
            self.assertEqual((self.root / d.FEED).read_bytes(), feed)

    def test_private_data_and_paths(self):
        for mac in (True, False):
            for name in ("../test", "Profile/Settings.xml", "profile/token", "Builds/one.xml",
                         "cn/language", "poe_api_response.json", "C:/user", "logs/boot.log"):
                with self.subTest(mac=mac, name=name), self.assertRaises(ValueError):
                    d.inspect_archive(self.package(mac, name))

    def test_resource_round_trip(self):
        archive = self.root / "resources.zip"
        assets.export_assets(self.cn, archive)
        dest = self.root / "new"
        assets.import_assets(archive, dest)
        self.assertEqual(d.digest(self.cn / "dictionary.tsv"), d.digest(dest / "dictionary.tsv"))
        with ZipFile(archive) as source:
            contents = {n: source.read(n) for n in source.namelist()}
        for change in ({"../outside": b"a"}, {"dictionary.tsv": b"altered"},
                       {"assets.json": json.dumps(dict(source="wrong", files={}))}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                with ZipFile(archive, "w") as output:
                    for name, data in {**contents, **change}.items():
                        output.writestr(name, data)
                assets.import_assets(archive, dest)
            self.assertFalse((self.root / "outside").exists())


if __name__ == "__main__":
    unittest.main()
