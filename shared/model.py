"""校验离线翻译依赖。仅首次构建缺文件时下载，不向外发送任何本地文本。"""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

HERE = Path(__file__).parent
ORT = 'libonnxruntime.1.22.1.dylib'
WHEEL = 'https://files.pythonhosted.org/packages/48/70/ca2a4d38a5deccd98caa145581becb20c53684f451e89eb3a39915620066/onnxruntime-1.22.1-cp312-cp312-macosx_13_0_universal2.whl'
FILES = {
    'encoder_model_quantized.onnx': 'd3b7912bf6a9bd27e4c074c2df91d4ff3d5b4bc5f7f6c8d7cc9c805c98fbafee',
    'decoder_model_merged_quantized.onnx': '023be4f841f4c47cd65fffcbaa81c0d99d7f7e0138f7ba0e03fa220a4e688aff',
    'tokenizer.json': 'd0c7da27056e8f42adce9e76d8e792e5daa64e15f5acd2e7aabf0121877dd4c1',
    'onnxruntime_c_api.h': 'd683537d0fdc29e977b5520f7f15d87a0ac212ae6d94fa9be8893a52655621ae',
    'onnxruntime_cxx_api.h': '28b21dfc371fb53d1ba67356adeb124f36643ee5ab6f1ad2e9afbf09eb4bf305',
    'onnxruntime_cxx_inline.h': 'c41b9a11aac46851f68f4bd888bb2444a0e1eb6b37eadb41bf15f5154b48ea31',
    'onnxruntime_float16.h': '6c4db3d1954b266c4febe413351af86cac922e3448538e7e452e51d646e56a4a',
}


def check(path, digest):
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f"翻译依赖校验失败 {path}")


def get(path, url, digest, *, contents_url=None):
    if not path.exists():
        with tempfile.TemporaryDirectory(dir=path.parent) as folder:
            temp = Path(folder) / path.name
            cmd = ['curl', '--fail', '--location', '--silent', '--show-error',
                   '--retry', '3', '--max-time', '240', '-o', temp]
            try:
                subprocess.run([*cmd, url], check=True)
            except subprocess.CalledProcessError as exc:
                # GitHub 原始文件服务繁忙时从同版本的文件接口获取，仍使用原有摘要。
                if not contents_url or exc.returncode not in (6, 7, 18, 22, 28, 56):
                    raise
                subprocess.run([*cmd, '-H', 'Accept: application/vnd.github.raw+json', contents_url], check=True)
            check(temp, digest)
            temp.rename(path)
    check(path, digest)


def prepare_model(cache, dest, exe):
    def run(*args):
        subprocess.run(args, check=True)

    cache.mkdir(parents=True, exist_ok=True)
    dest.mkdir()
    for name, sha in FILES.items():
        if name.endswith('.h'):
            continue
        base = 'https://huggingface.co/Xenova/opus-mt-en-zh/resolve/main/'
        if name.endswith('.onnx'):
            base += 'onnx/'
        get(cache / name, base + name, sha)
        if name.endswith('.onnx'):
            shutil.copyfile(cache / name, dest / name)

    # 只取运行库与许可证，运行时不依赖 Python 或系统级安装。
    files = ('LICENSE', 'ThirdPartyNotices.txt', 'capi/' + ORT)
    if any(not (cache / Path(name).name).exists() for name in files):
        wheel = cache / 'runtime.whl'
        get(wheel, WHEEL, 'a938d11c0dc811badf78e435daa3899d9af38abee950d87f3ab7430eb5b3cf5a')
        with zipfile.ZipFile(wheel) as archive:
            for name in files:
                (cache / Path(name).name).write_bytes(archive.read('onnxruntime/' + name))
    check(cache / ORT, '637c0aed2688fe886ea69adbb260bbad8af9bdd40ea45b879f692d0bd0c1e459')
    for name in files[:2]:
        shutil.copyfile(cache / name, dest / name)
    run('lipo', cache / ORT, '-thin', 'arm64', '-output', exe / ORT)
    compile_macos(cache, exe)
    vocab = json.loads((cache / 'tokenizer.json').read_text())['model']['vocab']
    with (dest / 'vocab.tsv').open('w') as out:
        for token, score in vocab:
            out.write(f'{token}\t{score}\n')
    return ''.join(t for t, _ in vocab)


def compile_macos(cache, exe):
    # 即使复用旧版模型，也必须编译当前提交的翻译逻辑。
    def run(*args):
        subprocess.run(args, check=True)

    cache.mkdir(parents=True, exist_ok=True)
    for name, sha in FILES.items():
        if name.endswith('.h'):
            header = 'include/onnxruntime/core/session/' + name
            get(cache / name, 'https://raw.githubusercontent.com/microsoft/onnxruntime/v1.22.1/' + header, sha,
                contents_url=f'https://api.github.com/repos/microsoft/onnxruntime/contents/{header}?ref=v1.22.1')
    lib = exe / 'cntranslate.dylib'
    run('clang++', '-arch', 'arm64', '-mmacosx-version-min=13.3', '-std=c++17', '-O2',
        '-dynamiclib', '-I', cache, HERE / 'service.cpp', HERE / 'translate.cpp', exe / ORT,
        '-Wl,-rpath,@loader_path', '-install_name', '@rpath/cntranslate.dylib', '-o', lib)
    for binary in (lib, exe / ORT):
        run('codesign', '--force', '--sign', '-', binary)
