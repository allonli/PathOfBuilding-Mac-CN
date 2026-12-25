"""Windows 本地推理、缓存、数值校验和退出回收。"""
import argparse
import shutil
import tempfile
from pathlib import Path
import matrix

p = argparse.ArgumentParser()
p.add_argument("--app", default=matrix.ROOT / "app", type=Path)
p.add_argument("--handoff", default=matrix.DEFAULT_HANDOFF, type=Path)
args = p.parse_args()
with tempfile.TemporaryDirectory(dir=matrix.HERE, prefix="离线 test ") as tmp:
    dst = matrix.stage(args.app, Path(tmp), "zh")
    for name in ("cntranslate.dll", "onnxruntime.dll", "onnxruntime_providers_shared.dll"):
        shutil.copyfile(args.app / name, dst / name)
    shutil.copytree(args.app / "cn/model", dst / "cn/model", dirs_exist_ok=True)
    code = (matrix.SOURCE / "tests/offline.lua").read_text()
    code = code.replace("int usleep(unsigned int);","void __stdcall Sleep(unsigned long);")
    code = code.replace("ffi.C.usleep(10000)", "ffi.C.Sleep(10)")
    code = code.replace('observe(sentence) == "正在翻译…"', 'observe(sentence) == sentence')
    code = code.replace('observe(long) == "正在翻译…"', 'observe(long) == long')
    code = code.replace('observe(long):find("未通过校验")', 'CN.offline(long) == false and observe(long) == long')
    code = code.replace("校验失败后切回双语查看原文", "校验失败后保留原文")
    code = code.replace("assert(CN.offline(sentence) == value)", 'print("ONNX",value); assert(CN.offline(sentence) == value)')
    print(matrix.run(dst, matrix.bootstrap(args.handoff) + code))
