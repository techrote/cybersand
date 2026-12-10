#!/usr/bin/env python3
"""Read exact-source live-body work without inventing a complete native-state hash."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
from read_source_replay import ENGINE, NATIVE, SOURCES, FLAGS, sha, dist

OBSERVER = '08ffdf0ad13614897042e89fa1c9315868aa108545ff402f13a0dacb3dabfd8f'
LITERAL_SHADER = '884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673'
CAMERA = ['camera_origin', 'view_size', 'zoom', 'glow_enabled', 'body_count']
WORK = ['native_tick', 'native_revision', 'session_tick', 'manual_steps', 'visited_cells',
        'scheduled_jobs', 'eligible_blocks', 'moves']


def semantic(value):
    """Resource IDs fence one process; their bytes and parameters compare processes."""
    if isinstance(value, dict):
        omit = {'instance', 'rid', 'path', 'file', 'material_instance', 'shader_instance'}
        return {key: semantic(item) for key, item in value.items() if key not in omit}
    if isinstance(value, list):
        return [semantic(item) for item in value]
    return value


def read(directory: Path):
    errors = []
    def require(value, reason):
        if not value:
            errors.append(reason)
    require(sha(directory / 'observer-source.gd') == OBSERVER, 'exact common executed observer')
    # This exact original shader has no CYBER_FULL_HISTORY_TRANSPORT definition.
    # Its only live palette_cache_texture reads are guarded by
    # `palette_cache_enabled && !palette_cache_write_enabled`.  Do not extend
    # this classification to another source variant or an enabled cache.
    require(sha(directory / 'shader-source.gdshader') == LITERAL_SHADER, 'exact literal cache-read source proof')
    original = None
    runs = []
    pooled = {key: {'step': [], 'frame': [], 'block': [], 'cpu': [], 'rss': []} for key in ['B', 'C']}
    emission = {'before': set(), 'after': set()}
    main = {'before': set(), 'after': set()}
    dormant_differences = []
    for index, mode in enumerate(['B', 'C', 'C', 'B']):
        path = directory / f'{index:02d}-{mode}'
        data = json.loads((path / 'live-body-fixed-steps.json').read_text())
        launch = json.loads((path / 'launch.json').read_text())
        process = json.loads((path / 'process.json').read_text())
        units = json.loads((path / 'process-units.json').read_text())
        require(data['schema'] == 'cybersand.006c.main-live-body-fixed-steps.v1' and data['source_arm'] == mode,
                f'recognized exact source population {index}')
        require(not data['failures'] and data['assertions'] == 256 and process['returncode'] == 0
                and process['script_errors'] == 0 and process['engine_errors'] == 0, f'complete natural assertions {index}')
        log = (path / 'process.log').read_text()
        require(sha(path / 'process.log') == process['log_sha256']
                and '"checks":256,"failures":[],"steps":32' in log, f'exact terminal/log custody {index}')
        require(data['engine']['hash'] == ENGINE and data['physics_ticks_per_second'] == 60, f'original engine/cadence {index}')
        require(data['source_hashes']['res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so'] == NATIVE
                and launch['native_sha256'] == NATIVE, f'genuine native runtime {index}')
        for name, expected in SOURCES[mode].items():
            require(data['source_hashes']['res://scripts/' + name] == expected
                    and launch['production'][name] == expected and sha(directory / ('source-' + mode) / name) == expected,
                    f'exact executed/archived production {index} {name}')
        require(data['source_hashes']['res://tests/probe_main_live_body_steps_006c.gd'] == OBSERVER
                and launch['observer_sha256'] == OBSERVER, f'common observer source {index}')
        require(launch['environment']['CYBERSAND_PALETTE_MATERIAL_DOMAIN'] == '0', f'literal full palette policy {index}')
        for flag in FLAGS:
            require(launch['environment'].get(flag) == ('1' if mode == 'C' else None), f'actual launch option {index} {flag}')
        require(all(data[key] is False for key in ['native_full_physical_hash_available', 'original_acceptance',
                'gpu_timing', 'physical_gpu']), f'honest narrower physical witness {index}')
        require([row['index'] for row in data['rows']] == list(range(32)), f'all32 ordered unique Steps {index}')
        if original is None:
            original = data
        for name, value in data['source_hashes'].items():
            if name not in ['res://scripts/' + item for item in SOURCES[mode]]:
                require(value == original['source_hashes'][name], f'unchanged original fixture/worker/runtime {index} {name}')
        for row, original_row in zip(data['rows'], original['rows']):
            first, last = row['before'], row['after']
            for counter in ['native_tick', 'session_tick', 'manual_steps']:
                require(last[counter] == first[counter] + 1, f'exact single physical/native Step {index} {row["index"]} {counter}')
            for key in ['generation', 'physical_epoch', 'session', 'body_count']:
                require(first[key] == last[key] == data['before']['boundary'][key], f'owner/roster fence {index} {key}')
            require(last['body_count'] == 2 and last['step_pending'] is False and last['host_paused'] is True,
                    f'actual retained two-body paused acknowledgement {index}')
            require(last['uploaded_revision'] == last['render_revision'] == last['simulation_revision']
                    and last['uploaded_generation'] == last['generation']
                    and last['uploaded_serial'] == last['render_serial'], f'complete image before acknowledgement {index}')
            require({key: first[key] for key in CAMERA} == {key: original_row['before'][key] for key in CAMERA}
                    and {key: last[key] for key in CAMERA} == {key: original_row['after'][key] for key in CAMERA},
                    f'matched actual camera/effects {index} {row["index"]}')
            require({key: last[key] for key in WORK} == {key: original_row['after'][key] for key in WORK},
                    f'matched actual native/physical work counters {index} {row["index"]}')
            require(row['elapsed_usec'] > 0 and row['frames'], f'actual process frames in each Step {index}')
        require(data['after']['boundary']['native_tick'] - data['before']['boundary']['native_tick'] == 32
                and data['after']['boundary']['manual_steps'] - data['before']['boundary']['manual_steps'] == 32,
                f'complete fixed physical/native block {index}')

        def verify_raw(value, label):
            if isinstance(value, dict):
                if {'file', 'bytes', 'sha256'} <= set(value):
                    relative = Path(value['file'])
                    bounded = not relative.is_absolute() and '..' not in relative.parts and (path / relative).resolve().is_relative_to(path.resolve())
                    require(bounded, f'bounded evidence path {index} {label}')
                    if bounded:
                        raw = path / relative
                        require(raw.is_file() and raw.stat().st_size == value['bytes'] and sha(raw) == value['sha256'],
                                f'actual complete raw bytes {index} {label}')
                for key, item in value.items():
                    verify_raw(item, label + '/' + key)
            elif isinstance(value, list):
                for number, item in enumerate(value):
                    verify_raw(item, label + '/' + str(number))

        for label in ['before', 'after']:
            endpoint, reference = data[label], original[label]
            verify_raw(endpoint, label)
            for key in ['geometry_sha256', 'geometry', 'physical_values', 'published_terrain',
                        'submitted_overlay_parts', 'submitted_overlay_mapping']:
                require(endpoint[key] == reference[key], f'exact body/terrain/overlay geometry and motion {index} {label} {key}')
            require(endpoint['physical_values_raw']['sha256'] == reference['physical_values_raw']['sha256'],
                    f'bit-exact body pose/velocity/mass values {index} {label}')
            require(endpoint['native_material']['sha256'] == reference['native_material']['sha256']
                    and endpoint['native_material']['bytes'] == 512 * 512 * 2, f'exact complete native RG8 {index} {label}')
            require(endpoint['native_full_physical_hash_available'] is False, f'no invented full native hash {index} {label}')
            for slot in ['current', 'previous']:
                history = endpoint['histories'][slot]
                require(history['cpu_sha256'] == history['image']['sha256'] == reference['histories'][slot]['cpu_sha256']
                        and history['image']['bytes'] == 512 * 512 * 2 and history['image']['format'] == 3,
                        f'exact original full material history {index} {label} {slot}')
                bound = endpoint['world_shader']['parameters'][slot + '_world_texture']
                require(bound['instance'] == history['source']['instance'] and bound['rid'] == history['source']['rid']
                        and bound['image']['sha256'] == history['cpu_sha256'], f'actual world sampler/history join {index} {label} {slot}')
            bound = endpoint['emission_shader']['parameters']['world_texture']
            require(bound['instance'] == endpoint['histories']['current']['source']['instance']
                    and bound['rid'] == endpoint['histories']['current']['source']['rid'], f'actual emission sampler join {index} {label}')
            for shader in ['world_shader', 'emission_shader']:
                actual, expected = semantic(endpoint[shader]), semantic(reference[shader])
                if shader == 'world_shader':
                    actual_parameters, expected_parameters = actual['parameters'], expected['parameters']
                    exact_disabled_source = all(value['shader_code_sha256'] == LITERAL_SHADER
                        and value['parameters']['palette_cache_enabled'] is False
                        and value['parameters']['palette_cache_write_enabled'] is False
                        for value in [actual, expected])
                    require(exact_disabled_source, f'original full shader with dormant cache {index} {label}')
                    dormant_actual = actual_parameters['palette_cache_texture']['image']
                    dormant_expected = expected_parameters['palette_cache_texture']['image']
                    if dormant_actual['sha256'] != dormant_expected['sha256']:
                        dormant_differences.append({'run': index, 'source': mode, 'endpoint': label,
                            'uniform': 'palette_cache_texture', 'sha256': dormant_actual['sha256'],
                            'reference_sha256': dormant_expected['sha256'], 'bytes': dormant_actual['bytes'],
                            'proof': 'exact original shader; no full-history define; palette_cache_enabled=false'})
                    if exact_disabled_source:
                        # Preserve the actual returned raw bytes in evidence and
                        # expose their inequality in the report. Only this proven
                        # unread digest is excluded from active-input equality.
                        dormant_actual['sha256'] = '<proven-unread>'
                        dormant_expected['sha256'] = '<proven-unread>'
                require(actual == expected, f'exact shader and every active uniform input {index} {label} {shader}')
            require(endpoint['world_shader']['parameters']['material_program_lut']['image']['sha256']
                    == endpoint['emission_shader']['parameters']['material_program_lut']['image']['sha256'],
                    f'same actual palette/emission program bytes {index} {label}')
            frame = endpoint['display_frame']
            require(frame['session'] == endpoint['boundary']['session'] and frame['epoch'] == endpoint['boundary']['physical_epoch']
                    and frame['world_generation'] == endpoint['boundary']['uploaded_generation']
                    and frame['revision'] == endpoint['boundary']['uploaded_revision']
                    and frame['tick'] == endpoint['boundary']['native_tick'], f'actual body/material/display owner join {index} {label}')
            require({key: value for key, value in frame.items() if key != 'native_completed_usec'}
                    == {key: value for key, value in reference['display_frame'].items() if key != 'native_completed_usec'},
                    f'exact display receipt values apart from wall timestamp {index} {label}')
            require(endpoint['native_response'] == reference['native_response'], f'exact native physical response {index} {label}')
            require({key: value for key, value in endpoint['rapier_response'].items() if key != 'snapshot'}
                    == {key: value for key, value in reference['rapier_response'].items() if key != 'snapshot'},
                    f'exact applied Rapier response apart from mailbox publication serial {index} {label}')
            emission[label].add(endpoint['emission_image']['sha256'])
            main[label].add(endpoint['main_image']['sha256'])
        first, last = data['rows'][0]['before']['cpu'], data['rows'][-1]['after']['cpu']
        ticks = sum(last[key] - first[key] for key in ['user_cpu_ticks', 'system_cpu_ticks'])
        require(ticks >= 0 and units['clock_ticks_per_second'] > 0 and units['page_bytes'] > 0, f'actual CPU/RSS units {index}')
        cpu = ticks / units['clock_ticks_per_second']
        rss = [row[side]['cpu']['resident_pages'] * units['page_bytes'] for row in data['rows'] for side in ['before', 'after']]
        step = [row['elapsed_usec'] for row in data['rows']]
        frames = [frame['interval_usec'] for row in data['rows'] for frame in row['frames']]
        runs.append({'index': index, 'source': mode, 'result_sha256': sha(path / 'live-body-fixed-steps.json'),
                     'assertions': data['assertions'], 'step_usec': dist(step), 'frame_interval_usec': dist(frames),
                     'block_elapsed_usec': data['block_elapsed_usec'], 'process_cpu_seconds': cpu,
                     'resident_bytes': dist(rss), 'emission_reuse': data['after']['boundary']['publication'].get('emission_reuse', {})})
        for key, value in [('step', step), ('frame', frames), ('rss', rss)]:
            pooled[mode][key].extend(value)
        pooled[mode]['block'].append(data['block_elapsed_usec'])
        pooled[mode]['cpu'].append(cpu)
    report = {'schema': 'cybersand.006c.live-body-reader.v1', 'passed': not errors, 'errors': errors,
              'order': ['B', 'C', 'C', 'B'], 'assertions': sum(run['assertions'] for run in runs), 'runs': runs,
              'arms': {mode: {key: dist(values) for key, values in pooled[mode].items()} for mode in ['B', 'C']},
              'emission_raw_equal_by_endpoint': {key: len(values) == 1 for key, values in emission.items()},
              'main_raw_equal_by_endpoint': {key: len(values) == 1 for key, values in main.items()},
              'all_bound_uniform_bytes_exact': not dormant_differences,
              'dormant_uniform_differences': dormant_differences,
              'native_full_physical_hash_available': False, 'original_acceptance': False, 'physical_gpu': False,
              'scope': '32 exact ordinary native and Rapier Steps per fresh process; observed active shader/material/body/geometry dependencies exact when passed; unread cache bytes separately retained; full native Cell hash remains unavailable',
              'cpu_scope': 'all process threads between first Step before-boundary and last Step after-boundary; endpoint captures excluded',
              'percentiles': 'nearest-rank p95/p99, median p50; two process observations per source'}
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    report = read(args.directory)
    text = json.dumps(report, indent=2) + '\n'
    if args.output:
        args.output.write_text(text)
    print(text)
    raise SystemExit(0 if report['passed'] else 1)
