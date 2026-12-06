#!/usr/bin/env python3
"""Additional causal ordinary comparison against the selected #945 native source.

The original benchmark, order, dimensions and numeric limits are unchanged.
Its original legacy-baseline admission remains explicitly unevaluated here.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

import scientific_replay_008 as replay

ROOT = replay.ROOT
sys.path.insert(0, str(ROOT / 'tools/material_renaissance'))
import benchmark

CONTROL = '5e8e6b2f80a40c41bad7323a9f3a13754389f167'
APPARATUS = Path('native/bench/material_renaissance.cpp')
CONTROLLERS = ('tools/material_convergence/ordinary_selected_008.py',
               'tools/material_renaissance/benchmark.py')


def reduce(raw, report):
    replay.require(report['baseline_source'] == CONTROL and report['candidate_source'] == replay.FINAL
                   and report['completed'] is True, 'causal source or execution incomplete')
    replay.require(report['configuration'] == {'sizes': [512, 1024, 2048], 'workers': [1, 4],
                   'repeats': 3, 'ticks': 128, 'sparse_ticks': 4096, 'warmup': 32,
                   'mature_warmup': 1024, 'seed': 807}, 'original ordinary population changed')
    expected = [(scene, side, workers, repeat, role)
                for scene in benchmark.UNCHANGED + benchmark.NEW for side in (512, 1024, 2048)
                for workers in (1, 4) for repeat in range(3)
                for role in ((('baseline', 'candidate') if repeat % 2 == 0 else ('candidate', 'baseline'))
                             if scene in benchmark.UNCHANGED else ('candidate',))]
    replay.require([(r['scene'], r['side'], r['workers'], r['repeat'], r['role']) for r in raw] == expected,
                   'original alternating native process population differs')
    groups = [benchmark.reduce_group(scene, side, workers,
                 [r for r in raw if (r['scene'], r['side'], r['workers']) == (scene, side, workers)])
              for scene in benchmark.UNCHANGED + benchmark.NEW for side in (512, 1024, 2048) for workers in (1, 4)]
    replay.require(groups == report['groups'], 'raw ordinary reduction differs')
    replay.require(report['registered_coverage_complete'] is False,
                   'selected-baseline supplement cannot claim original legacy admission')
    parity = [{'scene': scene, 'side': side,
               'pass': len({r['final_tuple_digest'] for r in raw
                            if r['role'] == 'candidate' and r['scene'] == scene and r['side'] == side}) == 1}
              for scene in benchmark.UNCHANGED + benchmark.NEW for side in (512, 1024, 2048)]
    replay.require(parity == report['candidate_worker_parity'], 'candidate worker parity differs')
    unchanged = [g for g in groups if g['unchanged_default_workload']]
    passed = (all(g['median_throughput_gate_pass'] and g['tuple_identity_pass']
                  and not g['tail_review_required'] for g in unchanged)
              and all(p['pass'] for p in parity)
              and all(g[role]['deterministic_repeat_digests'] for g in groups
                      for role in ('baseline', 'candidate') if role in g))
    return {'schema': 'cybersand.megaflora-008.selected-ordinary-causal.v1',
            'status': 'passed' if passed else 'failed', 'source_commit': replay.FINAL,
            'selected_control_source': CONTROL, 'groups': groups, 'worker_parity': parity,
            'native_process_count': len(raw), 'raw_interval_count': sum(len(r['tick_ms']) for r in raw),
            'minimum_median_retention': 0.95, 'tail_ratio_ceiling': 1.10,
            'original_legacy_admission_executed': False, 'original_amd_cohort_replaced': False,
            'native_execution_repeated_by_reducer': False, 'physical_owner_acceptance': False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    binding = replay.checked_observer(replay.FINAL, ROOT / '.github/megaflora-008-supplements.json')
    replay.require(not output.exists(), 'causal ordinary evidence must be fresh')
    output.mkdir(parents=True)
    for name in CONTROLLERS:
        raw = (ROOT / name).read_bytes()
        replay.require(raw == replay.git_bytes(binding['observer_commit'], name), 'ordinary controller changed')
        binding['execution_inputs'][name] = hashlib.sha256(raw).hexdigest()
    apparatus = replay.git_bytes(replay.FINAL, APPARATUS)
    replay.require(apparatus == replay.git_bytes(CONTROL, APPARATUS) == (ROOT / APPARATUS).read_bytes(),
                   'ordinary apparatus changed between selected and final implementations')
    binding['execution_inputs'][str(APPARATUS)] = hashlib.sha256(apparatus).hexdigest()
    replay.compare.write(output / 'controller-custody.json', binding)
    sources = replay.compare.stage_sources(output, CONTROL, ROOT, ROOT / APPARATUS,
                                            candidate_ref=replay.FINAL, apparatus_path=APPARATUS)
    compiler = shutil.which('g++-13')
    replay.require(compiler is not None, 'registered GCC13 compiler absent')
    version = replay.compare.execute([compiler, '--version'], output / 'compiler-version.log', ROOT)
    replay.require(version['returncode'] == 0 and '13.' in (output / 'compiler-version.log').read_text().splitlines()[0],
                   'actual GCC13 compiler identity differs')
    builds, binaries = {}, {}
    for role, ref in (('control', CONTROL), ('candidate', replay.FINAL)):
        stage = output / 'sources' / role
        replay.require(sources[role]['inputs'] == replay.custody.committed_inputs(ROOT, ref),
                       'ordinary native input inventory differs from frozen Git source')
        binary = output / ('material-' + role)
        command = [compiler, '-std=c++20', '-O2', '-pthread', '-I', str(stage / 'native/include'),
                   *[str(stage / 'native/src' / (name + '.cpp')) for name in replay.compare.CORE],
                   str(stage / APPARATUS), '-o', str(binary)]
        process = replay.compare.execute(command, output / (role + '-build.log'), ROOT, timeout=1800)
        builds[role] = {'source': sources[role], 'command': command, 'process': process,
                        'compiler_process': version, 'compiler': (output / 'compiler-version.log').read_text(),
                        'compiler_binary_sha256': replay.compare.digest(Path(compiler)),
                        'binary_sha256': replay.compare.digest(binary) if binary.is_file() else None}
        replay.compare.write(output / 'native-builds.json', builds)
        replay.require(process['returncode'] == 0 and replay.compare.native_inputs(stage) == sources[role]['inputs'],
                       'ordinary native compilation failed or inputs changed')
        binaries[role] = binary
    command = [sys.executable, str(ROOT / 'tools/material_renaissance/benchmark.py'),
               '--baseline', str(binaries['control']), '--baseline-source', CONTROL,
               '--candidate', str(binaries['candidate']), '--candidate-source', replay.FINAL,
               '--compiler-description', 'g++-13 -std=c++20 -O2 -pthread; frozen selected-baseline causal comparison',
               '--output', str(output / 'performance.json'), '--sizes', '512', '1024', '2048',
               '--workers', '1', '4', '--repeats', '3', '--ticks', '128', '--sparse-ticks', '4096',
               '--warmup', '32', '--mature-warmup', '1024']
    process = replay.compare.execute(command, output / 'execution.log', ROOT, timeout=3600)
    replay.compare.write(output / 'execution.json', process)
    replay.require(process['returncode'] == 0, 'complete ordinary causal population failed to execute')
    raw = [json.loads(line) for line in (output / 'performance.runs.jsonl').read_text().splitlines()]
    result = reduce(raw, json.loads((output / 'performance.json').read_text()))
    result.update(report_sha256=replay.compare.digest(output / 'performance.json'),
                  raw_runs_sha256=replay.compare.digest(output / 'performance.runs.jsonl'),
                  controller_custody_sha256=replay.compare.digest(output / 'controller-custody.json'))
    replay.compare.write(output / 'summary.json', result)
    print(json.dumps({k: result[k] for k in ('status', 'source_commit', 'native_process_count')}))
    raise SystemExit(0 if result['status'] == 'passed' else 1)


if __name__ == '__main__':
    main()
