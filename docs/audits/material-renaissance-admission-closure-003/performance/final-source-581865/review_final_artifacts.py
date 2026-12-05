"""Independent read-only review of actual final-campaign ZIP members."""
import argparse
import csv
import functools
import gzip
import hashlib
import io
import json
import math
import os
from pathlib import Path, PurePosixPath
import statistics
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(os.environ.get('CYBERSAND_REVIEW_ROOT', '/workspace/scratch/53dd52080383/cybersand')).resolve()
SOURCE = '58186571629d0eba0cd9616b14b04b60921c77a5'
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import timing
sys.path.insert(0, str(ROOT / 'tools/material_renaissance'))
import benchmark


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


@functools.lru_cache(maxsize=None)
def git_bytes(commit, path):
    return subprocess.check_output(['git', 'show', commit + ':' + path], cwd=ROOT)


def git(*args):
    return subprocess.check_output(['git', *args], cwd=ROOT, text=True).strip()


def verify_sources(report):
    sources = report['source_inputs']
    assert sources['candidate']['commit'] == SOURCE
    result = {}
    for role in ('control', 'candidate'):
        s = sources[role]
        assert not s['dirty']
        assert s['tree'] == git('rev-parse', s['commit'] + '^{tree}')
        paths = git('ls-tree', '-r', '--name-only', s['commit'], '--', 'native/include', 'native/src').splitlines()
        paths = [p for p in paths if Path(p).suffix in ('.hpp', '.h', '.cpp', '.inc')]
        assert set(paths) == set(s['inputs']), ('incomplete native input inventory', role)
        assert all(sha(git_bytes(s['commit'], p)) == s['inputs'][p] for p in paths)
        assert sha(json.dumps(s['inputs'], sort_keys=True).encode()) == s['native_inputs_sha256']
        b = report['builds'][role]
        assert b['source'] == s
        assert b['apparatus_sha256'] == sources['apparatus_sha256']
        assert b['apparatus'] == sources['apparatus_path']
        assert all(p['returncode'] == 0 for p in b['processes'])
        result[role] = {'commit': s['commit'], 'tree': s['tree'],
                        'native_input_files': len(paths), 'native_inputs_sha256': s['native_inputs_sha256'],
                        'recorded_binary_sha256': b['binary_sha256'], 'compiler': b['compiler'], 'flags': b['flags']}
    assert sources['apparatus_sha256'] == sha(git_bytes(SOURCE, sources['apparatus_path']))
    for key in ('compiler', 'flags', 'sanitizers', 'static_msvc_runtime', 'apparatus_sha256'):
        assert report['builds']['control'][key] == report['builds']['candidate'][key], key
    result['apparatus'] = {'path': sources['apparatus_path'], 'sha256': sources['apparatus_sha256']}
    result['binary_scope'] = 'Build receipt binary hashes retained; this artifact need not contain executable bytes.'
    return result


def verify_review_inputs():
    paths = ('tools/megaflora_performance/compare.py', 'tools/megaflora_performance/timing.py',
             'tools/material_renaissance/benchmark.py')
    result = {}
    for path in paths:
        raw = (ROOT / path).read_bytes()
        assert raw == git_bytes(SOURCE, path), ('review helper differs from final source', path)
        result[path] = sha(raw)
    return result


def verify_archive_custody(archive):
    path = archive.parent / 'download-receipt.json'
    receipt = json.loads(path.read_text())
    assert receipt['source'] == SOURCE and receipt['run_id'] == 47066389080 and receipt['run_attempt'] == 1
    assert receipt['artifact']['workflow_run']['head_sha'] == SOURCE
    assert receipt['artifact']['workflow_run']['id'] == 47066389080
    assert archive.stat().st_size == receipt['archive_bytes'] == receipt['artifact']['size_in_bytes']
    actual = sha(archive.read_bytes())
    assert actual == receipt['archive_sha256'] == receipt['artifact']['digest'].split(':')[1]
    with zipfile.ZipFile(archive) as z:
        assert {n for n in z.namelist() if not n.endswith('/')} == set(receipt['members'])
    return {'artifact_id': receipt['artifact']['id'], 'artifact_name': receipt['artifact']['name'],
            'archive_sha256': actual, 'archive_bytes': archive.stat().st_size,
            'download_receipt_sha256': sha(path.read_bytes()), 'archive_members': len(receipt['members'])}


def verify_archived_sources(z, report, report_member):
    prefix = report_member.rsplit('/', 1)[0] + '/' if '/' in report_member else ''
    checked = {}
    for role in ('control', 'candidate'):
        source = report['source_inputs'][role]
        stage = prefix + source['snapshot_path'] + '/'
        members = {n for n in z.namelist() if n.startswith(stage)}
        if not members:
            checked[role] = {'archived_source_payload_present': False,
                             'scope': 'Declared complete native input inventory independently checked against Git.'}
            continue
        for path, expected in source['inputs'].items():
            assert stage + path in members and sha(z.read(stage + path)) == expected
        app = stage + report['source_inputs']['apparatus_path']
        assert sha(z.read(app)) == report['source_inputs']['apparatus_sha256']
        checked[role] = {'archived_source_payload_present': True,
                         'native_files_verified': len(source['inputs']), 'apparatus_verified': True}
    return checked


def member_for_log(names, path):
    normalized = path.replace('\\', '/')
    while '//' in normalized:
        normalized = normalized.replace('//', '/')
    matches = [n for n in names if normalized.endswith('/' + n)]
    assert matches, ('missing execution log', path)
    return max(matches, key=len)


def verify_log(z, process):
    member = member_for_log(z.namelist(), process['log'])
    assert sha(z.read(member)) == process['log_sha256']
    return member


def verify_timing_inventory(z):
    manifests = [n for n in z.namelist() if n.endswith('/raw-inventory.json')]
    count = 0
    total = 0
    for name in manifests:
        base = PurePosixPath(name).parent
        inventory = json.loads(z.read(name))
        assert len({r['path'] for r in inventory}) == len(inventory)
        for row in inventory:
            assert PurePosixPath(row['retained_as']).name == row['retained_as']
            packed = z.read(str(base / row['retained_as']))
            assert sha(packed) == row['retained_sha256']
            raw = gzip.decompress(packed)
            assert len(raw) == row['bytes'] and sha(raw) == row['sha256']
            count += 1
            total += len(raw)
    return {'manifests': len(manifests), 'original_members': count, 'original_bytes': total}


def rows(z, member):
    raw = z.read(member)
    if member.endswith('.gz'):
        raw = gzip.decompress(raw)
    return list(csv.DictReader(io.StringIO(raw.decode())))


def reread_timing(archive):
    with zipfile.ZipFile(archive) as z:
        report = json.loads(z.read('report.json'))
        source = verify_sources(report)
        source['archived_payload'] = verify_archived_sources(z, report, 'report.json')
        assert report['native_budget_seconds'] == 600
        assert report['abba_blocks'] == 1
        assert report['workers'] == [1, 2, 4, 6]
        for build in report['builds'].values():
            for p in build['processes']:
                verify_log(z, p)
        custody = verify_timing_inventory(z)
        groups = []
        for group in report['groups']:
            assert len(group['runs']) == 4
            assert [(r['sequence'], r['role']) for r in group['runs']] == list(enumerate(('control', 'candidate', 'candidate', 'control')))
            all_work = []
            observations = []
            for run in group['runs']:
                process = run['process']
                verify_log(z, process)
                cmd = process['command']
                assert cmd[cmd.index('--seconds') + 1] == '600'
                assert cmd[cmd.index('--source-label') + 1] == report['source_inputs'][run['role']]['commit']
                assert cmd[cmd.index('--workers') + 1] == str(group['workers'])
                prefix = f"runs/{group['case']}-w{group['workers']}/{run['sequence']}-{run['role']}/{group['case']}"
                members = [n for n in z.namelist() if n.startswith(prefix + '/')]
                with tempfile.TemporaryDirectory(prefix='matched-read-', dir=archive.parent) as directory:
                    d = Path(directory)
                    for name in members:
                        path = d / PurePosixPath(name).name
                        path.write_bytes(z.read(name))
                    fresh = timing.analyze(d)
                fresh['directory'] = run['result']['directory']
                assert fresh == run['result'], ('raw reduction differs', group['case'], group['workers'], run['sequence'])
                tick_member = prefix + '/ticks.csv.gz'
                tick_rows = rows(z, tick_member) if tick_member in z.namelist() else []
                if tick_rows:
                    assert [int(r['tick']) for r in tick_rows] == list(range(1, len(tick_rows) + 1))
                    work = [{k: v for k, v in r.items() if k not in ('native_ns', 'observed_workers')} for r in tick_rows]
                else:
                    work = []
                all_work.append(work)
                observations.append({
                    'role': run['role'], 'sequence': run['sequence'], 'returncode': process['returncode'],
                    'wall_seconds': process['wall_seconds'], 'wall_timeout_seconds': process['timeout_seconds'],
                    'native_budget_seconds': 600, 'complete': fresh['complete'],
                    'completed_raw_ticks': len(tick_rows),
                    'observed_worker_population': sorted({int(r['observed_workers']) for r in tick_rows}),
                    'native_seconds_from_tick_rows': sum(int(r['native_ns']) for r in tick_rows) / 1e9,
                    'peak_process_rss_bytes': process.get('peak_process_rss_bytes'),
                    'phases': {k: fresh.get(k) for k in ('all', 'active', 'rest', 'rest_nonwrap', 'rest_epoch_wraps')},
                    'damage': fresh.get('damage'), 'summary': fresh.get('summary'),
                    'raw_work_sha256': sha(json.dumps(work, sort_keys=True).encode())})
            fresh_group = timing.compare_group(group['runs'])
            for key, value in fresh_group.items():
                assert group[key] == value, ('group reduction differs', group['case'], group['workers'], key)
            complete = all(r['result']['complete'] and r['process']['returncode'] == 0 for r in group['runs'])
            # Partial populations retain exact common-prefix evidence without substituting a complete ratio.
            common = min(map(len, all_work))
            equal_prefix = all(w[:common] == all_work[0][:common] for w in all_work)
            groups.append({'case': group['case'], 'requested_workers': group['workers'],
                           'qualified_comparison': group['qualified_comparison'],
                           'complete_full_window_population': complete,
                           'equal_complete_non_time_work_rows': complete and equal_prefix,
                           'common_completed_prefix_ticks': common,
                           'equal_common_prefix_non_time_work_rows': equal_prefix,
                           'speedups': group['speedups'], 'damage_speedups': group.get('damage_speedups', {}),
                           'failures': group['failures'], 'observations': observations})
        result = {'schema': 'cybersand.material-closure-003.independent-final-matched-review.v1',
                  'source': SOURCE, 'run_id': 47066389080, 'run_attempt': 1,
                  'archive_sha256': sha(archive.read_bytes()), 'raw_report_sha256': sha(z.read('report.json')),
                  'observed_original_status': report['status'], 'hardware': report['hardware'],
                  'source_identity': source, 'raw_custody': custody,
                  'groups': groups, 'review_status': 'passed',
                  'qualification_status': 'passed' if all(g['qualified_comparison'] for g in groups) else 'incomplete-or-failed',
                  'timing_reader_source_sha256': sha(git_bytes(SOURCE, 'tools/megaflora_performance/timing.py')),
                  'reviewer_sha256': sha(Path(__file__).read_bytes()),
                  'scope': 'Fresh final-source raw artifact reread. Diagnostic snapshots and timed performance are separate; original 600-second budget retained. No predecessor pass transfer.'}
        return result


def reread_exact(archive, report_member):
    with zipfile.ZipFile(archive) as z:
        report = json.loads(z.read(report_member))
        source = verify_sources(report)
        source['archived_payload'] = verify_archived_sources(z, report, report_member)
        report_prefix = report_member.rsplit('/', 1)[0] if '/' in report_member else ''
        for role in ('control', 'candidate'):
            expected = (report_prefix + '/' if report_prefix else '') + 'build/' + role + '/trajectory'
            matches = [n for n in z.namelist() if n in (expected, expected + '.exe')]
            if matches:
                assert len(matches) == 1
                assert sha(z.read(matches[0])) == report['builds'][role]['binary_sha256']
                source[role]['actual_archived_binary_member'] = matches[0]
                source[role]['actual_archived_binary_sha256'] = sha(z.read(matches[0]))
        inspected = {}
        for build in report['builds'].values():
            for p in build['processes']:
                verify_log(z, p)
        for process in report['processes']:
            verify_log(z, process)
            assert process['returncode'] == 0
        expected_cases = timing.compare.matrix(report['full_matrix'], None, None)
        expected_keys = {(role, f'{scene}-c{chunk}-w{workers}') for scene, workers, chunk in expected_cases
                         for role in ('control', 'candidate')}
        actual_keys = [(p['role'], p['case']) for p in report['processes']]
        assert len(actual_keys) == len(expected_keys) and set(actual_keys) == expected_keys

        def inspect(path):
            member = member_for_log(z.namelist(), path + '/summary.json')
            prefix = member.rsplit('/', 1)[0]
            if prefix in inspected:
                return inspected[prefix]
            summary = json.loads(z.read(member))
            trace = rows(z, prefix + '/trace.csv')
            inventory = json.loads(z.read(prefix + '/snapshot-inventory.json'))
            ticks = [int(r['tick']) for r in trace]
            assert ticks and ticks[0] == 0 and ticks[-1] == summary['ticks']
            assert len(trace) == summary['observations'] and ticks == sorted(set(ticks))
            required = {0, summary['ticks'], *range(summary['trace_every'], summary['ticks'] + 1, summary['trace_every'])}
            required.update(t for t in (1, 254, 255, 256, 257, 509, 510, 511, 640, 671, 704, 832, 833, 900, 901) if t <= summary['ticks'])
            assert required.issubset(ticks)
            assert all(r['restored_physical_equal'] == '1' for r in trace)
            assert summary['ticks'] < 832 or summary['restored_continuation']
            for suffix in ('.cells', '.cyps'):
                assert 'tick-0' + suffix in inventory and f"tick-{summary['ticks']}{suffix}" in inventory
            for name, item in inventory.items():
                assert PurePosixPath(item['retained_as']).name == item['retained_as']
                packed = z.read(prefix + '/' + item['retained_as'])
                assert sha(packed) == item['retained_sha256']
                raw = gzip.decompress(packed)
                assert len(raw) == item['bytes'] and sha(raw) == item['sha256']
            inspected[prefix] = (summary, trace, inventory, prefix)
            return inspected[prefix]

        pairs = []
        format_counts = {}
        for kind in ('comparisons', 'worker_parity'):
            for recorded in report[kind]:
                a, at, ai, ap = inspect(recorded['control'])
                b, bt, bi, bp = inspect(recorded['candidate'])
                for key in ('scenario', 'chunk_size', 'ticks', 'trace_every', 'observations'):
                    assert a[key] == b[key]
                if kind == 'comparisons':
                    assert a['workers'] == b['workers']
                assert len(at) == len(bt) == recorded['observations']
                semantic = ('tick', 'event', 'physical_hash', 'content_hash', 'restored_physical_equal')
                work = ('visited_cells', 'moved_cells', 'active_blocks', 'scheduled_cores')
                assert all(all(x[k] == y[k] for k in semantic) for x, y in zip(at, bt))
                equal_work = all(all(x[k] == y[k] for k in work) for x, y in zip(at, bt))
                assert equal_work == recorded['equal_observed_work']
                assert set(ai) == set(bi) and len(ai) == recorded['snapshot_files']
                for name in ai:
                    left = gzip.decompress(z.read(ap + '/' + ai[name]['retained_as']))
                    right = gzip.decompress(z.read(bp + '/' + bi[name]['retained_as']))
                    assert left == right, (kind, name)
                    suffix = PurePosixPath(name).suffix
                    format_counts[suffix] = format_counts.get(suffix, 0) + 1
                assert recorded['passed'] and not recorded['semantic_mismatches'] and not recorded['byte_mismatches']
                pairs.append({'kind': kind, 'left': ap, 'right': bp,
                              'trace_pairs': len(at), 'literal_pairs': len(ai),
                              'equal_observed_work': equal_work})
        populations = []
        for summary, trace, inventory, prefix in inspected.values():
            populations.append({'path': prefix, 'scenario': summary['scenario'],
                                'requested_workers': summary['workers'], 'chunk_size': summary['chunk_size'],
                                'ticks': summary['ticks'], 'observations': len(trace),
                                'observed_worker_population': sorted({int(r['observed_workers']) for r in trace})
                                if trace and 'observed_workers' in trace[0] else None})
        expected_processes = 80 if report['full_matrix'] else 32
        assert not report['development_subset'] and len(report['processes']) == expected_processes
        assert len(inspected) == expected_processes
        assert len(report['comparisons']) == (40 if report['full_matrix'] else 16)
        assert len(report['worker_parity']) == (60 if report['full_matrix'] else 16)
        assert sum(p['literal_pairs'] for p in pairs) == (2700 if report['full_matrix'] else 864)
        assert sum(p['trace_pairs'] for p in pairs) == (27400 if report['full_matrix'] else 2688)
        result = {'schema': 'cybersand.material-closure-003.independent-final-exactness.v1',
                  'source': SOURCE, 'run_id': 47066389080, 'run_attempt': 1,
                  'archive_sha256': sha(archive.read_bytes()), 'report_member': report_member,
                  'raw_report_sha256': sha(z.read(report_member)),
                  'source_identity': source, 'status': 'passed', 'sanitizers': report['sanitizers'],
                  'platform': report['platform'], 'logical_cpus': report['logical_cpus'],
                  'cpu_affinity': report['cpu_affinity'], 'cpu_model': 'Not reported in this exactness artifact',
                  'full_matrix': report['full_matrix'], 'processes': len(report['processes']),
                  'source_comparisons': len(report['comparisons']), 'worker_comparisons': len(report['worker_parity']),
                  'literal_pairs': sum(p['literal_pairs'] for p in pairs),
                  'literal_pairs_by_format': format_counts,
                  'trace_pairs': sum(p['trace_pairs'] for p in pairs),
                  'all_equal_observed_work': all(p['equal_observed_work'] for p in pairs),
                  'pairs': pairs, 'populations': populations,
                  'reviewer_sha256': sha(Path(__file__).read_bytes()),
                  'scope': 'Actual final-source original decompressed bytes and complete intermediate semantic traces independently compared. Diagnostic times are not performance evidence.'}
        return result


def reread_native_qualification(archive, report_member):
    with zipfile.ZipFile(archive) as z:
        report = json.loads(z.read(report_member))
        assert report['source'] == SOURCE and not report['tracked_source_dirty']
        assert report['source_tree'] == git('rev-parse', SOURCE + '^{tree}')
        prefixes = ('native/include', 'native/src', 'native/tests', 'native/bench',
                    'godot/native_extension', 'tools/megaflora', 'tools/megaflora002')
        paths = git('ls-tree', '-r', '--name-only', SOURCE, '--', *prefixes).splitlines()
        expected = {p for p in paths if Path(p).suffix in ('.hpp', '.cpp', '.inc', '.h', '.py')}
        inputs = {p.replace('\\', '/'): h for p, h in report['inputs'].items()}
        assert set(inputs) == expected
        assert all(sha(git_bytes(SOURCE, p)) == h for p, h in inputs.items())
        prefix = report_member.rsplit('/', 1)[0]
        actual_tests = []
        for p in report['processes']:
            log = z.read(prefix + '/' + p['name'] + '.log')
            assert sha(log) == p['log_sha256'] and p['returncode'] == 0
            if p['name'].startswith('run-'):
                actual_tests.append({'name': p['name'][4:], 'returncode': 0,
                                     'timeout_seconds': p['timeout_seconds'], 'wall_seconds': p['seconds'],
                                     'log_sha256': p['log_sha256'], 'log': log.decode(errors='replace')})
        expected_tests = [
            'test_megaflora_woody_planner', 'test_megaflora_colony_plans', 'test_megaflora_fungal_planner',
            'test_megaflora', 'test_megaflora_woody', 'test_megaflora_colonies', 'test_megaflora_fungal',
            'test_material_renaissance_living', 'material_renaissance002_living_tests',
            'test_megaflora002_state', 'test_botanical_cache_mutations', 'test_botanical_cache_residency',
            'test_botanical_noop_cache', 'test_material_convergence_prepared', 'test_workbench_extent',
            'test_material_renaissance_quality', 'test_material_renaissance_exotic',
            'test_material_renaissance_persistence', 'material_renaissance002_artistic_tests']
        assert [r['name'] for r in actual_tests] == expected_tests
        for p, h in report['native_capture_png_sha256'].items():
            assert sha(z.read(prefix + '/' + p.replace('\\', '/'))) == h
        assert report['status'] == 'PASS'
        return {'schema': 'cybersand.material-closure-003.independent-final-native-regressions.v1',
                'source': SOURCE, 'run_id': 47066389080, 'run_attempt': 1,
                'archive_sha256': sha(archive.read_bytes()), 'report_member': report_member,
                'report_sha256': sha(z.read(report_member)), 'status': 'passed',
                'compiler': report['compiler_identity'], 'platform': report['platform'],
                'native_inputs_checked': len(inputs), 'source_tree': report['source_tree'],
                'sanitizers': report['sanitizers'], 'verify_local_reads': report['verify_local_reads'],
                'scale_profile': report['scale_profile'],
                'executed_native_test_count': len(actual_tests), 'actual_test_runs': actual_tests,
                'build_process_count': len(report['processes']) - len(actual_tests),
                'native_png_captures_verified': len(report['native_capture_png_sha256']),
                'recorded_binary_hashes': report['binaries'],
                'reviewer_sha256': sha(Path(__file__).read_bytes()),
                'scope': '19 actual final-source native regressions; gallery and scale executables built separately without claiming their execution in this receipt.'}


def reread_ordinary(archive, expected_source=SOURCE):
    with zipfile.ZipFile(archive) as z:
        report = json.loads(z.read('performance.json'))
        raw = [json.loads(line) for line in z.read('performance.runs.jsonl').splitlines()]
        assert report['candidate_source'] == expected_source
        assert report['baseline_source'] == benchmark.BASELINE_SOURCE
        assert z.read('candidate-source.txt').decode().strip() == expected_source
        assert z.read('accepted-source.txt').decode().strip() == benchmark.BASELINE_SOURCE
        config = report['configuration']
        assert config == {'sizes': [512, 1024, 2048], 'workers': [1, 4], 'repeats': 3,
                          'ticks': 128, 'sparse_ticks': 4096, 'warmup': 32, 'mature_warmup': 1024, 'seed': 807}
        assert report['registration']['minimum_median_throughput_retention'] == .95
        assert report['registration']['tail_review_ratio'] == 1.10
        scenes = benchmark.UNCHANGED + benchmark.NEW
        expected = []
        for scene in scenes:
            for side in config['sizes']:
                for workers in config['workers']:
                    for repeat in range(3):
                        roles = ('baseline', 'candidate') if repeat % 2 == 0 else ('candidate', 'baseline')
                        if scene in benchmark.NEW:
                            roles = ('candidate',)
                        expected.extend((scene, side, workers, repeat, role) for role in roles)
        observed = [(r['scene'], r['side'], r['workers'], r['repeat'], r['role']) for r in raw]
        assert observed == expected
        for r in raw:
            ticks = 4096 if r['scene'] == 'sparse_rest' else 128
            warmup = 1024 if r['scene'] == 'mature_ecology' else 32
            assert r['semantic_ticks'] == ticks and r['warmup_ticks'] == warmup and r['seed'] == 807
            assert r['first_tick'] == warmup and r['last_tick'] == warmup + ticks
            values = r['tick_ms']
            assert len(values) == ticks and all(math.isfinite(v) and v >= 0 for v in values)
            assert math.isclose(r['elapsed_ms'], sum(values), rel_tol=1e-9, abs_tol=1e-9)
            assert math.isclose(r['ticks_per_second'], ticks * 1000 / sum(values), rel_tol=1e-9)
            ordered = sorted(values)
            for key, q in (('median_tick_ms', .5), ('p95_tick_ms', .95), ('p99_tick_ms', .99)):
                assert math.isclose(r[key], ordered[math.ceil(q * ticks) - 1], rel_tol=1e-9)
            assert math.isclose(r['maximum_tick_ms'], max(values), rel_tol=1e-9)
            command = r['command']
            for key, value in (('--scene', r['scene']), ('--size', str(r['side'])), ('--workers', str(r['workers'])),
                               ('--ticks', str(ticks)), ('--warmup', str(warmup)), ('--seed', '807')):
                assert command[command.index(key) + 1] == value
        groups = []
        equal_keys = ('setup_tuple_digest', 'final_tuple_digest', 'visited_cells', 'moved_cells',
                      'scheduled_cores', 'water_quantity', 'semantic_ticks', 'first_tick', 'last_tick')
        assert len(report['groups']) == 24
        for recorded in report['groups']:
            group = [r for r in raw if all(r[k] == recorded[k] for k in ('scene', 'side', 'workers'))]
            fresh = benchmark.reduce_group(recorded['scene'], recorded['side'], recorded['workers'], group)
            assert fresh == recorded
            equal_work = all(len({r[k] for r in group}) == 1 for k in equal_keys)
            if recorded['unchanged_default_workload']:
                assert equal_work
            samples = {role: [{k: r[k] for k in ('repeat', 'ticks_per_second', 'median_tick_ms',
                                                   'p95_tick_ms', 'p99_tick_ms', 'maximum_tick_ms',
                                                   'peak_process_rss_bytes', 'observed_workers',
                                                   'hardware_threads', 'visited_cells', 'moved_cells',
                                                   'scheduled_cores', 'water_quantity')}
                              for r in group if r['role'] == role]
                       for role in ('baseline', 'candidate') if any(r['role'] == role for r in group)}
            groups.append({**fresh, 'per_repeat': samples, 'equal_counted_work_and_state': equal_work,
                           'epoch_wrap_ticks': [tick for tick in range(group[0]['first_tick'] + 1, group[0]['last_tick'] + 1)
                                                if tick > 1 and (tick - 1) % 255 == 0],
                           'worst_observed_tick_ms': max(r['maximum_tick_ms'] for r in group)})
        parity = []
        for scene in scenes:
            for side in config['sizes']:
                gs = [g for g in groups if g['scene'] == scene and g['side'] == side]
                parity.append({'scene': scene, 'side': side,
                               'pass': len({g['candidate']['final_tuple_digest'] for g in gs}) == 1})
        assert parity == report['candidate_worker_parity']
        unchanged = [g for g in groups if g['unchanged_default_workload']]
        numeric = (all(p['pass'] for p in parity) and
                   all(g['median_throughput_gate_pass'] and g['tuple_identity_pass'] for g in unchanged))
        tails = any(g['tail_review_required'] for g in unchanged)
        assert report['completed'] and report['registered_coverage_complete']
        assert numeric == report['mandatory_numeric_and_identity_gates_pass']
        assert tails == report['tail_review_required']
        return {'schema': 'cybersand.material-closure-003.independent-final-ordinary.v1',
                'source': expected_source, 'run_id': 47066389080 if expected_source == SOURCE else 47004333542,
                'run_attempt': 1, 'archive_sha256': sha(archive.read_bytes()),
                'raw_report_sha256': sha(z.read('performance.json')),
                'raw_intervals_sha256': sha(z.read('performance.runs.jsonl')),
                'status': 'passed-independent-reread', 'original_disposition': report['disposition'],
                'hardware': report['hardware'], 'compiler_description': report['compiler_description'],
                'processes': len(raw), 'original_intervals': sum(len(r['tick_ms']) for r in raw),
                'groups': groups, 'candidate_worker_parity': parity,
                'median_floor_met': numeric, 'tail_review_required': tails,
                'minimum_ordinary_median_retention': min(g['throughput_retention'] for g in unchanged),
                'maximum_ordinary_p99_ratio': max(g['p99_tail_ratio'] for g in unchanged),
                'original_adverse_cpu_observed': report['hardware']['cpu_model'] == 'AMD EPYC 7763 64-Core Processor',
                'recorded_executables': report['executables'],
                'reviewer_sha256': sha(Path(__file__).read_bytes()),
                'scope': 'Every original repeat, interval, percentile and worker population retained. A different host cannot close the historical original-adverse-AMD requirement by itself.'}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('kind', choices=['timing', 'exact', 'qualification', 'ordinary'])
    parser.add_argument('archive', type=Path)
    parser.add_argument('--report', default='report.json')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    helpers = verify_review_inputs()
    archive_custody = verify_archive_custody(args.archive)
    if args.kind == 'timing':
        result = reread_timing(args.archive)
        name = 'independent-review.json'
    elif args.kind == 'exact':
        result = reread_exact(args.archive, args.report)
        name = 'independent-exact-review.json'
    elif args.kind == 'qualification':
        result = reread_native_qualification(args.archive, args.report)
        name = 'independent-native-qualification.json'
    else:
        result = reread_ordinary(args.archive)
        name = 'independent-ordinary-review.json'
    out = args.output or args.archive.parent / name
    result['review_helper_inputs'] = helpers
    result['archive_custody'] = archive_custody
    temporary = out.with_suffix(out.suffix + '.partial')
    temporary.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    temporary.replace(out)
    if args.kind == 'exact':
        print(json.dumps({k: result[k] for k in ('status', 'source', 'sanitizers', 'platform', 'full_matrix', 'processes', 'source_comparisons', 'worker_comparisons', 'literal_pairs', 'literal_pairs_by_format', 'trace_pairs', 'all_equal_observed_work')}))
        return
    if args.kind == 'qualification':
        print(json.dumps({k: result[k] for k in ('status', 'source', 'platform', 'native_inputs_checked', 'executed_native_test_count', 'build_process_count', 'native_png_captures_verified')}))
        return
    if args.kind == 'ordinary':
        print(json.dumps({k: result[k] for k in ('status', 'source', 'hardware', 'processes', 'original_intervals', 'original_disposition', 'minimum_ordinary_median_retention', 'maximum_ordinary_p99_ratio', 'tail_review_required')}))
        return
    print(json.dumps({'archive': str(args.archive), 'status': result['review_status'],
                      'qualification': result['qualification_status'], 'hardware': result['hardware'],
                      'groups': [{'case': g['case'], 'workers': g['requested_workers'],
                                  'complete': g['complete_full_window_population'],
                                  'equal_work': g['equal_complete_non_time_work_rows'],
                                  'active_ratio': (g['speedups'].get('active') or {}).get('candidate_over_control'),
                                  'rest_nonwrap_ratio': (g['speedups'].get('rest_nonwrap') or {}).get('candidate_over_control')}
                                 for g in result['groups']]}))


if __name__ == '__main__':
    main()
