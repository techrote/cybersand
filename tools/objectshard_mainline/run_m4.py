#!/usr/bin/env python3
"""Run the original M4 assertion populations with complete combined-source custody.

Only native admission and its explicitly declared manifest overlay are adapted.
The original cases, deadlines, semantic readers, failure and timing records stay
authoritative. An input-equivalent original build is identified as reuse, never
as a new compilation or a predecessor application pass.
"""
from __future__ import annotations

import argparse
import contextlib
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import common

ROOT = common.ROOT
sys.path.insert(0, str(ROOT / 'tools/objectshard'))
import qualify_workbench as inherited

COMPOUND = (
    ('test_object_shard_mainline_actor_publication', 'objectshard-mainline-actor-publication-v1'),
    ('test_object_shard_mainline_live_publication', 'objectshard-mainline-live-publication-v1'),
    ('test_object_shard_mainline_capacity', 'objectshard-mainline-capacity-v1'),
)

# Real worker/World/Rapier execution with deliberately controlled callback
# ordering. Keep these headless regressions separate from autonomous graphics.
CONTROLLED = (
    ('test_object_shard_mainline_controlled_boundary', 'objectshard-controlled-real-mailbox-boundary-v1'),
    ('test_object_shard_mainline_input_identity', 'objectshard-mainline-input-identity-v1'),
)


def parse_changed_paths(raw: bytes) -> set[str]:
    """Parse the original name-only query's unquoted NUL-delimited paths."""
    if not raw:
        return set()
    common.require(raw.endswith(b'\0'), 'Unterminated M4 source diff record')
    changed = set()
    for row in raw[:-1].split(b'\0'):
        common.require(row, 'Empty M4 source diff path')
        name = row.decode('utf-8')
        common.require(name not in changed, 'Duplicate M4 source diff path: ' + name)
        changed.add(name)
    return changed


def changed_worktree_paths(root: Path, scopes) -> set[str]:
    """Run the original source query with an isolated, byte-identical index.

    Git may refresh cached metadata during diff. Only the external temporary
    copy may change; the actual index and every other original payload file
    remain subject to the unchanged evaluator checks. Flags that inhibit the
    refresh changed clean-source decisions in real text/binary controls.
    """
    name = common.git(root, 'rev-parse', '--git-path', 'index').decode('utf-8').rstrip('\r\n')
    common.require(name, 'Missing M4 source index path')
    index = Path(name)
    if not index.is_absolute():
        index = root / index
    common.require(index.is_file() and not index.is_symlink(), 'Missing or linked M4 source index')
    original = index.read_bytes()
    with tempfile.TemporaryDirectory(prefix='objectshard-source-index-') as folder:
        copied = Path(folder) / 'index'
        common.require(not copied.resolve().is_relative_to(root.resolve()),
                       'M4 source index copy must be outside the source tree')
        copied.write_bytes(original)
        environment = dict(os.environ, GIT_INDEX_FILE=str(copied))
        raw = subprocess.check_output(
            ['git', '-C', str(root), 'diff', '--name-only', '-z', 'HEAD', '--', *scopes],
            env=environment, timeout=300)
    common.require(index.is_file() and not index.is_symlink() and index.read_bytes() == original,
                   'Original M4 source index changed during input admission')
    return parse_changed_paths(raw)


@contextlib.contextmanager
def selected_execution_environment():
    """Give every original child the explicit accepted controls, then restore."""
    previous = dict(os.environ)
    selected = common.selected_environment(previous)
    os.environ.clear()
    os.environ.update(selected)
    try:
        yield selected
    finally:
        os.environ.clear()
        os.environ.update(previous)


@contextlib.contextmanager
def bind(runtime: Path):
    platform = common.platform_name()
    source = common.admit_source(ROOT)
    record, checked = common.runtime_record(ROOT, runtime, platform)
    overlay = common.install_runtime(ROOT, runtime, ROOT / 'godot', platform)
    actual = common.observed_runtime(ROOT, runtime, ROOT / 'godot', platform)
    manifest_name = common.MANIFEST[platform]
    original_manifest = common.git(ROOT, 'show', 'HEAD:' + manifest_name)
    admission = {
        'schema': 'objectshard-mainline-m4-native-admission-v1', 'source': source,
        'original_build_source': record['source_commit'],
        'original_build_receipt_sha256': common.digest(runtime / 'PUBPRES-RUNTIME.json'),
        'native_input_binding': checked['application_binding'],
        'runtime': actual, 'explicit_manifest_overlay': {
            'path': manifest_name, 'sha256': common.digest(ROOT / manifest_name),
            'committed_sha256': hashlib.sha256(original_manifest).hexdigest()},
        'assertion_population': 'original tools/objectshard/qualify_workbench.py; unchanged',
        'selectors': dict(common.SELECTORS),
        'physical_acceptance': 'HOLD',
    }

    def confirm():
        common.require(common.observed_runtime(ROOT, runtime, ROOT / 'godot', platform) == actual,
                       'Admitted native build or dependency changed during M4 qualification')

    def linux_receipt(receipt, binary, root=ROOT):
        common.require(platform == 'linux' and root.resolve() == ROOT.resolve()
                       and Path(receipt).resolve() == (runtime / 'PUBPRES-RUNTIME.json').resolve(),
                       'Foreign Linux original-build receipt')
        confirm()
        common.require(common.digest(binary) == record['runtime_sha256'], 'Loaded Linux runtime differs')
        return admission

    def windows_candidate(root, directory):
        common.require(platform == 'windows' and root.resolve() == ROOT.resolve()
                       and directory.resolve() == runtime.resolve(), 'Foreign Windows original-build directory')
        confirm()
        return {**overlay, 'original_build_receipt': admission}

    def committed_inputs():
        scopes = ('godot', 'tools/objectshard', 'tools/objectshard_mainline', 'tools/ci', 'materials/catalogue',
                  'tools/pubpres_mainline', 'tools/pubpres_playability_build', 'tools/pubpres_playability_review',
                  'tools/pubpres_final_recovery', 'tools/pubpres_final', 'tools/pubpres_playability', 'tools/pubpres003')
        paths = common.git(ROOT, 'ls-files', '-z', '--', *scopes).decode().split('\0')
        selected = sorted(p for p in paths if p and '/bin/' not in p and '/.godot/' not in p
                          and Path(p).suffix in ('.gd', '.tscn', '.godot', '.py', '.json', '.gdextension', '.gdshader'))
        changed = changed_worktree_paths(ROOT, scopes)
        unexpected = set(selected).intersection(changed) - {manifest_name}
        common.require(not unexpected, 'Uncommitted M4 execution inputs: ' + ', '.join(sorted(unexpected)))
        confirm()
        return {name: common.digest(ROOT / name) for name in selected}

    saved = (inherited.verify_linux_receipt, inherited.native.verify, inherited.committed_inputs,
             inherited.FOCUSED, inherited.ADDITIONAL_GRAPHICAL_CASES)
    inherited.verify_linux_receipt = linux_receipt
    inherited.native.verify = windows_candidate
    inherited.committed_inputs = committed_inputs
    inherited.FOCUSED = (*inherited.FOCUSED, *COMPOUND, *CONTROLLED)
    inherited.ADDITIONAL_GRAPHICAL_CASES = frozenset(name for name, _ in COMPOUND)
    try:
        with selected_execution_environment():
            yield admission
            confirm()
    finally:
        (inherited.verify_linux_receipt, inherited.native.verify, inherited.committed_inputs,
         inherited.FOCUSED, inherited.ADDITIONAL_GRAPHICAL_CASES) = saved


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--runtime', required=True, type=Path)
    parser.add_argument('--godot', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--regressions', action='store_true')
    parser.add_argument('--profile', action='store_true')
    parser.add_argument('--render', action='store_true')
    parser.add_argument('--presentation', action='store_true')
    args = parser.parse_args()
    if args.render and not args.profile:
        parser.error('--render requires --profile')
    runtime = args.runtime.resolve()
    platform = common.platform_name()
    observed = SimpleNamespace(godot=args.godot, output=args.output,
        expected_source_sha=common.source_identity(ROOT)['source_commit'],
        native_candidate=runtime if platform == 'windows' else None,
        native_receipt=runtime / 'PUBPRES-RUNTIME.json' if platform == 'linux' else None,
        package=None, regressions=args.regressions, profile=args.profile, render=args.render)
    with bind(runtime) as admission:
        if args.presentation:
            import qualify_native_presentation
            result = qualify_native_presentation.qualify(observed)
            filename = 'summary.json'
        else:
            result = inherited.qualify(observed)
            filename = 'qualification.json'
        result['mainline_admission'] = admission
        common.write_json(args.output / filename, result)
    print(json.dumps({'status': result['status'], 'cases': len(result['cases']), 'failures': result['failures']}))
    return 0 if result['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
