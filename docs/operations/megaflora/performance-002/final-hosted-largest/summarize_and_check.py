"""Supplement the unchanged final largest review without changing its failures."""
import csv
import gzip
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT = Path('/tmp/cybersand-mrc002/cybersand')
OUT = Path(__file__).resolve().parent
EXPANDED = OUT / 'expanded'
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import review
import compare
import timing

source = '6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b'
reviewed = json.loads((OUT / 'independent-review.json').read_text())['reports'][0]
original = json.loads((EXPANDED / 'report.json').read_text())
assert original['cases'] == ['botanical-forest-8192x1024']
assert original['workers'] == [1, 2, 4, 6]
assert original['abba_blocks'] == 1 and original['native_budget_seconds'] == 600
assert reviewed['original_status'] == original['status'] == 'failed'
assert reviewed['native_source_custody_verified'] and reviewed['raw_and_work_ledgers_verified']

build_logs = []
for role, build in reviewed['builds'].items():
    for process in build['processes']:
        path = EXPANDED / 'build' / role / Path(process['log']).name
        assert compare.digest(path) == process['log_sha256']
        assert process['returncode'] == 0
        build_logs.append({'role':role, 'path':str(path.relative_to(EXPANDED)), 'sha256':compare.digest(path)})

reference = None
reference_census = None
windows = []
prefixes = []
for group in reviewed['groups']:
    assert group['qualified_comparison'] is False and group['speedups'] == {}
    for run in group['runs']:
        role, seq = run['role'], run['sequence']
        directory = EXPANDED / 'runs' / f"{group['case']}-w{group['workers']}" / f'{seq}-{role}' / group['case']
        ledger = review.work_ledger(directory)
        result = run['result']
        summary = result['summary']
        assert summary['planned_ticks'] == 32768 and summary['native_budget_seconds'] == 600
        assert summary['width'] == 8192 and summary['height'] == 1024
        assert result['all']['observed_workers_maximum'] == group['workers']
        if role == 'candidate':
            assert result['complete'] and run['process']['returncode'] == 0
            assert summary['completed_ticks'] == 32768 and summary['native_seconds'] <= 600
            assert summary['final_flora'] == 812661 and summary['content_hash'] == '417c0de03731a2d1'
            assert summary['rest_ticks'] == 11522 and summary['active_ticks'] == 21246
            if reference is None:
                reference = ledger
                reference_census = result['semantic_census']
            assert ledger == reference and result['semantic_census'] == reference_census
        else:
            assert not result['complete'] and run['process']['returncode'] == 2
            assert summary['completed_ticks'] < 32768 and summary['native_seconds'] >= 600
        windows.append({'workers':group['workers'], 'role':role, 'sequence':seq,
                        'exit_code':run['process']['returncode'], 'complete':result['complete'],
                        'completed_ticks':summary['completed_ticks'], 'native_seconds':summary['native_seconds'],
                        'flora':summary['final_flora'], 'content_hash':summary['content_hash'],
                        'observed_workers_maximum':result['all']['observed_workers_maximum'],
                        'active':result['active'], 'rest_nonwrap':result['rest_nonwrap'],
                        'rest_epoch_wraps':result['rest_epoch_wraps'], 'rest':result['rest'],
                        'full_window_speedup':None})

assert reference is not None and len(reference) == 32768
reference_by_tick = {row['tick']:row for row in reference_census}
for group in reviewed['groups']:
    for run in group['runs']:
        if run['role'] != 'control':
            continue
        directory = EXPANDED / 'runs' / f"{group['case']}-w{group['workers']}" / f"{run['sequence']}-control" / group['case']
        ledger = review.work_ledger(directory)
        assert ledger == reference[:len(ledger)]
        shared = [row for row in run['result']['semantic_census'] if row['tick'] in reference_by_tick]
        assert shared and all(row == reference_by_tick[row['tick']] for row in shared)
        prefixes.append({'workers':group['workers'], 'sequence':run['sequence'],
                         'available_prefix_ticks':len(ledger), 'prefix_work_equal':True,
                         'shared_census_ticks':[row['tick'] for row in shared], 'shared_census_equal':True,
                         'scope':'Only the original control prefix was executed. This is not full-window parity or a timing ratio.'})

identity = json.loads((OUT / 'producer.json').read_text())
summary = {'schema':'cybersand.material-convergence.final-largest-independent-review.v1',
           'source':source, 'native_input_sha256':reviewed['source_inputs']['candidate']['native_inputs_sha256'],
           'artifact':identity['artifact'], 'run_id':47004333542, 'run_attempt':1, 'job_id':143906277638,
           'hardware':reviewed['hardware'], 'original_status':'failed',
           'raw_source_build_log_and_per_tick_custody_verified':True,
           'complete_candidate_windows':8, 'incomplete_original_control_windows':8,
           'qualified_full_window_comparisons':0, 'full_window_speedup':None,
           'all_candidate_work_and_intermediate_census_equal':True,
           'build_logs':build_logs, 'windows':windows, 'available_control_prefix_checks':prefixes,
           'full_independent_review_sha256':compare.digest(OUT/'independent-review.json'),
           'scope':'All original32768/600/1,2,4,6 windows retained. Candidate completion and available-prefix parity do not substitute for incomplete pinned-control ABBA or complete literal-state qualification.',
           'admission_changed':False, 'physical_owner_acceptance':False}
(OUT/'summary.json').write_text(json.dumps(summary,indent=2,sort_keys=True)+'\n')
print(json.dumps({'hardware':summary['hardware'], 'candidate_windows':8, 'incomplete_controls':8,
                  'all_candidate_work_equal':True, 'all_available_control_prefixes_equal':True,
                  'windows':[{k:r[k] for k in ('workers','role','sequence','completed_ticks','native_seconds')} for r in windows]},indent=2))
