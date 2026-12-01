#!/usr/bin/env python3
"""Render source-bound mixed-load evidence with optional matplotlib.

Inputs are the retained matched-pair directories, each containing identity.json,
summary.json, catalog.json, plan.json, source/ and cases/. No engine is run and
no production dependency is installed. Example:

  python3 mixed_load_diagnostics_plot.py --compound-dir /evidence/compound \
    --single-dir /evidence/single --output-dir /evidence/visuals/plate-v1

Observed motion is shown only at recorded checkpoints. Reconstructed collider
drawings use the final quantized projection and the admitted fixture geometry.
Unknown fixture revisions fail closed until this renderer is reviewed for them.
"""
from __future__ import annotations

import argparse
from collections import defaultdict
import hashlib
import json
import math
import os
from pathlib import Path
import re
import sys
import tempfile

FIXTURE = 'godot/qualification/rapier_adversarial/mixed_load_diagnostics.gd'
REQUIRED_SOURCES = {
    FIXTURE,
    'godot/qualification/rapier_adversarial/lab_context.gd',
    'godot/qualification/rapier_adversarial/run.gd',
    'tools/ci/run_rapier_adversarial.py',
    'tools/ci/rapier_adversarial_policy.json',
}
ADMITTED_FIXTURES = {
    '42f354caad49034b4884ba566fead741162b25042afb29ea22c953672f071249',
    'e54ef8a8cc9528fa7a0be1faab966597c247be19a197a244c2e6ba5516b77084',
}
VERSION = '4.7.stable.official.5b4e0cb0f'
GODOT_SHA = 'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75'
RAPIER_SHA = '566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a'
DT, GRAVITY, ORIGIN = 1 / 60, 156.0, (-256.0, -128.0)
CUTOFF, INTERVAL = 30, 15
POSITION_SLACK, VELOCITY_BOUND = 0.01, 0.02
FAILURE_CODES = {'mixed_load_witness_position', 'mixed_load_witness_velocity'}
CHECKPOINT_CODES = FAILURE_CODES | {
    'mixed_load_population_delivered', 'mixed_load_witness_present',
    'mixed_load_witness_awake_dynamic', 'mixed_load_witness_isolated',
}
FINISH_CODES = {
    'mixed_load_checkpoint_coverage', 'mixed_load_contact_observation_coverage',
    'mixed_load_contact_population_exercised',
}
CASE_IDS = {
    'compound': ('mixed_load_live_witness', 'mixed_load_skipped_after_warmup_control'),
    'single': ('mixed_load_single_collider_reference',
               'mixed_load_single_collider_skipped_after_warmup_control'),
}


class EvidenceError(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise EvidenceError(message)


def sha_bytes(data):
    return hashlib.sha256(data).hexdigest()


def sha_file(path):
    return sha_bytes(Path(path).read_bytes())


def number(value):
    return type(value) in (int, float) and math.isfinite(value)


def vector(value):
    return isinstance(value, list) and len(value) == 2 and all(number(x) for x in value)


def close(a, b, absolute=1e-4):
    return number(a) and number(b) and math.isclose(a, b, rel_tol=2e-6, abs_tol=absolute)


class Inputs:
    def __init__(self):
        self.files = {}

    def read(self, path, expected=None):
        path = Path(path).resolve()
        data = path.read_bytes()
        digest = sha_bytes(data)
        require(expected is None or digest == expected, f'Input hash mismatch: {path}')
        self.files[str(path)] = {'sha256': digest, 'bytes': len(data)}
        return data

    def json(self, path, expected=None):
        return json.loads(self.read(path, expected))


def safe_relative(value):
    require(isinstance(value, str) and '\\' not in value, 'Unsafe evidence path')
    path = Path(value)
    require(not path.is_absolute() and '..' not in path.parts, 'Unsafe evidence path')
    return path


def nearest_rank(values, percentile):
    ordered = sorted(values)
    return ordered[max(0, math.ceil(len(ordered) * percentile) - 1)]


def verify_case(root, geometry, case_id, identity, summary, catalog, plan, inputs):
    matches = [row for row in summary['results'] if row.get('case') == case_id]
    require(len(matches) == 1, f'Need one result for {case_id}')
    saved = matches[0]
    label = safe_relative(saved['label'])
    require(len(label.parts) == 1, 'Case label must be a directory basename')
    directory = root / 'cases' / label
    evaluation = inputs.json(directory / 'evaluation.json')
    require(evaluation == saved, f'Summary/evaluation disagreement: {case_id}')
    hashes = evaluation.get('artifact_hashes', {})
    required = {'receipt.json', 'request.json', 'samples.jsonl', 'events.jsonl',
                'process.json', 'process.log', 'rss.json'}
    require(required <= hashes.keys(), f'Incomplete artifact hash ledger: {case_id}')
    raw = {}
    for name, digest in hashes.items():
        relative = safe_relative(name)
        require(len(relative.parts) == 1, 'Artifact must be a basename')
        raw[name] = inputs.read(directory / relative, digest)
    receipt = json.loads(raw['receipt.json'])
    request = json.loads(raw['request.json'])
    process = json.loads(raw['process.json'])
    samples = [json.loads(line) for line in raw['samples.jsonl'].splitlines()]
    registered = [row for row in catalog['cases'] if row.get('id') == case_id]
    planned = [row for row in plan if row.get('id') == case_id]
    require(len(registered) == len(planned) == 1, f'Catalog/plan selection: {case_id}')
    registered, planned = registered[0], planned[0]
    for key, value in planned.items():
        require(request.get(key) == value, f'Request/plan mismatch {case_id}:{key}')
    for key, value in registered.items():
        if key != 'steps':
            require(request.get(key) == value, f'Request/catalog mismatch {case_id}:{key}')
    configuration = receipt.get('configuration', {})
    for key, value in request.items():
        require(configuration.get(key) == value, f'Receipt/request mismatch {case_id}:{key}')
    control = case_id == CASE_IDS[geometry][1]
    require(request.get('id') == request.get('case') == receipt.get('case') == case_id,
            'Case identity mismatch')
    require(request.get('expected') == ('fail' if control else 'pass'), 'Expectation changed')
    require(request.get('module') == 'res://' + FIXTURE.removeprefix('godot/'), 'Fixture module changed')
    require(request.get('load_geometry') == ('single_collider_reference' if geometry == 'single' else None),
            'Collider treatment identity mismatch')
    if control:
        require(request.get('fault') == 'skip_step_after_warmup' and request.get('fault_after_step') == CUTOFF,
                'Control cutoff changed')
        require(request.get('control_for') == CASE_IDS[geometry][0] and
                set(request.get('expected_failure_codes', [])) == FAILURE_CODES and
                not request.get('allowed_failure_codes'), 'Control signature changed')
    else:
        require(request.get('fault', 'none') == 'none', 'Unexpected positive fault')
    steps, bodies = request.get('steps'), request.get('bodies')
    require(type(steps) is int and 120 <= steps <= 10000 and type(bodies) is int and 5 <= bodies <= 4096,
            'Unsupported duration/population')
    require(request.get('warmup') == CUTOFF and request.get('minimum_steps') == 120 and
            request.get('minimum_bodies') == 5, 'Registered duration requirement changed')
    require(receipt.get('backend') == 'Rapier2D' and receipt.get('platform') == 'Linux',
            'This admitted evidence format is for the pinned Linux runs')
    require(receipt.get('godot_version', {}).get('hash', '').startswith('5b4e0cb0f'), 'Receipt engine mismatch')
    require(receipt.get('completed') is True and receipt.get('steps_completed') == steps and
            receipt.get('steps_requested') == steps and len(samples) == steps, 'Incomplete observations')
    require(not process.get('timed_out') and not any(marker in raw['process.log'].decode(errors='replace') for marker in
            ('SCRIPT ERROR', 'ERROR:', 'ObjectDB instances leaked', 'RID allocations of type')), 'Runtime error')

    cycle = [1] if geometry == 'single' else [1, 4, 16, 32]
    shapes = 4 + sum(cycle[index % len(cycle)] for index in range(bodies - 1))
    flags = [True] * (CUTOFF if control else steps) + ([False] * (steps - CUTOFF) if control else [])
    chain = ''
    for index, sample in enumerate(samples):
        require(sample.get('step') == index + 1 and sample.get('finite') is True, 'Sample sequence/state invalid')
        require(sample.get('semantic_step_executed') is flags[index], 'Semantic flag sequence mismatch')
        require(sample.get('bodies') == bodies + 3 and sample.get('dynamic_bodies') == bodies and
                sample.get('static_bodies') == 3 and sample.get('shapes') == shapes and sample.get('sleeping') == 0,
                'Population/collider evidence mismatch')
        require(number(sample.get('step_usec')) and sample['step_usec'] >= 0 and
                type(sample.get('reported_contact_points')) is int and sample['reported_contact_points'] >= 0,
                'Malformed timing/contact observation')
        state_hash = sample.get('state_digest')
        require(isinstance(state_hash, str) and re.fullmatch('[0-9a-f]{64}', state_hash), 'Malformed state digest')
        chain = sha_bytes((chain + state_hash).encode())
        require(sample.get('trace_digest') == chain, 'Broken observation digest chain')
    require(receipt.get('trace_digest') == chain and receipt.get('semantic_steps') == sum(flags),
            'Final semantic/digest disagreement')
    accounting = receipt.get('resource_accounting', {})
    require(accounting.get('created') == accounting.get('removed') == bodies + 3 and
            accounting.get('live_bodies') == accounting.get('live_joints') == 0 and
            accounting.get('peak_shapes') == shapes, 'Unbalanced physical lifetime')

    checks = receipt.get('checks')
    require(isinstance(checks, list) and checks, 'Missing physical checks')
    actual_counts = defaultdict(lambda: {'passed': 0, 'failed': 0})
    for check in checks:
        require(isinstance(check, dict) and type(check.get('passed')) is bool and
                isinstance(check.get('code'), str), 'Malformed physical check')
        actual_counts[check['code']]['passed' if check['passed'] else 'failed'] += 1
    require(dict(actual_counts) == receipt.get('check_counts'), 'Physical invocation counts disagree')
    failures = [row for row in checks if not row['passed']]
    require(receipt.get('failures') == len(failures) and
            receipt.get('physics_outcome') == ('FAIL' if failures else 'PASS') and
            process.get('returncode') == (1 if failures else 0), 'Physical verdict/process disagreement')
    require({row['code'] for row in failures} == (FAILURE_CODES if control else set()),
            'Matched physical case has an unrelated failure or lost its strict control signature')
    if control:
        require(all(row.get('step', 0) > CUTOFF for row in failures) and
                evaluation.get('disposition') == 'CONTROL_DETECTED',
                'Control was not cleanly detected after the registered cutoff')
    checkpoint_steps = list(range(INTERVAL, steps + 1, INTERVAL))
    if steps % INTERVAL:
        checkpoint_steps.append(steps)
    for code in CHECKPOINT_CODES:
        require(sum(actual_counts[code].values()) == len(checkpoint_steps), f'Missing physical oracle: {code}')
    for code in FINISH_CODES:
        require(sum(actual_counts[code].values()) == 1, f'Missing finish oracle: {code}')
    registration = receipt.get('metrics', {}).get('mixed_load_registration', {})
    expected_registration = {'checkpoint_interval': INTERVAL, 'fault_after_step': CUTOFF,
                             'gravity': GRAVITY, 'velocity_error_max': VELOCITY_BOUND,
                             'position_slack': POSITION_SLACK, 'collider_counts_cycle': cycle,
                             'minimum_reported_contact_points_before_cutoff': 1,
                             'minimum_reported_contact_points_at_cutoff': 1}
    require(all(registration.get(key) == value for key, value in expected_registration.items()),
            'Physical registration changed')
    observations = receipt['metrics']['mixed_load_observations']
    points = observations.get('checkpoint_rows')
    require(isinstance(points, list) and [point.get('completed_turn') for point in points] == checkpoint_steps,
            'Missing recorded witness checkpoints')
    for point in points:
        step = point['completed_turn']
        elapsed = step * DT
        expected_position = [ORIGIN[0] + 12 * elapsed, ORIGIN[1] + 0.5 * GRAVITY * elapsed ** 2]
        expected_velocity = [12.0, GRAVITY * elapsed]
        require(all(vector(point.get(key)) for key in ('actual_position', 'actual_velocity', 'expected_position', 'expected_velocity')),
                'Invalid recorded witness vector')
        require(all(close(a, b) for a, b in zip(point['expected_position'], expected_position)) and
                all(close(a, b) for a, b in zip(point['expected_velocity'], expected_velocity)), 'Analytic reference changed')
        bound = GRAVITY * elapsed * DT + POSITION_SLACK
        require(close(point.get('position_bound'), bound) and point.get('velocity_bound') == VELOCITY_BOUND,
                'Physical threshold changed')
        # Cross-language arithmetic check; the original Godot errors and exact
        # registered bands determine each recorded verdict, without relaxation.
        require(close(point.get('position_error'), math.dist(point['actual_position'], expected_position)) and
                close(point.get('velocity_error'), math.dist(point['actual_velocity'], expected_velocity)),
                'Recorded physical error does not match observation')
        for code, field, limit in [('mixed_load_witness_position', 'position_error', bound),
                                   ('mixed_load_witness_velocity', 'velocity_error', VELOCITY_BOUND)]:
            matches = [check for check in checks if check['code'] == code and check.get('step') == step]
            require(len(matches) == 1 and matches[0].get('details') == point and
                    matches[0]['passed'] == (point[field] <= limit), 'Checkpoint/check binding disagreement')
    cutoff_point = next(point for point in points if point['completed_turn'] == CUTOFF)
    cutoff_contacts = cutoff_point['load_reported_contact_points']
    require(type(cutoff_contacts) is int and 0 < cutoff_contacts <= samples[CUTOFF - 1]['reported_contact_points'] and
            cutoff_contacts == observations.get('reported_contact_points_at_cutoff'), 'Cutoff contact witness missing')

    projection = receipt.get('final_state')
    require(isinstance(projection, list) and len(projection) == bodies + 3, 'Missing final projection')
    require(all(isinstance(row, list) and len(row) == 10 and isinstance(row[0], str) for row in projection),
            'Malformed final projection row')
    projected_ids = [row[0] for row in projection]
    expected_ids = {f'mixed_load_body_{i:04d}' for i in range(bodies - 1)} | {
        'mixed_load_witness', 'mixed_load_floor', 'mixed_load_left', 'mixed_load_right'}
    require(set(projected_ids) == expected_ids and projected_ids == sorted(projected_ids), 'Final projection roster changed')
    for row in projection:
        require(len(row) == 10 and all(number(value) for value in row[2:8]) and number(row[9]) and row[9] > 0,
                'Malformed final pose')
    canonical = json.dumps(projection, separators=(',', ':'), ensure_ascii=False).encode()
    require(sha_bytes(canonical) == samples[-1]['state_digest'],
            'Final geometry projection is not bound to the last state digest')
    final_witness = next(row for row in projection if row[0] == 'mixed_load_witness')
    require(all(abs(a - b) <= 0.000051 for a, b in zip(final_witness[2:4], points[-1]['actual_position'])) and
            all(abs(a - b) <= 0.000051 for a, b in zip(final_witness[5:7], points[-1]['actual_velocity'])),
            'Final checkpoint/projection mismatch beyond registered 1e-4 quantization')

    measured = [sample['step_usec'] / 1000 for sample in samples[CUTOFF:] if sample['semantic_step_executed']]
    quantiles = {} if not measured else {name: nearest_rank(measured, value) for name, value in
                                         [('p50', .5), ('p95', .95), ('p99', .99), ('max', 1)]}
    if not control:
        saved_quantiles = evaluation.get('latency_usec', {}).get('step_usec', {})
        require(all(close(value * 1000, saved_quantiles.get(name)) for name, value in quantiles.items()),
                'Saved latency quantiles disagree with actual samples')
    semantic_hz = receipt['semantic_steps'] * 1e6 / receipt['timing']['loop_usec']
    require(close(semantic_hz, evaluation.get('throughput', {}).get('instrumented_semantic_hz')),
            'Saved semantic throughput mismatch')
    return {'case': case_id, 'geometry': geometry, 'control': control, 'directory': str(directory),
            'receipt_sha256': hashes['receipt.json'], 'samples_sha256': hashes['samples.jsonl'],
            'request': request, 'receipt': receipt, 'samples': samples, 'points': points,
            'quantiles_ms': quantiles, 'semantic_hz': semantic_hz, 'shapes': shapes,
            'cutoff_load_contacts': cutoff_contacts, 'evaluation': evaluation}


def load_bundle(root, geometry, inputs):
    root = Path(root).resolve()
    summary = inputs.json(root / 'summary.json')
    identity_digest = summary.get('identity_sha256')
    require(isinstance(identity_digest, str) and re.fullmatch('[0-9a-f]{64}', identity_digest),
            'Missing source/runtime identity binding')
    identity = inputs.json(root / 'identity.json', identity_digest)
    require(summary.get('completed') is True and summary.get('source_unchanged') is True,
            'Campaign/source stability was not established')
    sources = identity.get('sources', {})
    require(REQUIRED_SOURCES <= sources.keys(), 'Incomplete retained source binding')
    require(sources.get(FIXTURE) in ADMITTED_FIXTURES, 'Unreviewed fixture source revision')
    if geometry == 'single':
        require(sources[FIXTURE] == 'e54ef8a8cc9528fa7a0be1faab966597c247be19a197a244c2e6ba5516b77084',
                'Source revision does not contain the registered reference')
    for relative, digest in sources.items():
        inputs.read(root / 'source' / safe_relative(relative), digest)
    require(identity.get('godot_version') == VERSION and identity.get('godot_sha256') == GODOT_SHA and
            identity.get('rapier_sha256') == RAPIER_SHA, 'Pinned runtime identity mismatch')
    catalog = inputs.json(root / 'catalog.json')
    plan = inputs.json(root / 'plan.json')
    cases = [verify_case(root, geometry, case_id, identity, summary, catalog, plan, inputs)
             for case_id in CASE_IDS[geometry]]
    return {'root': str(root), 'identity': identity, 'identity_sha256': sha_file(root / 'identity.json'), 'cases': cases}


def assemble(compound_dir, single_dir):
    inputs = Inputs()
    compound = load_bundle(compound_dir, 'compound', inputs)
    single = load_bundle(single_dir, 'single', inputs)
    cases = compound['cases'] + single['cases']
    for key in ('bodies', 'steps', 'seed', 'adapter'):
        require(len({case['request'][key] for case in cases}) == 1, f'Comparison changes {key}')
    for bundle in (compound, single):
        positive, control = bundle['cases']
        require([row['state_digest'] for row in positive['samples'][:CUTOFF]] ==
                [row['state_digest'] for row in control['samples'][:CUTOFF]], 'Pair initial states differ')
        require(len({row['state_digest'] for row in control['samples'][CUTOFF - 1:]}) == 1,
                'Frozen control has a changing recorded physical state')
    return inputs, compound, single


def rectangle_vertices(center, size, angle=0.0, offset=(0.0, 0.0)):
    c, s = math.cos(angle), math.sin(angle)
    vertices = []
    for x, y in [(-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)]:
        x, y = offset[0] + size[0] * x, offset[1] + size[1] * y
        vertices.append((center[0] + c * x - s * y, center[1] + s * x + c * y))
    return vertices


def draw_geometry(axis, case, color):
    from matplotlib.patches import Polygon
    count = case['request']['bodies'] - 1
    columns = math.ceil(math.sqrt(count))
    width = max(80.0, columns * 10.0 + 40.0)
    height = max(160.0, math.ceil(count / columns) * 10.0 + 32.0)
    boundaries = {'mixed_load_floor': (width + 16, 8),
                  'mixed_load_left': (8, height + 16), 'mixed_load_right': (8, height + 16)}
    minimum_y = 128.0
    for row in case['receipt']['final_state']:
        name, center, angle = row[0], row[2:4], row[4]
        if name == 'mixed_load_witness':
            continue
        if name in boundaries:
            axis.add_patch(Polygon(rectangle_vertices(center, boundaries[name], angle),
                                   facecolor='#cbd5e1', edgecolor='#64748b', linewidth=.6))
            continue
        index = int(name.removeprefix('mixed_load_body_'))
        tiles = 1 if case['geometry'] == 'single' else [1, 4, 16, 32][index % 4]
        tile_columns = 1 if tiles == 1 else 2 if tiles == 4 else 4
        tile_rows = tiles // tile_columns
        size = (8 / tile_columns, 8 / tile_rows)
        for tile in range(tiles):
            offset = (-4 + size[0] * (tile % tile_columns + .5),
                      -4 + size[1] * (tile // tile_columns + .5))
            axis.add_patch(Polygon(rectangle_vertices(center, size, angle, offset),
                                   facecolor=color, alpha=.35, edgecolor='#0f172a', linewidth=.38))
        axis.add_patch(Polygon(rectangle_vertices(center, (8, 8), angle), fill=False,
                               edgecolor='#0f172a', linewidth=.65))
        minimum_y = min(minimum_y, min(y for _, y in rectangle_vertices(center, (8, 8), angle)))
    axis.set_xlim(-9, width + 9)
    axis.set_ylim(140, minimum_y - 4)
    axis.set_aspect('equal', adjustable='box')
    axis.set_xlabel('World x (pixels)')
    axis.set_ylabel('World y (pixels; downward)')
    axis.grid(False)


def render(compound, single, output, dpi):
    with tempfile.TemporaryDirectory(prefix='mixed-load-mpl-') as mpl_config:
        os.environ.setdefault('MPLCONFIGDIR', mpl_config)
        import matplotlib
        matplotlib.use('Agg')
        import matplotlib.pyplot as plt
        matplotlib.rcParams.update({'font.family': 'DejaVu Sans', 'font.size': 10,
                                     'axes.titlesize': 12, 'axes.labelsize': 10,
                                     'svg.fonttype': 'none', 'svg.hashsalt': 'cybersand-mixed-load-v1',
                                     'axes.spines.top': False, 'axes.spines.right': False,
                                     'axes.edgecolor': '#94a3b8', 'text.color': '#0f172a',
                                     'axes.labelcolor': '#334155', 'xtick.color': '#475569',
                                     'ytick.color': '#475569'})
        fig = plt.figure(figsize=(16, 13.5), facecolor='white')
        grid = fig.add_gridspec(3, 2, left=.075, right=.965, bottom=.16, top=.865,
                               hspace=.51, wspace=.25, height_ratios=(1.12, 1, 1.05))
        axes = [fig.add_subplot(grid[row, column]) for row in range(3) for column in range(2)]
        positive, frozen = compound['cases']
        reference, reference_frozen = single['cases']
        blue, orange, purple = '#0f766e', '#c2410c', '#7c3aed'
        steps = positive['request']['steps']
        bodies = positive['request']['bodies']
        fig.text(.075, .961, 'Mixed load: a witness exposes skipped steps', fontsize=25, fontweight='bold')
        fig.text(.075, .934, f'{bodies} requested dynamic bodies  |  {steps} completed turns  |  '
                 f'Linux Godot 4.7 / Rapier2D 0.35.2  |  Research / Draft-HOLD', fontsize=11, color='#475569')
        fig.text(.075, .906, 'Recorded checkpoints only; no interpolation of physical trajectories. '
                 'Controls stop after 30 actual integrations.', fontsize=11, color='#334155')
        motion_same = all([[point['actual_position'], point['actual_velocity']] for point in a['points']] ==
                          [[point['actual_position'], point['actual_velocity']] for point in b['points']]
                          for a, b in [(positive, reference), (frozen, reference_frozen)])
        for axis, field, offset, title, ylabel in [
                (axes[0], 'position', ORIGIN[1], 'A  Witness displacement', 'Downward displacement (pixels)'),
                (axes[1], 'velocity', 0, 'B  Witness vertical velocity', 'Vertical velocity (pixels/second)')]:
            x = [point['completed_turn'] for point in positive['points']]
            axis.scatter(x, [point['expected_' + field][1] - offset for point in positive['points']],
                         s=62, marker='x', color='#334155', linewidths=1.3, label='Analytic reference', zorder=4)
            observations = [(positive, blue, 'o', 'Live (both geometries)' if motion_same else 'Live compound'),
                            (frozen, orange, 's', 'Frozen (both geometries)' if motion_same else 'Frozen compound')]
            if not motion_same:
                observations += [(reference, purple, '^', 'Live single'),
                                 (reference_frozen, '#be185d', 'v', 'Frozen single')]
            for case, color, marker, label in observations:
                axis.scatter([point['completed_turn'] for point in case['points']],
                             [point['actual_' + field][1] - offset for point in case['points']],
                             s=38, marker=marker, color=color, edgecolors='white', linewidths=.6,
                             label=label, zorder=3)
            axis.axvspan(CUTOFF, steps + 5, color=orange, alpha=.045, zorder=0)
            axis.axvline(CUTOFF, color='#64748b', linestyle='--', linewidth=1)
            axis.set_xlim(0, steps + 6)
            axis.set_ylim(bottom=-10)
            axis.set_title(title, loc='left', fontweight='bold', pad=12)
            axis.set_xlabel('Completed requested turns')
            axis.set_ylabel(ylabel)
            axis.grid(axis='y', color='#e2e8f0', linewidth=.7)
        axes[0].legend(loc='upper left', frameon=False, fontsize=9)
        axes[1].text(.98, .05, f'Live: {positive["receipt"]["semantic_steps"]} integrations\n'
                     f'Frozen: {frozen["receipt"]["semantic_steps"]} integrations',
                     transform=axes[1].transAxes, ha='right', va='bottom', color='#475569', fontsize=10)
        axis = axes[2]
        quantile_names = ['p50', 'p95', 'p99', 'max']
        for case, color, shift, label in [(positive, blue, -.12, 'Compound'),
                                          (reference, purple, .12, 'Single collider')]:
            values = [case['quantiles_ms'][name] for name in quantile_names]
            axis.scatter([index + shift for index in range(4)], values, s=65, color=color, label=label, zorder=3)
            for index, value in enumerate(values):
                axis.annotate(f'{value:.3f}', (index + shift, value), xytext=(0, 8),
                              textcoords='offset points', ha='center', fontsize=9, color=color)
        axis.set_xticks(range(4), ['p50', 'p95', 'p99', 'Maximum'])
        axis.set_yscale('log')
        axis.set_ylim(.1, max(positive['quantiles_ms']['max'], reference['quantiles_ms']['max']) * 2.8)
        axis.set_xlim(-.5, 3.5)
        axis.set_ylabel('Step latency (ms, logarithmic scale)')
        axis.set_title('C  Live-case step latency after 30-turn warmup', loc='left', fontweight='bold', pad=12)
        axis.grid(axis='y', color='#e2e8f0', linewidth=.7)
        axis.legend(loc='upper left', frameon=False, fontsize=9)
        axis.text(.98, .04, 'Compound envelope: ' + positive['evaluation']['performance_envelope'] +
                  '\nReference envelope: ' + reference['evaluation']['performance_envelope'],
                  transform=axis.transAxes, ha='right', va='bottom', color='#475569', fontsize=9)
        axis = axes[3]
        values = [positive['shapes'], reference['shapes'], positive['cutoff_load_contacts'], reference['cutoff_load_contacts']]
        locations = [0, .7, 2, 2.7]
        colors = [blue, purple, blue, purple]
        axis.barh(locations, values, height=.48, color=colors, alpha=.85)
        for location, value, color in zip(locations, values, colors):
            axis.text(value + max(values) * .015, location, str(value), va='center', color=color, fontweight='bold')
        axis.set_yticks(locations, ['Shapes · compound', 'Shapes · single', 'Points at 30 · compound', 'Points at 30 · single'])
        axis.invert_yaxis()
        axis.set_xlim(0, max(values) * 1.16)
        axis.set_xlabel('Recorded count (reported points are not unique contact pairs)')
        axis.set_title('D  Same body population; different collider load', loc='left', fontweight='bold', pad=12)
        axis.grid(axis='x', color='#e2e8f0', linewidth=.7)
        axis.set_axisbelow(True)
        for axis, case, letter, color in [(axes[4], positive, 'E', blue), (axes[5], reference, 'F', purple)]:
            draw_geometry(axis, case, color)
            label = 'Compound' if case['geometry'] == 'compound' else 'Single collider'
            axis.set_title(f'{letter}  {label}: reconstructed final pile geometry',
                           loc='left', fontweight='bold', pad=12)
            axis.text(.01, -.26, 'Recorded final poses (quantized 1e-4) + registered collider geometry.\n'
                      'Pile detail; the isolated witness is outside this crop.', transform=axis.transAxes,
                      color='#475569', fontsize=9, va='top')
        fig.text(.075, .064, 'The compound performance failure is retained. Serial cloud timings do not establish an isolated causal speedup.',
                 fontsize=10, color='#475569')
        fig.text(.075, .043, 'Source, receipt, sample-stream and final-projection bindings verified before rendering. '
                 'Full input/output SHA256 ledger: manifest.json.', fontsize=9, color='#64748b')
        fig.text(.075, .025, f'Compound identity {compound["identity_sha256"][:16]}…   '
                 f'Reference identity {single["identity_sha256"][:16]}…', fontsize=8, color='#64748b')
        metadata = {'Title': 'CyberSand mixed-load physical witness and collider reference',
                    'Description': 'Recorded checkpoints and raw timing/contact observations. Geometry is reconstructed from the bound final projection and registered source.'}
        fig.savefig(output / 'mixed_load_plate.svg', metadata=dict(metadata, Date=None))
        fig.savefig(output / 'mixed_load_plate.png', dpi=dpi, metadata=metadata)
        plt.close(fig)
        return {'matplotlib': matplotlib.__version__, 'dpi': dpi, 'observed_motion_interpolated': False,
                'coincident_witness_traces_combined': motion_same,
                'geometry_scope': 'reconstructed final pile crop from quantized projection and admitted fixture source'}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--compound-dir', required=True, type=Path)
    parser.add_argument('--single-dir', required=True, type=Path)
    parser.add_argument('--output-dir', type=Path)
    parser.add_argument('--dpi', type=int, default=180)
    parser.add_argument('--validate-only', action='store_true')
    args = parser.parse_args(argv)
    require(72 <= args.dpi <= 300, 'DPI must be 72..300')
    inputs, compound, single = assemble(args.compound_dir, args.single_dir)
    if args.validate_only:
        print(json.dumps({'status': 'VALID', 'bound_cases': 4, 'input_files': len(inputs.files)}))
        return 0
    require(args.output_dir is not None, '--output-dir is required to render')
    output = args.output_dir.resolve()
    require(not output.exists(), 'Output directory exists; preserve previous renders and choose a fresh name')
    output.mkdir(parents=True)
    manifest = {'schema': 'cybersand.rapier-adversarial.mixed-load-figure.v1', 'completed': False,
                'renderer_sha256': sha_file(__file__), 'python': sys.version, 'inputs': inputs.files,
                'compound_identity_sha256': compound['identity_sha256'], 'single_identity_sha256': single['identity_sha256'],
                'scope': 'source-bound research figure; no additional engine execution or production acceptance'}
    (output / 'manifest.json').write_text(json.dumps(manifest, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    manifest['rendering'] = render(compound, single, output, args.dpi)
    rows = []
    for case in compound['cases'] + single['cases']:
        rows.append({'case': case['case'], 'receipt_sha256': case['receipt_sha256'],
                     'samples_sha256': case['samples_sha256'], 'physical_outcome': case['receipt']['physics_outcome'],
                     'disposition': case['evaluation']['disposition'], 'semantic_steps': case['receipt']['semantic_steps'],
                     'completed_turns': case['request']['steps'], 'shapes': case['shapes'],
                     'cutoff_reported_load_points': case['cutoff_load_contacts'], 'live_step_quantiles_ms': case['quantiles_ms'],
                     'instrumented_semantic_hz': case['semantic_hz'], 'recorded_witness_checkpoints': case['points']})
    (output / 'plotted_data.json').write_text(json.dumps(rows, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    manifest['outputs'] = {path.name: {'sha256': sha_file(path), 'bytes': path.stat().st_size}
                           for path in sorted(output.iterdir()) if path.name != 'manifest.json'}
    manifest['completed'] = True
    (output / 'manifest.json').write_text(json.dumps(manifest, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    print(json.dumps({'status': 'RENDERED', 'output': str(output), 'manifest_sha256': sha_file(output / 'manifest.json')}))
    return 0


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (EvidenceError, OSError, ValueError, KeyError, TypeError, ImportError) as exc:
        print('MIXED-LOAD FIGURE REJECTED:', exc, file=sys.stderr)
        raise SystemExit(2)
