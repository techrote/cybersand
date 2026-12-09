#!/usr/bin/env python3
"""Execute the unchanged historical23 body shader controls on exact app bytes.

The original fixture and independent read_controls function are recovered from
their immutable reviewed source. A standalone project contains the selected
application's original palette inputs plus that exact fixture. No native or
whole-application qualification is claimed. All original assertions, input
bits, HDR comparisons, first/steady observations and1200s deadlines remain.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

OBSERVER_ROOT = Path(__file__).resolve().parents[4]
ORIGINAL = '95ae6500b9df9450da575e2ef7f484b4f4e69304'
FIXTURE = 'godot/tests/probe_body_zero_rotation.gd'
FIXTURE_SHA = 'da8048bc5b8fa41e57c0a107f21161a0f7b5f5b57715e81ee076a35c8b9f779a'
READER = 'tools/admission_003/completion_003/presentation/run_body_zero_controls.py'
READER_SHA = 'daf4baa2ab379004ed813ba073a445b4f029548e350aea92079b76e41ae52848'
BASELINE = '4ef3b80abec9ffb29186467ba11258abb538ef3b'
REFERENCE = 'c877383205797aab4408250f6c942867d93e702b'
REFERENCE_SHA = '8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349'
PREFIX = b'#define CYBER_BOUNDED_CROSSFADE\n'
PROFILES = ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME')


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args], timeout=300)


def frozen(root, path, expected):
    data = git(root, 'show', ORIGINAL + ':' + path)
    require(sha(data) == expected, 'Frozen original observer identity differs: ' + path)
    return data


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--expected-source', required=True)
    parser.add_argument('--expected-tree', required=True)
    parser.add_argument('--observer-source', required=True)
    parser.add_argument('--godot-archive', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(argv)
    root, output = args.root.resolve(strict=True), args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    receipt = output / 'original-body-controls.json'
    report = {'schema': 'cybersand.completion004.original-body-controls.v1', 'status': 'running',
              'errors': [], 'cases': [], 'application_qualification': False, 'native_qualification': False,
              'physical_acceptance': False, 'performance_qualified': False,
              'scope': 'Unchanged original23 live-body shader controls on exact standalone production palette inputs.',
              'run_id': os.environ.get('GITHUB_RUN_ID'), 'attempt': os.environ.get('GITHUB_RUN_ATTEMPT'),
              'driver_cache_coldness': 'unverified; seven fresh per-child user profile roots'}

    def save():
        receipt.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')

    save(); began = time.monotonic(); previous_root = None; runner = None
    try:
        require(sys.platform == 'win32', 'Actual Windows host required')
        require(all(re.fullmatch(r'[0-9a-f]{40}', value) for value in
                    [args.expected_source, args.expected_tree, args.observer_source]), 'Exact source/tree required')
        require(git(OBSERVER_ROOT, 'rev-parse', 'HEAD').decode().strip() == args.observer_source,
                'Observer source differs')
        observer_path = Path(__file__).resolve().relative_to(OBSERVER_ROOT).as_posix()
        require(Path(__file__).read_bytes() == git(OBSERVER_ROOT, 'show', args.observer_source + ':' + observer_path),
                'Uncommitted observer changes')
        report['observer'] = {'source': args.observer_source, 'path': observer_path,
                              'sha256': sha(Path(__file__).read_bytes())}
        require(git(root, 'rev-parse', 'HEAD').decode().strip() == args.expected_source and
                git(root, 'rev-parse', 'HEAD^{tree}').decode().strip() == args.expected_tree, 'Application source/tree differs')
        subprocess.run(['git', '-C', str(root), 'merge-base', '--is-ancestor', BASELINE, args.expected_source],
                       check=True, timeout=300)
        sys.path[:0] = [str(root / 'tools/admission_003/completion_002/qualification'),
                        str(root / 'tools/admission_003/completion_002/presentation'), str(root / 'tools/ci')]
        import run_candidate_controls as original_cases
        import probe_foundation_display_split as presentation
        from isolated_cli import fresh_environment
        runner, windows = original_cases.runner, original_cases.windows
        require(original_cases.ROOT == windows.ROOT == presentation.ROOT == runner.ROOT == root,
                'Original readers did not load from the selected application')
        with windows.metadata_budget():
            report['source'] = original_cases.source_identity(args.expected_source)
            require(report['source']['tree'] == args.expected_tree, 'Source identity changed')
            fixture = frozen(root, FIXTURE, FIXTURE_SHA)
            reader = frozen(root, READER, READER_SHA)
            reference = git(root, 'show', REFERENCE + ':godot/shaders/material_palette.gdshader')
            require(sha(reference) == REFERENCE_SHA, 'Original E shader reference differs')
            reference_path = output / 'frozen-e-palette.gdshader'; reference_path.write_bytes(reference)
            # Preserve the historical reader's path depth even under a short
            # extraction/output root; its module computes its original root.
            reader_path = output / 'historical-observer' / READER
            reader_path.parent.mkdir(parents=True)
            reader_path.write_bytes(reader)
            report['original_observer'] = {'source': ORIGINAL, 'fixture': FIXTURE, 'fixture_sha256': FIXTURE_SHA,
                                           'reader': READER, 'reader_sha256': READER_SHA,
                                           'reference_source': REFERENCE, 'reference_sha256': REFERENCE_SHA}
            staged, inputs = presentation.stage_palette_project(output, cache_probe=True)
            fixture_path = staged / FIXTURE; fixture_path.write_bytes(fixture)
            report['production_inputs'] = inputs
            report['observer_fixture_separate_from_application_source'] = True
            spec = importlib.util.spec_from_file_location('frozen_original_body_reader', reader_path)
            require(spec is not None and spec.loader is not None, 'Original reader cannot load')
            body_reader = importlib.util.module_from_spec(spec); spec.loader.exec_module(body_reader)
            require(len(body_reader.NAMES) == 23 and len(body_reader.INVISIBLE) == 5, 'Original body registration differs')
            report['registered_rows'] = list(body_reader.NAMES)
            godot, report['engine'] = windows.prepare_godot(args.godot_archive.resolve(strict=True))
            palette = (root / 'godot/shaders/material_palette.gdshader').read_bytes()
            shader_sha, variant_sha = sha(palette), sha(PREFIX + palette)
            report['shader_sha256'], report['variant_sha256'] = shader_sha, variant_sha
        previous_root, runner.ROOT = runner.ROOT, staged
        cases = [runner.Case('import', ('--editor', '--quit'), 1200.0, 3.0),
                 runner.Case('probe_body_zero_rotation', ('--rendering-driver', 'opengl3_angle', '--script',
                             'res://tests/probe_body_zero_rotation.gd'), 1200.0, 240.0, requires_display=True)]
        report['original_case_descriptors'] = [runner.case_dict(case) for case in cases]
        for index, case in enumerate(cases):
            directory = output / f'{index:02d}-{case.name}'; directory.mkdir()
            base = {key: value for key, value in os.environ.items()
                    if not key.startswith(('CYBERSAND_', 'MEGAFLORA_', 'ARCHITECTURE_'))}
            env = fresh_environment(output / 'profiles', str(index), base)
            env.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE='1',
                       CYBERSAND_BODY_ZERO_REFERENCE=str(reference_path), GODOT_SILENCE_ROOT_WARNING='1')
            process, failed = runner.run_case(str(godot), case, directory,
                'preflight' if index == 0 else 'diagnostic', env=env)
            entry = {'case': runner.case_dict(case), 'process': process, 'failed': failed,
                     'profile_roots': {key: env[key] for key in PROFILES},
                     'log_sha256': runner.sha256(directory / process['log'])}
            report['cases'].append(entry); save()
            require(not failed and process.get('natural_completion') is True,
                    'Original supervisor rejected ' + case.name)
            if index:
                report['readback'] = body_reader.read_controls(directory / process['log'],
                    expected_shader=shader_sha, expected_variant=variant_sha)
                save()
        runner.ROOT, previous_root = previous_root, None
        with windows.metadata_budget():
            require(original_cases.source_identity(args.expected_source) == report['source'],
                    'Immutable application inputs changed during execution')
            for relative, expected in inputs.items():
                require(sha((staged / 'godot' / relative).read_bytes()) == expected,
                        'Staged production source changed: ' + relative)
            require(fixture_path.read_bytes() == fixture and reader_path.read_bytes() == reader,
                    'Original fixture or reader changed during execution')
        report['status'] = 'passed'
    except Exception as error:
        report['status'] = 'failed'; report['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        if runner is not None and previous_root is not None:
            runner.ROOT = previous_root
    report['seconds'] = time.monotonic() - began; save()
    print(json.dumps({'status': report['status'], 'errors': report['errors'], 'receipt': str(receipt)}))
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
