#!/usr/bin/env python3
"""Replay exact real-Main emission custody and same-process presentation work.

Full root frames are retained and authenticated, not compared across time:
the original palette and other animated effects remain live. This reader does
not certify original Mature completion or claim GPU execution timing.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import struct

from read_emission_evidence import require, strict_json, sha, distribution, singleton

ENGINE = '5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88'
NATIVE = '4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c'
INPUT = '5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c'
PALETTE = '884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673'
FIXTURE = '329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40'
FIXTURE_DATA = '3547eabc6909ea466d3d1274fcf2746927525cab93d8ae8112443b6ec9867864'
PROBE_ADVERSE_REQUIRED = {
    'f560914f12228753c89c05ace79e4fd8d94106e97004894f937b7561eda00350': False,
    '96b8fd0b50e26db72ea55a30a0d6aed18a677c1dfb071ddadf32912d8d1e2649': True,
}
ORDER = [False, True, True, False, False, True, True, False]
NATIVE_KEYS = ['tick', 'snapshot_tick', 'generation', 'revision', 'native_ms', 'visited_cells',
               'scheduled_jobs', 'moves', 'render_serial', 'uploaded_serial',
               'uploaded_generation', 'uploaded_revision', 'paused']


def read(path):
    return strict_json(path.read_text())


def raw_frame(directory, entry, seen):
    name = entry.get('file')
    require(isinstance(name, str) and Path(name).name == name and ':' not in name and name not in seen,
            'safe unique raw frame')
    path = directory / name
    require(path.is_file() and not path.is_symlink(), 'actual raw frame')
    extent = entry.get('size')
    require(isinstance(extent, list) and len(extent) == 2 and
            all(type(x) is int and 0 < x <= 4096 for x in extent), 'bounded frame extent')
    data = path.read_bytes()
    require(entry.get('format') == 11 and len(data) == entry.get('bytes') == extent[0] * extent[1] * 16,
            'original HDR raw float frame')
    require(sha(data) == entry.get('sha256'), 'actual raw frame hash')
    require(all(math.isfinite(n[0]) for n in struct.iter_unpack('<f', data)), 'finite raw framebuffer')
    seen.add(name)
    return data


def adverse_controls(directory, identity):
    path = directory / 'main-emission-adverse.json'
    probe = identity.get('probe_sha256')
    require(probe in PROBE_ADVERSE_REQUIRED, 'unreviewed additive Main observer')
    if not path.exists():
        require(not PROBE_ADVERSE_REQUIRED[probe], 'final Main observer requires its complete adverse evidence')
        return {'status': 'not executed in this historical observation'}
    result = read(path)
    require(result.get('failures') == [] and result.get('source_identity') == identity,
            'actual Main adverse source and assertions')
    rows = result['observations']
    names = ['static_restored', 'animated_first', 'animated_later', 'previous_animated', 'both_histories_static']
    require([row.get('name') for row in rows] == names, 'complete actual Main adverse population')
    require(result['census_before'] == result['census_after'] and
            [result['native_before'][k] for k in NATIVE_KEYS] == [result['native_after'][k] for k in NATIVE_KEYS],
            'actual Main adverse native and ACK custody')
    seen, materials, emissions = set(), [], []
    for index, row in enumerate(rows):
        expected_reuse = index in [0, 4]
        require(row.get('reused') is expected_reuse and row['status'].get('active') is expected_reuse and
                row['status'].get('pending_draw') is False, 'actual Main adverse target eligibility')
        if not expected_reuse:
            require(row['status'].get('reason') == 'time_dependent_domain', 'animated history must select literal fallback')
        require(row.get('presentation_time_override') is None or row['presentation_time_override'] < 0,
                'engine TIME not overridden')
        pair = []
        for history in ['current', 'previous']:
            entry = row[history]
            name = entry.get('file')
            require(isinstance(name, str) and Path(name).name == name and ':' not in name and name not in seen,
                    'safe unique actual material frame')
            material_path = directory / name
            require(material_path.is_file() and not material_path.is_symlink(), 'actual material readback')
            data = material_path.read_bytes()
            require(entry.get('format') == 3 and entry.get('size') == [2048, 1024] and
                    len(data) == entry.get('bytes') == 4194304 and sha(data) == entry.get('sha256'),
                    'complete actual RG8 material frame')
            seen.add(name)
            pair.append(data)
        materials.append(pair)
        emissions.append(raw_frame(directory, row['emission'], seen))
    original = materials[0][0]
    require(sha(original) == INPUT, 'actual static readback is authentic complete original Mature input')
    animated = bytearray(original)
    for y in range(256, 288):
        for x in range(512, 560):
            animated[(y * 2048 + x) * 2:(y * 2048 + x) * 2 + 2] = bytes([77, 255])
    expected = [[original, original], [animated, animated], [animated, animated],
                [original, animated], [original, original]]
    require(materials == expected, 'same exact animated input and independent previous-history divergence')
    require(emissions[1] != emissions[2] and emissions[0] == emissions[4],
            'unchanged animated material advances with TIME; static emission recovers exactly')
    return {'status': 'PASS', 'rows': 5, 'raw_frames_authenticated': len(seen),
            'original_time_effect_witness': True, 'both_history_literal_fallback': True,
            'result_sha256': sha(path.read_bytes()), 'scope': 'actual Main adverse correctness; no performance claim'}


def verify(directory, source):
    result = read(directory / 'main-publication-replay.json')
    log = directory / 'process.log'
    process = read(directory / 'process.json')
    require(process.get('returncode') == 0 and process.get('script_errors') == 0 and
            process.get('engine_errors') == 0 and process.get('physical_gpu') is False and
            process.get('log_sha256') == sha(log.read_bytes()), 'natural local process receipt')
    footer = singleton(log, 'MAIN_PUBLICATION_REPLAY_006C_RESULT ')
    require(result.get('failures') == footer.get('failures') == [] and
            result.get('checks') == footer.get('checks') and result['checks'] > 0, 'producer checks')
    require(result.get('engine', {}).get('hash') == ENGINE and result.get('backend') == 'opengl3'
            and result.get('native_ticks_in_replay') == 0 and result.get('original_acceptance') is False
            and result.get('mature_native_reconstruction') is False and result.get('gpu_timing') is False
            and result.get('physical_acceptance') is False, 'runtime and limited claim scope')
    identity = result['source_identity']
    require(identity.get('native_sha256') == identity.get('expected_native_sha256') == NATIVE and
            identity.get('performance_app_sha256') == FIXTURE and
            identity.get('performance_fixture_sha256') == FIXTURE_DATA and result.get('input_sha256') == INPUT,
            'frozen original native, fixture and authentic presentation input')
    for path, digest in identity.items():
        if path.startswith('res://'):
            require(sha((source / 'godot' / path[6:]).read_bytes()) == digest, 'source differs: ' + path)
    require(sha((source / 'godot/tests/probe_main_emission_replay_006c.gd').read_bytes()) == identity.get('probe_sha256'),
            'actual additive observer source')
    require(result.get('selectors_changed') == ['Main._emission_presentation_reuse_requested'] and
            result.get('arm_design') == 'two repeated ABBA sequences', 'only emission varies across balanced arms')
    rows, blocks = result['rows'], result['blocks']
    require(len(rows) == footer['rows'] == 256 and len(blocks) == footer['blocks'] == 8,
            'all registered Main publications and blocks ran')
    require([(r.get('block'), r.get('index'), r.get('candidate')) for r in rows] ==
            [(b, i, candidate) for b, candidate in enumerate(ORDER) for i in range(32)], 'ordered balanced sample population')
    require([(b.get('block'), b.get('candidate')) for b in blocks] == list(enumerate(ORDER)), 'ordered block population')
    before, after = result['native_before'], result['native_after']
    require(before.get('paused') is True and [before[k] for k in NATIVE_KEYS] == [after[k] for k in NATIVE_KEYS],
            'native physical work, generation, render and ACK identities unchanged')
    require(all(before[k] == 0 for k in ['tick', 'snapshot_tick', 'native_ms', 'visited_cells', 'scheduled_jobs', 'moves']),
            'zero native simulation work, not a reconstructed mature World')
    require(result['census_before'] == result['census_after'] and
            result['census_before'].get('extent') == [2048, 1024] and
            sum(result['census_before'].get('counts', [])) == 2048 * 1024, 'independent complete native census unchanged')
    expected_proof = before['proof_instance']
    expected_program = before['material_program_rid']
    by_arm = {False: [], True: []}
    for row in rows:
        require(row['native_tick'] == before['tick'] and row['world_generation'] == before['generation'] and
                row['native_revision'] == before['revision'], 'all measured samples preserve native identity')
        publication = row['publication']
        require(publication.get('backend') == 'full' and publication.get('full_image_slots') == 2 and
                publication.get('exact_upload_reused') is True and publication.get('submitted_bytes') == 0 and
                publication.get('authoritative_bytes') == 4194304 and publication.get('logical_source_format') == 'RG8',
                'identical complete-image publisher retained in both arms')
        require(publication.get('palette_material_domain_policy') == 'off' and
                publication.get('palette_material_domain_requested') is False and
                publication.get('palette_static_region_requested') is False and
                publication.get('emission_proof_requested') is True and publication.get('emission_proof_supported') is True,
                'full original shader and exact source proof held constant')
        require(publication['emission_reuse'].get('active') is row['candidate'] and
                publication['emission_reuse'].get('pending_draw') is False and row['native_scan'].get('native_requested') is True,
                'actual returned reuse/literal target and fixed native scan')
        require(all(type(row[key]) is int and row[key] > 0 for key in ['publication_usec', 'frame_interval_usec']),
                'positive actual frame and publication intervals')
        by_arm[row['candidate']].append(row)
    seen, emission, render_stats, cpu = set(), None, [], []
    for block in blocks:
        a, b, candidate = block['before'], block['after'], block['candidate']
        for boundary in [a, b]:
            require([boundary[k] for k in NATIVE_KEYS] == [before[k] for k in NATIVE_KEYS], 'unchanged native boundary')
            require(boundary.get('proof_instance') == expected_proof and boundary.get('material_program_rid') == expected_program
                    and boundary.get('palette_shader_sha256') == PALETTE and boundary.get('domain_policy') == 'off'
                    and boundary.get('emission_proof_requested') is True, 'fixed proof/program/shader owner across blocks')
        require(b['publication']['palette_material_domain']['publication_count'] -
                a['publication']['palette_material_domain']['publication_count'] == 36 and
                b['rendered_frame'] - a['rendered_frame'] == 36, 'equal actual publications and natural returned frames')
        reuse_delta = b['emission']['guarded_reuses'] - a['emission']['guarded_reuses']
        require(reuse_delta >= 32 if candidate else reuse_delta == 0, 'actual returned product reuse count')
        require(b['emission_target_mode'] == (0 if candidate else 4), 'exact target update mode')
        actual = raw_frame(directory, block['emission'], seen)
        raw_frame(directory, block['frame'], seen)
        if emission is not None: require(actual == emission, 'actual emission frames differ across arms')
        emission = actual
        measured = by_arm[candidate]
        samples = [r for r in measured if r['block'] == block['block']]
        require(all(samples[i + 1]['process_frame'] - samples[i]['process_frame'] == 1 and
                    samples[i + 1]['rendered_frame'] - samples[i]['rendered_frame'] == 1 for i in range(31)),
                'no skipped measured process/render frames')
        render_stats.append({'block': block['block'], 'candidate': candidate,
                             'reuse_delta': reuse_delta, **b['renderer_counters']})
        if a.get('process_resources') and b.get('process_resources'):
            units = read(directory / 'process-units.json')
            elapsed_ticks = sum(b['process_resources'][key] - a['process_resources'][key]
                                for key in ['user_cpu_ticks', 'system_cpu_ticks'])
            require(elapsed_ticks >= 0 and units['clock_ticks_per_second'] > 0 and units['page_size_bytes'] > 0,
                    'actual process CPU and memory units')
            cpu.append({'block': block['block'], 'candidate': candidate,
                        'process_cpu_seconds': elapsed_ticks / units['clock_ticks_per_second'],
                        'resident_bytes_before': a['process_resources']['resident_pages'] * units['page_size_bytes'],
                        'resident_bytes_after': b['process_resources']['resident_pages'] * units['page_size_bytes']})
    distributions = {}
    for candidate, label in [(False, 'literal'), (True, 'reuse')]:
        distributions[label] = {key: distribution([r[key] for r in by_arm[candidate]])
                                for key in ['publication_usec', 'frame_interval_usec']}
    adverse = adverse_controls(directory, identity)
    return {'schema': 'cybersand.006c.main-emission-independent-replay.v1', 'status': 'PASS',
            'source_identity': identity, 'process_log_sha256': sha(log.read_bytes()),
            'result_sha256': sha((directory / 'main-publication-replay.json').read_bytes()),
            'process_seconds': process['seconds'], 'measured_publications': 256, 'all_publications_in_blocks': 288,
            'raw_frames_authenticated': len(seen), 'emission_raw_cross_arm_equality': True,
            'emission_raw_sha256': sha(emission), 'native_work_and_ack_unchanged': True,
            'native_snapshot_serials_observed': [before['snapshot_serial'], after['snapshot_serial']],
            'native_snapshot_note': 'paused publication metadata serials may advance; tick, physical revision, generation and render ACK stay unchanged',
            'distributions': distributions, 'renderer_counters': render_stats, 'process_resources': cpu,
            'cpu_scope': 'whole 36-frame block including warmup and material readback, not per-frame own CPU' if cpu else 'unmeasured; procfs observer returned no data',
            'whole_main_raw_cross_arm_equality_claimed': False,
            'actual_main_adverse_controls': adverse,
            'scope': 'real Main isolated emission correction, fixed proof/upload/scan path; natural frame wall time, no GPU timing or original Mature completion'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, required=True)
    parser.add_argument('--source-root', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = verify(args.directory, args.source_root)
    args.output.write_text(json.dumps(result, indent=2, allow_nan=False) + '\n')
    print(json.dumps({key: result[key] for key in ['status', 'measured_publications',
                     'raw_frames_authenticated', 'distributions', 'cpu_scope']}, indent=2))


if __name__ == '__main__':
    main()
