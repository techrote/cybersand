#!/usr/bin/env python3
"""Independently reread strict presentation proof; never rerun or edit product code.

Pixel equivalence and a focused Valley ABBA do not replace the separately
required complete portable consumer. All original deadline outcomes survive.
"""
from __future__ import annotations
import argparse
import ast
import hashlib
import json
import math
from pathlib import Path
import statistics
import struct
import subprocess
import zipfile

SOURCE = '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
NATIVE = 'f9e8bb36ef31be87a480fac106c476750591cda94fffa3ed91578c7ecf42032d'
ENGINE = 'd8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c'
ENGINE_EXECUTED = 'b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8'
ORDER = ['control', 'candidate', 'candidate', 'control']
SCENE = 'megaflora006-redwood-valley'
ROOT = Path(__file__).resolve().parents[2]
REQUEST = '.github/megaflora-008-presentation.json'
CONTROLLER = '.github/qualification/megaflora_presentation_008_compare.py'


def need(value, message):
    if not value:
        raise ValueError('Megaflora 008 presentation review: ' + message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def git(source, path):
    return subprocess.check_output(['git', 'show', source + ':' + path], cwd=ROOT)


def read_json(zipped, name):
    return json.loads(zipped.read(name).decode('utf-8-sig'))


def checked_archive(path, expected):
    with Path(path).open('rb') as handle:
        actual = hashlib.file_digest(handle, 'sha256').hexdigest()
    need(actual == expected, 'actual outer archive digest differs')
    return zipfile.ZipFile(path)


def exact_pair(zipped, first, second, expected=None, size=None):
    left, right = zipped.getinfo(first), zipped.getinfo(second)
    need(left.file_size == right.file_size > 0, 'raw byte population differs')
    if size is not None:
        need(left.file_size == size, 'raw image extent/format differs')
    digest = hashlib.sha256()
    with zipped.open(first) as a, zipped.open(second) as b:
        while True:
            chunk, other = a.read(1024 * 1024), b.read(1024 * 1024)
            need(chunk == other, 'actual raw pixel bytes differ: ' + first)
            if not chunk:
                break
            digest.update(chunk)
    if expected is not None:
        need(digest.hexdigest() == expected, 'reported pixel identity differs')
    return {'first': first, 'second': second, 'bytes': left.file_size,
            'sha256': digest.hexdigest()}


def common(zipped, apparatus, mode):
    reports = [name for name in zipped.namelist() if name.endswith('/review.json') or name == 'review.json']
    reports = [name for name in reports if read_json(zipped, name).get('schema') ==
               'cybersand.megaflora008.presentation-abba.v1']
    need(len(reports) == 1, 'one original controller receipt required')
    name = reports[0]
    report = read_json(zipped, name)
    prefix = name[:-len('review.json')]
    request = git(apparatus, REQUEST)
    need(report['request_sha256'] == sha(request) and report['request'] == json.loads(request),
         'preregistered immutable input differs')
    need(report['source_commit'] == SOURCE and report['native_sha256'] == NATIVE
         and report['engine_sha256'] == ENGINE and report['apparatus_commit'] == apparatus,
         'actual source, runtime, engine or apparatus differs')
    need(report['mode'] == mode and report['status'] == 'passed', 'controller did not pass this actual mode')
    need(report['request']['order'] == ORDER and report['request']['semantic_ticks'] == 4096
         and report['request']['original_deadline_seconds'] == 1200,
         'registered original population/deadline differs')
    for path, expected in report['request']['frozen_inputs_lf_sha256'].items():
        need(sha(git(SOURCE, path).replace(b'\r\n', b'\n')) == expected, 'frozen actual Git input differs: ' + path)
    observer = report['request']['lossless_observer']
    need(sha(git(apparatus, observer['apparatus_path'])) == observer['sha256'] ==
         sha(git(observer['source_commit'], observer['source_path'])), 'test-only observer donor differs')
    host_members = [path for path in zipped.namelist() if path.endswith('host/cpu.json')]
    need(len(host_members) == 1, 'actual job CPU receipt missing')
    return report, prefix, {'cpu': read_json(zipped, host_members[0]),
        'cpu_receipt_sha256': sha(zipped.read(host_members[0])), 'report_sha256': sha(zipped.read(name))}


def review_pixels(zipped, apparatus):
    report, prefix, host = common(zipped, apparatus, 'pixels')
    root = prefix + '00-pixels/'
    log = zipped.read(root + 'pixels.log').decode('utf-8', errors='replace')
    for execution, member in ((report['pixels']['execution'], root + 'pixels.log'),
                              (report['glow']['execution'], root + 'glow/execution.log')):
        need(execution['returncode'] == 0 and execution['log_sha256'] == sha(zipped.read(member))
             and '--headless' not in execution['command'], 'actual displayed pixel/HDR process or log differs')
    need('MATERIAL_PRESENTATION_RENDER: actual pixels passed' in log
         and 'skipped (headless' not in log and 'SCRIPT ERROR:' not in log,
         'original graphical pixel population did not execute')
    contexts = [json.loads(line.split('PALETTE_QUALIFICATION_CONTEXT ', 1)[1])
                for line in log.splitlines() if 'PALETTE_QUALIFICATION_CONTEXT ' in line]
    need(len(contexts) == 1 and contexts[0] == report['pixels']['context'], 'actual renderer context differs')
    context = contexts[0]
    need(context['display_server'] == context['platform'] == 'Windows'
         and context['source_revision'] == SOURCE and context['engine_sha256'] == ENGINE_EXECUTED
         == report['executed_engine_sha256'] == report['request']['executed_engine_sha256'],
         'actual Windows source/engine pixels required')
    need(context['fixture_sha256'] == sha(git(SOURCE, 'godot/tests/test_material_presentation_render.gd')),
         'original pixel predicates changed')
    pairs = report['pixels']['exact_raw_pairs']
    need(len(pairs) == 19 and len({p['reference'] for p in pairs}) == 19, 'nineteen distinct original pairs required')
    raw_pairs = [exact_pair(zipped, root + 'pixels/' + p['reference'],
        root + 'pixels/' + p['bounded'], p['sha256'], p['bytes']) for p in pairs]
    observed_raw = {n for n in zipped.namelist() if n.startswith(root + 'pixels/') and n.endswith('.raw')}
    need(observed_raw == {p[k] for p in raw_pairs for k in ('first', 'second')}, 'unreviewed original pixel population')
    glow = read_json(zipped, root + 'glow/readback.json')
    need(glow == report['glow']['readback'] and glow['errors'] == [], 'original composite predicates failed')
    check = glow['readback_self_test']
    need(check['ok'] is True and check['pixels'] == 10 and check['differences'] == [] and check['error'] == '',
         'actual lossless signed/subnormal/HDR observer did not pass')
    need(glow['output'] == [1280, 720] and glow['source'] == [240, 135], 'original composite population shrank')
    rows = glow['rows']
    need([(r['variation'], r['policy']) for r in rows] == [(v, p) for v in range(7) for p in (0, 1)],
         'all fourteen ordered original composite observations required')
    controller = ast.parse(git(apparatus, CONTROLLER).decode())
    function = next(node for node in controller.body if isinstance(node, ast.FunctionDef) and node.name == 'glow_proof')
    assignment = next(node for node in function.body if isinstance(node, ast.Assign)
                      and any(isinstance(target, ast.Name) and target.id == 'replacements' for target in node.targets))
    fixture = git(SOURCE, 'godot/tests/verify_workbench_glow_composite.gd').decode()
    for before, after in ast.literal_eval(assignment.value).items():
        need(fixture.count(before) == 1, 'retained composite predicate boundary differs')
        fixture = fixture.replace(before, after)
    # The registered Windows Path.write_text call uses native CRLF. Compare its
    # actual raw bytes; do not normalize an unexplained observation difference.
    fixture_raw = fixture.replace('\n', '\r\n').encode()
    need(sha(fixture_raw) == report['glow']['fixture_sha256'], 'executed observation overlay differs')
    control = report['request']['old_full_composite']
    need(sha(git(control['source_commit'], control['path'])) == control['sha256'] ==
         report['glow']['control_sha256'], 'original full thirteen-sample control differs')
    hdr_pairs = []
    for variation in range(7):
        a, b = rows[2 * variation:2 * variation + 2]
        need(a['sha256'] == b['sha256'] and a['format'] == b['format'] == check['format'],
             'observed raw HDR pair differs')
        hdr_pairs.append(exact_pair(zipped, root + f'glow/v{variation}-p0.raw',
            root + f'glow/v{variation}-p1.raw', a['sha256'], 1280 * 720 * 16))
    return {'status': 'passed', 'host': host, 'actual_renderer': context,
            'original_exact_raw_pairs': raw_pairs, 'lossless_observer_self_test': check,
            'original_exact_hdr_pairs': hdr_pairs, 'original_full_composite': control,
            'scope': 'Nineteen original-format pairs and seven separate lossless HDR pairs; original-format images are not relabelled HDR.'}


def displayed_window(zipped, root, apparatus):
    value = read_json(zipped, root + 'megaflora-app-readback.json')
    need(value['ok'] is True and value['native_backend'] is True
         and value['display'] == 'Windows' and value['failures'] == [], 'real displayed native process failed')
    identity = value['source_identity']
    need(identity['source_sha'] == SOURCE and identity['native_sha256'] ==
         identity['expected_native_sha256'] == NATIVE, 'observed native source/runtime differs')
    for field, path in (
        ('living_landscapes_008_app_sha256', '.github/qualification/megaflora_008_app.gd'),
        ('living_landscapes_008_witnesses_sha256', '.github/qualification/megaflora_008_witnesses.gd')):
        need(identity[field] == sha(git(apparatus, path)), 'actual graphical observation apparatus differs')
    for field, path in (
        ('living_landscapes_006_app_sha256', 'godot/tests/test_living_landscapes_006_app.gd'),
        ('living_landscapes_007_app_sha256', 'godot/tests/test_living_landscapes_007_app.gd')):
        need(identity[field] == sha(git(SOURCE, path)), 'retained actual graphical predicates changed')
    need(all(len(value[key]) == 1 for key in ('landscapes', 'frames', 'comparison_frames',
                                            'workbench_frame_observations')), 'full single-Valley population differs')
    scene, row = value['landscapes'][0], value['workbench_frame_observations'][0]
    need(scene['scene'] == row['scene'] == SCENE and scene['ordinary_workbench'] is True
         and scene['native_backend'] == 'CyberNativeCellWorld', 'wrong actual Workbench population')
    need(scene['extent'] == [8192, 1024] and scene['last_tick'] - scene['first_tick'] >= 4096,
         'original world extent or actual native tick window changed')
    need(row['completed_window'] is True and row['target_semantic_ticks'] == 4096
         and row['semantic_ticks'] >= 4096 and row['historical_deadline_seconds'] == 1200,
         'original growth population/deadline changed')
    elapsed = row['elapsed_seconds']
    need(type(elapsed) in (float, int) and math.isfinite(elapsed) and elapsed > 0
         and row['historical_deadline_passed'] == (elapsed <= 1200), 'actual original deadline verdict differs')
    need(scene['counts_after']['megaflora_cells'] > scene['counts_before']['megaflora_cells'] > 0,
         'no actual growth beyond seeds')
    cut = scene['ordinary_eraser_cut']
    need(scene['authored_save_reopen'] is True and scene['exact_live_state_continuation_claimed'] is False
         and cut['after_material'] == 0 and cut['undo_restored_material'] is True
         and 167 <= cut['before_material'] <= 197, 'meaningful botanical cut/Undo/authored reopening missing')
    transitions = [r for r in value['authored_transitions'] if r['scene'] == SCENE + '-authored-reopen']
    need(len(transitions) == 1, 'one actual authored reopen transition required')
    transition, evolution = transitions[0], scene['post_reopen_evolution']
    need(transition['request_applied'] is True and transition['request_serial'] ==
         transition['applied_request_serial'] > 0 and transition['world_generation'] > scene['world_generation']
         and transition['native_tick'] == 0, 'actual fresh authored generation differs')
    need(evolution['native_backend'] == 'CyberNativeCellWorld' and evolution['world_generation'] ==
         transition['world_generation'] and evolution['requested_ticks'] == 128
         and evolution['last_tick'] - evolution['first_tick'] >= 128 and evolution['watchdog_seconds'] == 120
         and 0 < evolution['elapsed_seconds'] <= 120, 'post-reopen biological interval incomplete')
    censuses = [evolution['counts_before'], evolution['counts_after']]
    for census in censuses:
        need(len(census['counts']) == 198 and sum(census['counts']) == scene['extent'][0] * scene['extent'][1]
             and sum(census['counts'][167:198]) == census['megaflora_cells'], 'complete biological census differs')
    need(any(censuses[0]['counts'][i] != censuses[1]['counts'][i] for i in range(167, 198))
         and evolution['biological_population_changed'] is True
         and 0 < censuses[0]['megaflora_cells'] <= scene['seed_edits'], 'actual post-reopen biology did not change')
    frames = []
    for frame in value['frames'] + value['comparison_frames']:
        raw = zipped.read(root + frame['file'])
        need(raw[:8] == b'\x89PNG\r\n\x1a\n' and sha(raw) == frame['sha256'], 'actual displayed PNG differs')
        need(list(struct.unpack('>II', raw[16:24])) == [frame['width'], frame['height']], 'capture extent differs')
        witness = frame['publication_witness']
        need(witness['native_revision'] == witness['uploaded_revision'] and witness['world_generation'] ==
             witness['uploaded_world_generation'], 'actual publication does not match displayed capture')
        frames.append({'file': frame['file'], 'sha256': sha(raw), 'publication_witness': witness})
    log = zipped.read(root + 'application.log').decode('utf-8', errors='replace')
    assertions = [line for line in log.splitlines() if line.startswith('ART_UNDO_CHECK ')]
    need(len(assertions) == value['checks'] > 0 and all(line.endswith(' true') for line in assertions),
         'actual source assertion stream differs')
    need(not any(marker in log for marker in ('SCRIPT ERROR:', 'Parse Error:', 'Failed to load script')),
         'actual graphical process contains errors')
    return row, {'source_identity': identity, 'true_assertions': len(assertions),
        'frames': frames, 'cut': cut, 'authored_reopen': transition,
        'post_reopen_evolution': evolution, 'readback_sha256': sha(zipped.read(root + 'megaflora-app-readback.json'))}


def review_abba(zipped, apparatus):
    report, prefix, host = common(zipped, apparatus, 'abba')
    runs = report['runs']
    need([r['role'] for r in runs] == ORDER and [r['order'] for r in runs] == list(range(4)),
         'complete preregistered alternating order differs')
    observed, profiles = [], []
    for index, run in enumerate(runs):
        root = prefix + f'{index:02d}-{run["role"]}/'
        row, details = displayed_window(zipped, root, apparatus)
        need(row == run['window'] and details['readback_sha256'] == run['readback_sha256'],
             'original application receipt differs from controller reduction')
        candidate = run['role'] == 'candidate'
        need(run['certificate_enabled'] is candidate and run['environment']['CYBERSAND_WORKBENCH_EMPTY_EFFECTS'] ==
             ('1' if candidate else '0'), 'actual requested presentation policy differs')
        need(run['environment']['APPDATA'] == run['environment']['LOCALAPPDATA'], 'isolated profile differs')
        profiles.append(run['environment']['APPDATA'])
        execution = run['execution']
        need(execution['returncode'] == 0 and execution['process_elapsed_seconds'] >= row['elapsed_seconds']
             and execution['log_sha256'] == sha(zipped.read(root + 'application.log')), 'actual natural process result differs')
        command = execution['command']
        need('--headless' not in command and 'opengl3_angle' in command
             and 'gl_compatibility' in command and 'res://tests/test_living_landscapes_008_app.gd' in command,
             'displayed retained fixture command changed')
        need(command.count('--max-fps') == 1 and command[command.index('--max-fps') + 1] == '30',
             'registered display frame cap changed')
        observed.append({'role': run['role'], 'order': index, 'window': row, 'details': details,
                         'original_deadline_passed': row['historical_deadline_passed']})
    need(len(set(profiles)) == 4, 'four independent fresh profiles required')
    controls = [x['window']['elapsed_seconds'] for x in observed if x['role'] == 'control']
    candidates = [x['window']['elapsed_seconds'] for x in observed if x['role'] == 'candidate']
    ratio = statistics.median(candidates) / statistics.median(controls)
    need(all(x <= 1200 for x in candidates) and ratio < 1, 'candidate missed original deadline or did not improve')
    need(math.isclose(ratio, report['candidate_over_control_elapsed'], rel_tol=1e-12)
         and report['candidate_original_deadlines_passed'] is True
         and report['control_original_deadlines_passed'] == [x <= 1200 for x in controls],
         'controller altered actual favorable or adverse outcomes')
    return {'status': 'passed', 'host': host, 'runs': observed, 'candidate_over_control_elapsed': ratio,
            'median_elapsed_reduction_percent': 100 * (1 - ratio), 'control_deadline_outcomes': [x <= 1200 for x in controls],
            'candidate_deadline_outcomes': [x <= 1200 for x in candidates], 'original_deadline_seconds': 1200}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('pixels', 'pixels-sha', 'abba', 'abba-sha', 'apparatus', 'output'):
        parser.add_argument('--' + name, required=True)
    parser.add_argument('--pixels-apparatus', help='Separately versioned pixel-only apparatus; ABBA is preserved')
    args = parser.parse_args()
    pixels_apparatus = args.pixels_apparatus or args.apparatus
    need(not Path(args.output).exists(), 'preserve earlier independent observations')
    report = {'schema': 'cybersand.megaflora008.presentation-independent-review.v1',
        'source_commit': SOURCE, 'native_sha256': NATIVE, 'engine_sha256': ENGINE,
        'apparatus_commit': args.apparatus, 'pixels_archive_sha256': args.pixels_sha,
        'pixels_apparatus_commit': pixels_apparatus, 'executed_engine_sha256': ENGINE_EXECUTED,
        'abba_archive_sha256': args.abba_sha, 'status': 'incomplete',
        'full_eight_scene_portable_consumer_required': True, 'physical_owner_acceptance': False}
    try:
        if pixels_apparatus != args.apparatus:
            abba_request = json.loads(git(args.apparatus, REQUEST))
            pixel_request = json.loads(git(pixels_apparatus, REQUEST))
            need(pixel_request['preserved_abba']['apparatus_commit'] == args.apparatus,
                 'pixel renewal does not identify the preserved ABBA apparatus')
            keys = ('source_commit', 'native_runtime_sha256', 'runtime_run', 'runtime_artifact',
                    'order', 'control_flag', 'candidate_flag', 'selector', 'semantic_ticks',
                    'original_deadline_seconds', 'functional_process_cap_seconds',
                    'post_reopen_ticks', 'post_reopen_watchdog_seconds', 'frozen_inputs_lf_sha256',
                    'lossless_observer', 'old_full_composite', 'sealed_payload')
            need(all(pixel_request[k] == abba_request[k] for k in keys),
                 'pixel renewal changed an original population, input, observer or deadline')
            report['separate_apparatus_input_join'] = {k: abba_request[k] for k in keys}
        with checked_archive(args.pixels, args.pixels_sha) as pixels:
            report['pixels'] = review_pixels(pixels, pixels_apparatus)
        with checked_archive(args.abba, args.abba_sha) as abba:
            report['abba'] = review_abba(abba, args.apparatus)
        report['status'] = 'passed-focused-presentation-proof'
        report['scope'] = 'Existing presentation option only. Selection additionally requires the same sealed policy archive full eight-scene consumer and complete source/payload custody. No native or scientific requirement is waived.'
    except Exception as error:
        report['status'] = 'failed-independent-review'
        report['failure'] = str(error)
        raise
    finally:
        Path(args.output).write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({k: report[k] for k in ('status', 'source_commit', 'apparatus_commit')}))


if __name__ == '__main__':
    main()
