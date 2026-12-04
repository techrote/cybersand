#!/usr/bin/env python3
"""Advisory repeated costs for exact authored gallery recipes; not a gate."""
from __future__ import annotations
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import platform
import statistics
import subprocess
import time

ROOT = Path(__file__).resolve().parents[2]

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def stamp():
    return datetime.datetime.now(datetime.timezone.utc).isoformat()

def source_manifest():
    paths = [path for folder in ('native/include', 'native/src')
             for path in (ROOT / folder).rglob('*') if path.is_file()]
    paths += [Path(__file__).resolve(), Path(__file__).with_name('gallery_cost_probe.cpp').resolve()]
    paths += list((ROOT / 'godot/data/material_renaissance002').rglob('*.json'))
    return {str(path.relative_to(ROOT)): sha(path) for path in sorted(paths)}

def prepare_recipe(path, output):
    recipe = json.loads(path.read_bytes())
    if (recipe['width'], recipe['height']) != (512, 512):
        raise ValueError(f'{path}: expected authored512square gallery')
    edits = recipe['edits']
    if not 1 <= len(edits) <= 4096:
        raise ValueError('rectangle count')
    for rectangle in edits:
        if len(rectangle) != 5 or any(type(value) is not int for value in rectangle):
            raise ValueError('rectangle schema')
        x, y, w, h, material = rectangle
        if min(x, y) < 0 or min(w, h) < 1 or x + w > 512 or y + h > 512 or material == 10 or not 0 <= material <= 166:
            raise ValueError('rectangle bounds or material')
    text = f'512 512 {len(edits)}\n' + ''.join(' '.join(map(str, row)) + '\n' for row in edits)
    output.write_text(text)
    return {'id': recipe['id'], 'path': str(path.relative_to(ROOT)), 'source_sha256': sha(path),
            'rectangle_count': len(edits), 'input_sha256': sha(output), 'input': str(output)}

def summarize(records):
    groups = []
    for recipe in sorted({row['recipe'] for row in records}):
        for workers in (1, 4):
            selected = [row['result'] for row in records if row['recipe'] == recipe and row['workers'] == workers]
            if len(selected) != 3:
                raise ValueError('incomplete repetition group')
            for phase_index, name in enumerate(('early_active', 'after_2048')):
                phases = [row['phases'][phase_index] for row in selected]
                if len({row['tuple_sha256'] for row in phases}) != 1:
                    raise ValueError('repeat semantic mismatch')
                elapsed = [row['elapsed_ms'] for row in phases]
                topology = [sum(row['worker_histogram'][i] for row in phases) for i in range(5)]
                groups.append({'recipe': recipe, 'workers': workers, 'phase': name, 'repeats': 3,
                    'median_elapsed_ms': statistics.median(elapsed), 'elapsed_ms_distribution': elapsed,
                    'median_ticks_per_second': statistics.median(row['ticks_per_second'] for row in phases),
                    'minimum_ticks_per_second': min(row['ticks_per_second'] for row in phases),
                    'maximum_ticks_per_second': max(row['ticks_per_second'] for row in phases),
                    'median_p95_tick_ms': statistics.median(row['p95_tick_ms'] for row in phases),
                    'median_p99_tick_ms': statistics.median(row['p99_tick_ms'] for row in phases),
                    'largest_tick_ms': max(row['maximum_tick_ms'] for row in phases),
                    'visited_cells_distribution': [row['visited_cells'] for row in phases],
                    'moved_cells_distribution': [row['moved_cells'] for row in phases],
                    'zero_work_ticks_distribution': [row['zero_work_ticks'] for row in phases],
                    'mean_active_blocks_distribution': [row['mean_active_blocks'] for row in phases],
                    'worker_histogram': topology, 'observed_worker_max': max(i for i, count in enumerate(topology) if count),
                    'tuple_sha256': phases[0]['tuple_sha256'], 'material_counts': phases[0]['material_counts'],
                    'water_quantity': phases[0]['water_quantity']})
    parity = []
    for recipe in sorted({row['recipe'] for row in records}):
        setup = {row['result']['setup_tuple_sha256'] for row in records if row['recipe'] == recipe}
        for name in ('early_active', 'after_2048'):
            states = {row['tuple_sha256'] for row in groups if row['recipe'] == recipe and row['phase'] == name}
            parity.append({'recipe': recipe, 'phase': name, 'setup_equal': len(setup) == 1, 'worker_state_equal': len(states) == 1})
    return groups, parity

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--binary', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--cpus', default='5,6,7,8')
    args = parser.parse_args()
    binary = args.binary.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    affinity = sorted({int(value) for value in args.cpus.split(',')})
    if not set(affinity) <= os.sched_getaffinity(0):
        raise ValueError('requested CPU affinity is unavailable')
    paths = sorted((ROOT / 'godot/data/material_renaissance002').rglob('*.json'))
    if len(paths) != 6:
        raise ValueError('expected six exact authored scenes')
    recipes = [prepare_recipe(path, output / (path.stem + '.rects')) for path in paths]
    inputs = source_manifest()
    plan = [{'repeat': repeat, 'recipe': recipe['id'], 'workers': workers, 'input': recipe['input']}
            for repeat in range(3) for recipe in recipes for workers in ((1,4) if repeat%2 == 0 else (4,1))]
    registration = {'schema': 1, 'classification': 'advisory current-source gallery costs; not a registered acceptance gate',
        'registered_utc': stamp(), 'binary_sha256': sha(binary), 'source_manifest': inputs,
        'platform': platform.platform(), 'compiler': subprocess.check_output(['g++','--version'], text=True).splitlines()[0],
        'compile_options': '-std=c++20 -pthread -O2', 'affinity': affinity,
        'available_affinity': sorted(os.sched_getaffinity(0)), 'recipes': recipes, 'plan': plan,
        'phases': {'early_active': [1,256], 'after_2048': [2049,2304]}, 'parallel_job_threshold': 8,
        'notes': ['Each process advances one authored scene through2304semantic ticks. Only two256-tick windows are timed.',
                  'The later phase is not assumed dormant; visit counts establish whether it rests.',
                  'All timing processes run serially; order alternates workers by repeat. Three repeats describe this host only.',
                  'No rendering, actors, user edits or Godot overhead measured. Requested workers are separate from observed participants.']}
    (output/'registration.json').write_text(json.dumps(registration, sort_keys=True, indent=2)+'\n')
    records = []
    started = stamp()
    with (output/'runs.jsonl').open('x') as stream:
        for index, item in enumerate(plan):
            began = time.monotonic()
            command = ['taskset','-c',','.join(map(str,affinity)),str(binary),item['input'],str(item['workers'])]
            completed = subprocess.run(command, capture_output=True, timeout=240)
            row = {**item, 'ordinal': index, 'recorded_utc': stamp(), 'returncode': completed.returncode,
                   'process_elapsed_seconds': time.monotonic()-began, 'stderr': completed.stderr.decode(errors='replace')}
            if completed.returncode:
                row['stdout'] = completed.stdout.decode(errors='replace')
                stream.write(json.dumps(row,sort_keys=True)+'\n');stream.flush()
                raise RuntimeError(f'probe failed; raw evidence retained: {row}')
            result = json.loads(completed.stdout)
            if result['requested_workers'] != item['workers'] or result['parallel_job_threshold'] != 8:
                raise ValueError('configuration mismatch')
            for phase, expected in zip(result['phases'], (('early_active',1,256),('after_2048',2049,2304))):
                if (phase['name'],phase['first_completed_tick'],phase['last_completed_tick']) != expected:
                    raise ValueError('phase coverage mismatch')
                if len(phase['tick_ms']) != 256 or sum(phase['worker_histogram']) != 256:
                    raise ValueError('missing measured tick')
                if abs(sum(phase['tick_ms'])-phase['elapsed_ms']) > .000001*max(1,phase['elapsed_ms']):
                    raise ValueError('tick aggregate mismatch')
            row['result']=result
            stream.write(json.dumps(row,sort_keys=True)+'\n');stream.flush();records.append(row)
            print(f"{index+1}/36 {item['recipe']} w{item['workers']} r{item['repeat']} {row['process_elapsed_seconds']:.2f}s",flush=True)
    groups, parity = summarize(records)
    current = source_manifest()
    drift = [name for name in sorted(set(current)|set(inputs)) if current.get(name) != inputs.get(name)]
    summary = {'schema':1,'classification':registration['classification'],'started_utc':started,'finished_utc':stamp(),
        'processes':len(records),'advanced_semantic_ticks':len(records)*2304,'measured_semantic_ticks':len(records)*512,
        'binary_sha256':sha(binary),'registration_sha256':sha(output/'registration.json'),'raw_jsonl_sha256':sha(output/'runs.jsonl'),
        'source_drift':drift,'binary_unchanged':sha(binary)==registration['binary_sha256'],'groups':groups,'parity':parity,
        'all_worker_states_equal':all(row['setup_equal'] and row['worker_state_equal'] for row in parity)}
    (output/'summary.json').write_text(json.dumps(summary,sort_keys=True,indent=2)+'\n')
    if drift or not summary['binary_unchanged'] or not summary['all_worker_states_equal']:
        raise RuntimeError('source/binary/semantic mismatch; all rows retained for diagnosis')
    print('gallery costs: all36processes retained;12worker-state comparisons equal; no gate claim')

if __name__ == '__main__':
    main()
