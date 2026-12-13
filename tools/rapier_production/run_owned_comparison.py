#!/usr/bin/env python3
"""Compare two exact owned-session sources with identical admitted runtimes.

The original active-motion oracle is inherited unchanged. A separate sleeping
scenario verifies actual sleep bits, stationary poses and zero velocities, and
must detect omitted sleep and spurious wake controls before timing is admitted.
"""
import argparse
import io
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import tarfile
import tempfile
import time

import inspect_hosted_campaigns as inspect
import native_runtime
import run_candidate_adversarial as admission
import run_coupled_matrix as matrix

ROOT = Path(__file__).resolve().parents[2]
OWNER = 'godot/scripts/rapier_owned_session.gd'
WRAPPER = 'tools/rapier_production/owned_observation_probe.gd'
FROZEN = 'tools/rapier_synthesis/workload_probe.gd'
NAMES = ('reference-owned', 'candidate-owned')


def stage(root, source, destination, backend, native):
    raw = subprocess.check_output(['git', '-C', str(root), 'archive', source, 'godot'],
        env={**os.environ, 'GIT_LFS_SKIP_SMUDGE': '1'})
    with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
        archive.extractall(destination, filter='data')
    project = destination / 'godot'
    for record in (backend, native):
        path = project / record['runtime_path']
        path.unlink()
        try: os.link(record['library'], path)
        except OSError: shutil.copy2(record['library'], path)
        admission.require(admission.digest(path) == record['runtime_sha256'], 'Staged runtime changed')
    frozen = project / 'qualification/owned_performance_frozen_probe.gd'
    frozen.parent.mkdir(parents=True, exist_ok=True)
    frozen.write_bytes((ROOT / FROZEN).read_bytes())
    probe = destination / FROZEN
    probe.parent.mkdir(parents=True)
    probe.write_bytes((ROOT / WRAPPER).read_bytes())
    return matrix.project_inventory(destination)


def inspect_attempt(directory, row):
    path = directory / ('%s-r%02d' % (row['config']['id'], row['attempt']))
    result = admission.strict_json(path / 'result.json')
    for key, name in [('result_sha256', 'result.json'), ('stdout_sha256', 'stdout.txt'), ('stderr_sha256', 'stderr.txt')]:
        admission.require(admission.digest(path / name) == row[key], 'Owned comparison original changed')
    admission.require(not row.get('timed_out') and not row.get('runtime_diagnostics')
        and set(row.get('problems', [])) <= {'process_failed', 'fixture_failed'}, 'Owned comparison process execution failed')
    ticks = row['config']['warmup'] + row['config']['steps']
    admission.require(result.get('completed_ticks') == result.get('manual_steps') == ticks
        and result.get('body_count') == row['config']['bodies'], 'Owned comparison lost semantic work')
    inspect.inspect_workload_result(result, row, (path / 'stdout.txt').read_text(errors='replace'),
                                   (path / 'stderr.txt').read_text(errors='replace'))
    return result


def compare(rows, profiles, repetitions):
    result = {}
    for case in profiles:
        key = 'w%d-%s' % (case['workers'], case['id'])
        groups = {name: sorted((row for row in rows if row['configuration'] == name and row['profile_key'] == key),
                               key=lambda row: row['attempt']) for name in NAMES}
        valid = all(len(group) == repetitions and [row['attempt'] for row in group] == list(range(repetitions))
                    and all(row['status'] == 'pass' for row in group) for group in groups.values())
        traces = [row.get('trace_sha256') for group in groups.values() for row in group]
        exact = valid and all(traces) and len(set(traces)) == 1
        pair = {'physical_all_pass': valid, 'physical_trace_exact': exact, 'timing_comparable': exact,
                'configurations': {}}
        if exact:
            for name, group in groups.items():
                pair['configurations'][name] = {'semantic_ticks_s': statistics.median(row['transaction_steps_per_second'] for row in group),
                    'phase_median_us': {phase: statistics.median(row['timing_us'][phase]['median'] for row in group)
                                        for phase in group[0]['timing_us']},
                    'latency_us': {phase: {q: [row['timing_us'][phase][q] for row in group] for q in ('median', 'p95', 'p99', 'max')}
                                   for phase in group[0]['timing_us']}}
            ratios = [groups[NAMES[1]][i]['transaction_steps_per_second'] / groups[NAMES[0]][i]['transaction_steps_per_second']
                      for i in range(repetitions)]
            pair.update(paired_ratios=ratios, paired_ratio_median=statistics.median(ratios),
                semantic_throughput_ratio=pair['configurations'][NAMES[1]]['semantic_ticks_s'] / pair['configurations'][NAMES[0]]['semantic_ticks_s'])
        result[key] = pair
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target-root', type=Path, required=True)
    parser.add_argument('--backend-source-root', type=Path, help='Explicit independent source checkout of the admitted backend build')
    parser.add_argument('--reference-source', required=True)
    parser.add_argument('--candidate-source', required=True)
    parser.add_argument('--rapier-build', type=Path, required=True)
    parser.add_argument('--expected-build-source', required=True)
    parser.add_argument('--native-build', type=Path, required=True)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--repetitions', type=int, choices=range(2, 9), default=4)
    parser.add_argument('--workers', type=int, nargs='+', default=[1, 4])
    parser.add_argument('--populations', type=int, nargs='+', default=[32, 128, 256])
    parser.add_argument('--wall-budget', type=float, default=1800)
    args = parser.parse_args()
    root, output, engine = args.target_root.resolve(), args.output.resolve(), args.godot.resolve()
    admission.require(not output.exists(), 'Choose a new output to retain prior evidence')
    admission.require(args.workers and len(set(args.workers)) == len(args.workers) and set(args.workers) <= {1, 4}
        and args.populations and len(set(args.populations)) == len(args.populations) and set(args.populations) <= {32, 128, 256},
        'Unregistered comparison profile')
    for source in (args.reference_source, args.candidate_source):
        admission.require(bool(admission.SHA1.fullmatch(source)), 'Exact source commits required')
    admission.require(admission.git(root, 'rev-parse', 'HEAD') == args.candidate_source, 'Candidate checkout source differs')
    changed = admission.git(root, 'diff', '--name-only', args.reference_source, args.candidate_source, '--', 'godot').splitlines()
    admission.require(changed == [OWNER], 'Comparison requires precisely the owner-only application change')
    matrix.tracked_identity(root)
    backend_source_root = args.backend_source_root.resolve() if args.backend_source_root else root
    backend = admission.verify_build(backend_source_root, args.rapier_build, args.expected_build_source, engine)
    native = native_runtime.verify(root, args.native_build, backend['platform'])
    if backend_source_root == root:
        for relative, digest in backend['backend_input_sha256'].items():
            admission.require(admission.sha(admission.blob(root, args.reference_source, relative)) == digest,
                              'Reference compiled backend input differs')
    else:
        admission.require(not admission.git(root, 'diff', '--name-only', args.reference_source, args.candidate_source,
            '--', admission.APPARATUS, 'third_party/rapier-bvh-build.lock.json'),
            'Application variants changed their backend context as well as owner source')
    for relative, digest in native['manifest']['source_inputs'].items():
        admission.require(admission.sha(admission.blob(root, args.reference_source, relative).replace(b'\r\n', b'\n')) == digest,
                          'Reference compiled native input differs')
    admission.require(native_runtime.inputs(root, args.reference_source) == native['manifest']['build_inputs'],
                      'Reference native build tooling differs')
    apparatus = matrix.apparatus_identity(ROOT)
    for relative in (WRAPPER, Path(__file__).relative_to(ROOT).as_posix()):
        raw = (ROOT / relative).read_bytes()
        admission.require(raw == admission.blob(ROOT, apparatus['head'], relative), 'Uncommitted comparison apparatus')
        apparatus['source_sha256'][relative] = admission.sha(raw)
    for source in (args.reference_source, args.candidate_source):
        admission.require(admission.blob(root, source, FROZEN) == (ROOT / FROZEN).read_bytes(), 'Physical base oracle differs')
    profiles = [{'id': '%s_%d' % (phase, count), 'scenario': 'free' if phase == 'active' else 'sleeping',
        'bodies': count, 'phase': phase, 'warmup': 60, 'steps': 180, 'workers': workers, 'extent': [1024, 512]}
        for workers in args.workers for count in args.populations for phase in ('active', 'sleeping')]
    output.mkdir(parents=True)
    report = {'schema': 'cybersand.rapier-production.owned-source-comparison.v1', 'complete': False, 'ok': False,
        'source': {name: {'head': source, 'tree': admission.git(root, 'rev-parse', source + '^{tree}')}
                   for name, source in zip(NAMES, (args.reference_source, args.candidate_source))},
        'source_difference': changed, 'apparatus': apparatus, 'engine_sha256': admission.digest(engine),
        'backend_source_root': str(backend_source_root),
        'backend': {key: value for key, value in backend.items() if key != 'library'},
        'native': {key: value for key, value in native.items() if key != 'library'},
        'profiles': profiles, 'repetitions': args.repetitions, 'rows': [], 'negative_controls': [], 'pairs': {},
        'host_before': matrix.host_context(), 'host_contention_controlled': False, 'ordering': 'interleaved ABBA',
        'expected_processes': len(profiles) * len(NAMES) * args.repetitions,
        'owner_physical_acceptance': False, 'performance_equivalence_claim': False,
        'scope': 'Same-runtime owned-session source comparison; inherited active physical oracle unchanged, additive sleeping controls'}
    summary = output / 'summary.json'
    workloads = matrix.load_module(ROOT / 'tools/rapier_synthesis/run_workloads.py', 'owned_comparison_workloads')
    deadline = time.monotonic() + args.wall_budget
    try:
        with tempfile.TemporaryDirectory(prefix='cybersand-owned-comparison-') as temporary:
            stages, inventory = {}, {}
            for name in NAMES:
                destination = Path(temporary) / name
                destination.mkdir()
                inventory[name] = stage(root, report['source'][name]['head'], destination, backend, native)
                stages[name] = destination
                with (output / (name + '-import.log')).open('wb') as stream:
                    process = subprocess.run([str(engine), '--headless', '--audio-driver', 'Dummy', '--path', str(destination / 'godot'),
                        '--editor', '--quit'], stdout=stream, stderr=subprocess.STDOUT, timeout=120)
                text = (output / (name + '-import.log')).read_text(errors='replace')
                admission.require(process.returncode == 0 and 'ERROR:' not in text, 'Owned comparison import failed')
            report['staging'] = inventory
            for name in NAMES:
                for control in ('omit_sleep', 'spurious_wake'):
                    case = dict(profiles[0], id='control_' + control, scenario='sleeping', bodies=32, workers=1, control=control, backend='owned')
                    directory = output / ('negative-' + name)
                    directory.mkdir(exist_ok=True)
                    row = workloads.run(stages[name], engine, directory, case, 0, 120)
                    result = inspect_attempt(directory, row)
                    row['configuration'] = name
                    row['detected'] = row['status'] == 'fail' and result.get('failures') == ['sleeping_body_state']
                    report['negative_controls'].append(row)
                    matrix.write(summary, report)
                    admission.require(row['detected'], 'Sleeping negative control was not specifically detected')
            for block, name, profile, repeat in matrix.schedule(profiles, NAMES, args.repetitions, 'interleaved'):
                remaining = deadline - time.monotonic()
                admission.require(remaining > 1, 'Owned comparison exhausted wall budget')
                directory = output / ('block-%02d-%s' % (block, name)) / ('w%d' % profile['workers'])
                directory.mkdir(parents=True, exist_ok=True)
                row = workloads.run(stages[name], engine, directory, dict(profile, backend='owned'), repeat, min(120, remaining))
                inspect_attempt(directory, row)
                row.update(configuration=name, profile_key='w%d-%s' % (profile['workers'], profile['id']), block=block)
                report['rows'].append(row)
                matrix.write(summary, report)
                print(name, row['profile_key'], row['status'], flush=True)
            report['source_drift'] = {name: matrix.project_inventory(stages[name]) != inventory[name] for name in NAMES}
            report['pairs'] = compare(report['rows'], profiles, args.repetitions)
            report['complete'] = len(report['rows']) == report['expected_processes'] and not any(report['source_drift'].values())
            report['ok'] = report['complete'] and all(pair['timing_comparable'] for pair in report['pairs'].values())
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        report['host_after'] = matrix.host_context()
        matrix.write(summary, report)
    print(json.dumps({'ok': report['ok'], 'processes': len(report['rows']), 'error': report.get('error')}))
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
