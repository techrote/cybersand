#!/usr/bin/env python3
"""Versioned 100 ms process-accounting observer; retain the original failure.

The unchanged original controller still owns all 112 World lifetimes, ABBA,
physical-state comparisons, memory populations and 600 s process watchdogs.
This adapter supplies only its explicitly registered observer successor.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import scientific_replay_008 as original

ROOT = original.ROOT
APPARATUS = 'tools/material_convergence/probes/botanical_process_residency_008.cpp'
REQUEST = '.github/megaflora-008-residency-observation.json'
WORKFLOW = '.github/workflows/megaflora-008-residency-observation.yml'
BUDGET_NS, SPACING_NS, STABLE_SAMPLES, JOIN_ITERATIONS = 100_000_000, 100_000, 3, 4096
PROTOCOL = 'MEGAFLORA-008-RESIDENCY-ACCOUNTING-OBSERVATION-001'


def expected_request():
    return {'schema': 'cybersand.megaflora008.residency-observation-request.v1',
            'protocol': PROTOCOL, 'candidate_ref': original.FINAL, 'control_ref': original.EAGER,
            'retirement_budget_ns': BUDGET_NS, 'sample_spacing_ns': SPACING_NS,
            'stable_samples_required': STABLE_SAMPLES, 'joined_thread_control_iterations': JOIN_ITERATIONS,
            'world_lifetimes': 112, 'process_watchdog_seconds': 600,
            'original_immediate_observer_failure_preserved': True,
            'original_failure_run_id': 47624191452, 'original_failure_artifact_id': 15977331143,
            'original_failure_artifact_sha256': '918027481d03881809fb647d61ab74db65b3a1e9d7d26727eb35d3cd20296afa',
            'production_native_source_changed': False, 'disposition': 'Draft/HOLD'}


def checked_observer():
    binding = original.checked_observer(original.FINAL, ROOT / '.github/megaflora-008-supplements.json')
    original.require(json.loads((ROOT / REQUEST).read_text()) == expected_request(),
                     'retirement observation registration changed')
    for name in (REQUEST, WORKFLOW, APPARATUS, 'tools/material_convergence/residency_observation_008.py',
                 'tools/material_convergence/test_residency_observation_008.py'):
        raw = (ROOT / name).read_bytes()
        original.require(raw == original.git_bytes(binding['observer_commit'], name),
                         'retirement observer input changed after checkout: ' + name)
        binding['execution_inputs'][name] = original.digest_bytes(raw)
    binding.update(protocol=PROTOCOL, original_observer_request_sha256=binding['request_sha256'],
                   request_sha256=original.compare.digest(ROOT / REQUEST),
                   observer_assumption_corrected=True, original_immediate_failure_preserved=True)
    return binding


def validate_observation(value, initial, *, expect_stable=True):
    original.require(isinstance(value, dict) and value.get('budget_ns') == BUDGET_NS and
                     value.get('sample_spacing_ns') == SPACING_NS and
                     value.get('stable_samples_required') == STABLE_SAMPLES, 'retirement bound changed')
    rows = value.get('samples', [])
    original.require(isinstance(rows, list) and 1 <= len(rows) <= 1024 and all(
        set(row) == {'elapsed_ns', 'threads'} and type(row['elapsed_ns']) is int and row['elapsed_ns'] >= 0
        and type(row['threads']) is int and row['threads'] > 0 for row in rows), 'invalid retirement samples')
    original.require(rows[0]['threads'] == initial and all(
        right['elapsed_ns'] - left['elapsed_ns'] >= SPACING_NS for left, right in zip(rows, rows[1:])),
        'initial count changed or samples reordered/compressed')
    passed = (len(rows) >= STABLE_SAMPLES and rows[-1]['elapsed_ns'] <= BUDGET_NS and
              all(row['threads'] == 1 for row in rows[-STABLE_SAMPLES:]))
    original.require(value.get('stable_single_thread') is passed, 'retirement result differs from actual counts')
    if expect_stable:
        original.require(passed, 'stable retirement not observed within 100 ms')
    else:
        original.require(not passed and initial >= 2 and rows[-1]['elapsed_ns'] >= BUDGET_NS and
                         all(row['threads'] >= 2 for row in rows), 'live-thread negative control did not fail')


def validate_rows(rows, generations, botanical, workers):
    phases = ['process-baseline'] + [phase for _ in range(generations) for phase in
               ('ordinary-resident', 'botanical-resident', 'cleared-live-world', 'world-destroyed')]
    original.require([r['phase'] for r in rows] == phases, 'original residency phase population changed')
    for index, row in enumerate(rows):
        generation = 0 if index == 0 else (index - 1) // 4 + 1
        original.require(row['generation'] == generation and row['botanical_chunks'] == botanical and
                         row['configured_workers'] == workers, 'original residency fixture changed')
        if row['phase'] in ('ordinary-resident', 'botanical-resident'):
            original.require(row['resident_chunks'] == 512 and row['observed_workers'] == workers,
                             'original extent or actual workers changed')
        if row['phase'] == 'world-destroyed':
            original.require(row['malloc_mapped_bytes'] == 0 and row['resident_chunks'] == 0 and
                             row['storage_estimate_bytes'] == 0 and row['reservation_estimate_bytes'] == 0,
                             'World memory or owned storage did not retire')
            validate_observation(row.get('retirement_observation'), row['process_threads'])


def controls(output):
    directory = output / 'accounting-controls'
    directory.mkdir()
    binary = directory / 'source-free-accounting-control'
    command = ['g++-13', '-std=c++20', '-O2', '-pthread', '-DCYBERSAND_RETIREMENT_ACCOUNTING_CONTROL',
               str(ROOT / APPARATUS), '-o', str(binary)]
    build = original.compare.execute(command, directory / 'build.log', ROOT, timeout=1800)
    original.require(build['returncode'] == 0, 'source-free accounting control did not build')
    original.compare.write(directory / 'build.json', {'process': build,
        'apparatus_sha256': original.compare.digest(ROOT / APPARATUS),
        'binary_sha256': original.compare.digest(binary), 'native_implementation_linked': False})
    executor = original.load_retained('largest_literal')
    executor.ROOT = ROOT
    results = {}
    for name, argument, expected_code in (('joined', '--joined-threads', 0), ('live', '--live-thread', 1)):
        target = directory / name
        process = executor.execute([str(binary), argument], target, 60)
        original.require(process['returncode'] == expected_code and process['exit_kind'] == 'natural' and
                         (target / 'stderr.log').stat().st_size == 0, 'accounting control exit changed')
        rows = [json.loads(line) for line in (target / 'stdout.log').read_text().splitlines()]
        original.require(len(rows) == (JOIN_ITERATIONS if name == 'joined' else 1), 'control population changed')
        for index, row in enumerate(rows):
            original.require(row['control'] == ('joined-threads' if name == 'joined' else 'live-thread') and
                             (name != 'joined' or row['iteration'] == index), 'control order changed')
            validate_observation(row['retirement_observation'], row['initial_threads'], expect_stable=name == 'joined')
        results[name] = {'process': process, 'raw_sha256': original.compare.digest(target / 'stdout.log'),
                         'observations': len(rows), 'initial_multiple_thread_observations':
                         sum(row['initial_threads'] > 1 for row in rows), 'native_implementation_linked': False}
    return results


def execute(output):
    control_results = controls(output)
    saved_build, saved_validator = original.fresh_builds, original.validate_residency_rows
    def observer_build(stage, control, apparatus, staged_name, binary_name):
        original.require((control, apparatus, staged_name, binary_name) == (original.EAGER,
            'tools/material_convergence/probes/botanical_process_residency.cpp',
            'native/bench/botanical_process_residency.cpp', 'residency'), 'original residency build changed')
        return saved_build(stage, control, APPARATUS, 'native/bench/botanical_process_residency_008.cpp', binary_name)
    try:
        original.fresh_builds, original.validate_residency_rows = observer_build, validate_rows
        result = original.residency(output)
    finally:
        original.fresh_builds, original.validate_residency_rows = saved_build, saved_validator
    immediate = []
    for run in result['runs']:
        stem = f"{run['cohort']}-{run['sequence']:02d}-{run['role']}"
        for row in map(json.loads, (output / stem / 'stdout.log').read_text().splitlines()):
            if row['phase'] == 'world-destroyed' and row['process_threads'] != 1:
                immediate.append({'process': stem, 'generation': row['generation'], 'initial_threads':
                                  row['process_threads'], 'observation': row['retirement_observation']})
    result.update(controls=control_results, original_immediate_adverse_samples=immediate,
                  observation_charged_to_process_wall_time=True, original_immediate_failure_preserved=True,
                  native_performance_gate_claimed=False, production_native_source_changed=False)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    binding = checked_observer()
    output = args.output.resolve()
    original.require(not output.exists(), 'choose fresh immutable observer evidence')
    output.mkdir(parents=True)
    report = {'schema': 'cybersand.megaflora008.residency-observation.v1', 'status': 'running', **binding}
    original.compare.write(output / 'report.json', report)
    try:
        report['result'] = execute(output)
        report['status'] = 'passed'
    except Exception as error:
        report.update(status='failed', error=str(error))
        raise
    finally:
        original.compare.write(output / 'report.json', report)


if __name__ == '__main__':
    main()
