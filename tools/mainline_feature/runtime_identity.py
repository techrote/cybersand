#!/usr/bin/env python3
"""Exact-source candidate receipt; no production runtime promotion or application PASS."""
import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import subprocess
import sys
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/ci'))
import native_candidate_identity as native
NAMES = {'linux': 'libcybersand_native.linux.x86_64.so', 'windows': 'cybersand_native.windows.x86_64.dll'}
SCHEMA = 'cybersand-mainline-native-candidate-v1'
CPP = '101ae38034304346a46ea9ea84ae156d3e860496'
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def cmd(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT, timeout=60).strip()
def validate_build_fields(record, target):
    compiler, cpp = record.get('compiler', {}), record.get('godot_cpp', {})
    pinned_version = '13.3.0' if target == 'linux' else '23.1.0'
    if (not isinstance(compiler, dict) or not isinstance(cpp, dict)
            or not isinstance(compiler.get('path'), str) or not compiler['path']
            or pinned_version not in str(compiler.get('version', ''))
            or not re.fullmatch(r'[0-9a-f]{64}', str(compiler.get('sha256', '')))
            or cpp.get('commit') != CPP
            or cpp.get('static_library') != 'libgodot-cpp.' + target + '.template_debug.x86_64.a'
            or not re.fullmatch(r'[0-9a-f]{64}', str(cpp.get('static_library_sha256', '')))):
        raise ValueError('Incomplete or unpinned compiler/godot-cpp custody')

def run(args):
    commit, tree, inputs = native.source(ROOT)
    binary = args.directory / NAMES[args.target]
    prefix = b'\x7fELF' if args.target == 'linux' else b'MZ'
    with binary.open('rb') as stream:
        if stream.read(len(prefix)) != prefix:
            raise ValueError('Incorrect native executable format')
    expected = dict(schema=SCHEMA, source_commit=commit, source_tree=tree, source_inputs=inputs,
                    target=args.target, artifact='godot/addons/cybersand_native/bin/' + binary.name,
                    sha256=sha(binary), size=binary.stat().st_size, production_promotion=False,
                    toolchain_lock_sha256=sha(ROOT / 'third_party/native-toolchain.lock.json'))
    receipt = args.directory / 'runtime-identity.json'
    if args.command == 'create':
        if not args.compiler or not args.godot_cpp:
            raise ValueError('create requires --compiler and --godot-cpp')
        if os.environ.get('CYBERSAND_ALLOW_TOOLCHAIN_DRIFT', '0') != '0':
            raise ValueError('Pinned candidate receipt refuses toolchain drift')
        version = cmd(str(args.compiler), '--version')
        if ('13.3.0' if args.target == 'linux' else '23.1.0') not in version:
            raise ValueError('Compiler does not match the production pin')
        if cmd('git', '-C', str(args.godot_cpp), 'rev-parse', 'HEAD') != CPP or cmd('git', '-C', str(args.godot_cpp), 'status', '--porcelain', '--untracked-files=no'):
            raise ValueError('godot-cpp source differs from the pin')
        static = args.godot_cpp / 'bin' / ('libgodot-cpp.' + args.target + '.template_debug.x86_64.a')
        result = dict(expected, compiler=dict(path=str(args.compiler), version=version, sha256=sha(args.compiler)),
                      godot_cpp=dict(commit=CPP, static_library=static.name, static_library_sha256=sha(static)),
                      workflow={k: os.environ.get(k) for k in ('GITHUB_REPOSITORY', 'GITHUB_SHA', 'GITHUB_RUN_ID', 'GITHUB_RUN_ATTEMPT')})
        receipt.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n', encoding='utf-8')
        if args.target == 'windows':
            native.create(ROOT, args.directory)
    else:
        result = json.loads(receipt.read_text(encoding='utf-8'))
        if any(result.get(k) != v for k,v in expected.items()) or result.get('godot_cpp', {}).get('commit') != CPP:
            raise ValueError('Native candidate identity mismatch')
        validate_build_fields(result, args.target)
        if args.target == 'windows':
            native.verify(ROOT, args.directory)
    print(json.dumps({k: result[k] for k in ('schema', 'source_commit', 'source_tree', 'target', 'sha256', 'size')}, indent=2))
if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('command', choices=('create','verify'))
    p.add_argument('--target', choices=tuple(NAMES), required=True)
    p.add_argument('--directory', type=Path, required=True)
    p.add_argument('--compiler', type=Path)
    p.add_argument('--godot-cpp', type=Path)
    run(p.parse_args())
