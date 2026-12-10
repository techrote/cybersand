#!/usr/bin/env python3
"""Independently replay 006C raw frame custody and fixed presentation work.

No provider success or producer 'exact' boolean substitutes for frame bytes.
All original application, native GL atlas, backend and Step gates are separate.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import statistics
import struct

ENGINE = '5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88'
EMISSION = '35935a4e0d3793abc5e04bfa9b93eafb8f1e33a6ed55d178ee502ebf770fd62d'
NAMES = ['static_nonzero', 'identical_publication_swap', 'changed_publication',
         'zero_emission', 'changed_zero_emission', 'camera_changed',
         'world_generation_changed', 'restored_nonzero', 'foreign_texture_consumer',
         'foreign_consumer_retired', 'foreign_texture_callback', 'foreign_callback_retired',
         'foreign_frame_callback', 'foreign_frame_retired', 'animated_current',
         'animated_time_changed', 'animated_previous', 'both_histories_restored',
         'authored_parameters_changed', 'target_resized', 'program_in_place_edit',
         'owned_program_recreated', 'program_signals_blocked', 'program_signals_restored',
         'program_property_force_draw', 'property_program_recreated', 'signed_zero_endpoint', 'signed_zero_colour',
         'inactive_invalid_curve', 'valid_program_restored', 'current_signals_blocked',
         'current_signals_restored', 'previous_signals_blocked', 'previous_signals_restored',
         'current_property_force_draw', 'current_property_repaired',
         'previous_property_force_draw', 'previous_property_repaired', 'foreign_current_upload',
         'owned_current_repaired', 'disabled', 'reenabled', 'certificate_retired']
REFUSED = {'foreign_texture_consumer', 'foreign_texture_callback', 'foreign_frame_callback',
           'animated_current', 'animated_time_changed', 'animated_previous',
           'program_in_place_edit', 'program_signals_blocked', 'program_property_force_draw',
           'current_signals_blocked', 'previous_signals_blocked',
           'current_property_force_draw', 'previous_property_force_draw',
           'inactive_invalid_curve', 'foreign_current_upload',
           'disabled', 'certificate_retired'}
SCENARIOS = ['static_repeat', 'zero_changing', 'static_changing', 'animated_refusal']


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def strict_json(value):
    def unique(pairs):
        result = {}
        for key, item in pairs:
            require(key not in result, 'duplicate JSON key: ' + key)
            result[key] = item
        return result
    return json.loads(value, object_pairs_hook=unique,
                      parse_constant=lambda token: (_ for _ in ()).throw(ValueError(token)))


def read_log(path, prefix):
    raw = path.read_bytes()
    require(len(raw) < 16 * 1024 * 1024, 'bounded log')
    text = raw.decode('utf-8-sig')
    require('SCRIPT ERROR:' not in text and '\nERROR:' not in text, 'engine/script error retained')
    return [strict_json(line[len(prefix):]) for line in text.splitlines() if line.startswith(prefix)]


def singleton(path, prefix):
    rows = read_log(path, prefix)
    require(len(rows) == 1, 'unique footer/control: ' + prefix)
    return rows[0]


def replay_frame(root, entry, seen):
    require(isinstance(entry, dict), 'frame metadata missing')
    name = entry.get('file')
    require(isinstance(name, str) and Path(name).name == name and ':' not in name, 'unsafe frame path')
    require(name not in seen, 'duplicate frame identity')
    seen.add(name)
    path = root / name
    require(path.is_file() and not path.is_symlink(), 'missing real frame: ' + name)
    size = entry.get('size')
    require(isinstance(size, list) and len(size) == 2 and
            all(type(n) is int and 0 < n <= 1024 for n in size), 'frame extent')
    data = path.read_bytes()
    require(entry.get('format') == 11 and entry.get('bytes') == len(data) == size[0] * size[1] * 16,
            'raw float frame byte extent: ' + name)
    require(sha(data) == entry.get('sha256'), 'raw frame digest: ' + name)
    samples = [item[0] for item in struct.iter_unpack('<f', data)]
    require(all(math.isfinite(n) for n in samples), 'nonfinite raw sample: ' + name)
    require(entry.get('nonzero') is any(n != 0 for n in samples), 'nonzero witness: ' + name)
    require(entry.get('hdr') is any(n > 1 for n in samples), 'HDR witness: ' + name)
    return data


def source_footer(footer, source, fixture):
    require(footer.get('failures') == 0 and type(footer.get('checks')) is int and footer['checks'] > 0,
            'producer failed its checks')
    require(footer.get('engine', {}).get('hash') == ENGINE and footer.get('emission_sha256') == EMISSION,
            'original engine/emission identity')
    require(footer.get('natural_shutdown') is True and footer.get('driver') in ['opengl3', 'opengl3_angle']
            and isinstance(footer.get('renderer'), str) and bool(footer['renderer']), 'actual renderer/natural completion')
    if source:
        for key, relative in [
            ('helper_sha256', 'godot/scripts/emission_presentation_reuse.gd'),
            ('certificate_sha256', 'godot/scripts/palette_material_domain_certificate.gd'),
            ('fixture_sha256', fixture),
        ]:
            require(sha((source / relative).read_bytes()) == footer.get(key), 'source differs: ' + relative)
    return {key: footer[key] for key in ['helper_sha256', 'certificate_sha256', 'fixture_sha256',
                                      'emission_sha256', 'driver', 'renderer', 'engine']}


def controls(directory, source):
    log = directory / 'process.log'
    footer = singleton(log, 'GRAPHICAL_006C_EMISSION_RESULT ')
    identity = source_footer(footer, source, 'godot/tests/probe_graphical_006c_emission_reuse.gd')
    control = singleton(log, 'GRAPHICAL_006C_EMISSION_HDR_CONTROL ')
    require(control.get('ok') is True and control.get('format') == 11 and control.get('pixels') == 10
            and control.get('differences') == [], 'original lossless HDR transport')
    rows = read_log(log, 'GRAPHICAL_006C_EMISSION_ROW ')
    require([(r.get('image_format'), r.get('name')) for r in rows] ==
            [(fmt, name) for fmt in (2, 3) for name in NAMES], 'complete exact ordered control population')
    require(footer.get('rows') == len(rows) == 86, 'complete population/footer')
    seen = set()
    by_name = {}
    for row in rows:
        expected = row['name'] not in REFUSED
        require(row.get('expected_reuse') is expected and row['status'].get('active') is expected
                and row['status'].get('pending_draw') is False and row['status'].get('default_enabled') is False,
                'eligibility/default/returned mismatch: ' + row['name'])
        require(row.get('mode') == (0 if expected or row['name'] == 'disabled' else 4), 'literal fallback mode')
        require(row.get('current_rid') != row.get('previous_rid') and
                all(type(row.get(k)) is int and row[k] > 0 for k in ['current_rid', 'previous_rid', 'world_generation']),
                'resource/generation identity')
        frames = []
        for stage in ['first', 'steady']:
            a = replay_frame(directory / 'frames', row[stage]['reference'], seen)
            b = replay_frame(directory / 'frames', row[stage]['candidate'], seen)
            require(a == b and row[stage].get('exact') is True, 'literal raw HDR inequality: ' + row['name'])
            frames.append(a)
        require(frames[0] == frames[1], 'first/steady raw identity: ' + row['name'])
        if row['name'] == 'static_nonzero':
            require(row['first']['reference'].get('hdr') is True, 'unclamped HDR witness')
        if row['name'] in ['signed_zero_endpoint', 'signed_zero_colour']:
            require(row['status'].get('content_strategy') == 'exact_full_content', 'signed zero must not use zero proof')
        by_name[row['image_format'], row['name']] = row
    for fmt in [2, 3]:
        require(by_name[fmt, 'static_nonzero']['status']['fills'] ==
                by_name[fmt, 'identical_publication_swap']['status']['fills'], 'identical swap recomputed target')
        require(by_name[fmt, 'zero_emission']['status']['fills'] ==
                by_name[fmt, 'changed_zero_emission']['status']['fills'], 'changed zero domain recomputed target')
        require(by_name[fmt, 'changed_zero_emission']['status']['fills'] <
                by_name[fmt, 'camera_changed']['status']['fills'] <
                by_name[fmt, 'world_generation_changed']['status']['fills'], 'camera/generation invalidation missing')
    forced = footer.get('property_force_records', [])
    require([(item.get('image_format'), item.get('subject')) for item in forced] ==
            [(fmt, subject) for fmt in [2, 3] for subject in ['program', 'current', 'previous']],
            'all real program/current/previous property-list forced draws')
    for item in forced:
        require(item.get('mode') == 4 and item['status'].get('active') is False and
                item['status'].get('pending_draw') is False and item['status'].get('program_valid') is True
                and item.get('material_records_still_valid') is True,
                'property-list draw did not refuse before changed notification')
        frames = {}
        for arm in ['prior', 'literal', 'candidate']:
            entry = item[arm]
            name = entry.get('file')
            require(isinstance(name, str) and Path(name).name == name and ':' not in name and name not in seen,
                    'unsafe or duplicate property-list frame')
            path = directory / 'frames' / name
            require(path.is_file() and not path.is_symlink(), 'missing property-list frame')
            raw = path.read_bytes()
            require(entry.get('format') == 11 and entry.get('size') == [36, 18] and
                    len(raw) == entry.get('bytes') == 36 * 18 * 16 and sha(raw) == entry.get('sha256'),
                    'immediate property-list raw HDR frame custody')
            require(all(math.isfinite(value[0]) for value in struct.iter_unpack('<f', raw)),
                    'nonfinite immediate property-list frame')
            seen.add(name)
            frames[arm] = raw
        require(item.get('expected_change') is (item['subject'] != 'previous') and
                frames['literal'] == frames['candidate'] and
                (frames['literal'] != frames['prior']) is item['expected_change'],
                'nested property-list frame stale or unequal')
    return {'status': 'PASS', 'rows': len(rows), 'raw_frames_replayed': len(seen),
            'nested_property_list_draws': len(forced),
            'first_and_steady_raw_equality': True, 'identity': identity,
            'log_sha256': sha(log.read_bytes()), 'scope': 'additive render-resource correctness only'}


def distribution(values):
    ordered = sorted(values)
    return {'n': len(values), 'mean_ms': statistics.mean(values) / 1000,
            'p50_ms': statistics.median(values) / 1000,
            'p95_ms': ordered[math.ceil(len(values) * .95) - 1] / 1000,
            'p99_ms': ordered[math.ceil(len(values) * .99) - 1] / 1000,
            'worst_ms': max(values) / 1000}


def benchmark(directory, source):
    log = directory / 'process.log'
    footer = singleton(log, 'GRAPHICAL_006C_EMISSION_BENCH_RESULT ')
    identity = source_footer(footer, source, 'godot/tests/bench_graphical_006c_emission_reuse.gd')
    control = singleton(log, 'GRAPHICAL_006C_EMISSION_BENCH_HDR_CONTROL ')
    require(control.get('ok') is True and control.get('differences') == [], 'raw HDR transport')
    require(footer.get('source_size') == [1024, 576] and footer.get('target_size') == [512, 288], 'fixed extent')
    rows = read_log(log, 'GRAPHICAL_006C_EMISSION_BENCH_ROW ')
    require([(r.get('scenario'), r.get('block'), r.get('arm')) for r in rows] ==
            [(s, b, a) for s in SCENARIOS for b, a in enumerate(['literal', 'reuse', 'reuse', 'literal'])],
            'complete balanced ABBA population')
    require(len(rows) == footer.get('rows') == 16, 'benchmark population/footer')
    seen, inputs, frames, by_arm, memory = set(), {}, {}, {}, {}
    for row in rows:
        scenario, arm = row['scenario'], row['arm']
        require(row.get('updates') == row.get('publication_delta') == row.get('drawn_frame_delta') == 64,
                'unequal actual publication/frame work')
        times = row.get('frame_wall_usec')
        require(isinstance(times, list) and len(times) == 64 and
                all(type(t) is int and t > 0 for t in times), 'actual natural-frame intervals')
        tape = row.get('input_sha256')
        require(isinstance(tape, list) and len(tape) == 64 and all(isinstance(h, str) and len(h) == 64 for h in tape),
                'complete exact input tape')
        if scenario in inputs: require(tape == inputs[scenario], 'unmatched input tape')
        inputs[scenario] = tape
        a = replay_frame(directory / 'frames', row['raw_hdr']['reference'], seen)
        b = replay_frame(directory / 'frames', row['raw_hdr']['candidate'], seen)
        require(a == b and row['raw_hdr'].get('exact') is True, 'benchmark raw HDR inequality')
        if scenario in frames: require(a == frames[scenario], 'cross-arm output inequality')
        frames[scenario] = a
        status = row['status_at_end']
        if arm == 'reuse' and scenario in ['static_repeat', 'zero_changing']:
            require(row.get('guarded_reuse_delta', 0) >= 63 and status.get('active') is True, 'missing actual reuse hit')
        if arm == 'reuse' and scenario == 'static_changing':
            require(row.get('fill_delta', 0) >= 63, 'material-changing work was skipped')
        if scenario == 'animated_refusal': require(status.get('active') is False, 'animated source cached')
        by_arm.setdefault((scenario, arm), []).extend(times)
        memory.setdefault((scenario, arm), []).append(row['memory_after'] - row['memory_before'])
    results = {}
    for scenario in SCENARIOS:
        a, b = distribution(by_arm[scenario, 'literal']), distribution(by_arm[scenario, 'reuse'])
        results[scenario] = {'literal': a, 'reuse': b,
                             'mean_improvement_percent': 100 * (1 - b['mean_ms'] / a['mean_ms']),
                             'godot_tracked_static_memory_delta_bytes': {
                                 arm: memory[scenario, arm] for arm in ['literal', 'reuse']}}
    return {'status': 'PASS', 'rows': len(rows), 'actual_publications': 16 * 64, 'raw_frames_replayed': len(seen),
            'equal_input_tapes': True, 'same_process_abba': True, 'identity': identity,
            'log_sha256': sha(log.read_bytes()), 'results': results,
            'scope': 'presentation component; natural wall time includes all frame work/waits; no GPU timing or application acceptance'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--controls', type=Path)
    parser.add_argument('--benchmark', type=Path)
    parser.add_argument('--source-root', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    require(args.controls or args.benchmark, 'at least one original evidence directory')
    report = {'schema': 'cybersand.006c.emission-independent-replay.v1'}
    if args.controls: report['controls'] = controls(args.controls, args.source_root)
    if args.benchmark: report['benchmark'] = benchmark(args.benchmark, args.source_root)
    args.output.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')
    print(json.dumps(report, indent=2, allow_nan=False))

if __name__ == '__main__':
    main()
