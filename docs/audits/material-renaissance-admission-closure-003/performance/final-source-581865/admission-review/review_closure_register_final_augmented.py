#!/usr/bin/env python3
"""Independently reproduce a source-581865 closure register; launch no native work.

Derived from the executed 11:13 reviewer, preserving its historical/raw checks.
A new input snapshot supplies actual job/artifact counts and dispositions.
"""
import argparse
from collections import Counter
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import tarfile
import zipfile

SOURCE = '58186571629d0eba0cd9616b14b04b60921c77a5'
ROOT = Path('/workspace/scratch/53dd52080383/cybersand')
EVIDENCE = Path('/workspace/scratch/53dd52080383/material-evidence')
AUDIT = Path('docs/audits/material-renaissance-admission-closure-003')
DIRECTORY = EVIDENCE / AUDIT / 'qualification'
OUTPUT = None
BASE_REVIEWER_SHA256 = '9d47241df57d8e8876db2491ef41a9f074f7beb30c6c4c5333b2160e739db1f6'


def sha(data):
    return hashlib.sha256(data).hexdigest()


def main():
    global ROOT, EVIDENCE, DIRECTORY, OUTPUT
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repository', type=Path, default=ROOT)
    parser.add_argument('--evidence-root', type=Path, default=EVIDENCE)
    parser.add_argument('--snapshot', type=Path, required=True)
    parser.add_argument('--execution-register', type=Path, required=True)
    parser.add_argument('--findings', type=Path, required=True)
    parser.add_argument('--register', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--require-terminal-run', action='store_true')
    args = parser.parse_args()
    ROOT, EVIDENCE = args.repository.resolve(strict=True), args.evidence_root.resolve(strict=True)
    DIRECTORY, OUTPUT = EVIDENCE / AUDIT / 'qualification', args.output.resolve()
    if OUTPUT.exists():
        raise ValueError('Review output must be new; prior receipts are immutable')
    for path in (args.snapshot, args.execution_register, args.findings, args.register):
        path.resolve(strict=True).relative_to(EVIDENCE)
    sys.path.insert(0, str(ROOT / 'tools/material_convergence'))
    import admission
    import closure_register
    inputs = {}
    evidence_head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=EVIDENCE, text=True).strip()

    def read(path):
        data = path.read_bytes()
        inputs[str(path.relative_to(EVIDENCE))] = {'bytes': len(data), 'sha256': sha(data)}
        return json.loads(data)

    reducers = {}
    for filename in ('admission.py', 'closure_register.py'):
        name = 'tools/material_convergence/' + filename
        data = (ROOT / name).read_bytes()
        assert data == subprocess.check_output(['git', 'show', SOURCE + ':' + name], cwd=ROOT)
        reducers[name] = sha(data)
    historical_path = EVIDENCE / AUDIT / 'historical-admission-register.json'
    historical = read(historical_path)
    assert sha(historical_path.read_bytes()) == closure_register.HISTORICAL_SHA256
    snapshot = read(args.snapshot.resolve())
    execution = read(args.execution_register.resolve())
    findings = read(args.findings.resolve())
    checkpoint = read(args.register.resolve())
    annotation_review = None
    original_review_metadata = None
    if 'review_provenance' in checkpoint:
        import review_register_augmentation
        original_review_metadata = checkpoint['review_provenance']
        checkpoint, annotation_review = review_register_augmentation.validate(
            ROOT, EVIDENCE, [args.snapshot.resolve()], args.findings.resolve(),
            args.execution_register.resolve(), args.register.resolve())
        annotation_review['reviewer_sha256'] = sha(Path(review_register_augmentation.__file__).read_bytes())
    assert not admission.snapshot_errors(snapshot)
    assert (snapshot['run']['id'], snapshot['run']['run_attempt'], snapshot['run']['head_sha']) == (47066389080, 1, SOURCE)
    assert isinstance(snapshot['observed_at'], str) and snapshot['observed_at'].endswith('Z')
    assert len(snapshot['jobs']['jobs']) == snapshot['jobs']['total_count']
    assert len(snapshot['artifacts']['artifacts']) == snapshot['artifacts']['total_count']
    assert len({row['id'] for row in snapshot['jobs']['jobs']}) == snapshot['jobs']['total_count']
    assert len({row['id'] for row in snapshot['artifacts']['artifacts']}) == snapshot['artifacts']['total_count']
    if args.require_terminal_run:
        assert snapshot['run']['status'] == 'completed' and snapshot['run']['conclusion'] is not None
        assert all(row['status'] == 'completed' for row in snapshot['jobs']['jobs'])
    assert execution == admission.build_register(SOURCE, [snapshot])
    assert len(execution['requirements']) == 22
    assert all('scientific_review' not in row for row in execution['requirements'])
    reconstructed = closure_register.build(historical_path.read_bytes(), execution, findings)
    assert all(checkpoint.get(key) == value for key, value in reconstructed.items())
    metadata = {key: value for key, value in checkpoint.items() if key not in reconstructed}
    if 'checkpoint' in metadata:
        record = metadata['checkpoint']
        assert record['observed_at'] == snapshot['observed_at']
        assert record['compact_delivery_qualification_separate'] is True
        for key, path in (('snapshot', args.snapshot), ('bare_execution_register', args.execution_register),
                          ('reviewed_findings', args.findings)):
            assert record[key] == path.resolve().relative_to(EVIDENCE / AUDIT).as_posix()
    rows = checkpoint['requirements']
    assert len(rows) == len(historical['requirements']) == 45
    assert [r['id'] for r in rows] == [r['id'] for r in historical['requirements']]
    for current, old in zip(rows, historical['requirements']):
        assert current['historical_requirement'] == old
        assert current['historical_source_commit'] == historical['source_commit']
        assert current['required_for_hosted_admission'] is old['required_for_hosted_admission']
        if current.get('selected_observation'):
            observation = current['selected_observation']
            assert observation['source_commit'] == SOURCE and observation['status'] == current['status']
        elif 'source_commit' in current:
            assert current['source_commit'] == SOURCE
    by_id = {r['id']: r for r in rows}
    counts = dict(sorted(Counter(r['status'] for r in rows).items()))
    assert counts == checkpoint['status_counts']
    blockers = [r['id'] for r in rows if r['required_for_hosted_admission'] and r['status'] != 'passed']
    assert blockers == checkpoint['blocking_requirements']
    assert sum(r['required_for_hosted_admission'] for r in rows) == 37
    assert checkpoint['historical_blocking_requirements'] == historical['blocking_requirements']
    assert len(checkpoint['historical_blocking_requirements']) == 7
    assert not checkpoint['mandatory_requirements_passed'] and not checkpoint['automatic_promotion_authorized']
    assert checkpoint['physical_owner_acceptance'] == 'incomplete' and checkpoint['disposition'] == 'Draft/HOLD'
    for name in ('botanical-original-costs', 'matched-botanical-forest-8192x1024', 'ordinary-material-tail', 'original-early-cut-rest-precondition'):
        assert by_id[name]['status'] == 'failed'
    # Consumer statuses come from this exact source's actual newer observations;
    # the four scientific/tail failures above still prohibit runtime publication.
    assert by_id['final-runtime-lfs-publication']['status'] in ('failed', 'incomplete', 'skipped')
    for name in ('windows-application', 'windows-package', 'documentation-and-provenance', 'amd-mature-rest-coverage', 'independent-linux-exact-byte-review', 'independent-msvc-native-byte-review', 'independent-desktop-application-byte-review'):
        assert by_id[name]['status'] == 'passed'
    assert by_id['pre-reset-unpublished-raw-custody']['status'] == 'invalid'
    assert by_id['final-largest-amd-candidate-window-completion']['status'] == 'incomplete'
    linked = {}
    for row in rows:
        for name in row.get('evidence', []):
            if not name.startswith('https://'):
                data = (EVIDENCE / name).read_bytes()
                linked[name] = {'bytes': len(data), 'sha256': sha(data)}

    performance = EVIDENCE / AUDIT / 'performance'
    summary = read(performance / 'final-source-581865/summary.json')
    ordinary = read(performance / 'final-source-581865/ordinary/independent-ordinary-review.json')
    amd = read(performance / 'amd-mature-rest/summary.json')
    assert ordinary['source'] == SOURCE and ordinary['run_id'] == 47066389080
    assert ordinary['original_intervals'] == 156672 and ordinary['processes'] == 108
    assert ordinary['minimum_ordinary_median_retention'] == 0.9696320210333581
    assert ordinary['maximum_ordinary_p99_ratio'] == 1.11289273209581
    assert ordinary['median_floor_met'] and ordinary['tail_review_required']
    assert ordinary['hardware']['cpu_model'] == 'AMD EPYC 7763 64-Core Processor'
    exact, sanitized = summary['native_exactness'], summary['asan_ubsan_exactness']
    keys = ('processes', 'source_comparisons', 'worker_comparisons', 'literal_pairs', 'trace_pairs')
    assert tuple(exact[k] for k in keys) == (80, 40, 60, 2700, 27400)
    assert tuple(sanitized[k] for k in keys) == (32, 16, 16, 864, 2688)
    assert amd['native_source'] == SOURCE and amd['control_source'] == '867b31fcb3bee9a7b092e74641e30053fe1bb27a'
    assert amd['execution_source'] == 'a82aee095d4ed79167e7469ddce22b6a349d2725'
    assert amd['hardware']['cpu_model'] == 'AMD EPYC 7763 64-Core Processor'
    assert amd['qualification_status'] == 'passed' and amd['all_complete'] and amd['all_equal_complete_work']
    assert (amd['planned_ticks_per_process'], amd['cut_before_tick'], amd['native_budget_seconds'], amd['process_watchdog_seconds']) == (49152, 32768, 600, 1800)
    assert amd['workers'] == [1, 2, 4, 6] and amd['allocations_executed'] == 1
    assert not amd['ordinary_tail_requirement_claimed'] and not amd['early_cut_requirement_claimed'] and not amd['further_allocation_authorized']
    matched = []
    for family in summary['matched_botanical']:
        identity = 'matched-' + family['groups'][0]['case']
        raw = family['artifact']
        largest = identity == 'matched-botanical-forest-8192x1024'
        if largest:
            # The unchanged admission reducer deliberately short-circuits a
            # failed job before assigning successful producer artifacts.
            assert by_id[identity]['selected_observation']['artifacts'] == []
            original = next(a for a in snapshot['artifacts']['artifacts'] if a['id'] == raw['artifact_id'])
            assert original['workflow_run']['head_sha'] == SOURCE and original['workflow_run']['id'] == 47066389080
            selected = original
        else:
            selected = by_id[identity]['selected_observation']['artifacts'][0]
        assert (selected['id'], selected['size_in_bytes'], selected['digest']) == (raw['artifact_id'], raw['archive_bytes'], 'sha256:' + raw['archive_sha256'])
        for group in family['groups']:
            complete = not largest or group['requested_workers'] in (4, 6)
            assert group['complete_full_window_population'] is complete
            assert group['equal_complete_non_time_work_rows'] is complete
            assert group['qualified_comparison'] is complete
            assert all(r['native_budget_seconds'] == 600 and r['wall_timeout_seconds'] == 1800 for r in group['observations'])
            if not complete:
                assert not group['speedups']
                assert group['equal_common_prefix_non_time_work_rows']
                assert group['common_completed_prefix_ticks'] == {1: 5815, 2: 16513}[group['requested_workers']]
            if largest:
                for run in group['observations']:
                    if run['role'] == 'candidate':
                        assert run['complete'] and run['completed_raw_ticks'] == 32768
                        assert run['summary']['final_flora'] == 812661
                        assert run['native_seconds_from_tick_rows'] < 600
                    elif not complete:
                        assert run['returncode'] == 2 and not run['complete'] and run['completed_raw_ticks'] < 32768
                        assert 600 <= run['native_seconds_from_tick_rows'] < 601
        matched.append({'requirement': identity, 'artifact_id': selected['id'], 'status': by_id[identity]['status']})
    assert len(matched) == 7

    causal = read(DIRECTORY / 'historical-causal-reread/reread.json')
    custody = read(DIRECTORY / 'historical-causal-reread/raw-custody.json')
    assert causal['reviewed_for_implementation'] == SOURCE and causal['selected_historical_source'] == '6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b'
    assert causal['historical_observer_source'] == '4b442c2cef94cd9b9cfb892ac838e5eaf7965203'
    assert (causal['original_run'], causal['original_attempt'], causal['original_rows'], causal['original_native_intervals'], causal['original_raw_members']) == (47016308236, 1, 192, 24576, 1827)
    assert causal['new_native_executions'] == 0 and not causal['amd_hosts'] and not causal['runtime_publication']
    parts = []
    for item in custody['parts']:
        path = DIRECTORY / 'historical-causal-reread' / item['name']
        # The evidence worktree intentionally leaves retained binary parts
        # sparse. Read their committed Git objects without materializing them.
        data = path.read_bytes() if path.is_file() else subprocess.check_output(
            ['git', 'show', evidence_head + ':' + path.relative_to(EVIDENCE).as_posix()], cwd=EVIDENCE)
        assert len(data) == item['bytes'] and sha(data) == item['sha256']
        parts.append(data)
    packed = b''.join(parts)
    assert len(packed) == custody['archive_bytes'] and sha(packed) == custody['archive_sha256']
    checked_zip_members = 0
    with tarfile.open(fileobj=io.BytesIO(packed), mode='r:xz') as archive:
        assert set(archive.getnames()) == set(custody['files'])
        for member in archive:
            data = archive.extractfile(member).read(); item = custody['files'][member.name]
            assert len(data) == item['bytes'] and sha(data) == item['sha256']
            if member.name.endswith('.zip'):
                replica = next(r for r in causal['replicas'] if r['original_artifact']['id'] == int(member.name[:-4]))
                assert sha(data) == replica['original_artifact']['sha256']
                assert replica['status'] == 'passed' and not replica['new_native_execution_performed']
                with zipfile.ZipFile(io.BytesIO(data)) as original:
                    assert len(original.namelist()) == len(set(original.namelist()))
                    for inner in original.infolist():
                        if not inner.is_dir():
                            assert len(original.read(inner)) == inner.file_size
                            checked_zip_members += 1
    assert checked_zip_members == 1827
    c9 = read(DIRECTORY / 'restored-c9-byte-review.json')
    assert c9['reviewed_for_implementation'] == SOURCE
    assert c9['historical_native_source'] == 'c9d44c90f96dcae722459143c176b93ca241d083'
    assert c9['historical_native_public_alias'] == '6a1bc90879eeeb3e7f29f0c3b33af857f622c1b3'
    assert c9['native_processes_executed_by_this_review'] == 0 and not c9['experiment_selected']
    assert len(c9['verified_git_blobs']) == 7 and len(c9['verified_raw_members']) == 95
    c9_archive = None
    for name, item in c9['verified_git_blobs'].items():
        data = subprocess.check_output(['git', 'show', c9['historical_evidence_commit'] + ':' + name], cwd=ROOT)
        assert len(data) == item['bytes'] and sha(data) == item['sha256']
        assert subprocess.check_output(['git', 'rev-parse', c9['historical_evidence_commit'] + ':' + name], cwd=ROOT, text=True).strip() == item['git_blob']
        if name.endswith('raw-evidence.tar.gz'):
            c9_archive = data
    with tarfile.open(fileobj=io.BytesIO(c9_archive), mode='r:gz') as archive:
        members = [m for m in archive if m.isfile()]
        assert {m.name for m in members} == set(c9['verified_raw_members'])
        for member in members:
            data = archive.extractfile(member).read(); item = c9['verified_raw_members'][member.name]
            assert len(data) == item['bytes'] and sha(data) == item['sha256']
    for identity in ('independent-intel-tail-causal-byte-review', 'restored-c9-unselected-evidence-custody'):
        assert by_id[identity]['status'] == 'passed' and not by_id[identity]['required_for_hosted_admission']
        assert 'Zero new native execution' in by_id[identity]['reason'] or 'zero new native execution' in by_id[identity]['reason']

    result = {
        'schema': 'cybersand.material-closure-003.independent-checkpoint-review.v1',
        'status': 'passed', 'source_commit': SOURCE, 'observed_at': snapshot['observed_at'],
        'evidence_git_head_used_for_sparse_binary_parts': evidence_head,
        'reviewer_sha256': sha(Path(__file__).read_bytes()), 'frozen_reducer_sha256': reducers,
        'derived_from_executed_1113_reviewer_sha256': BASE_REVIEWER_SHA256,
        'job_count': snapshot['jobs']['total_count'], 'artifact_count': snapshot['artifacts']['total_count'],
        'actual_run_status': snapshot['run']['status'], 'actual_run_conclusion': snapshot['run']['conclusion'],
        'terminal_run_required': args.require_terminal_run, 'register_metadata': metadata,
        'original_expanded_review_metadata': original_review_metadata,
        'independent_augmentation_review': annotation_review,
        'input_files': inputs, 'referenced_local_evidence': linked,
        'requirement_count': 45, 'mandatory_requirement_count': 37,
        'status_counts': counts, 'blocking_requirements': blockers,
        'historical_blocking_requirements': historical['blocking_requirements'],
        'base_execution_reduction_reproduced_exactly': True,
        'bare_publisher_input_has_no_review_annotations': True,
        'closure_core_reproduced_exactly': True,
        'original_rows_and_scopes_preserved_exactly': True,
        'historical_optional_native_execution_passes_transferred': False,
        'historical_causal_original_zip_members_reread': checked_zip_members,
        'historical_c9_git_blobs_rehashed': 7, 'historical_c9_raw_members_rehashed': 95,
        'matched_original_artifact_identity_checks': matched,
        'largest_partial_control_groups_remain_failed': [1, 2],
        'largest_complete_control_groups_remain_separate': [4, 6],
        'largest_main_timed_population_is_not_amd_coverage': True,
        'original_600_native_and_1800_wall_timing_budgets_preserved': True,
        'amd_late_cut_renewal_does_not_replace_tail_or_early_cut': True,
        'prior_checkpoint_dispositions_not_transferred': True,
        'native_processes_executed_by_this_review': 0,
        'limitations': [
            'This review applies only to the recorded snapshot and exact input bytes; later observations require another reduction.',
            'Historical archive bytes were reread, but their native timing remains attributed to original6571/observer4b442 and the unselectedc9 sources.',
            'Native performance and exactness statistics retain the previously independently authenticated complete raw reviews; this checkpoint review is not another native execution.',
            'Compact-package qualification remains additional to the preserved original45 requirements.',
        ],
    }
    OUTPUT.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'status': 'passed', 'requirements': len(rows), 'blockers': len(blockers), 'output': str(OUTPUT)}))


if __name__ == '__main__':
    main()
