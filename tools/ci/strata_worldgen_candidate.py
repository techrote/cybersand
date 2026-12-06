"""Opt-in custody for the unchanged complete Strata gallery populations.

Use the existing cumulative native/source/engine authorities. The original
runner still owns every process, scene, timeout, framebuffer and save predicate.
"""
from __future__ import annotations

import importlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def contracts(root: Path):
    directory = root / 'tools/mainline_feature'
    sys.path.insert(0, str(directory))
    module = importlib.import_module('run_interactions')
    if Path(module.__file__).resolve() != directory / 'run_interactions.py':
        raise RuntimeError('Foreign cumulative source/runtime custody module')
    return module


def generation_profiles(root: Path, shared) -> dict:
    """Admit only the original byte-exact canonical profile staging operation."""
    names = [name for name in shared.git(root, 'ls-files', '-z', '--', 'examples/worldgen').decode().split('\0')
             if name.endswith('.json') and Path(name).parent.as_posix() == 'examples/worldgen']
    shared.require({'examples/worldgen/gen007-deepworks.json', 'examples/worldgen/gen007-qualification.json'}
                   <= set(names), 'Missing canonical generation profile source')
    destination = root / 'godot/authoring/worldgen'
    expected = {Path(name).name for name in names}
    shared.require(destination.is_dir() and not destination.is_symlink()
                   and {path.name for path in destination.iterdir()} == expected,
                   'Stage the complete canonical generation profiles before candidate qualification')
    result = {}
    for name in sorted(names):
        original = root / name
        staged = destination / Path(name).name
        shared.regular(original)
        shared.regular(staged)
        data = original.read_bytes()
        shared.require(len(data) <= 1024 * 1024 and isinstance(json.loads(data), dict)
                       and data == shared.git(root, 'show', 'HEAD:' + name)
                       and staged.read_bytes() == data,
                       'Staged generation profile differs from committed source: ' + name)
        result[staged.relative_to(root).as_posix()] = {'source': name, 'sha256': shared.sha(staged)}
    return result


def producer_identity(manifest: dict, source: str, environment: dict, shared) -> dict:
    keys = ('GITHUB_REPOSITORY', 'GITHUB_SHA', 'GITHUB_RUN_ID', 'GITHUB_RUN_ATTEMPT')
    expected = {key: environment.get(key) for key in keys}
    if (environment.get('GITHUB_ACTIONS') == 'true'
            or expected['GITHUB_RUN_ID'] or expected['GITHUB_RUN_ATTEMPT']):
        shared.require(all(isinstance(value, str) and value for value in expected.values())
                       and expected['GITHUB_SHA'] == source
                       and expected['GITHUB_RUN_ID'].isdigit()
                       and int(expected['GITHUB_RUN_ID']) > 0
                       and expected['GITHUB_RUN_ATTEMPT'].isdigit()
                       and int(expected['GITHUB_RUN_ATTEMPT']) > 0,
                       'Incomplete expected Strata native producer identity')
        observed = manifest.get('workflow', {})
        shared.require(isinstance(observed, dict)
                       and all(observed.get(key) == value for key, value in expected.items()),
                       'Native candidate differs from the selected workflow run/attempt')
        return {'mode': 'same-workflow-run', **expected}
    return {'mode': 'local-explicit-candidate', 'workflow_origin_verified': False}


class CandidateCustody:
    def __init__(self, root: Path, godot: Path, candidate: Path, output: Path,
                 source: str, tree: str):
        self.root, self.godot = root.resolve(), godot.resolve()
        self.provenance = candidate.absolute() / 'runtime-identity.json'
        self.output = output.resolve()
        self.shared = contracts(self.root)
        self.shared.require(sys.platform in ('linux', 'win32'),
                            'Pinned Strata candidates support Linux and Windows')
        target = 'windows' if sys.platform == 'win32' else 'linux'
        # This original authority validates compiler/dependency fields as well
        # as exact Git/native inputs and the candidate artifact. Subsequent
        # checkpoints require its entire manifest and payload to remain equal.
        subprocess.run([sys.executable, str(self.root / 'tools/mainline_feature/runtime_identity.py'),
                        'verify', '--target', target, '--directory', str(self.provenance.parent)],
                       cwd=self.root, check=True, timeout=60)
        initial = self.observe()
        self.shared.require(initial['source']['source_commit'] == source
                            and initial['source']['source_tree'] == tree,
                            'Strata campaign and native custody source identities differ')
        producer = producer_identity(initial['runtime']['native_build'], source, os.environ, self.shared)
        self.baseline = self.fingerprint(initial)
        self.shared.write_json(self.output / 'source-inputs.json', initial['source'])
        self.shared.write_json(self.output / 'runtime-inputs.json', initial['runtime'])
        self.receipt = {'schema': 'strata-worldgen-candidate-custody-v1',
                        'source_commit': source, 'source_tree': tree,
                        'native_sha256': initial['runtime']['native_sha256'],
                        'producer': producer,
                        'fingerprint': self.baseline,
                        'source_ledger_sha256': self.shared.sha(self.output / 'source-inputs.json'),
                        'runtime_ledger_sha256': self.shared.sha(self.output / 'runtime-inputs.json'),
                        'checkpoints': [], 'production_promotion': False}

    def observe(self):
        import run_windows_godot_regressions as windows
        import qualify_strata_workbench as pins
        from strata_generated_imports import is_generated_strata_import
        runtime = self.shared.runtime_identity(self.root, self.godot, self.provenance,
                                               windows.native_input_paths, pins)
        self.shared.require(runtime['provenance_kind'] == 'candidate',
                            'Strata cumulative qualification requires a pinned native candidate')
        profiles = generation_profiles(self.root, self.shared)

        def generated(root, relative):
            return relative in profiles or is_generated_strata_import(root, relative)

        source = self.shared.source_identity(self.root, runtime['native_path'], generated)
        # Unlike ephemeral resource UIDs, staged recipes are execution inputs.
        # Preserve their complete original/staged identity in the stable ledger.
        source['staged_generation_profiles'] = profiles
        return {'source': source, 'runtime': runtime}

    def fingerprint(self, value):
        return self.shared.canonical_sha({'source': self.shared.stable_identity(value['source']),
                                          'runtime': value['runtime']})

    def checkpoint(self, label: str):
        current = self.fingerprint(self.observe())
        self.shared.require(current == self.baseline, 'Strata source/native/engine changed at ' + label)
        self.receipt['checkpoints'].append({'label': label, 'fingerprint': current})
