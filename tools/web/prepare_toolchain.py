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

LOCK_PATH = Path(__file__).resolve().parents[2] / 'third_party/web-toolchain.lock.json'
LOCK = json.loads(LOCK_PATH.read_text(encoding='utf-8'))
if LOCK.get('schema') != 'cybersand-web-toolchain-lock-v1':
    raise ValueError('Unsupported Web toolchain lock')
EMSDK_REV = LOCK['emscripten']['sdk_revision']
EMSDK_SHA256 = LOCK['emscripten']['archive_sha256']
CPP_REV = LOCK['godot_cpp']['revision']
GODOT_VERSION = LOCK['godot']['version']
GODOT_SHA256 = LOCK['godot']['editor']['sha256']
BASE = LOCK['godot']['release_url']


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


def verify_templates(directory: Path, expected: dict[str, str] | None = None) -> dict[str, str]:
    """A restored cache is admitted by committed content pins, never its name."""
    expected = expected or LOCK['godot']['templates']['files']
    for name, checksum in expected.items():
        path = directory / name
        if not path.is_file() or digest(path) != checksum:
            raise ValueError(f'Pinned Web template missing or changed: {name}')
    return dict(expected)


def prepare_templates(root: Path) -> tuple[Path, dict[str, str], str]:
    template_lock = LOCK['godot']['templates']
    templates = root / 'web-templates'
    try:
        return templates, verify_templates(templates), 'pinned-extracted-template-cache'
    except ValueError:
        pass
    templates_archive = root / template_lock['filename']
    download(BASE + templates_archive.name, templates_archive, template_lock['sha512'], 'sha512')
    templates.mkdir(exist_ok=True)
    with zipfile.ZipFile(templates_archive) as archive:
        for name, checksum in template_lock['files'].items():
            data = archive.read('templates/' + name)
            if hashlib.sha256(data).hexdigest() != checksum:
                raise ValueError(f'Pinned template differs inside official archive: {name}')
            (templates / name).write_bytes(data)
    # Only the four independently pinned Web templates belong in the cache.
    # The 1.28 GB cross-platform archive can always be restored by its hash.
    templates_archive.unlink()
    return templates, verify_templates(templates), 'pinned-archive-and-extracted-templates'


def prepare(root: Path) -> dict:
    root = root.resolve()
    root.mkdir(parents=True,exist_ok=True)
    sdk_archive = root / 'emsdk-4.0.20.tar.gz'
    download(LOCK['emscripten']['archive_url'],sdk_archive,EMSDK_SHA256)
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
        run(['git','-C',str(cpp),'remote','add','origin',LOCK['godot_cpp']['repository']])
        run(['git','-C',str(cpp),'fetch','--depth=1','origin',CPP_REV])
        run(['git','-C',str(cpp),'checkout','--detach','FETCH_HEAD'])
    if run(['git','-C',str(cpp),'rev-parse','HEAD']) != CPP_REV:
        raise ValueError('Cached godot-cpp revision differs from pin')
    if run(['git','-C',str(cpp),'status','--porcelain','--untracked-files=no']):
        raise ValueError('Cached godot-cpp source was modified')

    editor_lock = LOCK['godot']['editor']
    editor_archive = root/editor_lock['filename']
    download(BASE+editor_archive.name,editor_archive,GODOT_SHA256)
    editor = root/editor_lock['binary_filename']
    with zipfile.ZipFile(editor_archive) as archive:
        expected_editor = hashlib.sha256(archive.read(editor.name)).hexdigest()
        if expected_editor != editor_lock['binary_sha256']:
            raise ValueError('Pinned editor differs inside official archive')
        if not editor.is_file() or digest(editor) != expected_editor:
            editor.write_bytes(archive.read(editor.name))
    editor.chmod(0o755)
    if run([str(editor),'--version']) != GODOT_VERSION: raise ValueError('Unexpected editor version')

    templates, extracted, template_verification = prepare_templates(root)
    receipt = {'schema':'cybersand-web-toolchain-v1','godot':GODOT_VERSION,'godot_archive_sha256':GODOT_SHA256,
               'godot_cpp':CPP_REV,'emscripten':'4.0.20','emsdk_revision':EMSDK_REV,
               'emsdk_archive_sha256':EMSDK_SHA256,'templates_archive_sha512':LOCK['godot']['templates']['sha512'],
               'templates':extracted,'template_verification':template_verification,
               'toolchain_lock_sha256':digest(LOCK_PATH),'compiler_banner':emcc_version.splitlines()[0]}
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
