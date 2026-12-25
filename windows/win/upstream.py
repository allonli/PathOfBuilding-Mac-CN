"""只把干净的英文便携包副本升级到指定官方提交，下载内容不在此处执行。"""
from concurrent.futures import ThreadPoolExecutor
import hashlib
import os
from pathlib import Path
import re
import stat
import tempfile
import time
from urllib import error, request
import xml.etree.ElementTree as ET


PIN_VERSION = "0.28.1"
PIN_COMMIT = "60e8e7c4b761f12421c6b883e17cf6fa7a94ab65"
PIN_MANIFEST = "e7506acf199439dd9cd64a2d7b03ce2952bbdeea5aa05cdc494374296fe96047"
BASE_MANIFEST = "cf4bea4dc04271168526c7aa903e82dd8f8658a33ee52c95953bdac52c636dd2"
# 这两个文件只出现在官方便携包内，manifest.xml 不负责校验。
EXTRA = {
    "Update.exe": "faa53b12546193aebd9606955b3373da485641bd19d7af3fd7222e2712fe4a43",
    "msvcr100.dll": "60c06e0fa4449314da3a0a87c1a9d9577df99226f943637e06f61188e5862efa",
}
REPO = "PathOfBuildingCommunity/PathOfBuilding-PoE2"
HEAD = f"https://github.com/{REPO}.git/info/refs?service=git-upload-pack"
RAW = f"https://raw.githubusercontent.com/{REPO}/"
PARTS = {"program": "src/", "tree": "src/", "runtime": "runtime/", "default": ""}
SOURCE = {part: RAW + "{branch}/" + prefix for part, prefix in PARTS.items()}
MAX_FILE = 128 * 1024 * 1024
MAX_META = 2 * 1024 * 1024
_observed = {}


class _NoRedirect(request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def _get(url, maximum=MAX_META):
    if url != HEAD and not re.fullmatch(re.escape(RAW) + r"[a-f0-9]{40}/(?:[a-zA-Z0-9_/-]|\.(?!\.)|%20)+", url):
        raise ValueError("非官方上游")
    req = request.Request(url, headers={"User-Agent": "PoB2-Windows-CN-upstream"})
    opener = request.build_opener(_NoRedirect)
    # GitHub 偶尔因连接繁忙返回 503。只重试临时服务错误，不重试重定向和内容校验失败。
    for attempt in range(4):
        try:
            with opener.open(req, timeout=35) as response:
                data = response.read(maximum + 1)
                if response.status != 200 or not data or len(data) > maximum:
                    raise ValueError("上游响应无效或超过大小限制")
                return data
        except error.HTTPError as exc:
            exc.close()
            if attempt == 3 or exc.code not in (500, 502, 503, 504):
                raise
            delay = (exc.headers or {}).get("Retry-After", "0").strip()
            if not re.fullmatch(r"[0-9]{1,2}", delay) or int(delay) > 30:
                raise
            time.sleep(max(2 ** attempt, int(delay)))


def _version(version):
    if not isinstance(version, str) or not re.fullmatch(
            r"(?:0|[1-9]\d{0,5})(?:\.(?:0|[1-9]\d{0,5})){2}", version, re.ASCII):
        raise ValueError("需要稳定版三段版本号")
    return tuple(map(int, version.split(".")))


def _commit(sha):
    if not isinstance(sha, str) or not re.fullmatch("[0-9a-f]{40}", sha):
        raise ValueError("上游提交号无效")
    return sha


def _head():
    # 只读获取 Git 的公开引用，避免依赖令牌和 GitHub REST API 的匿名额度。
    refs = _get(HEAD, 8 * 1024 * 1024)
    matches = re.findall(rb"(?m)^[0-9a-f]{4}([0-9a-f]{40}) refs/heads/master\n", refs)
    if len(matches) != 1:
        raise ValueError("未找到唯一的官方 master 提交")
    return matches[0].decode("ascii")


def _name(raw, part):
    name = raw.replace("{space}", " ")
    pieces = name.split("/")
    if len(name) > 220 or any(not re.fullmatch(r"[a-zA-Z0-9_-][a-zA-Z0-9._ -]*", p)
                              or p.endswith((" ", ".")) or re.fullmatch(r"CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9]",
                                                                  p.split(".", 1)[0].rstrip().upper())
                              for p in pieces):
        raise ValueError("不安全的上游文件路径 " + name)
    first, ext = pieces[0], Path(name).suffix
    valid = (
        (part == "default" and name in {"changelog.txt", "help.txt", "LICENSE.md"}) or
        (part == "program" and (name in {"GameVersions.lua", "Launch.lua", "LaunchServer.lua",
                                         "UpdateApply.lua", "UpdateCheck.lua"}
                                or first in {"Classes", "Modules", "Data"} and ext in {".lua", ".zst"}
                                or first == "Assets" and ext in {".png", ".zst"})) or
        (part == "tree" and first == "TreeData" and ext in {".lua", ".json", ".png", ".jpg", ".zst"}) or
        (part == "runtime" and (len(pieces) == 1 and ext in {".exe", ".dll"}
                                or first == "lua" and ext == ".lua"
                                or first == "SimpleGraphic" and ext in {".tga", ".tgf"})))
    if not valid:
        raise ValueError("未允许的上游文件类型 " + name)
    return name


def _parse(raw):
    if len(raw) > MAX_META or b"<!" in raw:
        raise ValueError("无效的上游清单")
    root = ET.fromstring(raw.decode("utf-8"))
    if (root.tag != "PoBVersion" or len(root.findall("Version")) != 1 or
            any(x.tag not in {"Version", "Source", "File"} or len(x) for x in root)):
        raise ValueError("上游清单结构变化")
    version = root.find("Version").attrib
    _version(version["number"])
    if version.get("branch", "master") != "master" or version.get("platform", "win32") != "win32":
        raise ValueError("仅支持 master 上的 Windows 版本")
    sources = root.findall("Source")
    if (len(sources) != len(SOURCE) or {x.get("part"): x.get("url") for x in sources} != SOURCE
            or any(x.get("platform", "win32") != "win32" for x in sources)):
        raise ValueError("上游来源变化")
    files, seen = {}, set()
    for entry in root.findall("File"):
        part, digest = entry.get("part"), _commit(entry.get("sha1"))
        name = _name(entry.attrib["name"], part)
        if name.casefold() in seen or any(entry.get(k, "win32") != "win32" for k in ("platform", "runtime")):
            raise ValueError("重复路径或非 Windows 文件 " + name)
        seen.add(name.casefold())
        files[name] = (part, digest)
    return root, files


def latest():
    """先固定 master 的提交，再读取该提交的版本，避免两次请求间跨版本。"""
    commit = _head()
    raw = _get(RAW + commit + "/manifest.xml")
    digest = hashlib.sha256(raw).hexdigest()
    if commit == PIN_COMMIT and digest != PIN_MANIFEST:
        raise ValueError("固定提交的上游清单摘要不符")
    manifest, _ = _parse(raw)
    version = manifest.find("Version").attrib["number"]
    if _version(version) < _version(PIN_VERSION):
        raise ValueError("上游版本低于本地基线")
    # 自动更新时优先用本次联网查到的摘要核验缓存，避免同时误信缓存和旁边的摘要文件。
    _observed[commit] = digest
    return (version, PIN_COMMIT if version == PIN_VERSION else commit)


def _write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        tmp.write(data)
    try:
        os.replace(tmp.name, path)
    finally:
        Path(tmp.name).unlink(missing_ok=True)


def _manifest(version, commit, folder):
    cached = folder / "manifest.xml"
    checksum = folder / "manifest.sha256"
    digest = PIN_MANIFEST if version == PIN_VERSION else _observed.get(commit)
    if cached.is_file():
        if cached.is_symlink() or cached.stat().st_size > MAX_META:
            raise ValueError("清单缓存异常")
        raw = cached.read_bytes()
        if not digest:
            if checksum.is_symlink() or checksum.stat().st_size != 64:
                raise ValueError("清单摘要缓存异常")
            digest = checksum.read_text("ascii")
    else:
        # 新版首次进入缓存必须来自官方 master；后续按已记录的摘要离线复用。
        if not digest and commit != _head():
            raise ValueError("指定的新提交不是当前官方 master")
        raw = _get(RAW + commit + "/manifest.xml")
        digest = digest or hashlib.sha256(raw).hexdigest()
    if hashlib.sha256(raw).hexdigest() != digest:
        raise ValueError("上游清单摘要不符")
    root, files = _parse(raw)
    if root.find("Version").get("number") != version:
        raise ValueError("请求版本与提交清单不符")
    if not cached.exists():
        if version != PIN_VERSION:
            _write(checksum, digest.encode("ascii"))
        _write(cached, raw)
    return root, files


def _valid(name, data, expected):
    if hashlib.sha1(data).hexdigest() == expected:
        return True
    # 沿用官方 UpdateCheck.lua 对 Windows CRLF 的兼容规则，仅核对时转换，落盘保留原字节。
    return (Path(name).suffix in {".lua", ".txt", ".md", ".json"} and
            hashlib.sha1(data.replace(b"\n", b"\r\n")).hexdigest() == expected)


def _fetch(folder, commit, name, info, shared_core=None):
    part, digest = info
    blob = folder / digest
    # Mac 构建已取回官方源码。Windows 仍用自己的清单校验，缺少的文件才单独下载。
    source = blob
    if not blob.exists() and shared_core is not None and Path(name).suffix in {".lua", ".json", ".txt", ".md"}:
        source = shared_core / name
        if shared_core not in source.resolve().parents:
            raise ValueError("共用源码路径异常 " + name)
    if source.exists():
        if not source.is_file() or source.stat().st_size > MAX_FILE or source.is_symlink():
            raise ValueError("源文件异常 " + name)
        data = source.read_bytes()
    else:
        url = RAW + commit + "/" + PARTS[part] + name.replace(" ", "%20")
        data = _get(url, MAX_FILE)
    if not _valid(name, data, digest):
        raise ValueError("上游文件校验失败 " + name)
    if not blob.exists():
        _write(blob, data)
    return data


def _plan(before, after):
    # 新运行库必须单独适配。删除项也只能来自受信任的旧清单。
    def runtime(files):
        return {k: v for k, v in files.items() if v[0] == "runtime"}
    if runtime(before) != runtime(after):
        raise ValueError("Windows 运行库发生变化，请重新核对便携包")
    if not {"Launch.lua", "Modules/Main.lua", "GameVersions.lua", "LICENSE.md"} <= after.keys():
        raise ValueError("目标版本缺少关键文件")
    removed = before.keys() - after.keys()
    changed = [name for name in after if before.get(name) != after[name]]
    if {x.casefold() for x in removed} & {x.casefold() for x in changed}:
        raise ValueError("上游文件名大小写冲突")
    return changed, sorted(removed)


def materialize(root: Path, version: str, commit: str, cache: Path, shared_core=None):
    """仅接受刚从已校验 0.28.0 便携 ZIP 解压出的工作副本。"""
    _commit(commit)
    if _version(version) < _version(PIN_VERSION) or (version == PIN_VERSION and commit != PIN_COMMIT):
        raise ValueError("版本与固定提交不匹配")
    if getattr(root.lstat(), "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT or root.is_symlink():
        raise ValueError("工作目录不能是链接")
    root = root.resolve(strict=True)
    folder = (cache / commit).resolve()
    if (root == Path(__file__).resolve().parents[1] / "base" or root == folder or root in folder.parents
            or folder.parent != cache.resolve() or folder in root.parents):
        raise ValueError("更新目录必须是独立的英文工作副本")
    original = (root / "manifest.xml").read_bytes()
    if hashlib.sha256(original).hexdigest() != BASE_MANIFEST:
        raise ValueError("需要干净的 Windows 0.28.0 便携包副本")
    _, before = _parse(original)
    allowed = before.keys() | EXTRA.keys() | {"manifest.xml"}
    for path in root.rglob("*"):
        info = path.lstat()
        if (getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT or
                path.is_symlink() or (path.is_file() and path.relative_to(root).as_posix() not in allowed) or
                path.name.casefold() in {"profile", "builds"}):
            raise ValueError("目标不是干净的解压目录 " + str(path))
    for name, digest in EXTRA.items():
        if hashlib.sha256((root / name).read_bytes()).hexdigest() != digest:
            raise ValueError("便携包附带文件遭到修改 " + name)
    for name, (_, digest) in before.items():
        if not _valid(name, (root / name).read_bytes(), digest):
            raise ValueError("英文基线遭到修改 " + name)

    meta, after = _manifest(version, commit, folder)
    changed, removed = _plan(before, after)
    if shared_core is not None:
        shared_core = shared_core.resolve()
    # 先完成整组校验，任何网络错误或坏缓存都不能改动工作副本。
    def collect(name):
        _fetch(folder, commit, name, after[name], shared_core)
    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(collect, changed))
    for name in changed:
        # 逐个读取并复核，避免在内存中堆积整套增量。
        _write(root / name, _fetch(folder, commit, name, after[name]))
    for name in removed:
        (root / name).unlink()
    meta.find("Version").attrib.update(platform="win32", branch="master")
    _write(root / "manifest.xml", ET.tostring(meta, encoding="utf-8", xml_declaration=True))
    print(f"Windows {version} {commit}，上游清单 {len(after)} 项，更新 {len(changed)} 项，移除 {len(removed)} 项")
