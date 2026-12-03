#!/usr/bin/env python3
"""Re-read the original cost archive without expanding retained native images."""
from pathlib import Path
import csv, hashlib, importlib.util, io, json, subprocess, sys, zipfile

ROOT = Path('/tmp/cybersand-mrc002/cybersand')
BASE = Path('/workspace/scratch/03c50fbb00ef/material-convergence-performance-evidence')
SOURCE = '6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b'
spec = importlib.util.spec_from_file_location('original_cost', ROOT / 'tools/megaflora002/performance.py')
original = importlib.util.module_from_spec(spec); spec.loader.exec_module(original)
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import compare

def sha(data): return hashlib.sha256(data).hexdigest()

with zipfile.ZipFile(BASE / 'final-6571-costs/original.zip') as archive:
    report = json.loads(archive.read('execution.json'))
    inputs = json.loads(archive.read('candidate-build-inputs.json'))
    assert report['source_commit'] == inputs['source'] == SOURCE
    assert inputs['dirty'] is False and inputs['inputs'] == compare.native_inputs(ROOT)
    assert inputs['compiler'] == report['compiler'] and inputs['flags'] == report['compile_flags'] == original.COMPILE_FLAGS
    assert inputs['target'] == original.BENCHMARK
    assert inputs['target_sha256'] == sha((ROOT / original.BENCHMARK).read_bytes())
    assert inputs['binary_sha256'] == report['candidate_binary_sha256']
    failed = []
    for process in report['processes']:
        log = archive.read(process['name'] + '.log')
        assert sha(log) == process['log_sha256']
        if process['returncode']:
            failed.append({'process': process, 'original_assertion': log.decode()})
    reduced = []
    for result in report['results']:
        path = Path(result['path']); parent = path.parent.as_posix()
        summary = json.loads(archive.read(path.as_posix()))
        ticks_bytes = archive.read(parent + '/ticks.csv')
        rows = list(csv.DictReader(io.StringIO(ticks_bytes.decode())))
        active = [row for row in rows if int(row['visited_cells']) or int(row['active_blocks_after'])]
        rest = [row for row in rows if not int(row['visited_cells']) and not int(row['active_blocks_after'])]
        actual = {'path': result['path'], 'summary': summary,
                  'recipe_sha256': sha(archive.read(parent + '/seed-recipe.rects')),
                  'ticks_sha256': sha(ticks_bytes), 'all_window': original.window(rows),
                  'active_window': original.window(active), 'rest_window': original.window(rest)}
        assert actual == result, 'Original result reduction differs: ' + result['path']
        assert len(rows) == summary['completed_ticks']
        assert summary['native_budget_seconds'] == 600
        reduced.append(actual)
    parities = []
    for case in sorted({row['summary']['case'] for row in reduced if row['path'].startswith('scale/')}):
        values = [row for row in reduced if row['summary']['case'] == case and row['path'].startswith('scale/')]
        if len(values) > 1:
            parities.append({'case': case, 'workers': [row['summary']['configured_workers'] for row in values],
                             'equal_complete_content': all(row['summary']['completed_window'] for row in values) and len({row['summary']['content_hash'] for row in values}) == 1})
    assert sorted(parities, key=lambda row: row['case']) == sorted(report['worker_parity'], key=lambda row: row['case'])
    cuts = [row for row in reduced if row['summary']['case'] == 'botanical-rested-cut-recovery-2048x1024']
    assert len(cuts) == 2 and all(row['summary']['completed_window'] for row in cuts)
    assert len({row['summary']['content_hash'] for row in cuts}) == 1 and report['wake_observer_content_equal'] is True
    assert len(failed) == 2
    assert {row['process']['name'] for row in failed} == {'compare-rested-cut-recovery-2048x1024-candidate-w1', 'compare-rested-cut-recovery-2048x1024-candidate-w4'}
    assert all(row['original_assertion'] == 'MEGAFLORA_SCALE_FAIL rested cut fixture has not reached sleep\n' for row in failed)
    largest = [row for row in reduced if row['summary']['case'] == 'botanical-forest-8192x1024' and row['path'].startswith('scale/')]
    assert len(largest) == 3 and all(row['summary']['completed_window'] and row['summary']['planned_ticks'] == row['summary']['completed_ticks'] == 32768 for row in largest)
    result = {'schema': 'cybersand.material-convergence.final-cost-independent-review.v1',
              'source_commit': SOURCE, 'original_status': report['status'], 'original_execution_sha256': sha(archive.read('execution.json')),
              'hardware': report['hardware'], 'candidate_native_inputs_sha256': hashlib.sha256(json.dumps(inputs['inputs'], sort_keys=True).encode()).hexdigest(),
              'candidate_build_inputs': inputs, 'process_logs_authenticated': len(report['processes']),
              'native_result_reductions_authenticated': len(reduced), 'failed_processes': failed,
              'worker_parity': parities, 'wake_observer_content_equal': True,
              'largest_original_candidate_windows': largest,
              'all_original_results': reduced,
              'scope': 'Authenticated original source/build receipt and all original raw reductions. No paired baseline ratio is inferred from candidate-only largest windows. Both original early-cut failures remain failures.',
              'runtime_publication_eligible': False, 'physical_owner_acceptance': False}
    target = BASE / 'final-6571-costs-independent-review.json'
    if target.exists(): raise ValueError('Choose an immutable new output')
    target.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'status': report['status'], 'actual_cpu': report['hardware']['cpu_model'],
                      'logs': len(report['processes']), 'results': len(reduced), 'failures': [r['process']['name'] for r in failed],
                      'largest': [{k: r['summary'][k] for k in ('configured_workers','completed_ticks','native_seconds','final_flora','rest_ticks','content_hash')} for r in largest]}))
