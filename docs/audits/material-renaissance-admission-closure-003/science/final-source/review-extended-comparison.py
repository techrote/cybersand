#!/usr/bin/env python3
"""Independently reread the complete supplementary local largest-forest ABBA."""
import argparse
import csv
from decimal import Decimal
import gzip
import hashlib
import io
import json
import math
from pathlib import Path
import re
import statistics
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--repository', type=Path, required=True)
parser.add_argument('--evidence', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
ROOT, BASE = args.repository.resolve(), args.evidence.resolve()
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import delivery_contract

CONTROL = '867b31fcb3bee9a7b092e74641e30053fe1bb27a'
CANDIDATE = '6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b'
FINAL = '58186571629d0eba0cd9616b14b04b60921c77a5'
APPARATUS = '935850ef18ad2220a23abb7fd7dad9bea5faa0f1'
CASE = 'botanical-forest-8192x1024'
FIELDS = 'tick native_ns visited_cells moved_cells active_chunks_before active_chunks_after active_blocks_after dirty_chunks scheduled_cores chunk_allocations temperature_field_allocations deferred_events observed_workers phase_0_jobs phase_1_jobs phase_2_jobs phase_3_jobs'.split()
FLAGS = ['-std=c++20', '-O2', '-g0', '-pthread', '-Inative/include', '-Wall', '-Wextra']


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def git(*command):
    return subprocess.check_output(['git', *command], cwd=ROOT)


def window(rows):
    values = sorted(int(r['native_ns']) for r in rows)
    return {'ticks': len(rows), 'native_seconds': sum(values) / 1e9,
            'ticks_per_second': len(rows) * 1e9 / sum(values),
            **{f'p{p}_ms': values[math.ceil(len(values) * p / 100) - 1] / 1e6 for p in (50, 95, 99)},
            'maximum_ms': max(values) / 1e6,
            'visited_cells': sum(int(r['visited_cells']) for r in rows),
            'scheduled_cores': sum(int(r['scheduled_cores']) for r in rows),
            'observed_workers_maximum': max(int(r['observed_workers']) for r in rows)}


def main():
    r = json.loads((BASE / 'report.json').read_bytes())
    require(r['status'] == 'supplement-passed-original-failure-retained' and
            r['original_requirement_disposition'] == 'failed' and r['owner_adjudication_required'] and
            r['physical_owner_acceptance'] is False, 'supplement or original disposition differs')
    require(r['registration'] == {'biological_algorithm_changed': False, 'case': CASE,
            'native_timer_changed': False, 'order': ['control', 'candidate', 'candidate', 'control'],
            'original_admission_changed': False, 'original_native_budget_seconds': 600,
            'planned_ticks': 32768, 'supplementary_native_budget_seconds': 3600,
            'wall_watchdog_seconds': 4200, 'workers': 1}, 'registered supplementary scope differs')
    execution = json.loads((BASE / 'execution-inputs.json').read_bytes())
    require(execution['apparatus_commit'] == APPARATUS and len(execution['execution_inputs']) == 6,
            'controller input custody incomplete')
    for item in execution['execution_inputs']:
        raw = (BASE / 'execution-inputs' / item['path']).read_bytes()
        require(len(raw) == item['bytes'] and sha(raw) == item['sha256'] and
                raw == git('show', APPARATUS + ':' + item['path']), 'executed controller input differs')
    sources = json.loads((BASE / 'source-inputs.json').read_bytes())
    require(r['source_inputs'] == sources, 'source reports differ')
    native_inputs = {}
    for role, ref in (('control', CONTROL), ('candidate', CANDIDATE)):
        source, build = sources[role], r['builds'][role]
        inputs = delivery_contract.committed_inputs(ROOT, ref)
        native_inputs[role] = inputs
        require(source['commit'] == ref and source['dirty'] is False and source['inputs'] == inputs and
                source['tree'] == git('rev-parse', ref + '^{tree}').decode().strip() and
                source['native_inputs_sha256'] == sha(json.dumps(inputs, sort_keys=True).encode()) and
                build['source'] == source, 'complete native source identity differs')
        require(build['flags'] == FLAGS and build['sanitizers'] is False and
                len(build['processes']) == 5 and '14.2.0' in build['compiler'], 'normal compiler population differs')
        for name, expected in inputs.items():
            require(sha((BASE / 'sources' / role / name).read_bytes()) == expected, 'staged native input differs')
        for name in ('native/bench/megaflora_extended_window.cpp', 'native/bench/megaflora_scale.cpp'):
            require((BASE / 'sources' / role / name).read_bytes() == git('show', APPARATUS + ':' + name),
                    'compiled original apparatus or explicit long-budget adapter differs')
        binary = BASE / 'build' / role / 'extended-window'
        require(sha(binary.read_bytes()) == build['binary_sha256'], 'executed binary identity differs')
        for process in build['processes']:
            require(process['returncode'] == 0 and sha((BASE / 'build' / role / Path(process['log']).name).read_bytes())
                    == process['log_sha256'], 'compiler process or original log differs')
    require(delivery_contract.committed_inputs(ROOT, FINAL) == native_inputs['candidate'],
            'final native input equivalence is not complete')
    order = ('control', 'candidate', 'candidate', 'control')
    require([(row['sequence'], row['role']) for row in r['runs']] == list(enumerate(order)), 'ABBA order differs')
    reduced, semantic, census, recipe = [], None, None, None
    for index, run in enumerate(r['runs']):
        role, process = run['role'], run['process']
        directory = BASE / 'runs' / f'{index}-{role}' / CASE
        require(process['returncode'] == 0 and process['timeout_seconds'] == 4200 and
                process['command'][:3] == ['taskset', '-c', '1'] and process['command'][-1] == sources[role]['commit'] and
                Path(process['command'][3]).parts[-2:] == (role, 'extended-window') and
                sha((BASE / f'{index}-{role}.log').read_bytes()) == process['log_sha256'], 'original native execution differs')
        for phase in ('host_before', 'host_after'):
            require(run[phase]['shared_host'] is True and run[phase]['frequency_or_contention_controlled'] is False and
                    run[phase]['controller_affinity'] == [0, 1, 2], 'shared-host limitation absent')
        raw = {}
        inventory = json.loads((directory / 'raw-inventory.json').read_bytes())
        require({v['path'] for v in inventory} == {'ticks.csv', 'snapshots.jsonl', 'events.jsonl'}, 'raw ledger inventory differs')
        for item in inventory:
            packed = (directory / item['retained_as']).read_bytes()
            raw[item['path']] = gzip.decompress(packed)
            require(sha(packed) == item['retained_sha256'] and len(raw[item['path']]) == item['bytes'] and
                    sha(raw[item['path']]) == item['sha256'], 'sealed original ledger differs')
        require(raw['ticks.csv'].endswith(b'\n') and raw['events.jsonl'] == b'', 'partial ledger or unexpected damage')
        reader = csv.DictReader(io.StringIO(raw['ticks.csv'].decode()))
        require(reader.fieldnames == FIELDS, 'work ledger schema differs')
        rows = list(reader)
        require(len(rows) == 32768 and all(set(v) == set(FIELDS) and all(re.fullmatch(r'[0-9]+', x or '') for x in v.values())
                                         for v in rows), 'incomplete or malformed semantic ledger')
        require([int(v['tick']) for v in rows] == list(range(1, 32769)) and
                {int(v['observed_workers']) for v in rows} <= {0, 1} and
                max(int(v['observed_workers']) for v in rows) == 1,
                'tick or actual worker population differs')
        work = [{k: v for k, v in row.items() if k != 'native_ns'} for row in rows]
        if semantic is None:
            semantic = work
        require(work == semantic, 'complete semantic work differs between sources or repeats')
        s = json.loads((directory / 'summary.json').read_bytes(), parse_float=Decimal)
        total = sum(int(v['native_ns']) for v in rows)
        quantum = Decimal(10) ** (s['native_seconds'].adjusted() - 11)
        require(abs(Decimal(total) - s['native_seconds'] * 1_000_000_000) <= quantum * 500_000_000,
                'summed nanoseconds differ beyond original twelve-significant-digit precision')
        require(s['completed_ticks'] == s['planned_ticks'] == 32768 and s['completed_window'] and
                (s['width'], s['height'], s['configured_workers'], s['native_budget_seconds']) == (8192, 1024, 1, 3600) and
                s['content_hash'] == '417c0de03731a2d1' and s['final_flora'] == 812661,
                'complete original scientific window differs')
        quiet = lambda row: int(row['visited_cells']) == 0 and int(row['active_blocks_after']) == 0
        rest = [row for row in rows if quiet(row)]
        wrap = lambda row: int(row['tick']) > 1 and (int(row['tick']) - 1) % 255 == 0
        groups = {'all': rows, 'active': [row for row in rows if not quiet(row)], 'rest': rest,
                  'rest_epoch_wraps': [row for row in rest if wrap(row)], 'rest_nonwrap': [row for row in rest if not wrap(row)]}
        windows = {name: window(values) for name, values in groups.items()}
        require(all(windows[k] == run['result'][k] for k in windows), 'reported phase statistics differ')
        require([int(v['tick']) for v in rest] == list(range(21247, 32769)), 'rest semantic boundary differs')
        current_recipe = (directory / 'seed-recipe.rects').read_bytes()
        current_census = [{k: v for k, v in json.loads(line).items() if k not in
                          ('owned_storage_estimate_bytes', 'reservation_estimate_bytes')}
                         for line in raw['snapshots.jsonl'].splitlines()]
        if recipe is None:
            recipe, census = current_recipe, current_census
        require(recipe == current_recipe and census == current_census, 'authored recipe or biological census differs')
        reduced.append({'sequence': index, 'role': role, 'windows': windows, 'process': process,
                        'host_before': run['host_before'], 'host_after': run['host_after'],
                        'memory': run['result']['memory'], 'raw_tick_sha256': sha(raw['ticks.csv'])})
    ratios = {phase: statistics.median(x['windows'][phase]['ticks_per_second'] for x in reduced if x['role'] == 'candidate') /
              statistics.median(x['windows'][phase]['ticks_per_second'] for x in reduced if x['role'] == 'control')
              for phase in reduced[0]['windows']}
    require(all(value == r['supplementary_comparison']['speedups'][phase]['candidate_over_control'] for phase, value in ratios.items()),
            'supplementary median semantic throughput ratio differs')
    output = {'schema': 'cybersand.material-closure-003.independent-extended-review.v1', 'status': 'passed',
              'control_source': CONTROL, 'executed_candidate_source': CANDIDATE, 'apparatus_source': APPARATUS,
              'final_source_with_identical_native_inputs': FINAL, 'local_timing_relabelled_as_final_execution': False,
              'native_input_counts': {k: len(v) for k, v in native_inputs.items()}, 'hardware': r['hardware'],
              'registration': r['registration'], 'report_sha256': sha((BASE / 'report.json').read_bytes()),
              'complete_semantic_work_rows_per_run': 32768, 'runs': reduced, 'median_throughput_ratios': ratios,
              'original_600_second_matched_requirement': 'failed', 'owner_adjudication_required': True,
              'physical_owner_acceptance': False, 'official_budget_changed': False,
              'scope': 'Shared Intel Xeon 8573C/GCC14, one-worker supplementary 3600-native-second ABBA; not a pristine-host, AMD or original-budget admission'}
    args.output.write_text(json.dumps(output, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'status': 'passed', 'complete_runs': 4, 'ratios': ratios, 'original_requirement': 'failed'}))


if __name__ == '__main__':
    main()
