"""生成一次词典、字形和翻译模型。只在两端构建间传递白名单资源。"""
import hashlib
import json
from pathlib import Path
import re
import shutil
from zipfile import ZipFile, ZIP_DEFLATED

from .distribution import runtime_config

HERE = Path(__file__).resolve().parent
ASSETS = {"dictionary.tsv", "traditional.tsv", "atlas.lua", "model/vocab.tsv",
          "model/encoder_model_quantized.onnx", "model/decoder_model_merged_quantized.onnx",
          "model/LICENSE", "model/ThirdPartyNotices.txt"}


def copy_sources(cn):
    runtime_config(cn)
    for path in [*HERE.glob("*.lua"), HERE / "tree.tsv", HERE / "tree_tw.tsv"]:
        shutil.copyfile(path, cn / path.name)
    shutil.copytree(HERE / "licenses", cn / "licenses")


def fingerprint():
    # 同一提交在 Windows 检出时换行符可能不同。
    stamp = hashlib.sha256()
    for path in sorted(HERE.iterdir()):
        if path.suffix in {".swift", ".tsv", ".lua", ".py", ".json", ".cpp"}:
            data = path.read_bytes().replace(b"\r\n", b"\n")
            if path.suffix == ".json":
                data = json.dumps(json.loads(data), sort_keys=True).encode()
            stamp.update(path.name.encode() + b"\0" + data)
    return stamp.hexdigest()


def export_assets(cn, archive):
    names = sorted(ASSETS | {p.name for p in cn.glob("atlas-*.png")})
    checks = {}
    with ZipFile(archive, "w", ZIP_DEFLATED, compresslevel=2) as output:
        for name in names:
            data = (cn / name).read_bytes()
            checks[name] = hashlib.sha256(data).hexdigest()
            output.writestr(name, data)
        output.writestr("assets.json", json.dumps(dict(source=fingerprint(), files=checks)))


def import_assets(archive, cn):
    with ZipFile(archive) as package:
        manifest = json.loads(package.read("assets.json"))
        checks = manifest["files"]
        names = set(checks)
        if (manifest["source"] != fingerprint() or not ASSETS < names or "atlas-0.png" not in names
                or any(not re.fullmatch(r"atlas-[0-9]{1,2}\.png", n) for n in names - ASSETS)
                or sorted(package.namelist()) != sorted(names | {"assets.json"})
                or sum(i.file_size for i in package.infolist()) > 192 * 1024**2):
            raise ValueError("公共资源与共享源码不符，请从同一版本重新生成")
        for name in sorted(names):
            data = package.read(name)
            if not data or hashlib.sha256(data).hexdigest() != checks[name]:
                raise ValueError("公共资源校验失败 " + name)
            dest = cn / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
