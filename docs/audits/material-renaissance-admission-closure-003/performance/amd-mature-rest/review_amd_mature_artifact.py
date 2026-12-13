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
OBSERVER = 'a82aee095d4ed79167e7469ddce22b6a349d2725'
RUN = 47075696474
CONTROL = '867b31fcb3bee9a7b092e74641e30053fe1bb27a'
CASE = 'botanical-rested-cut-recovery-2048x1024'
PROTOCOL = 'MATERIAL-CLOSURE-003-AMD-MATURE-REST-001'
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
    assert receipt['execution_source'] == OBSERVER
    assert receipt['source'] == SOURCE and receipt['run_id'] == 47075696474 and receipt['run_attempt'] == 1
    assert receipt['artifact']['workflow_run']['repository_id'] == 1350077435
    assert receipt['artifact']['workflow_run']['head_repository_id'] == 1350077435
    assert receipt['artifact']['digest'].startswith('sha256:')
    assert receipt['artifact']['workflow_run']['head_sha'] == OBSERVER
    assert receipt['artifact']['workflow_run']['id'] == 47075696474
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
        report = json.loads(z.read('matched/report.json'))
        source = verify_sources(report)
        source['archived_payload'] = verify_archived_sources(z, report, 'matched/report.json')
        for role in ('control', 'candidate'):
            member = 'matched/build/' + role + '/megaflora-scale'
            actual_binary = sha(z.read(member))
            assert actual_binary == report['builds'][role]['binary_sha256']
            assert json.loads(z.read('matched/build/' + role + '/build.json')) == report['builds'][role]
            source[role]['actual_archived_binary_member'] = member
            source[role]['actual_archived_binary_sha256'] = actual_binary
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
                prefix = f"matched/runs/{group['case']}-w{group['workers']}/{run['sequence']}-{run['role']}/{group['case']}"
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
        result = {'schema': 'cybersand.material-closure-003.independent-amd-mature-rest-native.v1',
                  'source': SOURCE, 'run_id': 47075696474, 'run_attempt': 1,
                  'archive_sha256': sha(archive.read_bytes()), 'raw_report_sha256': sha(z.read('matched/report.json')),
                  'observed_original_status': report['status'], 'hardware': report['hardware'],
                  'source_identity': source, 'raw_custody': custody,
                  'groups': groups, 'review_status': 'passed',
                  'qualification_status': 'passed' if all(g['qualified_comparison'] for g in groups) else 'incomplete-or-failed',
                  'timing_reader_source_sha256': sha(git_bytes(SOURCE, 'tools/megaflora_performance/timing.py')),
                  'reviewer_sha256': sha(Path(__file__).read_bytes()),
                  'scope': 'Fresh final-source raw artifact reread. Diagnostic snapshots and timed performance are separate; original 600-second budget retained. No predecessor pass transfer.'}
        return result


def verify_auxiliary(archive):
    import stat
    c = json.loads((archive.parent / 'download-receipt.json').read_text())
    assert c['artifact']['name'] == f'material-closure-003-amd-mature-rest-{OBSERVER}-{RUN}-1'
    with zipfile.ZipFile(archive) as z:
        infos = z.infolist()
        assert len({i.filename for i in infos}) == len(infos)
        for i in infos:
            p = PurePosixPath(i.filename)
            assert not p.is_absolute() and '..' not in p.parts and chr(92) not in i.filename
            assert not stat.S_ISLNK(i.external_attr >> 16)
            if not i.is_dir():
                raw = z.read(i.filename)
                assert len(raw) == c['members'][i.filename]['bytes'] and sha(raw) == c['members'][i.filename]['sha256']
        raw_screen = z.read('host-screen.json'); s = json.loads(raw_screen)
        assert s['protocol'] == PROTOCOL and s['candidate_source'] == SOURCE and s['botanical_control'] == CONTROL
        assert s['execution_source'] == OBSERVER and s['execution_tree'] == git('rev-parse', OBSERVER + '^{tree}')
        assert (s['allocation'], s['maximum_allocations'], s['run_id'], s['run_attempt']) == (1, 4, RUN, 1)
        names = {'tools/megaflora_performance/compare.py', 'tools/megaflora_performance/timing.py', 'native/bench/megaflora_scale.cpp',
                 'tools/material_convergence/amd_mature_rest_plan.json', 'tools/material_convergence/amd_mature_rest_request.json',
                 '.github/workflows/material-amd-mature-rest.yml', 'tools/material_convergence/amd_mature_rest.py',
                 'tools/material_convergence/test_amd_mature_rest.py'}
        assert set(s['execution_inputs']) == names
        for name, expected in s['execution_inputs'].items(): assert sha(git_bytes(OBSERVER, name)) == expected
        for name in ('plan', 'request'):
            assert s[name + '_sha256'] == sha(git_bytes(OBSERVER, 'tools/material_convergence/amd_mature_rest_' + name + '.json'))
        plan = json.loads(git_bytes(OBSERVER, 'tools/material_convergence/amd_mature_rest_plan.json'))
        request = json.loads(git_bytes(OBSERVER, 'tools/material_convergence/amd_mature_rest_request.json'))
        assert request['allocation'] == 1 and request['prior_receipts'] == []
        assert [plan[k] for k in ('case','workers','abba_blocks','planned_ticks','cut_before_tick','native_budget_seconds',
                                 'native_process_watchdog_seconds','job_watchdog_minutes')] == [CASE,[1,2,4,6],1,49152,32768,600,1800,210]
        h = s['hardware']
        assert h['cpu_model'].startswith('AMD ') and h['machine'] == 'x86_64' and h['logical_cpus'] >= 4 and len(set(h['affinity'])) >= 4
        assert s['supported_host'] and s['stop_after_this_allocation']
        assert not s['ordinary_tail_requirement_claimed'] and not s['original_gate_or_budget_changed']
        controls = z.read('controller-controls.log').decode()
        assert 'Ran 13 tests' in controls and '\nOK\n' in controls
        policy = json.loads(z.read('provider-policy.json')); assert policy['status'] == 'passed' and policy['errors'] == []
        e = json.loads(z.read('execution-result.json'))
        assert e['source'] == SOURCE and e['control'] == CONTROL and e['host_screen_sha256'] == sha(raw_screen)
        assert not e['ordinary_tail_requirement_claimed'] and not e['physical_owner_acceptance']
        cmd = e['command']
        for arg, value in (('--candidate-ref', SOURCE), ('--control-ref', CONTROL), ('--case', CASE), ('--blocks', '1')):
            assert cmd[cmd.index(arg) + 1] == value
        assert cmd[cmd.index('--workers') + 1:cmd.index('--workers') + 5] == ['1','2','4','6'] and '--captures' in cmd
        raw_report = z.read('matched/report.json'); assert e['report_sha256'] == sha(raw_report)
        report = json.loads(raw_report)
        assert report['hardware'] == h and report['cases'] == [CASE] and report['source_inputs']['control']['commit'] == CONTROL
        assert [g['workers'] for g in report['groups']] == [1,2,4,6]
        for g in report['groups']:
            assert g['case'] == CASE
            for r in g['runs']:
                assert r['process']['timeout_seconds'] == 1800
                if r['result']['complete']:
                    v = r['result']; assert v['summary']['planned_ticks'] == v['summary']['completed_ticks'] == 49152
                    assert v['damage']['cut_tick'] == 32768 and v['rest_nonwrap']['ticks'] > 0
        return s, e


def bind_controller_qualification(result, execution):
    result['native_population_qualification_status'] = result['qualification_status']
    if execution['status'] == 'completed-original-population' and execution['returncode'] == 0:
        assert result['observed_original_status'] == 'passed'
        assert result['qualification_status'] == 'passed' and all(g['equal_complete_non_time_work_rows'] for g in result['groups'])
    else:
        result['qualification_status'] = 'incomplete-or-failed-controller'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    helpers = verify_review_inputs()
    custody = verify_archive_custody(args.archive)
    screen, execution = verify_auxiliary(args.archive)
    result = reread_timing(args.archive)
    bind_controller_qualification(result, execution)
    result.update(execution_source=OBSERVER, protocol=PROTOCOL, allocation=1, allocations_executed=1,
                  archive_custody=custody, original_host_screen=screen, observed_execution=execution,
                  original_reader_sha256='f1f9e45ac6b5a77de7e033b1d4d32337412994f51437b6b1fb9f2bb83fbca2e8',
                  review_helper_inputs=helpers, ordinary_tail_requirement_claimed=False, physical_owner_acceptance=False,
                  stop_reason='First eligible AMD host; no further allocation permitted regardless of timing outcome.',
                  scope='Independent original-byte reread of separately registered AMD-family mature rest. Exact final native source, original botanical control and original growth/rest/cut budgets retained. No ordinary-tail or biological-regrowth substitution.')
    out = args.output or args.archive.parent / 'independent-review.json'
    temporary = out.with_suffix(out.suffix + '.partial')
    temporary.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    temporary.replace(out)
    print(json.dumps({'review': result['review_status'], 'qualification': result['qualification_status'],
                      'hardware': result['hardware'], 'groups': [{'workers': g['requested_workers'],
                      'complete': g['complete_full_window_population'], 'equal_work': g['equal_complete_non_time_work_rows'],
                      'active_ratio': (g['speedups'].get('active') or {}).get('candidate_over_control'),
                      'rest_nonwrap_ratio': (g['speedups'].get('rest_nonwrap') or {}).get('candidate_over_control')} for g in result['groups']]}))


if __name__ == '__main__':
    main()
