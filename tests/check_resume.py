"""在本机回放支持和拒绝断点续传的代理。仅临时副本改用回环地址。"""
from hashlib import sha256
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
from threading import Thread

ROOT = Path(__file__).resolve().parents[1]
DATA = b"PoB2 Bilingual\n" * 2048
DIGEST = sha256(DATA).hexdigest()


class RangeServer(BaseHTTPRequestHandler):
    def do_GET(self):
        value = self.headers.get("Range")
        self.server.requests.append(value)
        if self.server.mode == "missing":
            self.send_error(404)
            return
        start = 1234 if value and self.server.mode == "range" else 0
        self.send_response(206 if start else 200)
        if start:
            self.send_header("Content-Range", f"bytes {start}-{len(DATA)-1}/{len(DATA)}")
        self.send_header("Content-Length", str(len(DATA) - start))
        self.end_headers()
        try:
            self.wfile.write(DATA[start:])
        except ConnectionError:
            pass

    def log_message(self, *args):
        pass


def helper(home, url):
    def local_copy(name):
        text = (ROOT / name).read_text("utf-8-sig")
        assert text.count("https://github.com/") == 1
        return text.replace("https://github.com/", url).replace("=https", "=http")

    if sys.platform == "win32":
        script = home / "Update-Package.ps1"
        script.write_text(local_copy("windows/win/Update-Package.ps1"), encoding="utf-8-sig")
        cn = home / "cn"
        cmd = ["powershell.exe", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "RemoteSigned",
               "-File", script, "-Action", "prepare",
               "-Version", "99.0.1", "-Sha256", DIGEST, "-Size", str(len(DATA)), "-OwnerPid", "0"]
        archive = cn / f"package-{DIGEST}.zip"
    elif sys.platform == "darwin":
        app = home / "PoB2 Bilingual.app/Contents"
        exe = app / "MacOS/pob2-update"
        exe.parent.mkdir(parents=True)
        (app / "Info.plist").write_bytes(plistlib.dumps(dict(
            CFBundleShortVersionString="1.1.0", CFBundleVersion="15", PoBCoreVersion="0.28.1",
            CFBundleIdentifier="me.allon.PoB2Bilingual", CFBundleExecutable="PoB2 Bilingual")))
        cn = app / "Resources/cn"
        script = home / "resume.swift"
        script.write_text(local_copy("macos/cn/Updater.swift"), encoding="utf-8")
        subprocess.run(["swiftc", "-parse-as-library", script, "-o", exe], check=True)
        cmd = [exe, "prepare", "99.0.1", DIGEST, str(len(DATA))]
        archive = home / "Updates" / f"PoB2-{DIGEST}.zip"
    else:
        raise RuntimeError("请在 macOS 或 Windows 上进行下载测试")
    cn.mkdir(parents=True)
    (cn / "release.json").write_text(json.dumps(dict(version="1.1.0", repository="allonli/test")))
    return cmd, archive


def check(home, server):
    home.mkdir()
    cmd, archive = helper(home, f"http://127.0.0.1:{server.server_port}/")
    env = dict(os.environ, POB_MAC_USER_DIR=str(home), NO_PROXY="127.0.0.1")
    if sys.platform == "win32":
        env.pop("PSMODULEPATH", None)
    else:
        env["no_proxy"] = env["NO_PROXY"]
    for mode, size, requests in [
        ("fresh", 0, [None]), ("range", 1234, ["bytes=1234-"]),
        ("ignore", 1234, ["bytes=1234-", None]), ("cached", len(DATA), []),
        ("missing", 1234, ["bytes=1234-"]),
    ]:
        server.mode, server.requests = mode, []
        if size:
            archive.write_bytes(DATA[:size])
        result = subprocess.run(cmd, cwd=home, env=env, capture_output=True, timeout=40)
        assert (result.returncode != 0) == (mode == "missing"), (mode, result.stderr[:400])
        assert server.requests == requests, (mode, server.requests)
        assert archive.read_bytes() == (DATA[:size] if mode == "missing" else DATA), mode
        print(mode, "PASS", flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp, ThreadingHTTPServer(("127.0.0.1", 0), RangeServer) as server:
        worker = Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            check(Path(tmp).resolve() / "测试 续传", server)
        finally:
            server.shutdown()
            worker.join()
