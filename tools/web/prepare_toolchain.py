#!/usr/bin/env python3
"""Prepare immutable Web compiler/editor/template inputs in a reusable CI cache.

The cache is an optimization: every invocation rechecks pinned source revisions,
compiler versions and download hashes. No expired Actions artifact is required.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile
import zipfile

EMSDK_REV = 'e4fe26ef59168ff44f4c23c466e497bf60b3411e'
EMSDK_SHA256 = '2a8a70eb1c0a47883272a001feb4c7209db6e9bcc36774dd9770050e7ac64fa0'
CPP_REV = '101ae38034304346a46ea9ea84ae156d3e860496'
GODOT_VERSION = '4.7.stable.official.5b4e0cb0f'
GODOT_SHA256 = '0b1a6c54c2c619c12e169fe9241edda4b81080b519451cec2984bf0d2c6cb73c'
BASE = 'https://github.com/godotengine/godot-builds/releases/download/4.7-stable/'


def run(command: list[str], **kwargs) -> str:
    print('+', ' '.join(map(str, command)), flush=True)
    return subprocess.check_output(command, text=True, timeout=1800, **kwargs).strip()


def digest(path: Path, kind='sha256') -> str:
    result = hashlib.new(kind)
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''): result.update(block)
    return result.hexdigest()


def download(url: str, path: Path, expected: str | None = None, kind='sha256') -> None:
    if path.is_file() and (expected is None or digest(path,kind) == expected): return
    partial = path.with_suffix(path.suffix + '.partial')
    run(['curl','--fail','--location','--retry','3','--connect-timeout','30',
         '--max-time','1200',url,'--output',str(partial)])
    if expected and digest(partial,kind) != expected:
        raise ValueError(f'Immutable download hash mismatch: {path.name}')
    partial.replace(path)


def prepare(root: Path) -> dict:
    root = root.resolve()
    root.mkdir(parents=True,exist_ok=True)
    sdk_archive = root / 'emsdk-4.0.20.tar.gz'
    download('https://github.com/emscripten-core/emsdk/archive/refs/tags/4.0.20.tar.gz',sdk_archive,EMSDK_SHA256)
    sdk = root / 'emsdk'
    if not (sdk / 'emsdk.py').is_file():
        with tarfile.open(sdk_archive) as archive:
            for entry in archive.getmembers():
                parts = Path(entry.name).parts
                if not parts or parts[0] != 'emsdk-4.0.20' or '..' in parts or entry.issym() or entry.islnk():
                    raise ValueError('Unexpected SDK archive member')
            archive.extractall(root,filter='data')
        (root / 'emsdk-4.0.20').rename(sdk)
    run([str(sdk/'emsdk'),'install','4.0.20'],cwd=sdk)
    run([str(sdk/'emsdk'),'activate','4.0.20'],cwd=sdk)
    emcc_version = run([str(sdk/'upstream/emscripten/emcc'),'--version'])
    if '4.0.20' not in emcc_version.splitlines()[0]: raise ValueError('Unexpected compiler')

    cpp = root / 'godot-cpp'
    if not (cpp/'.git').exists():
        run(['git','init',str(cpp)])
        run(['git','-C',str(cpp),'remote','add','origin','https://github.com/godotengine/godot-cpp.git'])
        run(['git','-C',str(cpp),'fetch','--depth=1','origin',CPP_REV])
        run(['git','-C',str(cpp),'checkout','--detach','FETCH_HEAD'])
    if run(['git','-C',str(cpp),'rev-parse','HEAD']) != CPP_REV:
        raise ValueError('Cached godot-cpp revision differs from pin')
    if run(['git','-C',str(cpp),'status','--porcelain','--untracked-files=no']):
        raise ValueError('Cached godot-cpp source was modified')

    editor_archive = root/'Godot_v4.7-stable_linux.x86_64.zip'
    download(BASE+editor_archive.name,editor_archive,GODOT_SHA256)
    editor = root/'Godot_v4.7-stable_linux.x86_64'
    with zipfile.ZipFile(editor_archive) as archive:
        expected_editor = hashlib.sha256(archive.read(editor.name)).hexdigest()
        if not editor.is_file() or digest(editor) != expected_editor:
            editor.write_bytes(archive.read(editor.name))
    editor.chmod(0o755)
    if run([str(editor),'--version']) != GODOT_VERSION: raise ValueError('Unexpected editor version')

    sums = root/'Godot-4.7-SHA512-SUMS.txt'
    download(BASE+'SHA512-SUMS.txt',sums)
    template_name = 'Godot_v4.7-stable_export_templates.tpz'
    candidates = [line.split()[0] for line in sums.read_text().splitlines()
                  if line.split()[-1].lstrip('*') == template_name]
    if len(candidates) != 1 or len(candidates[0]) != 128: raise ValueError('Ambiguous official template checksum')
    templates_archive = root/template_name
    download(BASE+template_name,templates_archive,candidates[0],'sha512')
    templates = root/'web-templates'
    templates.mkdir(exist_ok=True)
    extracted = {}
    with zipfile.ZipFile(templates_archive) as archive:
        for name in archive.namelist():
            target = Path(name).name
            if target.startswith('web_dlink_') and target.endswith('.zip'):
                data = archive.read(name)
                expected = hashlib.sha256(data).hexdigest()
                path = templates/target
                if not path.is_file() or digest(path) != expected: path.write_bytes(data)
                extracted[target] = expected
    if set(extracted) != {'web_dlink_debug.zip','web_dlink_release.zip',
                          'web_dlink_nothreads_debug.zip','web_dlink_nothreads_release.zip'}:
        raise ValueError('Official release lacks both GDExtension-capable Web profiles')
    receipt = {'schema':'cybersand-web-toolchain-v1','godot':GODOT_VERSION,'godot_archive_sha256':GODOT_SHA256,
               'godot_cpp':CPP_REV,'emscripten':'4.0.20','emsdk_revision':EMSDK_REV,
               'emsdk_archive_sha256':EMSDK_SHA256,'templates_archive_sha512':candidates[0],
               'templates':extracted,'compiler_banner':emcc_version.splitlines()[0]}
    (root/'toolchain-receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    if os.environ.get('GITHUB_ENV'):
        with open(os.environ['GITHUB_ENV'],'a',encoding='utf-8') as stream:
            for name,value in {'GODOT_BIN':editor,'GODOT_CPP_ROOT':cpp,'WEB_TEMPLATE_ROOT':templates,
                               'CYBERSAND_EMSDK_ROOT':sdk}.items(): stream.write(f'{name}={value}\n')
    return receipt


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',type=Path,required=True)
    args = parser.parse_args()
    print(json.dumps(prepare(args.root),indent=2))
