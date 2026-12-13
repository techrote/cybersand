#!/usr/bin/env python3
"""Independently reproduce the 10:01 admission checkpoint, without execution transfer."""
from __future__ import annotations

from collections import Counter
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import subprocess
import sys

SOURCE = '58186571629d0eba0cd9616b14b04b60921c77a5'
ROOT = Path('/workspace/scratch/53dd52080383/cybersand')
EVIDENCE_ROOT = Path('/workspace/scratch/53dd52080383/material-evidence')
AUDIT = Path('docs/audits/material-renaissance-admission-closure-003')
DIRECTORY = EVIDENCE_ROOT / AUDIT / 'qualification'
OUTPUT = Path('/workspace/scratch/53dd52080383/performance-a/closure-checkpoint-1001-independent-review.json')


def sha(payload: bytes) -> str:
    return hashlib.sha256(payload).hexdigest()


def main() -> None:
    sys.path.insert(0, str(ROOT / 'tools/material_convergence'))
    import admission
    import closure_register
    input_files = {}

    def read(path: Path):
        raw = path.read_bytes()
        input_files[str(path.relative_to(EVIDENCE_ROOT))] = {
            'sha256': sha(raw), 'size_bytes': len(raw),
        }
        return json.loads(raw)

    reducers = {}
    for name in ('admission.py', 'closure_register.py', 'test_closure_register.py'):
        relative = 'tools/material_convergence/' + name
        actual = (ROOT / relative).read_bytes()
        original = subprocess.check_output(['git', '-C', str(ROOT), 'show', SOURCE + ':' + relative])
        assert actual == original, relative
        reducers[relative] = sha(actual)

    historical_path = EVIDENCE_ROOT / AUDIT / 'historical-admission-register.json'
    historical = read(historical_path)
    assert sha(historical_path.read_bytes()) == closure_register.HISTORICAL_SHA256
    snapshot = read(DIRECTORY / 'principal-snapshot-1001.json')
    pristine = read(DIRECTORY / 'principal-execution-register-1001.json')
    annotated = read(DIRECTORY / 'principal-annotated-execution-register-1001.json')
    findings = read(DIRECTORY / 'reviewed-findings-1001.json')
    checkpoint = read(DIRECTORY / 'closure-checkpoint-1001.json')
    assert not admission.snapshot_errors(snapshot)
    assert snapshot['run']['id'] == 47066389080 and snapshot['run']['run_attempt'] == 1
    assert snapshot['run']['head_sha'] == SOURCE
    assert pristine == admission.build_register(SOURCE, [snapshot])
    assert len(pristine['requirements']) == 22

    annotation = None
    stripped = deepcopy(annotated)
    for row in stripped['requirements']:
        if 'scientific_review' in row:
            assert annotation is None and row['id'] == 'botanical-original-costs'
            annotation = row.pop('scientific_review')
            assert annotation['status'] == row['status'] == 'failed'
            assert annotation['source_commit'] == SOURCE
            assert annotation['required_for_hosted_admission'] is True
    assert annotation is not None and stripped == pristine
    reconstructed = closure_register.build(historical_path.read_bytes(), annotated, findings)
    assert all(checkpoint.get(key) == value for key, value in reconstructed.items())
    assert checkpoint['checkpoint_only'] is True
    assert checkpoint['observed_at'] == snapshot['observed_at'] == '2026-12-03T10:01:52Z'
    assert checkpoint['source_commit'] == SOURCE
    rows = checkpoint['requirements']
    assert len(rows) == len(historical['requirements']) == 45
    assert [row['id'] for row in rows] == [row['id'] for row in historical['requirements']]
    for current, original in zip(rows, historical['requirements']):
        assert current['historical_requirement'] == original
        assert current['required_for_hosted_admission'] is original['required_for_hosted_admission']
        assert current['historical_source_commit'] == historical['source_commit']
        observed = current.get('selected_observation')
        if observed is not None:
            assert observed['source_commit'] == SOURCE and observed['status'] == current['status']
        elif current.get('source_commit') is not None:
            assert current['source_commit'] == SOURCE
    states = dict(sorted(Counter(row['status'] for row in rows).items()))
    assert states == checkpoint['status_counts'] == {
        'failed': 3, 'incomplete': 13, 'invalid': 1, 'passed': 25,
        'skipped': 1, 'unsupported': 2,
    }
    by_id = {row['id']: row for row in rows}
    blocked = [row['id'] for row in rows if row['required_for_hosted_admission'] and row['status'] != 'passed']
    assert blocked == checkpoint['blocking_requirements'] and len(blocked) == 12
    assert sum(row['required_for_hosted_admission'] for row in rows) == 37
    assert checkpoint['historical_blocking_requirements'] == historical['blocking_requirements']
    assert len(checkpoint['historical_blocking_requirements']) == 7
    assert checkpoint['mandatory_requirements_passed'] is False
    assert checkpoint['automatic_promotion_authorized'] is False
    assert checkpoint['physical_owner_acceptance'] == 'incomplete'
    assert checkpoint['disposition'] == 'Draft/HOLD'

    for identity in ('ordinary-material-tail', 'original-early-cut-rest-precondition', 'botanical-original-costs'):
        assert by_id[identity]['status'] == 'failed'
    for identity in ('amd-mature-rest-coverage', 'independent-linux-exact-byte-review', 'independent-msvc-native-byte-review'):
        assert by_id[identity]['status'] == 'passed'
    for identity in ('independent-intel-tail-causal-byte-review', 'restored-c9-unselected-evidence-custody'):
        assert by_id[identity]['status'] == 'incomplete'
        assert by_id[identity]['required_for_hosted_admission'] is False
        assert by_id[identity]['historical_requirement']['status'] == 'passed'
    for identity in ('matched-botanical-forest-8192x1024', 'windows-application', 'windows-package',
                     'windows-assembly', 'windows-independent-extraction', 'final-runtime-lfs-publication',
                     'frozen-publication-source-contract', 'independent-sealed-owner-archive-byte-review'):
        assert by_id[identity]['status'] == 'incomplete'

    linked_files = {}
    for row in rows:
        for name in row.get('evidence', []):
            if name.startswith('https://'):
                continue
            raw = (EVIDENCE_ROOT / name).read_bytes()
            linked_files[name] = {'sha256': sha(raw), 'size_bytes': len(raw)}

    performance = EVIDENCE_ROOT / AUDIT / 'performance'
    summary = read(performance / 'final-source-581865/summary.json')
    ordinary = read(performance / 'final-source-581865/ordinary/independent-ordinary-review.json')
    amd = read(performance / 'amd-mature-rest/summary.json')
    assert ordinary['source'] == SOURCE and ordinary['run_id'] == 47066389080
    assert ordinary['original_intervals'] == 156672
    assert ordinary['minimum_ordinary_median_retention'] == 0.9696320210333581
    assert ordinary['maximum_ordinary_p99_ratio'] == 1.11289273209581
    assert ordinary['median_floor_met'] is True and ordinary['tail_review_required'] is True
    assert ordinary['hardware']['cpu_model'] == 'AMD EPYC 7763 64-Core Processor'
    exact = summary['native_exactness']
    assert (exact['processes'], exact['source_comparisons'], exact['worker_comparisons'],
            exact['literal_pairs'], exact['trace_pairs']) == (80, 40, 60, 2700, 27400)
    sanitized = summary['asan_ubsan_exactness']
    assert (sanitized['processes'], sanitized['source_comparisons'], sanitized['worker_comparisons'],
            sanitized['literal_pairs'], sanitized['trace_pairs']) == (32, 16, 16, 864, 2688)
    assert amd['native_source'] == SOURCE and amd['control_source'] == '867b31fcb3bee9a7b092e74641e30053fe1bb27a'
    assert amd['execution_source'] == 'a82aee095d4ed79167e7469ddce22b6a349d2725'
    assert amd['hardware']['cpu_model'] == 'AMD EPYC 7763 64-Core Processor'
    assert amd['qualification_status'] == 'passed' and amd['all_complete'] and amd['all_equal_complete_work']
    assert amd['planned_ticks_per_process'] == 49152 and amd['cut_before_tick'] == 32768
    assert amd['workers'] == [1, 2, 4, 6]
    assert amd['native_budget_seconds'] == 600 and amd['process_watchdog_seconds'] == 1800
    assert not amd['ordinary_tail_requirement_claimed'] and not amd['early_cut_requirement_claimed']
    assert amd['allocations_executed'] == 1 and not amd['further_allocation_authorized']
    artifact_checks = []
    for family in summary['matched_botanical']:
        identity = 'matched-' + family['groups'][0]['case']
        observation = by_id[identity]['selected_observation']
        actual = observation['artifacts'][0]
        sealed = family['artifact']
        assert actual['id'] == sealed['artifact_id']
        assert actual['size_in_bytes'] == sealed['archive_bytes']
        assert actual['digest'] == 'sha256:' + sealed['archive_sha256']
        assert all(group['complete_full_window_population'] for group in family['groups'])
        assert all(group['equal_complete_non_time_work_rows'] for group in family['groups'])
        artifact_checks.append({'requirement': identity, 'artifact_id': actual['id'], 'status': 'passed'})
    assert len(artifact_checks) == 6

    receipt = {
        'schema': 'cybersand.material-closure-003.independent-checkpoint-review.v1',
        'status': 'passed', 'source_commit': SOURCE,
        'reviewer_sha256': sha(Path(__file__).read_bytes()), 'frozen_reducer_sha256': reducers,
        'input_files': input_files, 'referenced_local_evidence': linked_files,
        'requirement_count': 45, 'mandatory_requirement_count': 37,
        'status_counts': states, 'blocking_requirements': blocked,
        'historical_blocking_requirements': historical['blocking_requirements'],
        'base_execution_reduction_reproduced_exactly': True,
        'annotated_execution_input': 'principal-annotated-execution-register-1001.json',
        'annotation_status_or_scope_change': False,
        'closure_core_reproduced_exactly': True,
        'original_rows_and_scopes_preserved_exactly': True,
        'historical_optional_execution_passes_transferred': False,
        'matched_original_artifact_identity_checks': artifact_checks,
        'scientific_budget_and_source_separation': '49,152/cut32,768 AMD renewal with600-native/1800-wall bounds remains separate from failed early8,192 cut and ordinary tails; 3,600-wall largest functional evidence does not qualify600-native timing.',
        'publication_scope': 'Actual frozen publisher separately refuses the1.10 tail failure; full closure includes publication itself and is not its execution-only input.',
        'original_checkpoint_kept_interim': True,
        'native_processes_executed_by_this_review': 0,
        'limitations': [
            'This review binds the10:01:52 checkpoint; later completed executions require a new checkpoint.',
            'Native/performance raw bytes were independently authenticated in the cited prior receipts; this checkpoint review rechecks those receipt and artifact identities, not another native execution.',
            'Desktop, scientific and documentation byte reviews retain their separately identified reviewers.',
        ],
    }
    OUTPUT.write_text(json.dumps(receipt, sort_keys=True, indent=2) + '\n')
    print(json.dumps({'status': 'passed', 'requirements': len(rows), 'blocked': len(blocked), 'output': str(OUTPUT)}))


if __name__ == '__main__':
    main()
