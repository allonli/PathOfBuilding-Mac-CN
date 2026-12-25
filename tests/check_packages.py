"""使用 Mac 包内的 LuaJIT 验证两个平台共用的更新逻辑。"""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile

from compare_dps import ARCHIVE, EN_APP, ROOT

with tempfile.TemporaryDirectory() as folder:
    work = Path(folder)
    with zipfile.ZipFile(ARCHIVE) as z:
        for name in ("cn/release.json", "cn/packages.lua", "src/lua/dkjson.lua"):
            out = work / name
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_bytes(z.read("PoB2 Bilingual.app/Contents/Resources/" + name))
    script = 'package.path="src/lua/?.lua"\n' + (ROOT / "tests/packages.lua").read_text()
    subprocess.run([sys.executable, "-B", ROOT / "tests/compare_dps.py", "--lua"], input=script, text=True,
                   cwd=work, env=dict(os.environ, POB_LIBRARY_PATH=str(EN_APP / "MacOS")), check=True)
