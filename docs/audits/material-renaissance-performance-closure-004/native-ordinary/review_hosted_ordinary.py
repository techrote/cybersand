#!/usr/bin/env python3
"""Independent read-only reduction of retained ordinary native intervals.

This audit reader imports no campaign reducer. It never runs a benchmark or
changes a threshold. Numerical failures remain valid observations and produce
a failed admission result; malformed evidence instead produces an exception.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import statistics
import subprocess

BASELINE = '2e8d81dd9510657e537e52a6e9e493e9576bf89c'
SCENES = ('sparse_rest', 'active_liquids', 'heavy_growth', 'mature_ecology')
CORE = ('world.cpp', 'material_rules.cpp', 'scheduler_geometry.cpp', 'settled_world_discovery.cpp')
APPARATUS = 'native/bench/material_renaissance.cpp'
WORK = ('visited_cells', 'moved_cells', 'mean_active_blocks', 'maximum_active_blocks',
        'scheduled_cores', 'resident_chunks', 'zero_work_ticks', 'water_quantity')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def load(path):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, 'duplicate JSON key: ' + key)
            result[key] = value
        return result
    return json.loads(path.read_text(), object_pairs_hook=pairs,
                      parse_constant=lambda value: (_ for _ in ()).throw(ValueError(value)))


def close(actual, expected, description):
    require(type(actual) in (int, float) and math.isfinite(actual) and
            math.isclose(actual, expected, rel_tol=1e-9, abs_tol=1e-9), description)


def git(root, *arguments):
    return subprocess.check_output(['git', *arguments], cwd=root)


def native_inputs(root, source):
    names = git(root, 'ls-tree', '-rz', '--name-only', source, 'native/include', 'native/src')
    return {name: digest(git(root, 'show', source + ':' + name))
            for name in (entry.decode() for entry in names.split(b'\0') if entry)
            if Path(name).suffix in ('.hpp', '.h', '.cpp', '.inc')}


def review_builds(directory, root, source, report):
    if not (directory / 'native-builds.json').is_file():
        require((directory / 'accepted-source.txt').read_text().strip() == BASELINE and
                (directory / 'candidate-source.txt').read_text().strip() == source,
                'registered job source records differ')
        lines = (directory / 'probe-binaries.sha256').read_text().splitlines()
        values = {Path(line.split(maxsplit=1)[1]).name: line.split(maxsplit=1)[0] for line in lines}
        require(values['material_renaissance.cpp'] == digest(git(root, 'show', source + ':' + APPARATUS)),
                'registered apparatus identity differs')
        for role in ('baseline', 'candidate'):
            require(values['material-' + role] == report['executables'][role]['sha256'],
                    'registered binary hash differs from executed report')
        return {'custody': 'workflow source, retained source files, apparatus and binary hash receipts',
                'actual_binary_bytes_retained': False,
                'limitation': 'This legacy performance artifact does not retain executable bytes or complete native source snapshots.'}
    sources, builds = load(directory / 'source-inputs.json'), load(directory / 'native-builds.json')
    require(sources['apparatus_path'] == APPARATUS and sources['apparatus_sha256'] ==
            digest(git(root, 'show', source + ':' + APPARATUS)), 'source-bound apparatus differs')
    result = {}
    for role, reference, measured in (('control', BASELINE, 'baseline'), ('candidate', source, 'candidate')):
        expected, record, build = native_inputs(root, reference), sources[role], builds[role]
        stage = directory / 'sources' / role
        require(record['commit'] == reference and record['dirty'] is False and
                record['tree'] == git(root, 'rev-parse', reference + '^{tree}').decode().strip() and
                record['inputs'] == expected and build['source'] == record, 'native source ledger differs: ' + role)
        actual = {p.relative_to(stage).as_posix(): digest(p.read_bytes())
                  for prefix in ('native/include', 'native/src') for p in sorted((stage / prefix).rglob('*'))
                  if p.is_file() and p.suffix in ('.hpp', '.h', '.cpp', '.inc')}
        require(actual == expected,
                'retained native source bytes differ: ' + role)
        require(digest((stage / APPARATUS).read_bytes()) == sources['apparatus_sha256'],
                'retained apparatus bytes differ: ' + role)
        require(record['native_inputs_sha256'] == digest(json.dumps(expected, sort_keys=True).encode()),
                'native input-set digest differs: ' + role)
        command, process = build['command'], build['process']
        require(process['returncode'] == 0 and not process.get('timed_out') and command == process['command'] and
                process['log_sha256'] == digest((directory / (role + '-build.log')).read_bytes()),
                'native build did not complete or log changed: ' + role)
        require(len(command) == 13 and Path(command[0]).name == 'g++-13' and
                command[1:5] == ['-std=c++20', '-O2', '-pthread', '-I'] and
                tuple(Path(item).name for item in command[6:10]) == CORE and
                Path(command[10]).name == 'material_renaissance.cpp' and command[11] == '-o',
                'native compiler or translation units differ: ' + role)
        recorded_stage = Path(command[5]).parent.parent
        require(recorded_stage.is_absolute() and recorded_stage.parts[-2:] == ('sources', role) and
                command[5] == str(recorded_stage / 'native/include') and
                command[6:10] == [str(recorded_stage / 'native/src' / name) for name in CORE] and
                command[10:] == [str(recorded_stage / APPARATUS), '-o',
                                 str(recorded_stage.parent.parent / ('material-' + role))],
                'actual compiler used another native snapshot or output: ' + role)
        compiler = (directory / 'compiler-version.log').read_text()
        require(build['compiler'] == compiler and '13.' in compiler.splitlines()[0] and
                build['compiler_process']['returncode'] == 0 and
                build['compiler_process']['log_sha256'] == digest(compiler.encode()) and
                re.fullmatch('[0-9a-f]{64}', build['compiler_binary_sha256']),
                'actual compiler receipt differs: ' + role)
        binary = directory / ('material-' + role)
        require(build['binary_sha256'] == digest(binary.read_bytes()) == report['executables'][measured]['sha256'],
                'retained binary bytes differ from executed native identity: ' + role)
        result[role] = {'source': reference, 'tree': record['tree'], 'inputs': len(expected),
                        'native_inputs_sha256': record['native_inputs_sha256'],
                        'binary_sha256': build['binary_sha256'], 'binary_bytes': binary.stat().st_size,
                        'compiler': compiler.splitlines()[0], 'compiler_binary_sha256': build['compiler_binary_sha256']}
    return {'actual_binary_bytes_retained': True, 'verified_native_builds': result}


def review(directory, root, source):
    path = directory / 'performance.json'
    report = load(path)
    require(report.get('completed') is True and report.get('candidate_source') == source and
            report.get('baseline_source') == BASELINE, 'source or completion differs')
    configuration = {'sizes': [512, 1024, 2048], 'workers': [1, 4], 'repeats': 3, 'ticks': 128,
                     'sparse_ticks': 4096, 'warmup': 32, 'mature_warmup': 1024, 'seed': 807}
    require(report['configuration'] == configuration and
            report['registration']['minimum_median_throughput_retention'] == .95 and
            report['registration']['tail_review_ratio'] == 1.10, 'fixed cohort configuration or thresholds differ')
    raw_path = path.with_suffix('.runs.jsonl')
    rows = [json.loads(line) for line in raw_path.read_text().splitlines() if line.strip()]
    expected = [(scene, size, workers, repeat, role)
                for scene in SCENES for size in (512, 1024, 2048) for workers in (1, 4) for repeat in range(3)
                for role in ((('baseline', 'candidate') if repeat % 2 == 0 else ('candidate', 'baseline'))
                             if scene in SCENES[:2] else ('candidate',))]
    require([(r['scene'], r['side'], r['workers'], r['repeat'], r['role']) for r in rows] == expected,
            'raw rows are missing, duplicated, reordered or additional')
    for row in rows:
        ticks = 4096 if row['scene'] == 'sparse_rest' else 128
        warmup = 1024 if row['scene'] == 'mature_ecology' else 32
        intervals = row['tick_ms']
        require(len(intervals) == ticks == row['semantic_ticks'] and row['first_tick'] == warmup and
                row['last_tick'] == warmup + ticks and row['warmup_ticks'] == warmup and row['seed'] == 807 and
                all(type(v) in (int, float) and math.isfinite(v) and v >= 0 for v in intervals),
                'incomplete or changed original tick interval')
        require(row['command'] == [report['executables'][row['role']]['path'], '--scene', row['scene'],
                '--size', str(row['side']), '--workers', str(row['workers']), '--ticks', str(ticks),
                '--warmup', str(warmup), '--seed', '807'], 'native command differs from registered executable or fixture')
        require(sum(intervals) > 0, 'empty native duration')
        close(row['elapsed_ms'], sum(intervals), 'native total differs from original intervals')
        close(row['ticks_per_second'], 1000 * ticks / sum(intervals), 'native throughput differs')
        ordered = sorted(intervals)
        for name, fraction in (('median_tick_ms', .50), ('p95_tick_ms', .95), ('p99_tick_ms', .99)):
            close(row[name], ordered[math.ceil(ticks * fraction) - 1], 'native nearest-rank percentile differs')
        close(row['maximum_tick_ms'], ordered[-1], 'native maximum differs')
        require(all(re.fullmatch('[0-9a-f]{64}', row[key]) for key in ('setup_tuple_digest', 'final_tuple_digest')),
                'native physical tuple witness absent')
    groups = []
    for scene in SCENES[:2]:
        for side in (512, 1024, 2048):
            for workers in (1, 4):
                sample = [r for r in rows if (r['scene'], r['side'], r['workers']) == (scene, side, workers)]
                group = {'scene': scene, 'side': side, 'workers': workers, 'processes': []}
                reduced = {}
                for role in ('baseline', 'candidate'):
                    values = [r for r in sample if r['role'] == role]
                    reduced[role] = {key: statistics.median(r[key] for r in values)
                                     for key in ('ticks_per_second', 'median_tick_ms', 'p95_tick_ms', 'p99_tick_ms')}
                    reduced[role]['worst_observed_tick_ms'] = max(r['maximum_tick_ms'] for r in values)
                    reduced[role]['observed_workers'] = sorted({r['observed_workers'] for r in values})
                    for row in values:
                        group['processes'].append({key: row[key] for key in
                            ('role', 'repeat', 'ticks_per_second', 'median_tick_ms', 'p95_tick_ms', 'p99_tick_ms',
                             'maximum_tick_ms', 'elapsed_ms', 'wall_seconds_including_setup')})
                group.update(reduced)
                group['throughput_retention'] = reduced['candidate']['ticks_per_second'] / reduced['baseline']['ticks_per_second']
                for level in ('p95', 'p99'):
                    group[level + '_tail_ratio'] = reduced['candidate'][level + '_tick_ms'] / max(reduced['baseline'][level + '_tick_ms'], 1e-12)
                group['tuple_identity_pass'] = all(len({r[key] for r in sample}) == 1 for key in ('setup_tuple_digest', 'final_tuple_digest'))
                present_work = [key for key in WORK if key in sample[0]]
                group['counted_work_equal'] = all(len({r[key] for r in sample}) == 1 for key in present_work)
                group['counted_work'] = {key: sample[0][key] for key in present_work}
                group['median_gate_pass'] = group['throughput_retention'] >= .95
                group['tail_gate_pass'] = max(group['p95_tail_ratio'], group['p99_tail_ratio']) <= 1.10
                recorded = next(g for g in report['groups'] if (g['scene'], g['side'], g['workers']) == (scene, side, workers))
                for key in ('throughput_retention', 'p95_tail_ratio', 'p99_tail_ratio'):
                    close(recorded[key], group[key], 'declared group reduction differs')
                require(recorded['tuple_identity_pass'] == group['tuple_identity_pass'] and
                        recorded['median_throughput_gate_pass'] == group['median_gate_pass'] and
                        recorded['tail_review_required'] == (not group['tail_gate_pass']), 'declared gate differs')
                groups.append(group)
    worker_parity = [{'scene': scene, 'side': side,
                      'pass': len({r['final_tuple_digest'] for r in rows if r['role'] == 'candidate' and
                                   r['scene'] == scene and r['side'] == side}) == 1}
                     for scene in SCENES for side in (512, 1024, 2048)]
    require(worker_parity == report['candidate_worker_parity'], 'declared worker parity differs')
    passed = all(g['median_gate_pass'] and g['tail_gate_pass'] and g['tuple_identity_pass'] and
                 g['counted_work_equal'] for g in groups) and all(g['pass'] for g in worker_parity)
    return {'schema': 'cybersand.material-closure-004.independent-ordinary-review.v1',
            'source': source, 'baseline': BASELINE, 'hardware': report['hardware'],
            'report_sha256': digest(path.read_bytes()), 'raw_rows_sha256': digest(raw_path.read_bytes()),
            'process_count': len(rows), 'native_intervals': sum(len(r['tick_ms']) for r in rows),
            'configuration': configuration, 'build_custody': review_builds(directory, root, source, report),
            'all_ordinary_groups_pass': passed, 'original_disposition': report['disposition'],
            'minimum_retention': min(g['throughput_retention'] for g in groups),
            'maximum_p99_ratio': max(g['p99_tail_ratio'] for g in groups),
            'maximum_p95_ratio': max(g['p95_tail_ratio'] for g in groups),
            'groups': groups, 'worker_parity': worker_parity,
            'literal_state_comparison_claimed': False, 'performance_observation_not_physical_owner_acceptance': True}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', required=True, type=Path)
    parser.add_argument('--git-root', required=True, type=Path)
    parser.add_argument('--source', required=True)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    require(not args.output.exists(), 'never overwrite a prior review')
    result = review(args.directory.resolve(), args.git_root.resolve(), args.source)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    print(json.dumps({key: result[key] for key in ('source', 'hardware', 'all_ordinary_groups_pass',
                     'minimum_retention', 'maximum_p99_ratio', 'maximum_p95_ratio', 'process_count', 'native_intervals')}))


if __name__ == '__main__':
    main()
