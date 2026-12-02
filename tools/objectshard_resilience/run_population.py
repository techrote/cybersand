"""Authenticate and execute the fixed coupled ObjectShard population matrix.

Twenty ordinary native World/Godot/Rapier processes retain cold, naturally
settled (or explicitly persistent contact), and post-mutation windows. These
are measurements, not FPS budgets, full CI, or physical owner acceptance.
"""
from __future__ import annotations

# Apply the focused runner's cache admission before repository helper imports.
# Disabling cache writes alone does not prevent importing an existing cache.
import os as _bootstrap_os
import sys as _bootstrap_sys
_bootstrap_sys.dont_write_bytecode = True
_bootstrap_sys.pycache_prefix = None
_bootstrap_os.environ.pop('PYTHONPYCACHEPREFIX', None)
_bootstrap_os.environ['PYTHONDONTWRITEBYTECODE'] = '1'
_bootstrap_source = _bootstrap_os.path.abspath(_bootstrap_os.path.join(_bootstrap_os.path.dirname(__file__), '../..'))
for _bootstrap_part in ('tools', 'godot'):
    for _bootstrap_directory, _bootstrap_dirs, _bootstrap_files in _bootstrap_os.walk(
            _bootstrap_os.path.join(_bootstrap_source, _bootstrap_part)):
        if any(_bootstrap_os.path.islink(_bootstrap_os.path.join(_bootstrap_directory, name))
               or getattr(_bootstrap_os.path, 'isjunction', lambda _path: False)(
                   _bootstrap_os.path.join(_bootstrap_directory, name))
               for name in (*_bootstrap_dirs, *_bootstrap_files)):
            raise RuntimeError('Linked source entry before helper imports: ' + _bootstrap_directory)
        if any(name.lower().endswith('.pyc') for name in _bootstrap_files):
            raise RuntimeError('Untracked executable Python cache before helper imports: ' + _bootstrap_directory)

import argparse
import json
import math
import os
from pathlib import Path
import time

from support import ENGINE_SHA256, ROOT, common, digest, focused_driver, require, write_json
import source_custody

focus = focused_driver()
RECORD = 'POPULATION-QUALIFICATION.json'
SCHEMA = 'objectshard-m4-admission-population-campaign-v1'
RECEIPT_SCHEMA = 'objectshard-m4-dynamics-population-v1'
SCRIPT = 'godot/tests/profile_object_shard_m4_dynamics_population.gd'
SECONDS = 4
CASES = {f'population-{medium}-{bodies}': {'medium': medium, 'bodies': bodies}
         for medium in ('dry', 'water', 'sand', 'lava') for bodies in (0, 1, 3, 6, 12)}
SELECTION = {name: RECEIPT_SCHEMA for name in CASES}
COSTS = ('callback_usec', 'observed_semantic_interval_usec', 'native_tick_ms',
         'worker_step_ms', 'snapshot_copy_ms', 'snapshot_publication_ms')
INPUTS = (SCRIPT, 'godot/tests/support/object_shard_m4_workbench_fixture.gd',
          'godot/tests/support/object_shard_m4_dynamics_cut.gd',
          'tools/objectshard_resilience/run_population.py',
          'tools/objectshard_resilience/run_focus.py',
          'tools/objectshard_resilience/support.py',
          'tools/objectshard_resilience/source_custody.py')


def distribution(values):
    require(isinstance(values, list) and all(type(value) in (int, float)
            and math.isfinite(value) and value >= 0 for value in values), 'Invalid population cost samples')
    if not values:
        return {'samples': 0}
    ordered = sorted(values)
    return {'samples': len(ordered), 'p50': ordered[math.ceil(len(ordered) * .50) - 1],
            'p95': ordered[math.ceil(len(ordered) * .95) - 1],
            'p99': ordered[math.ceil(len(ordered) * .99) - 1], 'worst': ordered[-1]}


def summarize(value, spec, source_commit, rendered):
    """Independently replay measured clocks, cohorts and tails from raw rows."""
    count, medium = spec['bodies'], spec['medium']
    require(value.get('source_commit') == source_commit
            and value.get('requested_bodies') == count and value.get('medium') == medium
            and value.get('requested_window_seconds') == SECONDS, 'Population receipt selection differs')
    require(isinstance(value.get('display'), str)
            and (value['display'] != 'headless') == rendered, 'Population receipt display mode differs')
    require(value.get('canvas') == [512, 512] and value.get('view_size') == [512, 512]
            and value.get('camera_origin') == [0, 0], 'Population geometry or observation viewport differs')
    require(value.get('cold_all_awake_observed') is True, 'Missing actual all-awake cold cohort')
    opportunity = value.get('settled_opportunity', {})
    settled = value.get('settled_established')
    require(type(settled) is bool and opportunity.get('established') is settled
            and opportunity.get('maximum_ticks') == 480
            and opportunity.get('maximum_boundary_drain_ticks') == 1
            and type(value.get('warmup_ticks')) is int and 120 <= value['warmup_ticks'] <= 481
            and opportunity.get('warmup_ticks') == value['warmup_ticks'], 'Unbounded or missing natural sleep opportunity')
    require(medium != 'dry' or settled, 'Dry settled population did not naturally sleep')
    require(settled or value['warmup_ticks'] >= 480, 'Persistent-contact window omitted its full sleep opportunity')
    phase = 'settled' if settled else 'persistent_contact'
    require(('persistent_contact' if settled else 'settled') not in value,
            'Conflicting settled and persistent-contact claims')
    if settled:
        require(opportunity.get('actual_backend_counts') == {'owned': count, 'awake': 0},
                'Settled opportunity has an awake actual backend body')
    phases = {}
    execution = None
    for name in ('cold_post_admission', phase, 'post_mutation'):
        row = value.get(name, {})
        elapsed = row.get('elapsed_usec')
        require(type(elapsed) is int and elapsed >= SECONDS * 1_000_000
                and row.get('held_reason') == '', 'Population window truncated or held: ' + name)
        ticks, intervals, segments = (row.get(key) for key in
                                     ('semantic_ticks', 'physical_intervals', 'actual_main_segments'))
        require(all(type(number) is int and number > 0 for number in (ticks, intervals, segments))
                and abs(ticks - intervals) <= 1 and abs(segments - 4 * intervals) <= 4,
                'Actual semantic/physical clocks failed: ' + name)
        settings = row.get('execution_before', {})
        require(settings == row.get('execution_after')
                and type(settings.get('native_worker_request')) is int
                and type(settings.get('native_worker_capacity')) is int and settings['native_worker_capacity'] > 0
                and type(settings.get('physics_ticks_per_second')) is int and settings['physics_ticks_per_second'] > 0
                and isinstance(settings.get('liquid_policy'), list), 'Execution policy changed or absent: ' + name)
        require(execution is None or execution == settings, 'Execution policy changed between population phases')
        execution = settings
        for rate, events in (('semantic_ticks_per_second', ticks),
                             ('physical_intervals_per_second', intervals),
                             ('physical_segments_per_second', segments)):
            measured = row.get(rate)
            require(type(measured) in (int, float) and math.isfinite(measured)
                    and math.isclose(measured, events * 1_000_000 / elapsed, rel_tol=1e-12, abs_tol=1e-8),
                    'Population rate disagrees with actual clock: ' + name + '/' + rate)
        for boundary in ('actual_before', 'actual_after', 'native_counts_before', 'native_counts_after'):
            counts = row.get(boundary, {})
            require(counts.get('owned') == count and type(counts.get('awake')) is int
                    and 0 <= counts['awake'] <= count, 'Population boundary differs: ' + name)
        cohorts = row.get('cohorts', {})
        require(isinstance(cohorts, dict) and cohorts, 'Missing population cohorts: ' + name)
        for key, cohort in cohorts.items():
            pieces = key.split('/')
            require(len(pieces) == 2 and all(piece.isdecimal() for piece in pieces)
                    and int(pieces[0]) == count and 0 <= int(pieces[1]) <= count,
                    'Changed population within measured window: ' + name)
            require(all(type(cohort.get(field)) is int and cohort[field] >= 0
                        for field in ('wall_usec', 'semantic_ticks', 'callbacks')),
                    'Invalid cohort clock: ' + name)
        require(sum(cohort['wall_usec'] for cohort in cohorts.values()) <= elapsed
                and sum(cohort['semantic_ticks'] for cohort in cohorts.values()) == ticks,
                'Cohort clocks disagree with measured window: ' + name)
        if name == 'settled':
            require(set(cohorts) == {f'{count}/0'} and all(row[boundary]['awake'] == 0
                    for boundary in ('actual_before', 'actual_after', 'native_counts_before', 'native_counts_after')),
                    'Whole settled window contains an awake body')
        raw, tails = row.get('raw_cost_samples', {}), row.get('cost_distributions', {})
        require(set(raw) == set(tails) == set(COSTS), 'Incomplete population latency inventory: ' + name)
        for cost in COSTS:
            expected = distribution(raw[cost])
            require(tails[cost] == expected and expected['samples'] > 0,
                    'Population latency tail differs from original samples: ' + name + '/' + cost)
        sampling = row.get('sampling', {})
        require(all(type(sampling.get(field)) is int and sampling[field] >= 0
                    for field in ('skipped_snapshot_ticks', 'batched_tick_observations')),
                'Missing explicit observation gaps: ' + name)
        phases[name] = {key: row[key] for key in (
            'elapsed_usec', 'semantic_ticks', 'physical_intervals', 'actual_main_segments',
            'semantic_ticks_per_second', 'physical_intervals_per_second', 'physical_segments_per_second',
            'actual_before', 'actual_after', 'execution_before', 'execution_after', 'cohorts', 'cost_distributions', 'sampling',
            'native_counter_deltas', 'worker_counter_deltas', 'runtime_counter_deltas',
            'main_stage_deltas', 'control_timing_deltas', 'scope')}
    mutations = value.get('mutations')
    require(isinstance(mutations, list) and len(mutations) == count
            and len({item.get('owner') for item in mutations}) == count,
            'Missing or duplicate source-bound geometry mutations')
    for mutation in mutations:
        require(type(mutation.get('rid')) is int and mutation['rid'] > 0
                and type(mutation.get('old_revision')) is int and type(mutation.get('new_revision')) is int
                and mutation['new_revision'] > mutation['old_revision']
                and mutation.get('receipt', {}).get('outcome') == 'Applied',
                'Geometry mutation did not complete on an actual physical owner')
    require(value.get('mutation_latency_usec') == distribution([item.get('elapsed_usec') for item in mutations]),
            'Geometry mutation tails differ from source-bound receipts')
    material = 43 if medium == 'lava' else 7
    expected_quantity = 960 - count if medium == 'lava' else 972 - 2 * count
    require(value.get('structural_material') == material
            and value.get('final_structural_material_count') == expected_quantity,
            'Population mutation quantity ledger differs')
    return {'bodies': count, 'medium': medium, 'structural_material': material,
            'recipe_sha256': value.get('recipe_sha256'), 'execution': execution, 'settled_opportunity': opportunity,
            'mutation_latency_usec': value['mutation_latency_usec'], 'phases': phases,
            'checks': value['checks'], 'failures': value['failures']}


def verify(folder: Path, source: Path, runtime: Path, platform: str):
    record = json.loads((folder / RECORD).read_bytes())
    require(record.get('schema') == SCHEMA and record.get('status') == 'passed'
            and record.get('failures') == [], 'Population campaign failed or absent')
    require(record.get('physical_owner_accepted') is False
            and record.get('full_integrated_qualification') is False,
            'Population measurements cannot grant full CI or physical acceptance')
    require(record.get('source') == common.source_identity(source), 'Population source differs')
    observed = common.observed_runtime(source, runtime, source / 'godot', platform)
    require(record.get('runtime') == observed
            and record.get('executed_source') == source_custody.verify(source, observed),
            'Population runtime or executed source differs')
    source_custody.verify_import_settings(source, record.get('generated_imports', {}), complete=True)
    require(record.get('platform') == platform and record.get('cases_selected') == CASES
            and record.get('engine_sha256') in ENGINE_SHA256[platform], 'Population campaign identity differs')
    cases = record.get('cases', [])
    require([case.get('name') for case in cases] == ['import', *CASES], 'Population campaign inventory incomplete')
    recipes, execution = {}, None
    for case in cases:
        log = folder / case['log']
        require(log.parent == folder and log.is_file() and not log.is_symlink()
                and digest(log) == case.get('log_sha256'), 'Changed original population log')
        raw = log.read_text(encoding='utf-8', errors='strict')
        require(case.get('returncode') == 0 and case.get('natural_completion') is True
                and case.get('timed_out') is False and not focus.ERROR.search(raw),
                'Original population process failed or skipped')
        name = case['name']
        if name not in CASES:
            continue
        value = focus.receipt(raw, RECEIPT_SCHEMA)
        require(value == case.get('receipt')
                and summarize(value, CASES[name], record['source']['source_commit'], record['rendered']) == case.get('summary'),
                'Population semantic receipt or measured summary differs')
        require(focus.inventory_files(value, folder, name, selection=SELECTION) == case.get('inventory_files'),
                'Population raw inventory changed')
        summary = case['summary']
        require(isinstance(summary.get('recipe_sha256'), str)
                and common.HEX64.fullmatch(summary['recipe_sha256']), 'Missing authored recipe identity')
        medium = CASES[name]['medium']
        require(medium not in recipes or recipes[medium] == summary['recipe_sha256'],
                'Population counts used different authored starts within one medium')
        recipes[medium] = summary['recipe_sha256']
        require(execution is None or execution == summary['execution'],
                'Population matrix changed worker or execution settings')
        execution = summary['execution']
    require(record.get('script_inputs_sha256') == {name: digest(source / name) for name in INPUTS},
            'Population driver or fixture changed')
    return record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--runtime', type=Path, required=True)
    parser.add_argument('--engine', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--render', action='store_true')
    args = parser.parse_args()
    source, runtime, folder = args.source.resolve(), args.runtime.resolve(), args.output.resolve()
    require(source == ROOT, 'Execute the population driver from its own exact source checkout')
    platform = 'windows' if os.name == 'nt' else 'linux'
    require(digest(args.engine) in ENGINE_SHA256[platform], 'Use the exact official pinned Godot 4.7 executable')
    require(not folder.exists(), 'Preserve previous population evidence; choose a new output')
    folder.mkdir(parents=True)
    common.admit_source(source)
    source_custody.canonicalize_checkout(source)
    common.install_runtime(source, runtime, source / 'godot', platform)
    observed = common.observed_runtime(source, runtime, source / 'godot', platform)
    executed_source = source_custody.verify(source, observed)
    source_custody.prepare_imports(source)
    identity = common.source_identity(source)
    environment = common.selected_environment(os.environ)
    environment.update(PYTHONDONTWRITEBYTECODE='1', GODOT_SILENCE_ROOT_WARNING='1',
                       CYBERSAND_SOURCE_REVISION=identity['source_commit'],
                       APPDATA=str(folder / 'userdata'), XDG_DATA_HOME=str(folder / 'userdata'))
    record = {'schema': SCHEMA, 'source': identity, 'platform': platform,
              'status': 'running', 'failures': [], 'runtime': observed, 'executed_source': executed_source,
              'runtime_observation_scope': 'Exact committed extension descriptors and source-bound native API execution; actual loaded-module inspection is a separate extracted-Windows gate.',
              'engine_sha256': digest(args.engine), 'cases_selected': CASES, 'cases': [],
              'rendered': args.render, 'watchdog_policy': focus.watchdog_identity(),
              'physical_owner_accepted': False, 'full_integrated_qualification': False,
              'scope': '512x512 authored Worlds; actual native semantic ticks and four-segment mechanical intervals, separately timed. Observer callback intervals include rendering and waits and are not FPS or native compute cost. No owner-machine performance acceptance or large-World application claim.',
              'script_inputs_sha256': {name: digest(source / name) for name in INPUTS}}
    flags = [str(args.engine.resolve()), '--path', str(source / 'godot'), '--render-thread', 'safe', '--audio-driver', 'Dummy']
    if platform == 'windows':
        flags += ['--rendering-method', 'gl_compatibility', '--rendering-driver', 'opengl3_angle']
    started = time.monotonic()
    try:
        case, _ = focus.execute([*flags, '--headless', '--editor', '--quit'], source, environment,
                                folder / 'import.log', focus.watchdog_seconds('godot_import_seconds'))
        case['name'] = 'import'; record['cases'].append(case)
        require(case['natural_completion'] and not case['error_or_skip'], 'Population editor import failed')
        record['generated_imports'] = source_custody.import_settings(source)
        for name, spec in CASES.items():
            argv = [*flags, *([] if args.render else ['--headless']), '--script', 'res://tests/' + Path(SCRIPT).name,
                    '--', f'--bodies={spec["bodies"]}', f'--medium={spec["medium"]}', f'--seconds={SECONDS}']
            selected_environment = focus.inventory_environment(environment, folder, name, selection=SELECTION)
            case, raw = focus.execute(argv, source, selected_environment, folder / (name + '.log'),
                                      focus.complex_process_seconds())
            case['name'] = name; record['cases'].append(case)
            try:
                require(case['natural_completion'] and not case['error_or_skip'], 'Population engine case failed: ' + name)
                case['receipt'] = focus.receipt(raw, RECEIPT_SCHEMA)
                case['summary'] = summarize(case['receipt'], spec, identity['source_commit'], args.render)
            except Exception as error:
                case['failure'] = str(error)
                record['failures'].append(name + ': ' + str(error))
            try:
                case['inventory_files'] = focus.inventory_files(case.get('receipt', {}), folder, name, selection=SELECTION)
            except Exception as error:
                record['failures'].append(name + ' inventory: ' + str(error))
            write_json(folder / RECORD, record)
            summary = case.get('summary', {})
            print(json.dumps({'name': name, 'returncode': case['returncode'],
                              'wall_seconds': case['wall_seconds'], 'failure': case.get('failure'),
                              'windows': {name: {key: row[key] for key in
                                  ('semantic_ticks_per_second', 'physical_segments_per_second', 'cost_distributions')}
                                  for name, row in summary.get('phases', {}).items()},
                              'mutation_latency_usec': summary.get('mutation_latency_usec')}), flush=True)
    except BaseException as error:
        record['failures'].append(type(error).__name__ + ': ' + str(error))
        if not isinstance(error, Exception):
            raise
    finally:
        try:
            require(source_custody.verify(source, common.observed_runtime(source, runtime, source / 'godot', platform))
                    == executed_source, 'Production source changed during population execution')
            require(digest(args.engine) == record['engine_sha256'], 'Engine changed during population execution')
            source_custody.verify_import_settings(source, record.get('generated_imports', {}), complete=True)
        except Exception as error:
            record['failures'].append(str(error))
        record['wall_seconds'] = time.monotonic() - started
        record['status'] = 'failed' if record['failures'] else 'passed'
        write_json(folder / RECORD, record)
    if record['status'] == 'passed':
        try:
            verify(folder, source, runtime, platform)
        except BaseException as error:
            record['failures'].append('Final retained population verification: ' + type(error).__name__ + ': ' + str(error))
            record['status'] = 'failed'
            write_json(folder / RECORD, record)
            if not isinstance(error, Exception):
                raise
    print(json.dumps({'status': record['status'], 'source': identity, 'failures': record['failures']}), flush=True)
    return int(record['status'] != 'passed')


if __name__ == '__main__':
    raise SystemExit(main())
