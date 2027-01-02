#!/usr/bin/env python3
"""Standalone contact-observation forensics; preserve the original lab failures.

Runs only two-body or small replicated reductions against the exact pinned
Rapier bytes. No production project copy, architecture changes or retuning.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[3]
SOURCE = Path(__file__).with_suffix('.gd')
VERSION = '4.7.stable.official.5b4e0cb0f'
GODOT_SHA256 = 'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75'
RUNTIMES = {
    'Linux': ('godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so',
              '566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a'),
    'Windows': ('godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll',
                'b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7'),
}
ENVELOPES = {
    'schema': 'cybersand.rapier-adversarial.machinery-diagnostics-registration.v1',
    'status': 'registered before additive diagnostic execution; original lane signatures unchanged',
    'dt': 1 / 60,
    'momentum_absolute_error': 0.01,
    'momentum_relative_error': 1e-5,
    'minimum_transfer_fraction': 0.5,
    'minimum_first_advance_fraction': 0.5,
    'energy_absolute_increase': 0.01,
    'energy_relative_increase': 1e-5,
    'known_impulse_delta_v_error': 1e-4,
    'ground_minimum_drop': 30.0,
    'ground_final_height_error': 0.6,
    'ground_final_speed': 1.0,
    'scope': 'physical response and observation diagnostics; no performance or production acceptance',
}
DEFAULTS = {
    'scenario': 'impact', 'pairs': 1, 'steps': 120, 'origin_x': 64.0, 'origin_y': 50.0,
    'separation': 45.0, 'target_shape': 'box', 'projectile_shape': 'circle',
    'target_mass': 4.0, 'projectile_mass': 0.25, 'velocity': 180.0,
    'report_limit': 64, 'depth_threshold': 0.0, 'force_threshold': 0.0,
    'predictive_allowance': None, 'ccd_mode': 2, 'target_ccd_mode': None,
    'projectile_ccd_mode': None, 'callbacks': True, 'callback_phase': 'early',
    'can_sleep': True, 'export_steps': [], 'require_callback_once_per_step': False,
    'cadence': 'step_flush', 'fault': 'none', 'require_contacts': False,
    'expected': 'pass', 'expected_failure_codes': [],
}


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write_json(path, value):
    Path(path).write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + '\n', encoding='utf-8')


def runtime_selection(system):
    if system not in RUNTIMES:
        raise ValueError('Only the registered Linux and Windows x86_64 runtimes are supported')
    relative, expected_hash = RUNTIMES[system]
    return Path(relative), expected_hash


def expected_engine_hash(system, supplied):
    if system == 'Linux':
        if supplied is not None and supplied.lower() != GODOT_SHA256:
            raise ValueError('The registered Linux Godot executable hash cannot be overridden')
        return GODOT_SHA256, 'registered Linux executable'
    if system != 'Windows' or not isinstance(supplied, str) or len(supplied) != 64 or any(c not in '0123456789abcdefABCDEF' for c in supplied):
        raise ValueError('Windows requires --godot-sha256 from the independently verified pinned 4.7 toolchain')
    return supplied.lower(), 'caller-supplied independently verified Windows executable'


def validate_export_artifacts(receipt, request, directory):
    """Bind advertised internal-state captures to retained bytes, not metadata alone."""
    if not request.get('export_steps'):
        return []
    exports = receipt.get('state_exports', []) if isinstance(receipt, dict) else []
    records = {row.get('name'): row for row in exports if isinstance(row, dict) and isinstance(row.get('name'), str)} if isinstance(exports, list) else {}
    errors = []
    for step in request['export_steps']:
        name = f'state_{step:04d}.json'
        path = directory / name
        if not path.is_file():
            errors.append(name + ':missing')
        elif name not in records or sha(path) != records[name].get('sha256'):
            errors.append(name + ':hash_mismatch')
    return errors


def catalog():
    rows = []
    def add(name, **overrides):
        rows.append(dict(DEFAULTS, id='machinery_diagnostics_' + name, **overrides))
    add('impact_x64')
    add('impact_x224', origin_x=224.0)
    add('contact_x64', require_contacts=True)
    add('contact_x224', origin_x=224.0, require_contacts=True)
    add('contact_disabled_control', require_contacts=True, report_limit=0,
        expected='fail', expected_failure_codes=['MD_CONTACT_NOT_VISIBLE'],
        control_for='machinery_diagnostics_contact_x64')
    add('collision_disabled_control', fault='disable_collision',
        expected='fail', expected_failure_codes=['MD_IMPACT_TRANSFER_MISSING'],
        control_for='machinery_diagnostics_impact_x64')
    add('no_step_control', fault='skip_step',
        expected='fail', expected_failure_codes=['MD_FIRST_ADVANCE_MISSING', 'MD_IMPACT_TRANSFER_MISSING'],
        control_for='machinery_diagnostics_impact_x64')
    add('impulse_isolated', scenario='impulse', origin_x=224.0, pairs=16)
    add('impulse_omitted_control', scenario='impulse', origin_x=224.0, pairs=16,
        fault='omit_impulse', expected='fail', expected_failure_codes=['MD_ISOLATED_IMPULSE_RESPONSE'],
        control_for='machinery_diagnostics_impulse_isolated')
    add('ground_support', scenario='ground', pairs=16)
    add('ground_omitted_control', scenario='ground', pairs=16, fault='omit_floor',
        expected='fail', expected_failure_codes=['MD_GROUND_SUPPORT_MISSING'],
        control_for='machinery_diagnostics_ground_support')
    add('callback_step_witness', callback_phase='after_initial', require_callback_once_per_step=True)
    add('callback_duplicate_flush_control', callback_phase='after_initial', cadence='double_flush',
        require_callback_once_per_step=True, expected='fail',
        expected_failure_codes=['MD_CALLBACK_MULTIPLICITY'], control_for='machinery_diagnostics_callback_step_witness')
    for x in (-1024.0, 0.0, 32.0, 128.0, 223.999, 224.001, 1000.0, 65536.0):
        add('translation_' + str(x).replace('-', 'm').replace('.', '_'), origin_x=x)
    for y in (-1024.0, 0.0, 224.0, 1000.0):
        add('translation_y_' + str(y).replace('-', 'm').replace('.', '_'), origin_x=224.0, origin_y=y)
    for x in (64.0, 224.0):
        suffix = '_x' + str(int(x))
        for target, projectile in (('box', 'box'), ('circle', 'circle'), ('circle', 'box')):
            add(target + '_' + projectile + suffix, origin_x=x, target_shape=target, projectile_shape=projectile)
        for limit in (0, 1, 4):
            add('report_limit_' + str(limit) + suffix, origin_x=x, report_limit=limit)
        for threshold in (0.001, 1.0):
            add('depth_' + str(threshold).replace('.', '_') + suffix, origin_x=x, depth_threshold=threshold)
        for threshold in (1.0, 1e12):
            add('force_' + str(threshold).replace('.', '_') + suffix, origin_x=x, force_threshold=threshold)
        for allowance in (0.0, 1e-7, 1e-5, 0.001, 0.002, 0.00201, 0.01,
                          0.01999, 0.02, 0.02000001, 0.02001, 0.03):
            add('allowance_' + str(allowance).replace('.', '_').replace('-', 'm') + suffix,
                origin_x=x, predictive_allowance=allowance)
        for cadence in ('step_only', 'flush_then_step', 'double_flush', 'alternate_flush', 'yield_frame', 'automatic'):
            add(cadence + suffix, origin_x=x, cadence=cadence)
        for ccd in (0, 1):
            add('ccd_' + str(ccd) + suffix, origin_x=x, ccd_mode=ccd)
        for mass in (0.25, 25.0, 2500.0):
            add('target_mass_' + str(mass).replace('.', '_') + suffix, origin_x=x, target_mass=mass)
        for mass in (25.0, 2500.0):
            add('target_mass_no_sleep_' + str(mass).replace('.', '_') + suffix,
                origin_x=x, target_mass=mass, can_sleep=False)
        for velocity in (30.0, 1000.0, 12000.0):
            add('velocity_' + str(int(velocity)) + suffix, origin_x=x, velocity=velocity)
        add('velocity_no_sleep_30' + suffix, origin_x=x, velocity=30.0, can_sleep=False)
        for velocity in (1000.0, 12000.0):
            add('velocity_' + str(int(velocity)) + '_target_ccd_off' + suffix,
                origin_x=x, velocity=velocity, target_ccd_mode=0)
        add('callbacks_off' + suffix, origin_x=x, callbacks=False)
        add('callbacks_after_initial' + suffix, origin_x=x, callback_phase='after_initial')
        add('callbacks_each_step' + suffix, origin_x=x, callback_phase='each_step')
        add('callbacks_after_initial_automatic' + suffix, origin_x=x, callback_phase='after_initial', cadence='automatic')
        add('state_export' + suffix, origin_x=x, export_steps=[12, 13, 14, 52, 53])
        add('state_export_allowance' + suffix, origin_x=x, predictive_allowance=0.02000001,
            export_steps=[12, 13, 14, 52, 53])
    add('impact_16_pairs', pairs=16)
    add('contact_16_pairs', pairs=16, require_contacts=True)
    return rows


def number(value):
    return type(value) in (int, float) and math.isfinite(value)


def vector(value):
    return isinstance(value, list) and len(value) == 2 and all(number(x) for x in value)


def evaluate(receipt, request, process):
    errors = []
    if process.get('returncode') != 0:
        errors.append('process_exit')
    if process.get('timed_out'):
        errors.append('process_timeout')
    if process.get('runtime_errors'):
        errors.append('runtime_errors')
    if process.get('artifact_errors'):
        errors.append('state_export_artifact')
    if not isinstance(receipt, dict):
        return {'outcome': 'FAIL', 'disposition': 'CONTROL_INVALID' if request['expected'] == 'fail' else 'FAIL',
                'expectation_met': False, 'errors': errors + ['missing_receipt']}
    if receipt.get('schema') != 'cybersand.rapier-adversarial.machinery-diagnostics.v1':
        errors.append('receipt_schema')
    if receipt.get('configuration') != request:
        errors.append('configuration_identity')
    if receipt.get('completed') is not True:
        errors.append('incomplete_receipt')
    initial = receipt.get('initial')
    samples = receipt.get('samples')
    if not isinstance(initial, dict) or not initial:
        errors.append('initial_state_schema')
        initial = {}
    if not isinstance(samples, list) or len(samples) != request['steps']:
        errors.append('missing_observations')
        samples = []
    expected_roster = {f'target_{i:02d}' for i in range(request['pairs'])}
    if request['scenario'] == 'impact':
        expected_roster |= {f'projectile_{i:02d}' for i in range(request['pairs'])}
    elif request['scenario'] == 'ground' and request['fault'] != 'omit_floor':
        expected_roster |= {f'floor_{i:02d}' for i in range(request['pairs'])}
    if set(initial) != expected_roster:
        errors.append('initial_body_roster')
    if type(receipt.get('steps_requested')) is not int or receipt['steps_requested'] != request['steps']:
        errors.append('requested_step_count')
    if any(not isinstance(row, dict) or row.get('step') != i + 1 for i, row in enumerate(samples)):
        errors.append('observation_sequence')
    for states in [initial] + [r.get('states', {}) for r in samples if isinstance(r, dict)]:
        if not isinstance(states, dict) or set(states) != set(initial):
            errors.append('body_roster')
            continue
        for state in states.values():
            if (not isinstance(state, dict) or state.get('finite') is not True or
                not vector(state.get('position')) or not vector(state.get('velocity')) or
                not number(state.get('mass')) or state['mass'] <= 0 or
                not number(state.get('angle')) or not number(state.get('angular_velocity')) or
                type(state.get('sleeping')) is not bool or type(state.get('mode')) is not int or
                not isinstance(state.get('contacts'), list) or state.get('direct_state_present') is not True):
                errors.append('body_state_schema')
                continue
            if (type(state.get('report_limit')) is not int or state['report_limit'] != request['report_limit'] or
                    len(state['contacts']) > state['report_limit']):
                errors.append('contact_report_limit')
            for contact in state['contacts']:
                if (not isinstance(contact, dict) or contact.get('other') not in initial or
                    any(not vector(contact.get(key)) for key in ('local_position', 'collider_position', 'normal', 'impulse'))):
                    errors.append('contact_schema')
    for row in samples:
        if not isinstance(row, dict):
            continue
        if type(row.get('engine_physics_frame')) is not int:
            errors.append('engine_frame_schema')
        phases = row.get('phase_contact_counts')
        if not isinstance(phases, dict) or not {'before', 'after_step', 'after_flush'} <= phases.keys():
            errors.append('phase_contact_schema')
        else:
            for counts in phases.values():
                if (not isinstance(counts, dict) or set(counts) != expected_roster or
                        any(type(v) is not int or v < 0 or v > request['report_limit'] for v in counts.values())):
                    errors.append('phase_contact_schema')
        impulses = row.get('pair_impulses')
        if not isinstance(impulses, list) or len(impulses) != (request['pairs'] if request['scenario'] == 'impact' else 0):
            errors.append('pair_impulse_schema')
        elif any(not isinstance(v, dict) or v.get('pair') != i or not vector(v.get('target')) or
                 not vector(v.get('projectile')) for i, v in enumerate(impulses)):
            errors.append('pair_impulse_schema')
    if (any(type(receipt.get(k)) is not int for k in ('bodies_created', 'bodies_removed', 'live_bodies')) or
            receipt.get('bodies_created') != len(initial) or receipt.get('bodies_removed') != len(initial) or receipt.get('live_bodies') != 0):
        errors.append('unbalanced_lifetime')
    expected_steps = 0 if request['cadence'] == 'automatic' or request['fault'] == 'skip_step' else request['steps']
    if type(receipt.get('manual_steps_executed')) is not int or receipt['manual_steps_executed'] != expected_steps:
        errors.append('manual_step_count')
    if type(receipt.get('automatic')) is not bool or receipt['automatic'] != (request['cadence'] == 'automatic'):
        errors.append('step_mode_identity')
    if type(receipt.get('engine_physics_frames_elapsed')) is not int or receipt['engine_physics_frames_elapsed'] < 0:
        errors.append('engine_frame_schema')
    elif request['cadence'] == 'automatic' and receipt['engine_physics_frames_elapsed'] < request['steps']:
        errors.append('automatic_frame_count')
    if not isinstance(receipt.get('project_settings'), dict) or not isinstance(receipt.get('callback_observations'), dict):
        errors.append('observation_metadata_schema')
    elif set(receipt['callback_observations']) != expected_roster:
        errors.append('callback_body_roster')
    if request.get('require_callback_once_per_step'):
        callbacks = receipt.get('callbacks_before_teardown')
        if not isinstance(callbacks, dict) or set(callbacks) != expected_roster:
            errors.append('callback_phase_schema')
        elif any(not isinstance(row, dict) or type(row.get('calls')) is not int or row['calls'] < 0 for row in callbacks.values()):
            errors.append('callback_phase_schema')
    if request.get('export_steps'):
        exports = receipt.get('state_exports')
        if (not isinstance(exports, list) or any(not isinstance(row, dict) for row in exports) or
                [row.get('step') for row in exports] != request['export_steps']):
            errors.append('state_export_obligation')
        elif any(type(row.get('step')) is not int or row.get('name') != f'state_{row["step"]:04d}.json' or
                 not isinstance(row.get('sha256'), str) or len(row['sha256']) != 64 or
                 any(c not in '0123456789abcdef' for c in row['sha256']) for row in exports):
            errors.append('state_export_schema')
    if not isinstance(receipt.get('impulses'), list):
        errors.append('impulse_event_schema')
    else:
        for event in receipt['impulses']:
            if (not isinstance(event, dict) or event.get('body') not in expected_roster or
                    event.get('step') != 31 or event.get('requested') != [8.0, 0.0] or
                    not isinstance(event.get('before'), dict) or not isinstance(event.get('after'), dict) or
                    not vector(event['before'].get('velocity')) or not vector(event['after'].get('velocity'))):
                errors.append('impulse_event_schema')
    if errors:
        return {'outcome': 'FAIL', 'disposition': 'CONTROL_INVALID' if request['expected'] == 'fail' else 'FAIL',
                'expectation_met': False, 'errors': sorted(set(errors))}
    checks, metrics = [], []
    def check(passed, code, details):
        checks.append({'passed': bool(passed), 'code': code, 'details': details})
    for index in range(request['pairs']):
        target = f'target_{index:02d}'
        states = [r['states'][target] for r in samples]
        contacts = sum(len(s['contacts']) for s in states)
        entry = {'pair': index, 'target_contacts': contacts,
                 'first_target_sleep_step': next((i + 1 for i, s in enumerate(states) if s['sleeping']), None)}
        if request['scenario'] == 'impact':
            projectile = f'projectile_{index:02d}'
            p_states = [r['states'][projectile] for r in samples]
            total_p = request['projectile_mass'] * request['velocity']
            common_v = total_p / (request['target_mass'] + request['projectile_mass'])
            target_peak = max(s['velocity'][0] for s in states)
            projectile_min = min(s['velocity'][0] for s in p_states)
            momentum_errors = [math.hypot(t['mass'] * t['velocity'][0] + p['mass'] * p['velocity'][0] - total_p,
                                          t['mass'] * t['velocity'][1] + p['mass'] * p['velocity'][1])
                               for t, p in zip(states, p_states)]
            energy0 = 0.5 * request['projectile_mass'] * request['velocity'] ** 2
            energies = [0.5 * t['mass'] * sum(v * v for v in t['velocity']) +
                        0.5 * p['mass'] * sum(v * v for v in p['velocity']) for t, p in zip(states, p_states)]
            first_advance = p_states[0]['position'][0] - initial[projectile]['position'][0]
            expected_advance = min(request['velocity'] / 60, request['separation'] - 7.0)
            check(first_advance >= ENVELOPES['minimum_first_advance_fraction'] * expected_advance,
                  'MD_FIRST_ADVANCE_MISSING', {'pair': index, 'actual': first_advance, 'reference': expected_advance})
            fraction = ENVELOPES['minimum_transfer_fraction']
            transfer = target_peak >= fraction * common_v and projectile_min <= request['velocity'] - fraction * (request['velocity'] - common_v)
            check(transfer, 'MD_IMPACT_TRANSFER_MISSING', {'pair': index, 'target_peak': target_peak,
                  'projectile_min': projectile_min, 'inelastic_reference_velocity': common_v})
            p_bound = max(ENVELOPES['momentum_absolute_error'], ENVELOPES['momentum_relative_error'] * abs(total_p))
            check(max(momentum_errors) <= p_bound, 'MD_MOMENTUM_NOT_CONSERVED',
                  {'pair': index, 'maximum_error': max(momentum_errors), 'bound': p_bound})
            energy_bound = max(ENVELOPES['energy_absolute_increase'], ENVELOPES['energy_relative_increase'] * energy0)
            check(max(energies) - energy0 <= energy_bound, 'MD_ENERGY_INCREASE',
                  {'pair': index, 'maximum_increase': max(energies) - energy0, 'bound': energy_bound})
            first = next((i for i, t in enumerate(states) if t['velocity'][0] >= fraction * common_v), None)
            entry.update({'projectile_contacts': sum(len(s['contacts']) for s in p_states),
                          'target_peak_velocity': target_peak, 'projectile_min_velocity': projectile_min,
                          'momentum_max_error': max(momentum_errors), 'momentum_bound': p_bound,
                          'physical_transfer': transfer, 'first_transfer_step': first + 1 if first is not None else None,
                          'final_surface_gap_x': states[-1]['position'][0] - p_states[-1]['position'][0] - 7.0,
                          'first_transfer': {'target': states[first], 'projectile': p_states[first]} if first is not None else None})
            first_sleep = next((i for i, (t, p) in enumerate(zip(states, p_states)) if t['sleeping'] or p['sleeping']), None)
            entry['first_either_body_sleep_step'] = first_sleep + 1 if first_sleep is not None else None
            entry['momentum_max_error_before_any_sleep'] = max(momentum_errors[:first_sleep], default=0.0) if first_sleep is not None else max(momentum_errors)
            impulses = [r['pair_impulses'][index]['target'] for r in samples]
            entry['narrowphase_target_impulse_max'] = max(math.hypot(*v) for v in impulses)
            entry['narrowphase_target_impulse_sum_x'] = sum(v[0] for v in impulses)
            entry['narrowphase_first_transfer_impulse'] = impulses[first] if first is not None else None
            entry['closing_velocity_contact_disagreements_after_transfer'] = sum(
                (p['velocity'][0] > t['velocity'][0]) != (len(t['contacts']) > 0)
                for t, p in zip(states[first:], p_states[first:])) if first is not None else None
        elif request['scenario'] == 'ground':
            start_y = initial[target]['position'][1]
            drop = max(s['position'][1] - start_y for s in states)
            final = states[-1]
            maximum_center = start_y + 100.0 - 5.0 - 3.0 + ENVELOPES['ground_final_height_error']
            supported = drop >= ENVELOPES['ground_minimum_drop'] and final['position'][1] <= maximum_center and abs(final['velocity'][1]) <= ENVELOPES['ground_final_speed']
            check(supported, 'MD_GROUND_SUPPORT_MISSING', {'pair': index, 'maximum_drop': drop,
                  'final_y': final['position'][1], 'maximum_center_y': maximum_center, 'final_vy': final['velocity'][1]})
            entry.update({'maximum_drop': drop, 'final_y': final['position'][1], 'final_vy': final['velocity'][1]})
        else:
            impulses = [event for event in receipt.get('impulses', []) if event.get('body') == target]
            if len(impulses) != 1:
                return {'outcome': 'FAIL', 'disposition': 'CONTROL_INVALID' if request['expected'] == 'fail' else 'FAIL',
                        'expectation_met': False, 'errors': ['impulse_event_count']}
            event = impulses[0]
            before, after = event['before']['velocity'], event['after']['velocity']
            error = math.hypot(after[0] - before[0] - 8.0 / request['target_mass'], after[1] - before[1])
            check(error <= ENVELOPES['known_impulse_delta_v_error'], 'MD_ISOLATED_IMPULSE_RESPONSE',
                  {'pair': index, 'delta_v_error': error, 'bound': ENVELOPES['known_impulse_delta_v_error']})
            entry['impulse_delta_v_error'] = error
        if request['require_contacts']:
            check(contacts > 0, 'MD_CONTACT_NOT_VISIBLE', {'pair': index, 'reported_points': contacts})
        metrics.append(entry)
    if request.get('require_callback_once_per_step'):
        for body, row in receipt['callbacks_before_teardown'].items():
            check(row['calls'] == receipt['manual_steps_executed'], 'MD_CALLBACK_MULTIPLICITY',
                  {'body': body, 'callbacks_before_teardown': row['calls'], 'actual_manual_steps': receipt['manual_steps_executed']})
    failures = {c['code'] for c in checks if not c['passed']}
    required = set(request['expected_failure_codes'])
    allowed = set(request.get('allowed_failure_codes', required))
    negative = request['expected'] == 'fail'
    matched = bool(required) and required <= failures and failures <= allowed
    disposition = ('CONTROL_DETECTED' if matched else 'CONTROL_MISSED' if not failures else 'CONTROL_INVALID') if negative else ('FAIL' if failures else 'PASS')
    projection = [{body: {key: value for key, value in state.items() if key in
                         ('position', 'angle', 'velocity', 'angular_velocity', 'mass', 'mode', 'sleeping')}
                   for body, state in sorted(row['states'].items())} for row in samples]
    physical_digest = hashlib.sha256(json.dumps(projection, sort_keys=True, separators=(',', ':')).encode()).hexdigest()
    return {'outcome': 'FAIL' if failures else 'PASS', 'disposition': disposition,
            'expectation_met': matched if negative else not failures, 'errors': [],
            'failed_check_codes': sorted(failures), 'expected_failure_codes': sorted(required),
            'checks': checks, 'pairs': metrics, 'physical_trace_sha256': physical_digest,
            'callback_observations': receipt['callback_observations'],
            'callbacks_before_teardown': receipt.get('callbacks_before_teardown'),
            'state_exports': receipt.get('state_exports', []),
            'project_settings': receipt['project_settings'],
            'unsupported_treatments': ['depth_threshold'] if request['depth_threshold'] != 0 and not receipt.get('depth_threshold_api_supported') else [],
            'manual_steps_executed': receipt['manual_steps_executed'],
            'engine_physics_frames_elapsed': receipt['engine_physics_frames_elapsed']}


def stage(directory, project_root, request, runtime_path, system):
    directory.mkdir(parents=True)
    (directory / '.godot').mkdir()
    extension = Path('addons/godot-rapier2d/godot-rapier2d.gdextension')
    (directory / extension.parent / 'bin').mkdir(parents=True)
    shutil.copy2(project_root / 'godot' / extension, directory / extension)
    selected = directory / runtime_path.relative_to('godot')
    if system == 'Windows':
        try:
            os.link(project_root / runtime_path, selected)
        except OSError:
            shutil.copy2(project_root / runtime_path, selected)
    else:
        selected.symlink_to(project_root / runtime_path)
    (directory / '.godot/extension_list.cfg').write_text('res://' + extension.as_posix() + '\n', encoding='utf-8')
    shutil.copy2(SOURCE, directory / 'machinery_diagnostics.gd')
    project = ('config_version=5\n\n[application]\nconfig/name="Rapier machinery diagnostics"\n'
               '\n[physics]\n2d/physics_engine="Rapier2D"\n2d/default_gravity=156.0\n'
               '2d/default_linear_damp=0.0\n2d/default_angular_damp=0.0\n')
    if request['predictive_allowance'] is not None:
        project += 'rapier/solver/predictive_contact_allowance_threshold=' + str(request['predictive_allowance']) + '\n'
    project += '\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n'
    (directory / 'project.godot').write_text(project)
    return project


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True, type=Path)
    parser.add_argument('--godot-sha256', help='Required on Windows: SHA256 from the independently verified pinned toolchain')
    parser.add_argument('--project-root', '--target-root', type=Path, default=ROOT,
                        help='Checkout supplying the pinned runtime only; no candidate architecture adapter is loaded')
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--temporary-root', type=Path, default=Path(tempfile.gettempdir()) / 'rapier-adversarial-machinery-followup')
    parser.add_argument('--suite', choices=('smoke', 'controls', 'forensics', 'all'), default='smoke')
    parser.add_argument('--cases', help='Comma-separated exact diagnostic IDs, overriding suite')
    parser.add_argument('--repeat', type=int, default=1)
    parser.add_argument('--timeout', type=float, default=30)
    args = parser.parse_args(argv)
    if not 1 <= args.repeat <= 5 or args.timeout <= 0:
        parser.error('Repeat must be 1..5 and timeout positive')
    output = args.output.resolve()
    if output.exists():
        parser.error('Output exists; preserve previous evidence and choose a fresh directory')
    godot, project_root = args.godot.resolve(), args.project_root.resolve()
    system = platform.system()
    runtime_path, runtime_hash = runtime_selection(system)
    engine_hash, engine_hash_source = expected_engine_hash(system, args.godot_sha256)
    if subprocess.check_output([str(godot), '--version'], text=True).strip() != VERSION or sha(godot) != engine_hash:
        raise ValueError('Exact pinned Godot 4.7 version and executable hash required')
    if sha(project_root / runtime_path) != runtime_hash:
        raise ValueError('Exact selected baseline Rapier library required')
    rows = catalog()
    if args.cases:
        names = args.cases.split(',')
        mapping = {r['id']: r for r in rows}
        if any(name not in mapping for name in names):
            parser.error('Unknown diagnostic case ID')
        rows = [mapping[name] for name in names]
    elif args.suite == 'smoke':
        rows = rows[:7]
    elif args.suite == 'controls':
        rows = rows[:3] + rows[4:13]
    elif args.suite == 'forensics':
        rows = [r for r in rows if r['expected'] != 'fail' and not r['require_contacts']]
    output.mkdir(parents=True)
    args.temporary_root.mkdir(parents=True, exist_ok=True)
    identity = {'schema': 'cybersand.rapier-adversarial.machinery-diagnostics-identity.v1',
                'source_head': subprocess.check_output(['git', '-C', str(ROOT), 'rev-parse', 'HEAD'], text=True).strip(),
                'target_head': subprocess.check_output(['git', '-C', str(project_root), 'rev-parse', 'HEAD'], text=True).strip(),
                'target_root': str(project_root), 'architecture_adapter': 'standalone_rapier_runtime_only',
                'runner_sha256': sha(__file__), 'probe_sha256': sha(SOURCE),
                'godot_version': VERSION, 'godot_sha256': sha(godot),
                'godot_expected_sha256': engine_hash, 'godot_hash_source': engine_hash_source,
                'rapier_relative_path': runtime_path.as_posix(), 'rapier_sha256': sha(project_root / runtime_path),
                'extension_sha256': sha(project_root / 'godot/addons/godot-rapier2d/godot-rapier2d.gdextension'),
                'platform': platform.platform(), 'process_timeout_seconds': args.timeout,
                'owner_physical_acceptance': False, 'performance_qualification': False,
                'project_scope': 'minimal standalone project; same pinned Rapier bytes; no native cellular extension'}
    write_json(output / 'identity.json', identity)
    write_json(output / 'registration.json', ENVELOPES)
    plan = [dict(r, repetition=i) for i in range(args.repeat) for r in rows]
    write_json(output / 'plan.json', plan)
    shutil.copy2(__file__, output / 'machinery_diagnostics.py')
    shutil.copy2(SOURCE, output / 'machinery_diagnostics.gd')
    campaign = {'schema': 'cybersand.rapier-adversarial.machinery-diagnostics-campaign.v1',
                'identity_sha256': sha(output / 'identity.json'), 'registration_sha256': sha(output / 'registration.json'),
                'plan_sha256': sha(output / 'plan.json'), 'completed': False, 'results': []}
    write_json(output / 'campaign.json', campaign)
    for ordinal, request in enumerate(plan):
        case = output / f'{ordinal:03d}-{request["id"]}-r{request["repetition"]}'
        case.mkdir()
        write_json(case / 'request.json', request)
        with tempfile.TemporaryDirectory(prefix='probe-', dir=args.temporary_root) as temp:
            project = Path(temp) / 'project'
            project_text = stage(project, project_root, request, runtime_path, system)
            (case / 'project.godot').write_text(project_text)
            command = [str(godot), '--headless', '--path', str(project), '--script', 'res://machinery_diagnostics.gd']
            if request['cadence'] == 'automatic':
                command += ['--fixed-fps', '60']
            command += ['--', '--request=' + str(case / 'request.json'), '--receipt=' + str(case / 'receipt.json')]
            started = time.monotonic()
            timed_out = False
            with (case / 'process.log').open('w') as log:
                try:
                    result = subprocess.run(command, stdout=log, stderr=subprocess.STDOUT, timeout=args.timeout, check=False)
                    code = result.returncode
                except subprocess.TimeoutExpired:
                    timed_out, code = True, None
            log = (case / 'process.log').read_text(errors='replace')
            process = {'command': command, 'returncode': code, 'timed_out': timed_out,
                       'elapsed_seconds': time.monotonic() - started,
                       'runtime_errors': any(word in log for word in ('SCRIPT ERROR', 'ERROR:', 'ObjectDB instances leaked', 'RID allocations of type'))}
        try:
            receipt = json.loads((case / 'receipt.json').read_text())
        except (OSError, ValueError):
            receipt = None
        process['artifact_errors'] = validate_export_artifacts(receipt, request, case)
        write_json(case / 'process.json', process)
        evaluation = evaluate(receipt, request, process)
        evaluation['case'] = request['id']
        evaluation['label'] = case.name
        evaluation['artifact_hashes'] = {p.name: sha(p) for p in case.iterdir() if p.is_file()}
        write_json(case / 'evaluation.json', evaluation)
        campaign['results'].append(evaluation)
        write_json(output / 'campaign.json', campaign)
        print(request['id'], evaluation['disposition'], evaluation.get('failed_check_codes', []), evaluation['errors'], flush=True)
    campaign['source_unchanged'] = identity['runner_sha256'] == sha(__file__) and identity['probe_sha256'] == sha(SOURCE)
    campaign['completed'] = len(campaign['results']) == len(plan) and campaign['source_unchanged']
    campaign['all_expectations_met'] = campaign['completed'] and all(r['expectation_met'] for r in campaign['results'])
    write_json(output / 'campaign.json', campaign)
    return 0 if campaign['all_expectations_met'] else 1


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        print('MACHINERY DIAGNOSTICS APPARATUS ERROR:', exc, file=sys.stderr)
        raise SystemExit(2)
