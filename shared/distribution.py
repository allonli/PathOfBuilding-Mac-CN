"""按发布版本核对两份安装包，只在所有检查通过后生成同一份正式清单。"""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
RELEASE = json.loads((HERE / "version.json").read_bytes())
REPO = "allonli/PoB2-Bilingual"
LEGACY = "allonli/PathOfBuilding-Mac-CN"
MAC = "PoB2-Bilingual.zip"
WIN = "PoB2-Bilingual-Windows-x64.zip"
FEED = "PoB2-Bilingual.json"


def runtime_config(cn):
    # 不接受来自网络的仓库名或任意安装命令。
    config = {**RELEASE, "repository": REPO}
    (cn / "release.json").write_text(json.dumps(config) + "\n", encoding="ascii")


def digest(file):
    sha = hashlib.sha256()
    with file.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            sha.update(chunk)
    return sha.hexdigest()


def inspect_archive(file):
    if file.name not in (MAC, WIN):
        raise ValueError("未知的安装包文件名")
    mac = file.name == MAC
    root = "PoB2 Bilingual.app/Contents/" if mac else ""
    cn = root + "Resources/cn/" if mac else "cn/"
    with ZipFile(file) as z:
        names = z.namelist()
        if not names or len(names) != len(set(n.casefold() for n in names)):
            raise ValueError("安装包文件为空或重复")
        for p in names:
            key = p.casefold()
            parts = key.rstrip("/").split("/")
            if (not p.startswith(root) and p != "PoB2 Bilingual.app/"
                    or any(x in ("", ".", "..") or ":" in x for x in parts) or "\\" in p
                    or (z.getinfo(p).external_attr >> 16) & 0o170000 == 0o120000
                    or not p.endswith("/") and (
                        "profile" in parts or "builds" in parts or "updates" in parts
                        or key.startswith(("cn/update-", "cn/package-"))
                        or key.endswith((".xml", ".log")) and parts[-1] != "manifest.xml"
                        or parts[-1] in {"poe_api_response.json", "language", "last-check"})):
                raise ValueError(f"安装包包含非发布内容 {p}")
        settings = json.loads(z.read(cn + "release.json"))
        if settings != {**RELEASE, "repository": REPO}:
            raise ValueError("安装包版本或仓库不符")
        if mac:
            info = plistlib.loads(z.read(root + "Info.plist"))
            if (info["CFBundleIdentifier"], info["CFBundleShortVersionString"],
                    info["CFBundleVersion"], info["PoBCoreVersion"]) != (
                    "me.allon.PoB2Bilingual", RELEASE["version"], str(RELEASE["build"]), RELEASE["core"]):
                raise ValueError("Mac 版本不符")
            binaries = ("MacOS/PoB2 Bilingual", "MacOS/pob2-mcp", "MacOS/pob2rpc.dylib", "MacOS/pob2-update")
        else:
            info = json.loads(z.read("cn/version.json"))
            if (info["channel"], info["version"], info["core"], info["commit"], info["build"]) != (
                    "windows-private", RELEASE["version"], RELEASE["core"], RELEASE["upstream"], RELEASE["build"]):
                raise ValueError("Windows 版本不符")
            binaries = ("PoB2 Bilingual.exe", "pob2-mcp.exe", "pob2rpc.dll", "cntranslate.dll",
                        "Install-Update.ps1", "Update-Package.ps1", "lua51.dll", "SimpleGraphic.dll")
        for name in binaries:
            if not z.getinfo(root + name).file_size:
                raise ValueError(f"缺少程序 {name}")
        # 两端使用同一套源码和词表，平台差异只在运行时选择。
        common = [p.name for p in HERE.glob("*.lua")]
        common += [name[len(cn):] for name in names if name.startswith(cn + "atlas-") and name.endswith(".png")]
        if "atlas-0.png" not in common:
            raise ValueError("安装包缺少中文字形")
        common += ["dictionary.tsv", "tree.tsv", "tree_tw.tsv", "traditional.tsv", "atlas.lua", "model/vocab.tsv",
                   "model/encoder_model_quantized.onnx", "model/decoder_model_merged_quantized.onnx"]
        result = {}
        for name in common:
            content = z.read(cn + name)
            if not content or (HERE / name).is_file() and content != (HERE / name).read_bytes():
                raise ValueError("打包的共享文件与源码不一致 " + name)
            result[name] = hashlib.sha256(content).hexdigest()
        return result


def make_feed(folder, mac_only=False):
    tag = "cn-v" + RELEASE["version"]
    assets = []
    common = None
    for name in ([MAC] if mac_only else [MAC, WIN]):
        file = folder / name
        current = inspect_archive(file)
        if common is not None and current != common:
            raise ValueError("两端共用文件不一致 " + str(sorted(k for k in common.keys() | current.keys() if common.get(k) != current.get(k))))
        common = current
        # 1.0.1 会逐字核对旧版下载地址，GitHub 的旧地址跳转须保留。
        repo = LEGACY if name == MAC else REPO
        url = f"https://github.com/{repo}/releases/download/{tag}/{name}"
        assets.append(dict(name=name, size=file.stat().st_size, state="uploaded",
                           browser_download_url=url, digest="sha256:" + digest(file)))
    release = dict(tag_name=tag, draft=False, prerelease=False, assets=assets, **RELEASE)
    return json.dumps([release], ensure_ascii=False, separators=(",", ":")) + "\n"


def write_feed(folder, mac_only=False):
    feed = make_feed(folder, mac_only)
    dest = folder / FEED
    tmp = dest.with_suffix(".tmp")
    tmp.write_bytes(feed.encode())
    tmp.replace(dest)
    if not mac_only:
        files = [folder / MAC, folder / WIN, dest]
        (folder / "SHA256SUMS").write_bytes("".join(f"{digest(f)}  {f.name}\n" for f in files).encode())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    write_feed(args.directory)
    print((args.directory / "SHA256SUMS").read_text(), end="")
