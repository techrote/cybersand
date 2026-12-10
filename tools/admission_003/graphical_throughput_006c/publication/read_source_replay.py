#!/usr/bin/env python3
"""Verify the complete source-separated B/C/C/B Main replay and reduce its samples."""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
import math
from pathlib import Path
import statistics

ENGINE = '5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88'
NATIVE = '4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c'
INPUT = '5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c'
SOURCES = {
    'B': {'main.gd': 'dac4662748d63901a17630e69a2068789861598c8670af96e81f0d03dbcd98e0',
          'palette_material_domain_certificate.gd': 'c65afd6cdcf15072ea866bb8cbf0c07a364387fcce45fd9a401fb79416c67ace',
          'vapour_source_certificate.gd': 'd67e3ede4e8c27e831ef59c4347cefcb024037577ee45d2a3168d650d30c38a2',
          'exact_material_upload.gd': 'absent', 'emission_presentation_reuse.gd': 'absent'},
    'C': {'main.gd': '6b29725318f728fb3cba3967064deae71bc6c6b9cd87c7894ff1874da38b214d',
          'palette_material_domain_certificate.gd': '29feb0d05a230242d1f9cc95ffff1cfe652d6ed4dc9be620958802dfee30cf3b',
          'vapour_source_certificate.gd': 'e201d6d0615c7fd7281cf55f97d213af017d8c5139fbf1715e40b15b3f68dde0',
          'exact_material_upload.gd': '8ac0d79371b00aa64d0d41e80698c4845d6582e423d2dbc4e72cdfe6844a06aa',
          'emission_presentation_reuse.gd': 'bfdf3a02c144c9bc8c3f93b070aa84733068614fb15ded2203dd08cfa946cc20'}}
FLAGS = ['CYBERSAND_VAPOUR_NATIVE_SCAN', 'CYBERSAND_EXACT_MATERIAL_UPLOAD', 'CYBERSAND_EXPERIMENTAL_EMISSION_REUSE']
NATIVE_KEYS = ['tick', 'generation', 'revision', 'uploaded_serial', 'uploaded_generation', 'uploaded_revision']
VISUAL_KEYS = ['camera_origin', 'view_size', 'zoom', 'emission_extent', 'emission_shader_sha256', 'palette_shader_sha256', 'glow_enabled']


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest() if path.exists() else 'absent'


def dist(values):
    ordered = sorted(values)
    if not ordered or not all(math.isfinite(v) and v >= 0 for v in ordered):
        raise ValueError('finite nonnegative measured distribution required')
    return {'n': len(ordered), 'mean': statistics.mean(ordered), 'p50': statistics.median(ordered),
            'p95': ordered[math.ceil(.95 * len(ordered)) - 1], 'p99': ordered[math.ceil(.99 * len(ordered)) - 1],
            'worst': ordered[-1]}


def read(directory: Path, input_path: Path | None = None):
    errors = []

    def require(value, why):
        if not value:
            errors.append(why)

    observer_sha = sha(directory / 'observer-source.gd')
    require(observer_sha == '97310e04c95b91997c184533c2dac21d0b6f3d72b6f59f7c28cd9de079bf631d',
            'exact common executed observer')
    if input_path is not None:
        require(input_path.stat().st_size == 4194304 and sha(input_path) == INPUT, 'exact independent historical input')
    for mode, files in SOURCES.items():
        for name, expected in files.items():
            require(sha(directory / ('source-' + mode) / name) == expected, f'archived exact production {mode} {name}')
    all_rows = {'B': [], 'C': []}
    all_cpu = {'B': [], 'C': []}
    all_rss = {'B': [], 'C': []}
    runs = []
    emission_hashes = set()
    main_hashes = set()
    original_visual = original_census = original_native = None
    for index, mode in enumerate(['B', 'C', 'C', 'B']):
        path = directory / f'{index:02d}-{mode}'
        data = json.loads((path / 'main-source-replay.json').read_text())
        process = json.loads((path / 'process.json').read_text())
        launch = json.loads((path / 'launch.json').read_text())
        units = json.loads((path / 'process-units.json').read_text())
        require(data['schema'] == 'cybersand.006c.main-source-replay.v1' and data['source_mode'] == mode,
                f'exact source schema {index}')
        require(process['returncode'] == 0 and process['script_errors'] == 0 and process['engine_errors'] == 0
                and not data['failures'] and data['checks'] > 0, f'natural clean process and assertions {index}')
        require(process['log_sha256'] == sha(path / 'process.log'), f'complete process log {index}')
        require(data['source_identity']['observer_sha256'] == observer_sha and launch['observer_sha256'] == observer_sha,
                f'identical executed observer {index}')
        require(data['engine']['hash'] == ENGINE and data['source_identity']['native_sha256'] == NATIVE
                and launch['native_sha256'] == NATIVE, f'exact engine/native {index}')
        require(data['input_sha256'] == INPUT and data['native_ticks_in_replay'] == 0, f'exact work input {index}')
        require(all(data[key] is False for key in ['production_selectors_mutated', 'original_acceptance',
                'gpu_timing', 'physical_gpu', 'mature_native_reconstruction']), f'scope boundaries {index}')
        require(launch['environment']['CYBERSAND_PALETTE_MATERIAL_DOMAIN'] == '0', f'original literal shader domain {index}')
        for flag in FLAGS:
            require(launch['environment'].get(flag) == ('1' if mode == 'C' else None), f'launch-only source selector {index} {flag}')
        for name, expected in SOURCES[mode].items():
            require(data['source_identity']['res://scripts/' + name] == expected and launch['production'][name] == expected,
                    f'executed exact production {index} {name}')
        require(data['census_before'] == data['census_after'], f'conserved complete census {index}')
        if original_census is None:
            original_census = data['census_before']
            original_native = {key: data['native_before'][key] for key in NATIVE_KEYS}
            original_visual = {key: data['native_before'][key] for key in VISUAL_KEYS}
        require(data['census_before'] == original_census, f'same original seed census across sources {index}')
        require(len(data['rows']) == 192 and len(data['blocks']) == 3, f'complete fixed populations {index}')
        require([block['block'] for block in data['blocks']] == [0, 1, 2], f'ordered complete blocks {index}')
        require(len({(row['block'], row['index']) for row in data['rows']}) == 192, f'unique measured samples {index}')
        require(Counter(row['block'] for row in data['rows']) == {0: 64, 1: 64, 2: 64}, f'equal block population {index}')
        last_process = last_rendered = -1
        for row in data['rows']:
            require(row['process_frame'] > last_process and row['rendered_frame'] > last_rendered, f'actual frame progress {index}')
            last_process, last_rendered = row['process_frame'], row['rendered_frame']
            require((row['native_tick'], row['generation'], row['revision']) ==
                    (original_native['tick'], original_native['generation'], original_native['revision']), f'equal native work {index}')
            publication = row['publication']
            require(publication.get('exact_upload_reused', False) == (mode == 'C')
                    and publication['submitted_bytes'] == (0 if mode == 'C' else 4194304), f'actual full transfer path {index}')
            require(publication['palette_material_domain_policy'] == 'off'
                    and publication['palette_material_domain_requested'] is False, f'full literal palette path {index}')
        for boundary in [data['native_before'], data['native_after']] + [block[key] for block in data['blocks'] for key in ['before', 'measured_end']]:
            require(boundary['paused'], f'paused native owner {index}')
            require({key: boundary[key] for key in NATIVE_KEYS} == original_native, f'exact native/ACK boundaries {index}')
            require({key: boundary[key] for key in VISUAL_KEYS} == original_visual, f'exact camera/shader/effect boundaries {index}')
        cpu = []
        rss = []
        for block in data['blocks']:
            require(sorted(row['index'] for row in data['rows'] if row['block'] == block['block']) == list(range(64)),
                    f'complete ordered sample block {index} {block["block"]}')
            require(len(block['material_readbacks']) == 2 and all(item['sha256'] == INPUT and item['bytes'] == 4194304
                    and item['size'] == [2048, 1024] and item['format'] == 3 for item in block['material_readbacks']),
                    f'actual full current/previous material readbacks {index} {block["block"]}')
            before, after = block['before'], block['measured_end']
            if mode == 'C':
                require(after['vapour_scan']['native_requested'] and after['vapour_scan']['native_scans'] > before['vapour_scan']['native_scans'],
                        f'actual native source scan {index}')
                first = before['publication']['emission_reuse']
                last = after['publication']['emission_reuse']
                require(last['guarded_reuses'] > first['guarded_reuses'], f'actual emission reuse {index}')
            else:
                require(not before['vapour_scan'] and 'emission_reuse' not in before['publication'], f'original B lacks candidate helpers {index}')
            for kind in ['main', 'emission']:
                image = block[kind]
                relative = Path(image['file'])
                bounded = not relative.is_absolute() and '..' not in relative.parts and (path / relative).resolve().is_relative_to(path.resolve())
                require(bounded, f'bounded raw image {index}')
                if bounded:
                    raw = path / relative
                    require(raw.stat().st_size == image['bytes'] and sha(raw) == image['sha256'], f'actual raw image {index} {kind}')
                require(image['format'] == 11 and image['bytes'] == image['size'][0] * image['size'][1] * 16,
                        f'full RGBAF image precision {index}')
                require(image['size'] == ([1600, 900] if kind == 'main' else original_visual['emission_extent']), f'same image extent {index}')
                (emission_hashes if kind == 'emission' else main_hashes).add(image['sha256'])
            start, end = before['resources'], after['resources']
            require(start.get('source') == '/proc/self/stat' and end.get('source') == '/proc/self/stat', f'actual process accounting {index}')
            ticks = sum(end[key] - start[key] for key in ['user_cpu_ticks', 'system_cpu_ticks'])
            require(ticks >= 0 and units['clock_ticks_per_second'] > 0 and units['page_bytes'] > 0, f'monotone valid process accounting {index}')
            cpu.append(ticks / units['clock_ticks_per_second'])
            rss.extend(value['resident_pages'] * units['page_bytes'] for value in [start, end])
        all_rows[mode].extend(data['rows'])
        all_cpu[mode].extend(cpu)
        all_rss[mode].extend(rss)
        runs.append({'index': index, 'mode': mode, 'result_sha256': sha(path / 'main-source-replay.json'),
                     'checks': data['checks'], 'process_seconds': process['seconds'], 'phases': data['phases'],
                     'publication_usec': dist([row['publication_usec'] for row in data['rows']]),
                     'frame_interval_usec': dist([row['frame_interval_usec'] for row in data['rows']]),
                     'cpu_seconds_per_block': dist(cpu), 'resident_boundary_bytes': dist(rss)})
    require(len(emission_hashes) == 1, 'exact emitted HDR bytes across both sources and every captured block')
    report = {'schema': 'cybersand.006c.main-source-replay-reader.v1', 'passed': not errors, 'errors': errors,
              'order': ['B', 'C', 'C', 'B'], 'runs': runs, 'arms': {}, 'all_emission_raw_equal': len(emission_hashes) == 1,
              'all_final_main_raw_equal': len(main_hashes) == 1, 'gpu_timing': False, 'physical_gpu': False,
              'original_acceptance': False, 'native_ticks_in_replay': 0,
              'scope': 'source-separated real Main replay including all candidate proof overhead; paused original seed World, historical Mature projection only',
              'cpu_scope': 'all process threads; 8 warmup plus 64 measured publications per block; material/final image readbacks excluded',
              'percentiles': 'p50 median; p95/p99 nearest rank; two fresh processes per source, not an independent 384-host population'}
    for mode in ['B', 'C']:
        report['arms'][mode] = {key: dist([row[key] for row in all_rows[mode]])
                               for key in ['publication_usec', 'frame_interval_usec', 'memory_bytes']}
        report['arms'][mode]['cpu_seconds_per_block'] = dist(all_cpu[mode])
        report['arms'][mode]['resident_boundary_bytes'] = dist(all_rss[mode])
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--input', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    report = read(args.directory, args.input)
    text = json.dumps(report, indent=2) + '\n'
    if args.output:
        args.output.write_text(text)
    print(text)
    raise SystemExit(0 if report['passed'] else 1)
