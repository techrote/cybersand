#!/usr/bin/env python3
"""Original native-GL atlas: historical baseline, Q adverse, literal endpoint.

This is an isolated same-host diagnostic. It never changes the application
checkout, original fixture, comparator, shader defaults, or admission result.
"""
from __future__ import annotations

import argparse
import contextlib
import hashlib
import io
import json
import os
import re
from pathlib import Path
import subprocess
import sys
import time

Q = '3be9720fdae430086f5cc2b96c4241f6fa57e5d5'
TREE = '20ab9a6ac9f48d7e437bf476e2f62f9fd65105f0'
SHADER = 'godot/shaders/material_palette.gdshader'
Q_SHADER = '02351ec1b2cee3f21272c74f6f1952c0152cac1141ec780a00251c7c68fceecf'
BASE = 'adaaa37ae35ffcdaa961b80353be3a23b805c0cc'
BASE_SHADER = '3d9ee3b04ce6eee03490ad2c4af1f487f208e9ff0db31e6d514127633c2e0fef'
ORDER = ('baseline-0', 'q-adverse', 'literal-0', 'literal-1', 'baseline-1')
TOKEN = b'\t\tinside_view && snapshot_blend != 1.0) {'
REPLACEMENT = (b'\t\tinside_view\n#ifdef CYBER_BOUNDED_CROSSFADE\n'
               b'\t\t&& snapshot_blend != 1.0\n#endif\n\t) {')


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def tokens(raw):
    return re.findall(rb'[A-Za-z_]\w*|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?|\|\||&&|==|!=|<=|>=|<<|>>|\+\+|--|[^\s]', raw)


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + '\n')


def candidate(raw):
    require(sha(raw) == Q_SHADER and raw.count(TOKEN) == 1, 'Exact Q endpoint predicate required')
    return raw.replace(TOKEN, REPLACEMENT)


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args], timeout=300)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(); root = args.root.resolve(); out = args.output.resolve()
    require(not out.exists(), 'Evidence destination already exists')
    out.mkdir(parents=True)
    sys.path[:0] = [str(root / 'tools/play'), str(root / 'tools/ci')]
    import run_palette_shader_qualification as original
    import palette_qualification_contract as contract
    import run_godot_regressions as runner
    import compare_pace003_palette_atlas as atlas
    from check_repository import verify_runtime, verify_rapier_overrides
    report = {'schema': 'cybersand.completion005.native-endpoint-atlas.v1',
              'scope': 'Original isolated 16-frame atlas diagnostic only; no final campaign or physical acceptance',
              'application_source': Q, 'application_tree': TREE,
              'observer_source': os.environ.get('COMPLETION005_OBSERVER_SOURCE'),
              'observer_script_sha256': sha(Path(__file__).read_bytes()),
              'run_id': os.environ.get('GITHUB_RUN_ID'), 'attempt': os.environ.get('GITHUB_RUN_ATTEMPT'),
              'status': 'FAIL', 'errors': [], 'order': list(ORDER), 'processes': [],
              'policy': contract.policy.identity(), 'original_Q_failure_retained': True,
              'application_admission': False}
    before = None
    observer_bytes = Path(__file__).read_bytes()
    try:
        observer_source = report['observer_source']
        require(isinstance(observer_source, str) and re.fullmatch('[0-9a-f]{40}', observer_source), 'Exact observer source required')
        observer_path = 'tools/admission_003/completion_005/correctness/native_endpoint_atlas.py'
        require(git(root, 'show', observer_source + ':' + observer_path) == observer_bytes, 'External observer differs from immutable Git source')
        report['observer_tree'] = git(root, 'rev-parse', observer_source + '^{tree}').decode().strip()
        require(git(root, 'rev-parse', 'HEAD').decode().strip() == Q and
                git(root, 'rev-parse', 'HEAD^{tree}').decode().strip() == TREE, 'Exact Q application checkout required')
        git(root, 'diff', '--exit-code', 'HEAD', '--', *original.SCOPES, ':!godot/.godot')
        with original.metadata_budget('original source/runtime preflight'):
            before = original.source_inputs(); report['source_inputs_before'] = before
            native = json.loads((root / 'godot/addons/cybersand_native/runtime-provenance.linux.json').read_text())
            require(not verify_runtime(root, native), 'Original native provenance failed')
            require(not verify_rapier_overrides(root, json.loads((root / 'godot/third_party/rapier2d.lock.json').read_text())),
                    'Original Rapier provenance failed')
            report['runtimes'] = {path: {'sha256': sha((root / path).read_bytes()), 'bytes': (root / path).stat().st_size}
                                  for path in sorted(original.runtime_paths('linux'))}
            engine, report['engine'] = original.prepare_engine(args.archive.resolve(), 'linux')
        sources = out / 'source-inputs'; sources.mkdir()
        q = git(root, 'show', Q + ':' + SHADER); baseline = git(root, 'show', BASE + ':' + SHADER)
        require(sha(q) == Q_SHADER and sha(baseline) == BASE_SHADER, 'Pinned shader source differs')
        fixed = candidate(q)
        code = {'q': q, 'baseline': baseline, 'literal': fixed}
        for name, raw in code.items():
            (sources / (name + '.gdshader')).write_bytes(raw)
        report['shader_sha256'] = {name: sha(raw) for name, raw in code.items()}
        # The exact original source fixture and comparator are retained, not edited.
        for path in ('godot/tests/play_pace003_palette_atlas.gd', 'tools/play/compare_pace003_palette_atlas.py',
                     'tools/ci/run_godot_regressions.py', 'tools/play/run_palette_shader_qualification.py'):
            raw = git(root, 'show', Q + ':' + path)
            require((root / path).read_bytes() == raw, 'Original apparatus changed: ' + path)
            (sources / Path(path).name).write_bytes(raw)
        # Independent C preprocessor shows unchanged complete ANGLE token program.
        cpp = {}
        for name in ('q', 'literal'):
            cpp[name] = subprocess.check_output(['cpp', '-P', '-DCYBER_BOUNDED_CROSSFADE', '-x', 'c', '-'],
                                                input=code[name], timeout=300)
            (sources / (name + '-angle-preprocessed.txt')).write_bytes(cpp[name])
        require(tokens(cpp['q']) == tokens(cpp['literal']), 'Native endpoint correction altered ANGLE tokens')
        report['angle_preprocessed_tokens_exact'] = True
        environment = os.environ | {'CYBERSAND_SOURCE_REVISION': Q, 'GODOT_SILENCE_ROOT_WARNING': '1',
                                     'LIBGL_ALWAYS_SOFTWARE': '1'}

        def run_case(case, destination, env):
            with contextlib.redirect_stdout(io.StringIO()):
                result, failed = runner.run_case(str(engine), case, destination,
                                                 'completion005 original native endpoint diagnostic', env=env)
            write(destination / 'process.json', result)
            require(not failed and result.get('natural_completion') is True and result.get('status') == 'passed',
                    'Original process did not complete naturally: ' + case.name)
            return result

        imported = out / 'import'; imported.mkdir()
        report['import'] = run_case(runner.Case('import', ('--editor', '--quit'),
                                               contract.policy.watchdog_seconds('godot_import_seconds'), 0),
                                    imported, environment | original.cache_environment(imported / 'profile'))
        write(out / 'receipt.json', report)
        for name in ORDER:
            directory = out / name; directory.mkdir(); captures = directory / 'captures'; captures.mkdir()
            arm = 'baseline' if name.startswith('baseline') else 'literal' if name.startswith('literal') else 'q'
            env = environment | original.cache_environment(directory / 'profile') | {
                'CYBERSAND_ATLAS_OUTPUT': str(captures), 'CYBERSAND_ATLAS_SHADER': str(sources / (arm + '.gdshader'))}
            # Original graphical watchdog, original fixture, actual native GL.
            case = runner.Case(name, ('--rendering-driver', 'opengl3', '--script',
                                     'res://tests/play_pace003_palette_atlas.gd'),
                               contract.policy.watchdog_seconds('graphical_case_seconds'), 0, True)
            result = run_case(case, directory, env)
            log = (directory / result['log']).read_text()
            require(contract.one(log, 'CYBERSAND_SHADER_ATLAS_RESULT ') == {'frames': 16, 'failures': 0},
                    'Original atlas completion marker differs')
            record = atlas.load(captures)
            require(record['source_revision'] == Q and record['shader_sha256'] == sha(code[arm]) and
                    record['godot']['hash'] == contract.GODOT_HASH and record['platform'] == 'Linux' and
                    record['display_server'] == 'X11', 'Actual atlas source/runtime/backend differs')
            report['processes'].append({'name': name, 'arm': arm, 'process': result,
                                        'log_sha256': sha((directory / result['log']).read_bytes()),
                                        'atlas_sha256': sha((captures / 'atlas.json').read_bytes())})
            write(out / 'receipt.json', report)
            print(json.dumps({'case': name, 'natural_completion': True, 'seconds': result['seconds']}), flush=True)
        comparisons = {}
        for name in ('q-adverse', 'literal-0', 'literal-1'):
            comparisons[name] = atlas.compare(out / 'baseline-0/captures', out / name / 'captures')
            write(out / (name + '-comparison.json'), comparisons[name])
        require(not comparisons['q-adverse']['passed'], 'Matched original Q adverse control did not reproduce')
        failures = [row['index'] for row in comparisons['q-adverse']['frames'] if not row['passed']]
        require(failures == [14], 'Matched Q divergence differs from original frame14 evidence')
        for name in ('literal-0', 'literal-1'):
            require(comparisons[name]['passed'] and all(row['native_framebuffer_bytes_exact'] for row in comparisons[name]['frames']),
                    'Literal endpoint candidate failed original 16-frame raw-byte contract')
        first, last = atlas.load(out / 'baseline-0/captures'), atlas.load(out / 'baseline-1/captures')
        require([(f['raw_sha256'], f['png_sha256']) for f in first['frames']] ==
                [(f['raw_sha256'], f['png_sha256']) for f in last['frames']], 'Same-host baseline drifted')
        qraw = (out / 'q-adverse/captures/atlas_14.raw').read_bytes()
        braw = (out / 'baseline-0/captures/atlas_14.raw').read_bytes()
        report['matched_Q_changed_raw_bytes'] = sum(a != b for a, b in zip(qraw, braw, strict=True))
        require(report['matched_Q_changed_raw_bytes'] == 4, 'Original four-byte adverse signature differs')
        report['comparisons'] = comparisons
        report['baseline_repetition_byte_exact'] = True
        report['status'] = 'PASS isolated literal endpoint causal correction only'
    except Exception as error:
        report['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        if Path(__file__).read_bytes() != observer_bytes:
            report['errors'].append('External observer changed during execution'); report['status'] = 'FAIL'
        report['observer_script_unchanged'] = Path(__file__).read_bytes() == observer_bytes
        if before is not None:
            try:
                with original.metadata_budget('original source postflight'):
                    after = original.source_inputs(); report['source_inputs_after'] = after
                    require(set(before) == set(after), 'Postflight source population changed')
                    changes = [path for path in before if before[path] != after[path]]
                    require(set(changes).issubset(original.NORMALIZED_IMPORTS), 'Application source changed during diagnostic')
                    for path in changes:
                        allowed = original.import_checkout_digests(git(root, 'show', Q + ':' + path))
                        require(before[path] in allowed and after[path] in allowed, 'Import changed content')
                    report['permitted_import_rewrites'] = changes; report['source_unchanged'] = True
            except Exception as error:
                report['errors'].append('Source custody: ' + str(error)); report['status'] = 'FAIL'
        write(out / 'receipt.json', report)
        # Preserve all original raw/PNG frames and logs; managed caches remain
        # inventoried separately and are not qualification replacements.
        manifest = {}
        for path in sorted(out.rglob('*')):
            if path.is_file() and 'profile' not in path.relative_to(out).parts:
                manifest[path.relative_to(out).as_posix()] = {'bytes': path.stat().st_size, 'sha256': sha(path.read_bytes())}
        write(out / 'manifest.json', manifest)
    print(json.dumps({'status': report['status'], 'errors': report['errors'], 'processes': len(report['processes'])}))
    return 0 if report['status'].startswith('PASS') else 1


if __name__ == '__main__':
    raise SystemExit(main())
