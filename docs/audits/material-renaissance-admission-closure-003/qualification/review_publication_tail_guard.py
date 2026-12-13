#!/usr/bin/env python3
"""Read-only review of the frozen publisher's independent ordinary-tail guard.

The actual archived ordinary population is reduced by the unchanged frozen
publisher.  Only the preceding remote lease/index and execution-admission checks
are stubbed in the stage-boundary diagnostic, deliberately isolating the tail
guard.  This is not a complete publication execution or a publication receipt.
"""
from __future__ import annotations

import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import subprocess
import sys
import tempfile
from types import SimpleNamespace
from unittest.mock import patch
import zipfile

ROOT = Path('/workspace/scratch/53dd52080383/cybersand')
SOURCE = '58186571629d0eba0cd9616b14b04b60921c77a5'
ARCHIVE = Path('/workspace/scratch/53dd52080383/performance-a/final-581865/ordinary/original.zip')
DESTINATION = Path('/workspace/scratch/53dd52080383/performance-a/publication-tail-guard-581865.json')
EXPECTED_ARCHIVE_SHA256 = '10e47639604e2c402538a7dd70ef4e86c394d69d6e758d85842f35fe61828027'
INPUTS = (
    'tools/material_convergence/publication.py',
    'tools/material_convergence/admission.py',
    'tools/material_renaissance_002/performance_status.py',
    'tools/material_renaissance/publication.py',
    'tools/material_renaissance/benchmark.py',
    '.github/workflows/megaflora-performance-001.yml',
)


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def git(*args: str) -> bytes:
    return subprocess.check_output(['git', '-C', str(ROOT), *args])


def main() -> None:
    assert git('rev-parse', 'HEAD').decode().strip() == SOURCE
    inputs = {}
    for name in INPUTS:
        actual = (ROOT / name).read_bytes()
        assert actual == git('show', SOURCE + ':' + name), name
        inputs[name] = {'sha256': sha(actual), 'size_bytes': len(actual)}
    archive_bytes = ARCHIVE.read_bytes()
    assert sha(archive_bytes) == EXPECTED_ARCHIVE_SHA256
    assert len(archive_bytes) == 185210
    spec = importlib.util.spec_from_file_location('frozen_tail_publication', ROOT / INPUTS[0])
    assert spec and spec.loader
    pub = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = pub
    spec.loader.exec_module(pub)
    members = {}
    with tempfile.TemporaryDirectory(prefix='tail-guard-readonly-', dir=DESTINATION.parent) as temporary:
        extracted = Path(temporary)
        with zipfile.ZipFile(ARCHIVE) as zipped:
            for entry in zipped.infolist():
                name = PurePosixPath(entry.filename)
                assert not name.is_absolute() and '..' not in name.parts
                assert str(name) not in members and not entry.is_dir()
                assert (entry.external_attr >> 16) & 0o170000 != 0o120000
                payload = zipped.read(entry)
                members[str(name)] = {'sha256': sha(payload), 'size_bytes': len(payload)}
                target = extracted / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(payload)
        assert len(members) == 7
        report = json.loads((extracted / 'performance.json').read_text())
        assert report['candidate_source'] == SOURCE
        recorded = []
        actual_evaluate = pub.performance_status.evaluate

        def evaluate(*args):
            result = actual_evaluate(*args)
            recorded.append(result)
            return result

        args = SimpleNamespace(source_sha=SOURCE, admission=Path('isolated-admission'),
                               snapshot=[Path('isolated-snapshot')], findings=None,
                               performance=extracted, matched=[])
        refusal = None
        with patch.dict(os.environ, {'GITHUB_RUN_ID': '47066389080', 'GITHUB_RUN_ATTEMPT': '1'}), \
             patch.object(pub, 'check_source'), patch.object(pub.custody, 'git', return_value=b''), \
             patch.object(pub, 'read', return_value={}), \
             patch.object(pub, 'verify_admission', return_value={'requirements': []}), \
             patch.object(pub.performance_status, 'evaluate', side_effect=evaluate) as evaluated, \
             patch.object(pub, 'verify_matched', side_effect=AssertionError('tail guard was bypassed')) as matched, \
             patch.object(pub.shutil, 'copyfile') as copied, patch.object(pub.custody, 'write') as written:
            try:
                pub.stage(args)
            except ValueError as error:
                refusal = str(error)
            assert refusal == 'Registered ordinary-material retention or tail review remains HOLD', refusal
            evaluated.assert_called_once_with(SOURCE, extracted, 'success')
            matched.assert_not_called()
            copied.assert_not_called()
            written.assert_not_called()
        assert len(recorded) == 1
        status = recorded[0]
        original = status['registered_performance_status']
        assert status['registered_performance_eligible'] is False
        assert original['runtime_publication_eligible'] is False
        assert original['tail_review_required'] is True
        assert original['disposition'] == 'HOLD_FOR_TAIL_REVIEW'
        assert original['workflow_job_result'] == 'success'
        assert report['mandatory_numeric_and_identity_gates_pass'] is True
        adverse = [row for row in report['groups'] if row.get('tail_review_required')]
        assert len(adverse) == 1
        assert adverse[0]['scene'] == 'active_liquids' and adverse[0]['side'] == 512 and adverse[0]['workers'] == 4
        assert adverse[0]['p99_tail_ratio'] == 1.11289273209581
        result = {
            'schema': 'cybersand.material-closure-003.publication-tail-guard-review.v1',
            'status': 'passed', 'source_commit': SOURCE,
            'source_tree': git('rev-parse', SOURCE + '^{tree}').decode().strip(),
            'reviewer_sha256': sha(Path(__file__).read_bytes()), 'source_files': inputs,
            'original_artifact': {'run_id': 47066389080, 'run_attempt': 1, 'artifact_id': 15701189590,
                                 'size_bytes': len(archive_bytes), 'sha256': EXPECTED_ARCHIVE_SHA256,
                                 'members': members},
            'actual_unchanged_population_reduction': {
                'mandatory_numeric_and_identity_gates_pass': True,
                'registered_performance_eligible': False,
                'disposition': original['disposition'],
                'tail_review_required': True, 'adverse_group': adverse[0],
                'raw_processes': len((extracted / 'performance.runs.jsonl').read_text().splitlines()),
            },
            'isolated_stage_guard': {
                'status': 'refused', 'refusal': refusal, 'runtime_copy_calls': 0,
                'provenance_write_calls': 0, 'matched_verification_reached': False,
                'preceding_checks_stubbed': ['remote source lease', 'initial index/diff', '22-gate execution admission'],
                'ordinary_evaluation_stubbed': False,
                'scope': 'Read-only guard diagnostic against actual raw intervals; not complete publication execution.',
            },
            'conclusion': 'Existing frozen source refuses publication on the independent 1.10 ordinary tail requirement even when preceding execution admission is represented as passed.',
            'supplemental_guard_required': False,
            'runtime_publication_established': False,
        }
        DESTINATION.write_text(json.dumps(result, sort_keys=True, indent=2) + '\n')
        print(json.dumps({'status': result['status'], 'refusal': refusal,
                          'p99_ratio': adverse[0]['p99_tail_ratio'], 'receipt': str(DESTINATION)}))


if __name__ == '__main__':
    main()
