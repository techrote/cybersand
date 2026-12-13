#!/usr/bin/env python3
"""Independent per-repeat comparison of the two original AMD7763 tail groups."""
import argparse
import hashlib
import io
import json
import math
from pathlib import Path
import statistics
import subprocess
import sys
import zipfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--repository', type=Path, required=True)
p.add_argument('--fresh-archive', type=Path, required=True)
p.add_argument('--output', type=Path, required=True)
args = p.parse_args()
ROOT = args.repository.resolve()
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import delivery_contract
FINAL = '58186571629d0eba0cd9616b14b04b60921c77a5'
HISTORICAL = '6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b'
BASELINE = '2e8d81dd9510657e537e52a6e9e493e9576bf89c'
ARCHIVE_SOURCE = 'f61556f05881d45bf77b1080b2c68396f1ff3510'
ARCHIVE_PATH = 'docs/operations/megaflora/performance-002/final-hosted-6571/final-6571-ordinary/original.zip'
ORDER = [('baseline', 0), ('candidate', 0), ('candidate', 1), ('baseline', 1), ('baseline', 2), ('candidate', 2)]
COUNTERS = ('setup_tuple_digest', 'final_tuple_digest', 'visited_cells', 'moved_cells', 'scheduled_cores',
            'water_quantity', 'observed_workers', 'hardware_threads', 'semantic_ticks', 'first_tick', 'last_tick',
            'resident_chunks', 'zero_work_ticks', 'living_cells', 'nano_cells', 'maximum_active_blocks', 'mean_active_blocks')
METRICS = ('ticks_per_second', 'median_tick_ms', 'p95_tick_ms', 'p99_tick_ms', 'maximum_tick_ms')


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def require(value, reason):
    if not value:
        raise ValueError(reason)


def git(*command):
    return subprocess.check_output(['git', *command], cwd=ROOT)


def main():
    old = git('show', ARCHIVE_SOURCE + ':' + ARCHIVE_PATH)
    fresh = args.fresh_archive.read_bytes()
    require(len(old) == 184311 and sha(old) == 'f5b587879908fd479c8ddd5738770a34a2ff70c008af3ec6b54fb93b24e13105',
            'historical actual ZIP identity differs')
    require(len(fresh) == 185210 and sha(fresh) == '10e47639604e2c402538a7dd70ef4e86c394d69d6e758d85842f35fe61828027',
            'fresh actual ZIP identity differs')
    require(delivery_contract.committed_inputs(ROOT, HISTORICAL) == delivery_contract.committed_inputs(ROOT, FINAL),
            'production native inputs changed between candidate campaigns')
    observations, campaigns = [], {}
    for label, source, raw, run, artifact in [('historical', HISTORICAL, old, 47004333542, 15672553848),
                                               ('fresh', FINAL, fresh, 47066389080, 15701189590)]:
        z = zipfile.ZipFile(io.BytesIO(raw))
        require(len(z.namelist()) == len(set(z.namelist())) == 7, 'original archive inventory differs')
        inventory = {n: {'bytes': len(v), 'sha256': sha(v)} for n in z.namelist() for v in [z.read(n)]}
        r = json.loads(z.read('performance.json'))
        require(r['candidate_source'] == source and r['baseline_source'] == BASELINE and
                z.read('candidate-source.txt').decode().strip() == source and z.read('accepted-source.txt').decode().strip() == BASELINE,
                'actual source receipts differ')
        require(r['hardware']['cpu_model'] == 'AMD EPYC 7763 64-Core Processor' and r['hardware']['logical_cpus'] == 4 and
                r['configuration']['warmup'] == 32 and r['configuration']['ticks'] == 128 and r['configuration']['repeats'] == 3 and
                r['configuration']['seed'] == 807 and r['registration']['tail_review_ratio'] == 1.10 and
                r['registration']['minimum_median_throughput_retention'] == .95, 'original host, intervals or gates differ')
        work = [json.loads(line) for line in z.read('performance.runs.jsonl').splitlines()]
        selected = [v for v in work if (v['scene'], v['side'], v['workers']) == ('active_liquids', 512, 4)]
        require([(v['role'], v['repeat']) for v in selected] == ORDER, 'original six-process order differs')
        group = next(v for v in r['groups'] if (v['scene'], v['side'], v['workers']) == ('active_liquids', 512, 4))
        samples = []
        for v in selected:
            require(v['first_tick'] == 32 and v['last_tick'] == 160 and v['semantic_ticks'] == 128 and
                    v['warmup_ticks'] == 32 and v['seed'] == 807 and v['stderr'] == '', 'semantic interval or execution differs')
            values = v['tick_ms']; ordered = sorted(values)
            require(len(values) == 128 and all(math.isfinite(t) and t >= 0 for t in values), 'raw intervals incomplete')
            require(math.isclose(sum(values), v['elapsed_ms'], rel_tol=1e-9, abs_tol=1e-9) and
                    math.isclose(128000 / sum(values), v['ticks_per_second'], rel_tol=1e-9), 'semantic throughput reduction differs')
            for key, rank in (('median_tick_ms', 64), ('p95_tick_ms', 122), ('p99_tick_ms', 127)):
                require(v[key] == ordered[rank - 1], 'original nearest-rank percentile differs')
            require(v['maximum_tick_ms'] == ordered[-1], 'worst original tick differs')
            require(all(v['command'][v['command'].index(k) + 1] == val for k, val in
                        [('--scene', 'active_liquids'), ('--size', '512'), ('--workers', '4'), ('--ticks', '128'),
                         ('--warmup', '32'), ('--seed', '807')]), 'executed original workload differs')
            samples.append({k: v[k] for k in ('role', 'repeat', *METRICS, 'peak_process_rss_bytes')})
        require(not [t for t in range(33, 161) if (t - 1) % 255 == 0], 'unexpected epoch rollover')
        observations.extend(selected)
        medians = {role: {k: statistics.median(v[k] for v in selected if v['role'] == role) for k in METRICS}
                   for role in ('baseline', 'candidate')}
        for role in medians:
            require(all(group[role][key] == medians[role][key] for key in METRICS if key != 'maximum_tick_ms'),
                    'original registered per-role median differs')
        ratios = {'throughput_retention': medians['candidate']['ticks_per_second'] / medians['baseline']['ticks_per_second'],
                  'p50_ratio': medians['candidate']['median_tick_ms'] / medians['baseline']['median_tick_ms'],
                  'p95_ratio': medians['candidate']['p95_tick_ms'] / medians['baseline']['p95_tick_ms'],
                  'p99_ratio': medians['candidate']['p99_tick_ms'] / medians['baseline']['p99_tick_ms']}
        require(ratios['throughput_retention'] == group['throughput_retention'] and ratios['p99_ratio'] == group['p99_tail_ratio'] and
                group['median_throughput_gate_pass'] and group['tail_review_required'], 'original gate reduction differs')
        scatter = {role: {key: {'minimum': min(v[key] for v in selected if v['role'] == role),
                               'maximum': max(v[key] for v in selected if v['role'] == role),
                               'span_over_median': (max(v[key] for v in selected if v['role'] == role) -
                                                   min(v[key] for v in selected if v['role'] == role)) / medians[role][key]}
                          for key in ('median_tick_ms', 'p99_tick_ms')} for role in ('baseline', 'candidate')}
        dominance = {key: sum(c[key] > b[key] for c in selected if c['role'] == 'candidate'
                             for b in selected if b['role'] == 'baseline') for key in ('median_tick_ms', 'p99_tick_ms')}
        campaigns[label] = {'source': source, 'run_id': run, 'artifact_id': artifact, 'archive_sha256': sha(raw),
                            'raw_inventory': inventory, 'hardware': r['hardware'], 'compiler': r['compiler_description'],
                            'started_utc': r['started_utc'], 'completed_utc': r['completed_utc'], 'group': group,
                            'recorded_executables': r['executables'], 'recorded_binary_manifest': z.read('probe-binaries.sha256').decode(),
                            'per_repeat': samples, 'ratios': ratios, 'scatter': scatter,
                            'candidate_greater_than_baseline_cross_pairs_out_of_nine': dominance,
                            'paired_repeat_p99_ratios_descriptive_only': [next(v['p99_tick_ms'] for v in selected if v['role'] == 'candidate' and v['repeat'] == n) /
                                next(v['p99_tick_ms'] for v in selected if v['role'] == 'baseline' and v['repeat'] == n) for n in range(3)],
                            'epoch_wrap_ticks': []}
    require(all(len({v[k] for v in observations}) == 1 for k in COUNTERS), 'counted work/state differs between original populations')
    require(campaigns['historical']['recorded_binary_manifest'] == campaigns['fresh']['recorded_binary_manifest'],
            'recorded executable or apparatus identity changed')
    result = {'schema': 'cybersand.material-closure-003.independent-amd-tail-repeat-review.v1', 'status': 'passed-raw-review-tail-hold-retained',
              'group': {'scene': 'active_liquids', 'side': 512, 'workers': 4}, 'campaigns': campaigns,
              'counted_work_and_state_equal_across_all_twelve_processes': {k: observations[0][k] for k in COUNTERS},
              'matched_original_tick_intervals': 1536, 'production_native_inputs_unchanged': True,
              'actual_benchmark_binary_bytes_available_in_these_two_artifacts': False,
              'recorded_benchmark_binary_identities_unchanged': True, 'native_counter_or_scheduling_cause_established': False,
              'new_timing_executed': False, 'unrelated_conditions_pooled': False, 'ordinary_material_tail_disposition': 'HOLD',
              'scope': 'Independent original per-repeat reduction and descriptive scatter; no causal isolation or acceptance waiver'}
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'status': result['status'], 'ratios': {k: v['ratios'] for k, v in campaigns.items()},
                      'p99_cross_pair_counts_out_of_nine': {k: v['candidate_greater_than_baseline_cross_pairs_out_of_nine']['p99_tick_ms'] for k, v in campaigns.items()}}))


if __name__ == '__main__':
    main()
