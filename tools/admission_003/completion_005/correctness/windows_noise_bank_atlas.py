#!/usr/bin/env python3
"""Original Windows ANGLE atlas: exact B and the guarded noise coordinate bank.

The application/fixture/runtime remain B. The immutable candidate shader is
supplied as an external input, with its actual commit and complete source join.
This isolates program equivalence; it grants no final campaign or physical pass.
"""
from __future__ import annotations

import argparse
import ast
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

B = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
SHADER = 'godot/shaders/material_palette.gdshader'
B_SHADER = '884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673'
CANDIDATE_SHADER = 'f21e91314a64cf31fa47179558ce8cd6a8499e29d36173c0805d5b2a74518f48'
CANDIDATE_BOUNDED = '160d6212ecbb2c22842fc3babde695d8fa76185d31efb822450e3eda8ccaff9e'
CANDIDATE_SOURCE = '5bdc0f257c7384b3efbb451638813e4343573a41'
CANDIDATE_TREE = '02e1bed1efcb17630d1730f23f0eb78d58fea85b'
B_BOUNDED = '6b9ec844787f8595339ce8067f5addd9b58baaf1aa5387030e82cfae36f5dea4'
ORDER = ('b-0', 'candidate-0', 'candidate-1', 'b-1')
PREFIX = b'#define CYBER_BOUNDED_CROSSFADE\n'


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def tokens(raw):
    return re.findall(rb'[A-Za-z_]\w*|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?|\|\||&&|==|!=|<=|>=|<<|>>|\+\+|--|[^\s]', raw)


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + '\n')


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args], timeout=300)


def verify_repeated_atlas(first, last):
    # load() independently checks every retained file, original coverage,
    # finite values, frame population and real render/capture timestamps.
    # Only timestamps differ between repeated executions. Retain every other
    # source/runtime/configuration/input/hash field, including unknown fields.
    def identity(record):
        result = {key: value for key, value in record.items()
                  if key not in ('frames', 'frame_submissions_usec')}
        result['frames'] = [{key: value for key, value in frame.items()
                             if key not in ('started_usec', 'captured_usec')}
                            for frame in record['frames']]
        return result
    require(identity(first) == identity(last),
            'Same-host B baseline source/runtime/configuration/input or raw/PNG bytes drifted')
    return {'complete_non_timing_identity_exact': True, 'frames': len(first['frames']),
            'excluded_measurements': ['frame_submissions_usec', 'frames.started_usec', 'frames.captured_usec']}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--candidate-source', required=True)
    args = parser.parse_args(); root = args.root.resolve(); out = args.output.resolve()
    require(not out.exists(), 'Evidence destination already exists')
    out.mkdir(parents=True)
    sys.path[:0] = [str(root / 'tools/play'), str(root / 'tools/ci')]
    import run_palette_shader_qualification as original
    import palette_qualification_contract as contract
    import run_godot_regressions as runner
    import compare_pace003_palette_atlas as atlas
    from check_repository import verify_runtime, verify_rapier_overrides
    report = {'schema': 'cybersand.completion005.windows-noise-bank-atlas.v1',
              'scope': 'Original isolated B/candidate/candidate/B 16-frame ANGLE atlas; no final campaign or physical acceptance',
              'application_source': B, 'application_tree': TREE,
              'observer_source': os.environ.get('COMPLETION005_OBSERVER_SOURCE'),
              'observer_script_sha256': sha(Path(__file__).read_bytes()),
              'run_id': os.environ.get('GITHUB_RUN_ID'), 'attempt': os.environ.get('GITHUB_RUN_ATTEMPT'),
              'status': 'FAIL', 'errors': [], 'order': list(ORDER), 'processes': [],
              'policy': contract.policy.identity(), 'historical_native_GL_contract_unchanged': True,
              'application_admission': False}
    before = None
    observer_bytes = Path(__file__).read_bytes()
    try:
        observer_source = report['observer_source']
        require(isinstance(observer_source, str) and re.fullmatch('[0-9a-f]{40}', observer_source), 'Exact observer source required')
        observer_path = 'tools/admission_003/completion_005/correctness/windows_noise_bank_atlas.py'
        require(git(root, 'show', observer_source + ':' + observer_path) == observer_bytes, 'External observer differs from immutable Git source')
        report['observer_tree'] = git(root, 'rev-parse', observer_source + '^{tree}').decode().strip()
        require(git(root, 'rev-parse', 'HEAD').decode().strip() == B and
                git(root, 'rev-parse', 'HEAD^{tree}').decode().strip() == TREE, 'Exact B application checkout required')
        git(root, 'diff', '--exit-code', 'HEAD', '--', *original.SCOPES, ':!godot/.godot')
        with original.metadata_budget('original source/runtime preflight'):
            before = original.source_inputs(); report['source_inputs_before'] = before
            native = json.loads((root / 'godot/addons/cybersand_native/runtime-provenance.json').read_text())
            require(not verify_runtime(root, native), 'Original native provenance failed')
            require(not verify_rapier_overrides(root, json.loads((root / 'godot/third_party/rapier2d.lock.json').read_text())),
                    'Original Rapier provenance failed')
            report['runtimes'] = {path: {'sha256': sha((root / path).read_bytes()), 'bytes': (root / path).stat().st_size}
                                  for path in sorted(original.runtime_paths('win32'))}
            engine, report['engine'] = original.prepare_engine(args.archive.resolve(), 'win32')
        sources = out / 'source-inputs'; sources.mkdir()
        require(os.name == 'nt', 'Actual Windows ANGLE execution required')
        require(args.candidate_source == CANDIDATE_SOURCE, 'Exact reviewed candidate source required')
        candidate_source = args.candidate_source
        candidate_tree = git(root, 'rev-parse', candidate_source + '^{tree}').decode().strip()
        require(candidate_tree == CANDIDATE_TREE, 'Exact reviewed candidate tree differs')
        git(root, 'merge-base', '--is-ancestor', B, candidate_source)
        b = git(root, 'show', B + ':' + SHADER)
        changed = git(root, 'show', candidate_source + ':' + SHADER)
        require(sha(b) == B_SHADER and sha(changed) == CANDIDATE_SHADER, 'Pinned complete shader source differs')
        code = {'b': PREFIX + b, 'candidate': PREFIX + changed}
        require(sha(code['b']) == B_BOUNDED and sha(code['candidate']) == CANDIDATE_BOUNDED,
                'Actual bounded programs differ from independent source proof')
        report['candidate_source'] = candidate_source
        report['candidate_tree'] = candidate_tree
        custody = ast.parse(git(root, 'show', B + ':tools/cumulative_runtime_preflight/custody.py'))
        scopes = ast.literal_eval(next(node.value for node in custody.body if isinstance(node, ast.Assign)
            and any(isinstance(target, ast.Name) and target.id == 'SCOPES' for target in node.targets)))
        inputs = git(root, 'ls-tree', '-r', '-z', B, '--', *scopes)
        require(len([row for row in inputs.split(b'\0') if row]) == 163 and
                git(root, 'ls-tree', '-r', '-z', candidate_source, '--', *scopes) == inputs,
                'Candidate changed original native compiled/build inputs')
        report['native_compiled_input_count'] = 163
        for name, raw in code.items():
            (sources / (name + '.gdshader')).write_bytes(raw)
        report['shader_sha256'] = {name: sha(raw) for name, raw in code.items()}
        # The exact original source fixture and comparator are retained, not edited.
        for path in ('godot/tests/play_pace003_palette_atlas.gd', 'tools/play/compare_pace003_palette_atlas.py',
                     'tools/ci/run_godot_regressions.py', 'tools/play/run_palette_shader_qualification.py'):
            raw = git(root, 'show', B + ':' + path)
            require((root / path).read_bytes() == raw and git(root, 'show', candidate_source + ':' + path) == raw,
                    'Original apparatus changed: ' + path)
            (sources / Path(path).name).write_bytes(raw)
        environment = os.environ | {'CYBERSAND_SOURCE_REVISION': B, 'GODOT_SILENCE_ROOT_WARNING': '1'}

        def run_case(case, destination, env):
            with contextlib.redirect_stdout(io.StringIO()):
                result, failed = runner.run_case(str(engine), case, destination,
                                                 'completion005 original Windows ANGLE noise-bank comparison', env=env)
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
            arm = 'candidate' if name.startswith('candidate') else 'b'
            env = environment | original.cache_environment(directory / 'profile') | {
                'CYBERSAND_ATLAS_OUTPUT': str(captures), 'CYBERSAND_ATLAS_SHADER': str(sources / (arm + '.gdshader'))}
            # Original graphical watchdog and fixture, actual Windows ANGLE.
            case = runner.Case(name, ('--rendering-driver', 'opengl3_angle', '--script',
                                     'res://tests/play_pace003_palette_atlas.gd'),
                               contract.policy.watchdog_seconds('graphical_case_seconds'), 0, True)
            result = run_case(case, directory, env)
            log = (directory / result['log']).read_text()
            require(contract.one(log, 'CYBERSAND_SHADER_ATLAS_RESULT ') == {'frames': 16, 'failures': 0},
                    'Original atlas completion marker differs')
            record = atlas.load(captures)
            require(record['source_revision'] == B and record['shader_sha256'] == sha(code[arm]) and
                    record['godot']['hash'] == contract.GODOT_HASH and record['platform'] == 'Windows' and
                    record['display_server'] == 'Windows' and 'ANGLE' in record['video_adapter'], 'Actual atlas source/runtime/backend differs')
            report['processes'].append({'name': name, 'arm': arm, 'process': result,
                                        'log_sha256': sha((directory / result['log']).read_bytes()),
                                        'atlas_sha256': sha((captures / 'atlas.json').read_bytes())})
            write(out / 'receipt.json', report)
            print(json.dumps({'case': name, 'natural_completion': True, 'seconds': result['seconds']}), flush=True)
        comparisons = {}
        for name in ('candidate-0', 'candidate-1'):
            comparisons[name] = atlas.compare(out / 'b-0/captures', out / name / 'captures')
            write(out / (name + '-comparison.json'), comparisons[name])
        report['comparisons'] = comparisons
        # Retain all reports before refusing any mismatch. A close PNG never
        # substitutes for the original native framebuffer byte identity.
        write(out / 'receipt.json', report)
        for name in ('candidate-0', 'candidate-1'):
            require(comparisons[name]['passed'] and len(comparisons[name]['frames']) == 16 and
                    all(row['native_framebuffer_bytes_exact'] for row in comparisons[name]['frames']),
                    'Original strict 16-frame byte identity failed: ' + name)
        first, last = atlas.load(out / 'b-0/captures'), atlas.load(out / 'b-1/captures')
        report['baseline_repetition'] = verify_repeated_atlas(first, last)
        report['baseline_repetition_byte_exact'] = True
        report['status'] = 'PASS isolated noise-bank ANGLE atlas equivalence only'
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
                        allowed = original.import_checkout_digests(git(root, 'show', B + ':' + path))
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
