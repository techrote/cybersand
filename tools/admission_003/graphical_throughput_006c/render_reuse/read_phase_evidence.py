#!/usr/bin/env python3
"""Strict reduction of the additive, unchanged-original 006C phase observer.

An INCOMPLETE receipt is a censored frontier, never an original acceptance.
Inclusive phase intervals, previous Main callbacks, retained upload values,
per-worker-turn snapshot values and lagged viewport queries are separate.
There is deliberately no synthetic CPU+GPU+native frame-cost total.
"""
from __future__ import annotations

import argparse
from bisect import bisect_left, bisect_right
from collections import Counter, defaultdict
import json
import math
from pathlib import Path
import statistics
import struct

from read_emission_evidence import require, sha, strict_json

OBSERVER = 'd6e0bbcad5301feb86e41f67a04e2b6ebbe6b48cf6d6ee1dca9758b137aee11d'
ENGINE_BANNER = 'Godot Engine v4.7.stable.official.5b4e0cb0f - https://godotengine.org'
NATIVE = {'Linux': '4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c',
          'Windows': 'de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26'}
SELECTORS = {'CYBERSAND_VAPOUR_NATIVE_SCAN', 'CYBERSAND_EXACT_MATERIAL_UPLOAD',
             'CYBERSAND_EXPERIMENTAL_EMISSION_REUSE', 'CYBERSAND_EMISSION_REUSE_TRACE',
             'CYBERSAND_PALETTE_MATERIAL_DOMAIN', 'CYBERSAND_PALETTE_STATIC_REGION_CACHE',
             'CYBERSAND_FOUNDATION_TIMING', 'CYBERSAND_006C_VIEWPORT_TIMING'}
FIXTURE = '329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40'
FIXTURE_DATA = '3547eabc6909ea466d3d1274fcf2746927525cab93d8ae8112443b6ec9867864'
GALLERY = ['performance-settled', 'performance-cut', 'performance-recovered',
           'performance-live-edit', 'performance-reopened']
STEP_PHASES = ['mature-before-cut', 'damage-response', 'mature-after-cut']
ROOT_PHASE = 'original_exercise'
PHASE_NAMES = {'startup', 'natural_shutdown', ROOT_PHASE,
               'world_preparation_installation_and_seed_census', 'installation:performance-rested-cut',
               'installation:performance-authored-reopen', 'growth', 'native_census', 'native_region_capture',
               'pause_acknowledgement', 'cut_damage_recovery_and_rest', 'live_edit_authored_reopen',
               *STEP_PHASES, *('gallery_capture:' + name for name in GALLERY)}


def read(path):
    return strict_json(path.read_text())


def integer(value, label, minimum=0):
    require(isinstance(value, (int, float)) and not isinstance(value, bool) and
            math.isfinite(value) and int(value) == value and value >= minimum, label)
    return int(value)


def number(value, label, minimum=0):
    require(isinstance(value, (int, float)) and not isinstance(value, bool) and
            math.isfinite(value) and value >= minimum, label)
    return value


def stats(values):
    if not values:
        return {'count': 0}
    ordered = sorted(number(v, 'finite nonnegative timing') for v in values)
    return {'count': len(ordered), 'mean': statistics.fmean(ordered),
            'p50': statistics.median(ordered),
            'p95': ordered[math.ceil(len(ordered) * .95) - 1],
            'p99': ordered[math.ceil(len(ordered) * .99) - 1],
            'worst': ordered[-1], 'minimum': ordered[0]}


def jsonl(path, partial):
    require(path.is_file() and not path.is_symlink(), 'actual JSONL: ' + path.name)
    raw = path.read_bytes()
    require(len(raw) <= 512 * 1024 * 1024, 'bounded JSONL')
    lines = raw.splitlines(keepends=True)
    ignored = 0
    if lines and not lines[-1].endswith(b'\n'):
        require(partial, 'complete JSONL must end at a record boundary')
        ignored = len(lines.pop())
    rows = [strict_json(line) for line in lines]
    require(all(isinstance(row, dict) for row in rows), 'JSONL records are objects')
    return rows, {'sha256': sha(raw), 'bytes': len(raw), 'complete_records': len(rows),
                  'incomplete_trailing_bytes': ignored}


def phase_tree(rows, complete, cpu_hz):
    """Reconstruct containment; never add inclusive ancestors to children."""
    sequence = set()
    end_previous = -1
    for row in rows:
        seq = integer(row.get('sequence'), 'phase sequence')
        require(seq not in sequence, 'unique phase sequence')
        sequence.add(seq)
        require(row.get('phase') in PHASE_NAMES and row.get('parent') in PHASE_NAMES, 'original phase labels')
        begin = integer(row['before']['time_usec'], 'phase begin')
        end = integer(row['after']['time_usec'], 'phase end')
        require(end >= begin and end >= end_previous and row.get('elapsed_usec') == end - begin,
                'phase duration and completion order')
        require(type(row.get('original_operation_ok')) is bool, 'original operation result')
        end_previous = end
    if complete:
        require(sequence == set(range(len(rows))), 'complete contiguous phase population')
    stack, children, unresolved = [], defaultdict(list), []
    sorted_rows = sorted(rows, key=lambda r: (r['before']['time_usec'], r['sequence']))
    for row in sorted_rows:
        begin, end = row['before']['time_usec'], row['after']['time_usec']
        while stack and begin >= stack[-1]['after']['time_usec']:
            stack.pop()
        if stack:
            parent = stack[-1]
            require(end <= parent['after']['time_usec'] and row['sequence'] > parent['sequence'] and
                    row['parent'] == parent['phase'], 'proper nested phase interval')
            children[parent['sequence']].append(row)
        else:
            expected_root = row['phase'] == ROOT_PHASE and row['parent'] == 'startup'
            require(not complete or expected_root, 'complete phase tree has one original root')
            if not expected_root:
                unresolved.append({'sequence': row['sequence'], 'parent': row['parent'],
                                   'reason': 'parent interval not closed in retained stream'})
        stack.append(row)
    grouped = defaultdict(lambda: {'inclusive': [], 'exclusive': [], 'cpu': [], 'ok': [], 'rss': []})
    exclusive_rows, exclusive_total_usec = [], 0
    census_index = 0
    for row in sorted_rows:
        item = grouped[row['phase']]
        duration = row['elapsed_usec']
        exclusive = duration - sum(child['elapsed_usec'] for child in children[row['sequence']])
        require(exclusive >= 0, 'nonnegative exclusive observed interval')
        exclusive_total_usec += exclusive
        item['inclusive'].append(duration / 1000)
        item['exclusive'].append(exclusive / 1000)
        item['ok'].append(row['original_operation_ok'])
        resource_pair = [row[side].get('resources', {}) for side in ['before', 'after']]
        if all('user_cpu_ticks' in v and 'system_cpu_ticks' in v for v in resource_pair):
            before, after = [integer(v['user_cpu_ticks'], 'process user ticks') +
                             integer(v['system_cpu_ticks'], 'process system ticks') for v in resource_pair]
            require(after >= before, 'process CPU is monotonic')
            if cpu_hz:
                item['cpu'].append((after - before) / cpu_hz)
        for resource in resource_pair:
            if 'resident_pages' in resource:
                item['rss'].append(integer(resource['resident_pages'], 'resident pages'))
        role = row['phase']
        if role == 'native_census':
            require(census_index < 5, 'no extra native census')
            role = ['seed_census', 'mature_census', 'recovered_census', 'live_edit_census', 'reopened_census'][census_index]
            census_index += 1
        exclusive_rows.append({'sequence': row['sequence'], 'phase': row['phase'], 'role': role,
                               'parent': row['parent'], 'begin_usec': row['before']['time_usec'],
                               'end_usec': row['after']['time_usec'], 'exclusive_observed_ms': exclusive / 1000,
                               'before_tick': row['before'].get('tick'), 'after_tick': row['after'].get('tick'),
                               'before_generation': row['before'].get('generation'),
                               'after_generation': row['after'].get('generation')})
    summary = {}
    for name, item in grouped.items():
        summary[name] = {'count': len(item['inclusive']), 'all_original_operations_ok': all(item['ok']),
                         'inclusive_ms': stats(item['inclusive']),
                         'inclusive_seconds': sum(item['inclusive']) / 1000,
                         'exclusive_observed_seconds': sum(item['exclusive']) / 1000,
                         'process_cpu_seconds_inclusive': stats(item['cpu']),
                         'resident_pages_at_boundaries': stats(item['rss'])}
    if complete:
        roots = [row for row in rows if row['phase'] == ROOT_PHASE]
        require(len(roots) == 1 and exclusive_total_usec == roots[0]['elapsed_usec'], 'exclusive wall partition')
    return {'by_name': summary, 'unclosed_parent_references': unresolved,
            'exclusive_intervals': exclusive_rows,
            'scope': 'Inclusive phases overlap. Exclusive intervals subtract direct completed children only; '
                     'the residual is other/unattributed owner wall time, not rendering. Process CPU is '
                     'all process threads over an inclusive interval and can exceed wall time.'}


def frame_observations(rows, phases, script_started=None):
    groups = defaultdict(lambda: defaultdict(list))
    reasons = defaultdict(Counter)
    active = Counter()
    boundary_times = sorted({r[side]['time_usec'] for r in phases for side in ['before', 'after']})
    boundary_crossings = Counter()
    query_values = defaultdict(lambda: defaultdict(list))
    previous = None
    for index, row in enumerate(rows):
        require(integer(row.get('index'), 'frame index') == index, 'contiguous captured frames')
        now = integer(row.get('time_usec'), 'frame time')
        interval = integer(row.get('interval_usec'), 'frame interval')
        if previous is not None:
            require(now > previous['time_usec'] and interval == now - previous['time_usec'], 'exact frame intervals')
            require(row['process_frame'] > previous['process_frame'] and
                    row['rendered_frame'] >= previous['rendered_frame'], 'monotonic engine frames')
        elif script_started is not None:
            require(now - interval == script_started, 'initial frame starts at script boundary')
        phase = row.get('phase')
        require(phase in PHASE_NAMES, 'original frame phase label')
        group = groups[phase]
        group['observed_frame_interval_ms'].append(interval / 1000)
        # Callback observations are wall timings, not CPU-consumption counters.
        if row.get('foundation_timing_enabled') is True:
            for key in ['last_main_process_usec', 'last_material_consume_usec', 'last_shader_update_usec']:
                group['previous_completed_' + key + '_ms'].append(number(row[key], key) / 1000)
        if 'last_upload_ms' in row:
            group['retained_last_upload_ms_samples'].append(number(row['last_upload_ms'], 'last upload'))
        if 'memory_static_bytes' in row:
            group['godot_static_memory_bytes'].append(number(row['memory_static_bytes'], 'Godot memory'))
        if bisect_right(boundary_times, now) > bisect_left(boundary_times, now - interval):
            boundary_crossings[phase] += 1
        emission = row.get('emission', {})
        if emission:
            reasons[phase][emission.get('reason', 'unknown')] += 1
            active[phase] += int(emission.get('active') is True)
            if previous and previous.get('generation') == row.get('generation'):
                prior = previous.get('emission', {})
                for key in ['guarded_reuses', 'exact_content_reuses', 'zero_emission_reuses', 'fills', 'invalidations']:
                    if key in prior and key in emission:
                        delta = emission[key] - prior[key]
                        if delta >= 0:
                            group['observed_counter_delta_' + key].append(delta)
                        else:
                            group['counter_reset_' + key].append(1)
        for query in row.get('viewport_queries', []):
            require('retain' in query.get('query_scope', ''), 'stale viewport query scope retained')
            key = (str(query.get('path')), integer(query.get('rid'), 'viewport RID'))
            values = query_values[key]
            for field in ['last_available_cpu_ms', 'last_available_gpu_ms', 'draw_calls']:
                values[field].append(number(query[field], 'last viewport query'))
            values['requested_update_mode'].append(integer(query['requested_update_mode'], 'requested mode', -1))
        previous = row
    summaries = {}
    for phase, data in groups.items():
        summaries[phase] = {key: stats(values) for key, values in data.items() if not key.startswith(('observed_counter_', 'counter_reset_'))}
        summaries[phase]['observed_nonnegative_emission_counter_deltas'] = {
            key.removeprefix('observed_counter_delta_'): sum(values)
            for key, values in data.items() if key.startswith('observed_counter_delta_')}
        summaries[phase]['counter_resets'] = {key: len(values) for key, values in data.items() if key.startswith('counter_reset_')}
        summaries[phase]['emission_active_samples'] = active[phase]
        summaries[phase]['emission_reason_samples'] = dict(reasons[phase])
        summaries[phase]['intervals_crossing_known_phase_boundaries'] = boundary_crossings[phase]
    queries = [{'path': path, 'rid': rid,
                **{key: stats(values) for key, values in data.items() if key != 'requested_update_mode'},
                'requested_update_modes_observed': sorted(set(data['requested_update_mode']))}
               for (path, rid), data in query_values.items()]
    return {'rows': len(rows), 'by_observed_phase': summaries,
            'last_available_viewport_query_samples': queries,
            'scope': 'Frame interval phase is the phase at the sample endpoint; boundary intervals can span phases. '
                     'Main/material/shader are previous completed callback wall samples; material/shader are nested '
                     'subsets of Main, never additive. Last upload is retained until another image and has no '
                     'per-frame serial here, so it is never summed. Viewport CPU/GPU/draw values can be lagged or '
                     'stale on disabled targets; no target-return frame identity exists, so they are never summed. '
                     'Emission deltas exclude generation boundaries/resets and can undercount at a censored tail.'}


def source_receipt(source, launch, final):
    require(launch.get('schema') == 'cybersand.006c.phase-launch.v1' and
            launch.get('deadline_seconds') == 1200 and launch.get('original_acceptance') is False,
            'unchanged outer deadline and additive scope')
    paths = {'res://tests/probe_graphical_phases_006c.gd': OBSERVER,
             'res://tests/test_megaflora_performance_app.gd': FIXTURE,
             'res://tests/fixtures/megaflora_performance_rest_cut.json': FIXTURE_DATA}
    identity = final.get('original_identity', {}) if final else {}
    if final:
        require(final.get('schema') == 'cybersand.006c.original-phase-observer.v1', 'reviewed final observer schema')
        require(final.get('observer_sha256') == OBSERVER and identity.get('performance_app_sha256') == FIXTURE and
                identity.get('performance_fixture_sha256') == FIXTURE_DATA and
                identity.get('source_sha') == launch.get('source_commit'), 'source-bound original fixture')
        require(identity.get('os') in NATIVE and identity.get('native_sha256') == identity.get('expected_native_sha256') ==
                launch['configuration'].get('MEGAFLORA_EXPECTED_NATIVE_SHA256') == NATIVE[identity['os']],
                'frozen B native binary source hash')
        require(identity.get('display') != 'headless' and identity.get('godot') == '4.7-stable (official)',
                'original graphical pinned Godot')
        require(final.get('extra_native_work') is False and final.get('original_acceptance') is False and
                final.get('physical_gpu_acceptance') is False, 'limited claim scope')
        graph = identity.get('graphical_source_sha256', {})
        require(set(graph) == {'res://tests/probe_graphical_phases_006c.gd', 'res://scripts/main.gd',
                              'res://scripts/emission_presentation_reuse.gd', 'res://scripts/exact_material_upload.gd',
                              'res://scripts/palette_material_domain_certificate.gd', 'res://scripts/vapour_source_certificate.gd'},
                'complete observed graphical source population')
        require(graph.get('res://tests/probe_graphical_phases_006c.gd') == OBSERVER,
                'same reviewed observer in both source identity fields')
        paths.update(graph)
        native_name = ('cybersand_native.windows.x86_64.dll' if identity.get('os') == 'Windows'
                       else 'libcybersand_native.linux.x86_64.so')
        paths['res://addons/cybersand_native/bin/' + native_name] = identity['native_sha256']
        require(set(identity.get('graphical_selectors', {})) == SELECTORS, 'complete observed configuration population')
        for key, value in identity['graphical_selectors'].items():
            require(value == launch['configuration'].get(key, ''), 'exact observed selector ' + key)
        for key, value in identity.items():
            if key.endswith('.gd'):
                paths['res://scripts/' + key] = value
        for key, name in [('test_sha256', 'test_art_undo.gd'), ('megaflora_app_sha256', 'test_megaflora_app.gd'),
                          ('megaflora002_app_sha256', 'test_megaflora002_app.gd')]:
            paths['res://tests/' + name] = identity[key]
    for name, digest in paths.items():
        require(name.startswith('res://') and '..' not in Path(name[6:]).parts, 'safe source name')
        require(sha((source / 'godot' / name[6:]).read_bytes()) == digest, 'exact source bytes: ' + name)
    return {'source_commit': launch.get('source_commit'), 'source_tree': launch.get('source_tree'),
            'verified_source_sha256': paths, 'selectors': launch['configuration'],
            'source_identity_available': bool(final)}


def original_complete(directory, original, final, phases, fixture):
    require(original.get('schema') == 'cybersand.megaflora-performance.app.v1', 'original result schema')
    require(original.get('ok') is True and original.get('failures') == [] and original.get('native_backend') is True,
            'original native application assertions passed')
    require(final.get('completed') is True and final.get('original_fixture_ok') is True and
            final.get('original_failures') == [] and final.get('exercise_ran') is True and
            final.get('exercise_succeeded') is True and final.get('natural_shutdown') is True,
            'natural complete original exercise required')
    require(integer(final.get('original_checks'), 'original assertion count', 1) == original.get('checks') and
            original.get('source_identity') == final.get('original_identity'), 'matching original checks and source')
    performance = original['performance']
    require(performance.get('natural_shutdown') is True and performance.get('recipe') == fixture,
            'original authored population and natural retirement')
    count = Counter(row['phase'] for row in phases)
    response_steps = integer(performance.get('response_steps'), 'response Steps', 1)
    expected = {'original_exercise': 1, 'world_preparation_installation_and_seed_census': 1,
                'installation:performance-rested-cut': 1, 'installation:performance-authored-reopen': 1,
                'growth': 1, 'native_census': 5, 'native_region_capture': 44, 'pause_acknowledgement': 2,
                'mature-before-cut': fixture['literal_rest_steps'], 'mature-after-cut': fixture['literal_rest_steps'],
                'damage-response': response_steps, 'cut_damage_recovery_and_rest': 1, 'live_edit_authored_reopen': 1}
    expected.update({'gallery_capture:' + name: 1 for name in GALLERY})
    require(count == expected == final.get('phase_counts'), 'complete original phase population')
    require(all(row['original_operation_ok'] is True for row in phases), 'all original wrapped operations completed')
    for census_name in ['seed_census', 'mature_census', 'recovered_census', 'live_edit_census', 'reopened_census']:
        census = performance[census_name]
        counts = census['counts']
        require(census.get('extent') == [2048, 1024] and len(counts) == 198 and
                all(integer(n, 'native census material count') >= 0 for n in counts) and
                sum(counts) == 2048 * 1024 and counts[10] == 0 and
                sum(counts[167:198]) == census.get('megaflora_cells'), 'complete real native census')
    require(performance['mature_census']['megaflora_cells'] > performance['seed_census']['megaflora_cells'] and
            performance['reopened_census']['megaflora_cells'] == performance['seed_census']['megaflora_cells'],
            'real native forest develops and authored seed population reopens')
    require(performance.get('live_edit_cells') == 13 and performance.get('live_edit_before_materials') == [0] * 25 and
            performance['live_edit_census']['counts'][2] == performance['recovered_census']['counts'][2] + 13 and
            performance['reopened_census']['counts'][2] == performance['seed_census']['counts'][2] + 13,
            'actual thirteen-cell edit and authored persistence')
    before, erased, recovered = [performance[k] for k in ['cut_before_materials', 'cut_erased_materials', 'cut_recovered_materials']]
    require(len(before) == len(erased) == len(recovered) == 4608 and
            all(type(n) is int and 0 <= n < 198 and n != 10 for data in [before, erased, recovered] for n in data),
            'complete native cut observations')
    cut_cells = sum(167 <= n <= 197 for n in before)
    require(cut_cells > 0 and performance.get('cut_cells') == cut_cells and
            erased == [0 if 167 <= n <= 197 else n for n in before] and
            performance.get('regrown_cut_cells') == sum(167 <= a <= 197 and 167 <= b <= 197 for a, b in zip(before, recovered)),
            'exact living cut and retained adverse regrowth')
    samples_by_phase = defaultdict(list)
    for sample in original['samples']:
        require(sample.get('phase') in ['growth'] + STEP_PHASES, 'original sample population')
        samples_by_phase[sample['phase']].append(sample)
    step_results = {}
    for phase in STEP_PHASES:
        rows = sorted([r for r in phases if r['phase'] == phase], key=lambda r: r['sequence'])
        samples = samples_by_phase[phase]
        require(len(rows) == len(samples) == expected[phase], 'all fixed Steps retained: ' + phase)
        require(all(b['tick'] == a['tick'] + 1 for a, b in zip(samples, samples[1:])),
                'uninterrupted actual one-tick Step population')
        native_brackets, residuals = [], []
        for row, sample in zip(rows, samples):
            b, a = row['before'], row['after']
            require(a['tick'] == b['tick'] + 1 == sample['tick'] and
                    a['generation'] == b['generation'] == sample['world_generation'], 'exact one native tick per Step')
            require(row.get('require_rest') is (phase != 'damage-response'), 'unchanged rest predicate')
            for sample_key, snapshot_key in [('visited_cells', 'visited_cells'), ('scheduled_jobs', 'scheduled_jobs'),
                                             ('eligible_cores', 'eligible_blocks'), ('moves', 'moves'), ('native_ms', 'native_ms')]:
                require(sample[sample_key] == a[snapshot_key], 'matching actual Step native counters')
                if phase != 'damage-response' and sample_key != 'native_ms':
                    require(sample[sample_key] == 0, 'original literal zero-native-work rest')
            require(number(sample['acknowledgement_ms'], 'Step acknowledgement') <= row['elapsed_usec'] / 1000,
                    'acknowledgement contained by owner interval')
            # Only a bracket temporally contained by this exact tick's Step is usable.
            started, ended = a.get('native_started_usec', -1), a.get('native_completed_usec', -1)
            if b['time_usec'] <= started <= ended <= a['time_usec']:
                duration = (ended - started) / 1000
                native_brackets.append(duration)
                residuals.append(row['elapsed_usec'] / 1000 - duration)
        step_results[phase] = {'steps': len(samples), 'acknowledgement_ms': stats([s['acknowledgement_ms'] for s in samples]),
                              'reported_native_ms': stats([s['native_ms'] for s in samples]),
                              'contained_native_bracket_ms': stats(native_brackets),
                              'owner_wall_minus_contained_native_bracket_ms': stats(residuals),
                              'native_work_sums': {key: sum(s[key] for s in samples) for key in
                                                   ['visited_cells', 'scheduled_jobs', 'eligible_cores', 'moves']},
                              'scope': 'One-to-one actual fixed Steps. Residual is unattributed pacing/frame/owner wall, '
                                       'not rendering cost. Per-turn worker/snapshot timings may overlap or be stale.'}
    damage = samples_by_phase['damage-response']
    rest = lambda s: all(s[k] == 0 for k in ['visited_cells', 'scheduled_jobs', 'eligible_cores', 'moves'])
    trailing = 0
    for sample in reversed(damage):
        if not rest(sample):
            break
        trailing += 1
    require(response_steps <= fixture['maximum_response_steps'] and
            trailing == performance.get('response_rest_steps') >= fixture['consecutive_response_rest_steps'] and
            performance.get('local_wake_observed') is True and any(s['visited_cells'] > 0 for s in damage),
            'original physical damage wakes and returns to consecutive rest')
    windows = original['play_windows']
    require(len(windows) == 1 and windows[0]['phase'] == 'growth', 'original complete growth window')
    growth = windows[0]
    require(growth['requested_ticks'] == fixture['minimum_growth_ticks'] == 32768 and
            growth['last_tick'] - growth['first_tick'] == growth['completed_ticks'] >= 32768 and
            growth['timeout_seconds'] == 1800, 'unchanged original growth work and inner watchdog')
    growth_samples = samples_by_phase['growth']
    require(growth_samples and all(b['tick'] > a['tick'] for a, b in zip(growth_samples, growth_samples[1:])) and
            all(growth['first_tick'] <= s['tick'] <= growth['last_tick'] for s in growth_samples),
            'strictly increasing actual published growth samples within window')
    require(samples_by_phase['mature-before-cut'][0]['tick'] == growth['last_tick'] + 1 and
            damage[0]['tick'] == performance['cut_tick'] + 1 and
            samples_by_phase['mature-after-cut'][0]['tick'] == performance['cut_tick'] + response_steps + 1,
            'unchanged physical work across growth, rest and damage boundaries')
    require(performance['cut_tick'] == growth['last_tick'] + 257 and
            performance['live_edit_tick'] >= performance['cut_tick'] + response_steps + 257 + 64,
            'full pre/post rest and continued live editing native work')
    captures = original['frames']
    require([frame['name'] for frame in captures] == GALLERY, 'all five original gallery captures')
    for frame in captures:
        require(frame.get('file') == frame['name'] + '.png' and frame.get('width') == 1600 and frame.get('height') == 900,
                'original full-size capture')
        path = directory / frame['file']
        require(path.is_file() and not path.is_symlink(), 'actual capture retained')
        raw = path.read_bytes()
        require(sha(raw) == frame['sha256'] and raw[:8] == b'\x89PNG\r\n\x1a\n' and
                struct.unpack('>II', raw[16:24]) == (1600, 900), 'capture content authentication')
        witness = frame['publication_witness']
        require(witness['world_generation'] == witness['uploaded_world_generation'] and
                witness['uploaded_revision'] >= witness['native_revision'] and witness['render_serial'] > 0,
                'original capture publication custody')
    transitions = original['authored_transitions']
    require([r['scene'] for r in transitions] == ['performance-rested-cut', 'performance-authored-reopen'] and
            all(r['world_generation'] > r['previous_generation'] and r['request_serial'] > 0 and
                r['request_serial'] == r['applied_request_serial'] and r['request_applied'] is True for r in transitions),
            'both exact generation-fenced installation receipts')
    return {'checks': original['checks'], 'captures': len(captures), 'growth_window': growth,
            'fixed_step_work': step_results, 'response_steps': response_steps, 'cut_cells': cut_cells,
            'regrown_cut_cells': performance['regrown_cut_cells'],
            'native_census_living': {name: performance[name]['megaflora_cells'] for name in
                                    ['seed_census', 'mature_census', 'recovered_census', 'live_edit_census', 'reopened_census']},
            'growth_native_samples': len(samples_by_phase['growth']),
            'growth_sampling_scope': 'Latest published tick sampled once per graphical frame, not a complete per-tick native timing census.'}


def reduce(directory, source):
    launch = read(directory / 'launch.json')
    fixture_dir = directory / 'fixture'
    final_path = fixture_dir / '006c-phase-observer.json'
    final = read(final_path) if final_path.exists() else None
    process_path = directory / 'process' / 'process.json'
    process = read(process_path) if process_path.exists() else None
    original_path = fixture_dir / 'megaflora-performance-app.json'
    original = read(original_path) if original_path.exists() else None
    complete = bool(final and final.get('completed') is True)
    phases, phase_digest = jsonl(fixture_dir / '006c-phases.jsonl', not complete)
    frames, frame_digest = jsonl(fixture_dir / '006c-frames.jsonl', not complete)
    sources = source_receipt(source, launch, final)
    if final:
        require(final.get('phase_intervals') == phases and final.get('frame_rows') == len(frames),
                'final report exactly matches durable raw streams')
        require(final.get('frame_dropped') == 0, 'complete frame observation population without silent cap')
        require(final.get('phase_counts') == dict(Counter(r['phase'] for r in phases)), 'declared phase count replay')
    cpu_hz = integer(launch['CLK_TCK'], 'recorded process clock units', 1) if 'CLK_TCK' in launch else None
    page_size = integer(launch['PAGE_SIZE'], 'recorded page size', 1) if 'PAGE_SIZE' in launch else None
    result = {'schema': 'cybersand.006c.phase-reader.v1', 'status': 'INCOMPLETE',
              'original_acceptance': False, 'physical_gpu_acceptance': False,
              'sources': sources, 'raw_streams': {'phases': phase_digest, 'frames': frame_digest},
              'process': process, 'process_units': {'clock_ticks_per_second': cpu_hz, 'page_bytes': page_size},
              'phase_account': phase_tree(phases, complete, cpu_hz),
              'frame_observations': frame_observations(frames, phases, final.get('script_started_usec') if final else None),
              'frontier': {k: frames[-1].get(k) for k in ['index', 'phase', 'time_usec', 'tick', 'generation']} if frames else {},
              'censoring': {'final_report_present': bool(final), 'original_result_present': bool(original),
                            'process_receipt_present': bool(process),
                            'scope': 'Unclosed phases and up to 255 buffered tail frames are absent if the process is censored. '
                                     'Absence is not zero work or success; this receipt never substitutes for an original route.'}}
    if process:
        log = directory / 'process' / 'process.log'
        log_raw = log.read_bytes()
        require(process.get('log_sha256') == sha(log_raw) and process.get('log_bytes') == len(log_raw), 'actual process log custody')
        if process.get('returncode') != 0 or process.get('script_errors') or process.get('engine_errors'):
            result['status'] = 'FAILED' if original else 'INCOMPLETE'
    if complete:
        require(process and process.get('returncode') == 0 and process.get('script_errors') == 0 and
                process.get('engine_errors') == 0 and process.get('seconds', math.inf) <= 1200 and
                process.get('physical_gpu') is False, 'natural bounded graphical process')
        require(original is not None, 'complete original result present')
        log_text = (directory / 'process' / 'process.log').read_text()
        require([line for line in log_text.splitlines() if line.startswith('Godot Engine ')] == [ENGINE_BANNER],
                'exact qualified engine banner including build short hash')
        original_footers = [strict_json(line.split(' ', 1)[1]) for line in log_text.splitlines()
                            if line.startswith('MEGAFLORA_PERFORMANCE_APP_RESULT ')]
        observer_footers = [strict_json(line.split(' ', 1)[1]) for line in log_text.splitlines()
                            if line.startswith('GRAPHICAL_PHASE_OBSERVER_006C ')]
        require(original_footers == [original] and len(observer_footers) == 1 and
                observer_footers[0].get('completed') is True and observer_footers[0].get('checks') == original['checks'] and
                observer_footers[0].get('failures') == [] and observer_footers[0].get('phases') == len(phases) and
                observer_footers[0].get('frames') == len(frames), 'matching natural original and observer footers')
        fixture = read(source / 'godot/tests/fixtures/megaflora_performance_rest_cut.json')
        result['original_work'] = original_complete(fixture_dir, original, final, phases, fixture)
        result['status'] = 'NATURAL_COMPLETE_ADDITIVE_OBSERVATION'
        started, ended = final['script_started_usec'], final['ended_usec']
        result['wall_account'] = {'script_observed_seconds': (ended - started) / 1e6,
                                  'startup_to_exercise_seconds': (final['exercise_started_usec'] - started) / 1e6,
                                  'original_exercise_seconds': (final['exercise_ended_usec'] - final['exercise_started_usec']) / 1e6,
                                  'retirement_and_final_reporting_seconds': (ended - final['exercise_ended_usec']) / 1e6,
                                  'process_seconds': process['seconds'],
                                  'process_minus_script_span_seconds': process['seconds'] - (ended - started) / 1e6,
                                  'frame_observer_wall_seconds': final['frame_observer_usec'] / 1e6,
                                  'scope': 'Process-minus-script span includes earlier engine startup and later teardown; '
                                           'observer callback wall is contained in application intervals, not an extra additive phase.'}
    elif final:
        result['status'] = 'FAILED'
        result['original_failures'] = final.get('original_failures')
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('run', type=Path, help='parent directory containing launch.json, fixture/, process/')
    parser.add_argument('--source', type=Path, required=True, help='exact source checkout with godot/')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    try:
        result = reduce(args.run, args.source)
    except (ValueError, KeyError, OSError, TypeError, struct.error) as error:
        result = {'schema': 'cybersand.006c.phase-reader.v1', 'status': 'INVALID', 'error': str(error),
                  'original_acceptance': False, 'physical_gpu_acceptance': False}
    encoded = json.dumps(result, indent=2, allow_nan=False) + '\n'
    if args.output:
        args.output.write_text(encoded)
    print(json.dumps({'status': result['status'], 'error': result.get('error'),
                      'frontier': result.get('frontier'), 'output': str(args.output) if args.output else None}))
    if not args.output:
        print(encoded)
    return {'NATURAL_COMPLETE_ADDITIVE_OBSERVATION': 0, 'FAILED': 1, 'INVALID': 2, 'INCOMPLETE': 3}[result['status']]


if __name__ == '__main__':
    raise SystemExit(main())
