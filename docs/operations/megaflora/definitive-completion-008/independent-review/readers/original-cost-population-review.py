#!/usr/bin/env python3
"""Join all original cost obligations after independent raw-ledger reduction.

This reader checks the exact original command population and both predecessor
rest windows. It preserves the two candidate refusals and reports advisory
costs under different biology; it creates no numeric performance waiver.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import zipfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--archive', type=Path, required=True)
p.add_argument('--archive-sha256', required=True)
p.add_argument('--independent-review', type=Path, required=True)
p.add_argument('--independent-review-sha256', required=True)
p.add_argument('--source', required=True)
p.add_argument('--output', type=Path, required=True)
a = p.parse_args()
sha = lambda raw: hashlib.sha256(raw).hexdigest()


def require(ok, why):
    if not ok:
        raise ValueError(why)


raw = a.archive.read_bytes()
review_raw = a.independent_review.read_bytes()
require(sha(raw) == a.archive_sha256, 'actual archive identity differs')
require(sha(review_raw) == a.independent_review_sha256, 'raw-ledger review identity differs')
prior = json.loads(review_raw)
require(prior['source_commit'] == a.source and prior['artifact_sha256'] == a.archive_sha256
        and prior['status'] == 'passed-raw-review-original-failed'
        and prior['process_logs_authenticated'] == 47
        and prior['complete_result_reductions'] == 40, 'complete prior raw review required')
with zipfile.ZipFile(io.BytesIO(raw)) as z:
    report_raw = z.read('execution.json')
require(sha(report_raw) == prior['original_execution_sha256'], 'reviewed execution receipt differs')
report = json.loads(report_raw)
require(report['source_commit'] == a.source and report['full_campaign']
        and report['status'] == 'failed', 'original source/population/outcome differs')
old = '19f98ffbfe9d7c3d4678943a64269ac4a0f7d31d'
require(report['predecessor_commit'] == old, 'product predecessor differs')
extents = ('512x512', '1024x512', '1024x1024', '2048x1024', '4096x1024', '8192x1024')
cases = ('isolated-2048x1024', 'grove-2048x1024', 'wide-forest-8192x1024',
         'rested-cut-recovery-2048x1024')
native_sources = ('world', 'material_rules', 'scheduler_geometry', 'settled_world_discovery')
flags = ['-std=c++20', '-O2', '-g0', '-pthread', '-Inative/include', '-Wall', '-Wextra']
require(report['compile_flags'] == flags, 'original flags differ')
processes = report['processes']
compiler = processes[0]['command'][0]
base = PurePosixPath(processes[4]['command'][-1]).parent
candidate = next(r['command'][0] for r in processes if r['name'] == 'compare-isolated-2048x1024-candidate-w1')
require(PurePosixPath(candidate).is_absolute(), 'candidate path must be explicit')
expected = []
objects = []
for name in native_sources:
    obj = str(base / ('predecessor-' + name + '.o'))
    expected.append(('build-predecessor-' + name,
                     [compiler, *flags, '-c', 'native/src/' + name + '.cpp', '-o', obj]))
    objects.append(obj)
expected.append(('link-predecessor', [compiler, *flags, 'native/bench/megaflora_scale.cpp',
                                     *objects, '-o', str(base / 'predecessor-scale')]))
for index, case in enumerate(cases):
    for workers in (1, 4):
        pair = [('predecessor', str(base / 'predecessor-scale'), old), ('candidate', candidate, a.source)]
        for role, exe, source in (pair if index % 2 == 0 else list(reversed(pair))):
            expected.append((f'compare-{case}-{role}-w{workers}',
                             [exe, str(base / 'comparisons' / role / f'w{workers}'), '--case', case,
                              '--workers', str(workers), '--seconds', '600', '--no-captures', '--source-label', source]))
scale_cases = [f'botanical-{family}-{extent}' for extent in extents for family in ('monument', 'forest', 'fungal')]
scale_cases.append('botanical-rested-cut-recovery-2048x1024')
for case in scale_cases:
    expected.append((case + '-w1', [candidate, str(base / 'scale/w1'), '--profile', 'botanical',
                                    '--case', case, '--workers', '1', '--seconds', '600', '--source-label', a.source]))
for case in ('botanical-forest-2048x1024', 'botanical-forest-8192x1024', 'botanical-fungal-8192x1024'):
    for workers in (2, 4):
        expected.append((case + f'-w{workers}', [candidate, str(base / 'scale' / f'w{workers}'), '--profile', 'botanical',
                                               '--case', case, '--workers', str(workers), '--seconds', '600',
                                               '--no-captures', '--source-label', a.source]))
expected.append(('wake-observer', [candidate, str(base / 'wake-observer'), '--profile', 'botanical',
                                  '--case', scale_cases[-1], '--workers', '1', '--seconds', '600',
                                  '--no-captures', '--observe-wakes', '--source-label', a.source]))
require(len(expected) == len(processes) == 47, 'original population count differs')
require([(r['name'], r['command']) for r in processes] == expected, 'original command or execution order differs')
refusals = {f'compare-{cases[-1]}-candidate-w{workers}' for workers in (1, 4)}
require(all(r['timeout_seconds'] == 1200 and not r.get('timed_out')
            and r['returncode'] == (1 if r['name'] in refusals else 0) for r in processes),
        'original deadlines or failure population differs')
results = {r['path']: r for r in prior['all_original_results']}
require(len(results) == 40, 'duplicate or missing independently reduced result')
pairs = []
for case in cases[:-1]:
    for workers in (1, 4):
        arms = {role: results[f'comparisons/{role}/w{workers}/{case}/summary.json']
                for role in ('predecessor', 'candidate')}
        left, right = arms['predecessor'], arms['candidate']
        require(left['recipe_sha256'] == right['recipe_sha256']
                and left['summary']['planned_ticks'] == right['summary']['planned_ticks'],
                'original authored recipe or planned window differs')
        phases = {}
        for phase in ('all_window', 'active_window', 'rest_window'):
            x, y = left[phase], right[phase]
            phases[phase] = {'predecessor': x, 'candidate': y,
                             'candidate_over_predecessor_elapsed': y['seconds'] / x['seconds'] if x['seconds'] else None,
                             'candidate_over_predecessor_p99': y['p99_ms'] / x['p99_ms'] if x['p99_ms'] else None}
        pairs.append({'case': case, 'workers': workers, 'recipe_sha256': left['recipe_sha256'],
                      'planned_ticks': left['summary']['planned_ticks'], 'phases': phases,
                      'biological_counts': {role: {key: arm['summary'][key] for key in
                                            ('final_flora', 'cut_cells', 'visited_cells', 'moved_cells')}
                                            for role, arm in arms.items()}})
expected_equivalence = [{'case': pair['case'], 'workers': pair['workers'],
                         'equal_authored_recipe_and_window': True, 'complete_both': True} for pair in pairs]
require(report['predecessor_recipe_equivalence'] == expected_equivalence,
        'six original non-rest matched comparisons differ')
rest = [results[f'comparisons/predecessor/w{workers}/{cases[-1]}/summary.json'] for workers in (1, 4)]
require(all(r['summary']['planned_ticks'] == 16384 and r['summary']['completed_ticks'] == 16384
            and r['summary']['cut_cells'] > 0 for r in rest)
        and len({r['recipe_sha256'] for r in rest}) == 1, 'both original predecessor rest windows required')
require(all(r['summary']['native_budget_seconds'] == 600 and r['summary']['completed_window']
            and r['summary']['exact_water_conserved'] for r in results.values()),
        'complete original timer and water-conservation windows required')
out = {'schema': 'cybersand.megaflora-008.original-cost-population-review.v1',
       'status': 'COMPLETE-ORIGINAL-POPULATION-HISTORICAL-REFUSALS-RETAINED', 'source_commit': a.source,
       'archive_sha256': a.archive_sha256, 'prior_independent_review_sha256': a.independent_review_sha256,
       'reader_sha256': sha(Path(__file__).read_bytes()), 'hardware': prior['hardware'],
       'original_status': 'failed', 'historical_failures_relabelled': False,
       'native_execution_repeated': False, 'numeric_admission_claimed': False,
       'cross_lineage_state_equality_claimed': False, 'original_native_budget_seconds': 600,
       'original_wall_watchdog_seconds': 1200, 'exact_original_command_order_and_arguments': True,
       'process_receipts': 47, 'build_processes': 5, 'native_processes': 42,
       'complete_native_processes': 40, 'candidate_refusals': prior['failed_processes'],
       'scale_windows': 25, 'six_extent_windows': 18, 'parallel_scale_windows': 6,
       'non_rest_predecessor_pairs': pairs, 'original_predecessor_rest_windows': rest,
       'wake_observer_matches_original_late_scale_content': report['wake_observer_content_equal'],
       'candidate_binary_raw_bytes_in_this_artifact': prior['candidate_binary_raw_bytes_in_this_artifact'],
       'candidate_binary_scope': prior['candidate_binary_scope']}
require(not a.output.exists(), 'immutable output already exists')
a.output.write_text(json.dumps(out, indent=2, sort_keys=True) + '\n')
print(json.dumps({'status': out['status'], 'source': a.source, 'receipts': 47, 'native': 42,
                  'complete': 40, 'refusals': 2, 'predecessor_pairs': len(pairs)}))
