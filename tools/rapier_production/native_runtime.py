#!/usr/bin/env python3
"""Source-exact native candidate identity, separate from retained runtime custody."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re
import sys
import run_candidate_adversarial as admission
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/ci'))
import native_candidate_identity
NAMES = {'linux': 'libcybersand_native.linux.x86_64.so', 'windows': 'cybersand_native.windows.x86_64.dll'}
INPUTS = ['third_party/native-toolchain.lock.json', 'tools/build_pinned_godot_cpp.sh',
          'tools/build_native_extension.sh', 'tools/build_native_extension_windows.sh',
          'tools/requirements-build.txt', 'tools/toolchains/g++', 'tools/ci/parallel_native_compile.py']


def inputs(root, source):
    return {p: admission.sha(admission.blob(root, source, p)) for p in INPUTS}


def verify_executable(library, target):
    """Check platform and x86_64 machine bytes independently of manifest labels."""
    admission.require(target in NAMES and library.is_file() and library.stat().st_size > 1024,
                      'Native artifact is missing or incomplete')
    with library.open('rb') as stream:
        header = stream.read(64)
        if target == 'linux':
            valid = (header[:4] == b'\x7fELF' and header[4:6] == b'\x02\x01'
                     and int.from_bytes(header[18:20], 'little') == 62)
        else:
            offset = int.from_bytes(header[60:64], 'little')
            valid = header[:2] == b'MZ' and 64 <= offset <= library.stat().st_size - 6
            if valid:
                stream.seek(offset)
                valid = stream.read(6) == b'PE\x00\x00\x64\x86'
    admission.require(valid, 'Native executable format or architecture mismatch')


def verify_toolchain(toolchain, target=None):
    admission.require(isinstance(toolchain, dict) and isinstance(toolchain.get('compiler'), str)
                      and bool(toolchain['compiler'].strip())
                      and toolchain.get('godot_cpp_commit') == '101ae38034304346a46ea9ea84ae156d3e860496',
                      'Native compiler/dependency identity absent')
    platform = toolchain.get('platform')
    admission.require(platform in NAMES and (target is None or platform == target)
                      and toolchain.get('scons') == '4.10.1'
                      and toolchain.get('toolchain_drift') is False
                      and isinstance(toolchain.get('godot_cpp_library_sha256'), str)
                      and re.fullmatch('[0-9a-f]{64}', toolchain['godot_cpp_library_sha256']) is not None,
                      'Native production toolchain scope is missing or drifted')
    first_line = toolchain['compiler'].splitlines()[0]
    if platform == 'linux':
        admission.require(re.search(r'^g\+\+(?:-13)?\s.*\b13\.3\.0\b', first_line) is not None
                          and toolchain.get('windows_toolchain_archive_sha256') is None,
                          'Linux native candidate requires the pinned GCC13.3 toolchain')
    else:
        admission.require(first_line.startswith('clang version 23.1.0 ')
                          and 'Target: x86_64-w64-windows-gnu' in toolchain['compiler']
                          and toolchain.get('windows_toolchain_archive_sha256') ==
                          'cee8d2ce3da5145ce4dc882e70d0b0719a783d53a99752c60948fc0659975a65',
                          'Windows native candidate requires the pinned LLVM-MinGW23.1 archive')


def create(root, library, target, toolchain):
    source, tree, sources = native_candidate_identity.source(root)
    admission.require(library.name == NAMES[target], 'Native filename/platform mismatch')
    verify_executable(library, target)
    verify_toolchain(toolchain, target)
    build_inputs = inputs(root, source)
    for relative, expected in build_inputs.items():
        admission.require(admission.digest(root / relative) == expected,
                          'Uncommitted native build input: ' + relative)
    return {'schema': 'cybersand.rapier-production.native-candidate.v1', 'platform': target,
            'source_commit': source, 'source_tree': tree, 'source_inputs': sources,
            'build_inputs': build_inputs, 'artifact': library.name,
            'sha256': admission.digest(library), 'size': library.stat().st_size, 'toolchain': toolchain,
            'accepted_runtime_publication': False}


def verify(root, manifest_path, target):
    m = admission.strict_json(manifest_path)
    admission.require(m.get('schema') == 'cybersand.rapier-production.native-candidate.v1' and m.get('platform') == target, 'Native manifest platform/schema mismatch')
    source, tree, current = native_candidate_identity.source(root)
    build = m.get('source_commit', '')
    admission.require(bool(admission.SHA1.fullmatch(build)), 'Native build source must be exact')
    admission.require(admission.git(root, 'rev-parse', build+'^{tree}') == m.get('source_tree'), 'Native build tree mismatch')
    admission.require(m.get('source_inputs') == current, 'Native source input mismatch')
    for relative, expected in current.items():
        admission.require(admission.sha(admission.blob(root, build, relative).replace(b'\r\n', b'\n')) == expected, 'Native build source does not match declared inputs: '+relative)
    admission.require(m.get('build_inputs') == inputs(root, build) == inputs(root, source), 'Native build tooling differs')
    for relative, expected in m['build_inputs'].items():
        admission.require(admission.digest(root / relative) == expected, 'Uncommitted native build input: '+relative)
    admission.require(m.get('artifact') == NAMES[target], 'Unexpected native artifact name')
    library = manifest_path.parent / m['artifact']
    admission.require(admission.digest(library) == m.get('sha256') and library.stat().st_size == m.get('size') and library.stat().st_size > 1024, 'Native library hash/size mismatch')
    verify_executable(library, target)
    toolchain = m.get('toolchain', {})
    verify_toolchain(toolchain, target)
    return {'manifest': m, 'manifest_sha256': admission.digest(manifest_path), 'library': str(library),
            'candidate_source': source, 'candidate_tree': tree, 'source_inputs_match': True,
            'runtime_path': 'addons/cybersand_native/bin/'+library.name,
            'runtime_sha256': m['sha256'], 'runtime_size': m['size'], 'accepted_runtime_publication': False}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--create', action='store_true')
    p.add_argument('--manifest', type=Path, required=True)
    p.add_argument('--library', type=Path)
    p.add_argument('--platform', choices=NAMES, required=True)
    p.add_argument('--toolchain', type=Path)
    a = p.parse_args()
    if a.create:
        admission.require(a.library is not None and a.toolchain is not None and not a.manifest.exists(), 'Create requires new manifest, library and toolchain record')
        record = create(ROOT, a.library, a.platform, admission.strict_json(a.toolchain))
        a.manifest.write_text(json.dumps(record, indent=2, sort_keys=True)+'\n')
    else:
        record = verify(ROOT, a.manifest, a.platform)
    print(json.dumps(record))


if __name__ == '__main__': main()
