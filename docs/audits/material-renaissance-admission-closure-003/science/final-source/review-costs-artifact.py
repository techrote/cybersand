#!/usr/bin/env python3
"""Reproduce every original final-source cost reduction from the actual ZIP."""
import argparse
import csv
from decimal import Decimal
import hashlib
import importlib.util
import io
import json
import lzma
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import urllib.request
import zipfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--repository', type=Path, required=True)
p.add_argument('--archive-url', required=True)
p.add_argument('--output-directory', type=Path, required=True)
args = p.parse_args()
ROOT = args.repository.resolve()
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import delivery_contract
FINAL = '58186571629d0eba0cd9616b14b04b60921c77a5'
OLD = '19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d'
ARTIFACT = 15702412719
ARCHIVE_SHA = '9f7f93e340fe694dfa7752dfbe2506d3b0826feca3d319c53a0eca16abff3965'
REDUCER = 'tools/megaflora002/performance.py'
FIELDS = 'tick native_ns visited_cells moved_cells active_chunks_before active_chunks_after active_blocks_after dirty_chunks scheduled_cores chunk_allocations temperature_field_allocations deferred_events observed_workers phase_0_jobs phase_1_jobs phase_2_jobs phase_3_jobs'.split()


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def git(*command):
    return subprocess.check_output(['git', *command], cwd=ROOT)


def rows(raw):
    require(raw.endswith(b'\n'), 'partial tick ledger')
    reader = csv.DictReader(io.StringIO(raw.decode()))
    require(reader.fieldnames == FIELDS, 'original work schema differs')
    result = list(reader)
    require(all(set(row) == set(FIELDS) and all(re.fullmatch(r'[0-9]+', x or '') for x in row.values()) for row in result),
            'malformed original work row')
    require([int(row['tick']) for row in result] == list(range(1, len(result) + 1)), 'missing or duplicate original tick')
    return result


def main():
    require((ROOT / REDUCER).read_bytes() == git('show', FINAL + ':' + REDUCER), 'original cost reducer source differs')
    spec = importlib.util.spec_from_file_location('original_cost_reducer', ROOT / REDUCER)
    original = importlib.util.module_from_spec(spec); spec.loader.exec_module(original)
    raw = urllib.request.urlopen(args.archive_url, timeout=120).read()
    require(len(raw) == 14638771 and sha(raw) == ARCHIVE_SHA, 'actual original archive identity differs')
    z = zipfile.ZipFile(io.BytesIO(raw)); names = z.namelist()
    require(len(names) == len(set(names)) == 431 and all(not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts
                                                     for n in names), 'original member population differs')
    inventory = {name: {'bytes': len(value), 'sha256': sha(value)} for name in names for value in [z.read(name)]}
    load = lambda name: json.loads(z.read(name))
    report, inputs = load('execution.json'), load('candidate-build-inputs.json')
    require(report['source_commit'] == inputs['source'] == FINAL and report['predecessor_commit'] == OLD and
            inputs['dirty'] is False and report['full_campaign'] is True and report['status'] == 'failed', 'original source/population differs')
    require(inputs['inputs'] == delivery_contract.committed_inputs(ROOT, FINAL) and
            inputs['compiler'] == report['compiler'] and inputs['flags'] == report['compile_flags'] == original.COMPILE_FLAGS and
            inputs['target'] == original.BENCHMARK and inputs['target_sha256'] == sha(git('show', FINAL + ':' + original.BENCHMARK)) and
            inputs['binary_sha256'] == report['candidate_binary_sha256'], 'candidate build input receipt differs')
    predecessor = delivery_contract.committed_inputs(ROOT, OLD)
    predecessor[original.BENCHMARK] = sha(git('show', OLD + ':' + original.BENCHMARK))
    require({name[len('predecessor-source/'):] for name in names if name.startswith('predecessor-source/')} == set(predecessor),
            'complete original predecessor input set differs')
    for name, expected in predecessor.items():
        require(sha(z.read('predecessor-source/' + name)) == expected, 'actual predecessor input differs')
    require(sha(z.read('predecessor-scale')) == report['predecessor_binary_sha256'], 'actual predecessor executable differs')
    failures = []
    require(len(report['processes']) == 47, 'original process population incomplete')
    for process in report['processes']:
        log = z.read(process['name'] + '.log')
        require(sha(log) == process['log_sha256'] and process['timeout_seconds'] == 1200 and not process.get('timed_out'),
                'original process log/watchdog differs')
        if '--seconds' in process['command']:
            require(process['command'][process['command'].index('--seconds') + 1] == '600', 'original native budget differs')
        if process['returncode']:
            require(process['returncode'] == 1 and log == b'MEGAFLORA_SCALE_FAIL rested cut fixture has not reached sleep\n',
                    'failure is not the unchanged maturity guard')
            workers = int(process['name'].rsplit('w', 1)[-1])
            prefix = f'comparisons/candidate/w{workers}/rested-cut-recovery-2048x1024/'
            work = rows(z.read(prefix + 'ticks.csv'))
            require(len(work) == 8191 and work[-1]['active_blocks_after'] == '16' and work[-1]['moved_cells'] == '61' and
                    z.read(prefix + 'events.jsonl') == b'' and prefix + 'summary.json' not in names, 'original early-cut refusal moved')
            failures.append({'process': process, 'original_assertion': log.decode(), 'last_work_row': work[-1], 'cut_occurred': False})
    require({r['process']['name'] for r in failures} == {'compare-rested-cut-recovery-2048x1024-candidate-w1',
            'compare-rested-cut-recovery-2048x1024-candidate-w4'}, 'unexpected original failure population')
    reduced = []
    require(len(report['results']) == 40, 'original completed-result population differs')
    for result in report['results']:
        path = PurePosixPath(result['path']); parent = str(path.parent)
        summary = load(str(path)); raw_ticks = z.read(parent + '/ticks.csv'); work = rows(raw_ticks)
        rest = [row for row in work if int(row['visited_cells']) == int(row['active_blocks_after']) == 0]
        active = [row for row in work if int(row['visited_cells']) or int(row['active_blocks_after'])]
        actual = {'path': result['path'], 'summary': summary, 'recipe_sha256': sha(z.read(parent + '/seed-recipe.rects')),
                  'ticks_sha256': sha(raw_ticks), 'all_window': original.window(work),
                  'active_window': original.window(active), 'rest_window': original.window(rest)}
        require(actual == result, 'actual original reduction differs: ' + str(path))
        require(len(work) == summary['completed_ticks'] == summary['planned_ticks'] and summary['completed_window'] and
                summary['native_budget_seconds'] == 600, 'completed window or original budget differs')
        precise = json.loads(z.read(str(path)), parse_float=Decimal)['native_seconds']
        total = sum(int(row['native_ns']) for row in work)
        quantum = Decimal(10) ** (precise.adjusted() - 11)
        require(abs(Decimal(total) - precise * 1_000_000_000) <= quantum * 500_000_000, 'native timer ledger total differs')
        reduced.append(actual)
    extents = [r for r in reduced if r['path'].startswith('scale/w1/botanical-') and '-rested-cut-' not in r['path']]
    require({r['summary']['case'] for r in extents} == {f'botanical-{family}-{size}' for family in ('monument', 'forest', 'fungal')
            for size in original.EXTENTS} and len(extents) == 18, 'six original extents incomplete')
    parities = []
    for case in sorted({r['summary']['case'] for r in reduced if r['path'].startswith('scale/')}):
        values = [r for r in reduced if r['summary']['case'] == case and r['path'].startswith('scale/')]
        if len(values) > 1:
            parities.append({'case': case, 'workers': [r['summary']['configured_workers'] for r in values],
                             'equal_complete_content': len({r['summary']['content_hash'] for r in values}) == 1})
    require(sorted(parities, key=lambda v: v['case']) == sorted(report['worker_parity'], key=lambda v: v['case']) and
            all(r['equal_complete_content'] for r in parities), 'original worker parity differs')
    later = [r for r in reduced if r['summary']['case'] == 'botanical-rested-cut-recovery-2048x1024']
    require(len(later) == 2 and len({r['summary']['content_hash'] for r in later}) == 1 and report['wake_observer_content_equal'],
            'later wake-observer content differs')
    largest = [r for r in reduced if r['summary']['case'] == 'botanical-forest-8192x1024' and r['path'].startswith('scale/')]
    result = {'schema': 'cybersand.material-closure-003.final-cost-independent-review.v1', 'status': 'passed-raw-review-original-failed',
              'source_commit': FINAL, 'artifact_id': ARTIFACT, 'artifact_bytes': len(raw), 'artifact_sha256': ARCHIVE_SHA,
              'run_id': 47066389080, 'run_attempt': 1, 'original_status': report['status'], 'hardware': report['hardware'],
              'raw_members': len(inventory), 'original_execution_sha256': sha(z.read('execution.json')),
              'original_reducer_sha256': sha(git('show', FINAL + ':' + REDUCER)), 'candidate_build_inputs': inputs,
              'candidate_binary_raw_bytes_in_this_artifact': False, 'candidate_binary_scope': 'Original producer build and execution identity receipt; this artifact retains the predecessor executable but not the candidate executable bytes',
              'predecessor_source_inputs_authenticated': len(predecessor), 'process_logs_authenticated': 47,
              'complete_result_reductions': 40, 'failed_processes': failures, 'worker_parity': parities,
              'original_six_extent_results': extents, 'largest_candidate_windows': largest, 'all_original_results': reduced,
              'original_requirement': 'failed', 'owner_adjudication_required': True, 'physical_owner_acceptance': False}
    args.output_directory.mkdir(parents=True, exist_ok=True)
    for name, value in ((f'costs-{ARTIFACT}-raw-members.json', inventory), (f'costs-{ARTIFACT}-independent-review.json', result)):
        (args.output_directory / name).write_text(json.dumps(value, indent=2, sort_keys=True) + '\n')
    packed = lzma.compress(raw, preset=9); require(lzma.decompress(packed) == raw, 'original ZIP round-trip differs')
    parts = []
    for index, start in enumerate(range(0, len(packed), 4194304), 1):
        data = packed[start:start + 4194304]; name = f'costs-{ARTIFACT}.zip.xz.part-{index:04d}'
        (args.output_directory / name).write_bytes(data); parts.append({'path': name, 'bytes': len(data), 'sha256': sha(data)})
    require(b''.join((args.output_directory / r['path']).read_bytes() for r in parts) == packed, 'retained segmented ZIP differs')
    (args.output_directory / f'costs-{ARTIFACT}.zip.xz.parts.json').write_text(json.dumps({'original_archive_bytes': len(raw),
        'original_archive_sha256': ARCHIVE_SHA, 'compressed_bytes': len(packed), 'compressed_sha256': sha(packed),
        'parts': parts, 'round_trip_verified': True}, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'status': result['status'], 'cpu': report['hardware']['cpu_model'], 'extent_cases': 18,
                     'logs': 47, 'reductions': 40, 'failed_original_cases': 2, 'largest': [{k: r['summary'][k] for k in
                         ('configured_workers', 'native_seconds', 'completed_ticks', 'final_flora')} for r in largest]}))


if __name__ == '__main__':
    main()
