#!/usr/bin/env python3
"""Strict pixels and full Valley ABBA for the existing presentation certificate.

No native/application source or original deadline changes. Complete eight-scene
portable qualification remains independently required before owner selection.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import time

SOURCE = '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
NATIVE = 'f9e8bb36ef31be87a480fac106c476750591cda94fffa3ed91578c7ecf42032d'
ENGINE = 'd8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c'
ENGINE_EXECUTED = 'b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8'
SCENE = 'megaflora006-redwood-valley'
ORDER = ('control', 'candidate', 'candidate', 'control')


def require(ok, message):
    if not ok:
        raise ValueError('Megaflora 008 presentation: ' + message)


def digest(path):
    with Path(path).open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def write(path, value):
    Path(path).write_text(json.dumps(value, indent=2) + '\n', encoding='utf-8')


def review_window(value):
    require(value.get('ok') is True and value.get('native_backend') is True
            and value.get('display') == 'Windows' and value.get('failures') == [],
            'actual displayed native functional execution required')
    ident = value.get('source_identity', {})
    require(ident.get('source_sha') == SOURCE and ident.get('native_sha256') == NATIVE
            and ident.get('expected_native_sha256') == NATIVE, 'actual source/runtime identity differs')
    rows = value.get('workbench_frame_observations', [])
    require(len(rows) == 1 and rows[0].get('scene') == SCENE, 'exact full Valley population required')
    row = rows[0]
    require(row.get('completed_window') is True and row.get('target_semantic_ticks') == 4096
            and type(row.get('semantic_ticks')) is int and row['semantic_ticks'] >= 4096,
            'original semantic window incomplete')
    require(row.get('historical_deadline_seconds') == 1200, 'original deadline changed')
    require(type(row.get('elapsed_seconds')) in (int, float) and row['elapsed_seconds'] > 0,
            'elapsed interval missing')
    require(row.get('historical_deadline_passed') == (row['elapsed_seconds'] <= 1200),
            'historical deadline outcome inconsistent')
    require(len(value.get('frames', [])) == len(value.get('comparison_frames', []))
            == len(value.get('landscapes', [])) == 1, 'displayed before/after evidence missing')
    scene = value['landscapes'][0]
    require(scene.get('authored_save_reopen') is True and scene.get('ordinary_workbench') is True
            and scene.get('ordinary_eraser_cut', {}).get('undo_restored_material') is True
            and scene.get('ordinary_eraser_cut', {}).get('after_material') == 0,
            'actual edit/Undo/authored reopening missing')
    evolution = scene.get('post_reopen_evolution', {})
    require(evolution.get('requested_ticks') == 128 and evolution.get('last_tick', 0)
            - evolution.get('first_tick', 0) >= 128 and evolution.get('elapsed_seconds', 121) <= 120
            and evolution.get('biological_population_changed') is True,
            'real biological evolution after reopening missing')
    return row


def review_pixels(log, folder):
    text = Path(log).read_text(encoding='utf-8', errors='replace')
    require('MATERIAL_PRESENTATION_RENDER: actual pixels passed' in text
            and 'skipped (headless' not in text and 'SCRIPT ERROR:' not in text,
            'original actual-pixel test did not execute successfully')
    contexts = [json.loads(line.split('PALETTE_QUALIFICATION_CONTEXT ', 1)[1])
                for line in text.splitlines() if 'PALETTE_QUALIFICATION_CONTEXT ' in line]
    require(len(contexts) == 1 and contexts[0]['display_server'] != 'headless'
            and contexts[0]['source_revision'] == SOURCE and contexts[0]['engine_sha256'] == ENGINE_EXECUTED,
            'actual renderer/source context missing')
    pairs = []
    for ref in sorted(Path(folder).glob('*-reference.raw')):
        bounded = ref.with_name(ref.name.replace('-reference.raw', '-bounded.raw'))
        require(bounded.is_file() and ref.read_bytes() == bounded.read_bytes(),
                'bounded presentation changed exact raw pixels: ' + ref.name)
        pairs.append({'reference': ref.name, 'bounded': bounded.name, 'sha256': digest(ref),
                      'bytes': ref.stat().st_size})
    require(len(pairs) == 19 and all(p['bytes'] > 0 for p in pairs),
            'all nineteen spatial, live-LUT and retained-vapour pairs required')
    return {'context': contexts[0], 'exact_raw_pairs': pairs}


def clean_environment(profile, flag):
    # Windows environment names are case-insensitive; os.environ exposes them
    # uppercase, while a plain copied dict no longer performs that lookup.
    env = {k.upper(): v for k, v in os.environ.items()
           if not k.upper().startswith(('CYBERSAND_', 'MEGAFLORA_'))}
    require(bool(env.get('SYSTEMROOT')), 'actual Windows system directory missing')
    system = Path(env['SYSTEMROOT'])
    env['PATH'] = os.pathsep.join(map(str, (system / 'System32', system,
        system / 'System32/Wbem', system / 'System32/WindowsPowerShell/v1.0')))
    env.update(APPDATA=str(profile), LOCALAPPDATA=str(profile),
               CYBERSAND_SOURCE_REVISION=SOURCE, MEGAFLORA_SOURCE_SHA=SOURCE,
               MEGAFLORA_EXPECTED_NATIVE_SHA256=NATIVE,
               CYBERSAND_WORKBENCH_EMPTY_EFFECTS=str(flag))
    return env


def run(command, cwd, env, log, seconds):
    started = time.perf_counter()
    with Path(log).open('wb') as f:
        result = subprocess.run(list(map(str, command)), cwd=cwd, env=env,
                                stdout=f, stderr=subprocess.STDOUT, timeout=seconds)
    return {'command': list(map(str, command)), 'returncode': result.returncode,
            'process_elapsed_seconds': time.perf_counter() - started,
            'log_sha256': digest(log)}


def glow_proof(root, apparatus, project, private, evidence, flags, env):
    control = subprocess.check_output(['git', 'show',
        '06ed43bea89822de729e16eee2386570d5a1ccee:godot/shaders/glow_composite.gdshader'], cwd=root)
    require(hashlib.sha256(control).hexdigest() == 'b282d72045c51f4ce544d9dacf06268be0b59399dd8097dead531152409019ec',
            'original full glow control differs')
    (project / 'tests/megaflora_008_glow_control.gdshader').write_bytes(control)
    shutil.copy2(apparatus / '.github/qualification/megaflora_presentation_008_hdr_readback.gd',
                 project / 'tests/megaflora_008_hdr_readback.gd')
    fixture = project / 'tests/verify_workbench_glow_composite.gd'
    code = fixture.read_text()
    replacements = {
        'const Main = preload': 'const Readback = preload("res://tests/megaflora_008_hdr_readback.gd")\n\nconst Main = preload',
        '\tvar app := Main.new()': '\tvar reader := Readback.new()\n\treader.initialize(root)\n\tvar self_check: Dictionary = await reader.self_test()\n\tif not self_check.ok:\n\t\tpush_error("Lossless HDR readback control failed: "+JSON.stringify(self_check))\n\t\tquit(1)\n\t\treturn\n\tvar app := Main.new()',
        '\t\t\tvar image := output.get_texture().get_image()': '\t\t\tvar image: Image = await reader.read(output.get_texture(),output.size)\n\t\t\tif image == null:\n\t\t\t\tpush_error("Lossless HDR readback unavailable")\n\t\t\t\tquit(1)\n\t\t\t\treturn',
        '\t\t\tvar identity := sha(image.get_data())': '\t\t\tvar identity := sha(image.get_data())\n\t\t\tvar raw := FileAccess.open(OS.get_environment("MEGAFLORA_GLOW_RAW").path_join("v%d-p%d.raw"%[variation,policy]),FileAccess.WRITE)\n\t\t\traw.store_buffer(image.get_data())\n\t\t\traw.close()',
        'var result := {"errors":errors': 'var result := {"readback_self_test":self_check,"errors":errors',
    }
    for before, after in replacements.items():
        require(code.count(before) == 1, 'retained glow predicate boundary changed')
        code = code.replace(before, after)
    fixture.write_text(code, encoding='utf-8')
    folder = evidence / 'glow'
    folder.mkdir()
    env.update(CYBERSAND_TEST_GLOW_CONTROL='res://tests/megaflora_008_glow_control.gdshader',
               CYBERSAND_TEST_GLOW_OUTPUT=str(folder / 'readback.json'), MEGAFLORA_GLOW_RAW=str(folder))
    result = run(flags + ['--script', 'res://tests/verify_workbench_glow_composite.gd'],
                 private, env, folder / 'execution.log', 1200)
    require(result['returncode'] == 0, 'original seven-variation HDR composite predicates failed')
    value = json.loads((folder / 'readback.json').read_text())
    require(value.get('errors') == [] and value.get('readback_self_test', {}).get('ok') is True
            and len(value.get('rows', [])) == 14, 'complete lossless HDR observation required')
    for variation in range(7):
        first, second = (folder / f'v{variation}-p{policy}.raw' for policy in (0, 1))
        require(first.stat().st_size == 1280 * 720 * 16 and first.read_bytes() == second.read_bytes(),
                'HDR including alpha changed: variation ' + str(variation))
        for row in [x for x in value['rows'] if x['variation'] == variation]:
            require(row['sha256'] == digest(first), 'raw HDR hash differs from observed receipt')
    return {'execution': result, 'readback': value, 'fixture_sha256': digest(fixture),
            'control_sha256': hashlib.sha256(control).hexdigest(),
            'apparatus_scope': 'Original seven-case predicates with separately versioned lossless GLES readback and raw capture; no production shader edits.'}


def main():
    parser = argparse.ArgumentParser()
    for name in ('checkout', 'apparatus', 'engine', 'payload', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    parser.add_argument('--mode', choices=('pixels','abba'), required=True)
    args = parser.parse_args()
    root, apparatus, engine, payload, out = (getattr(args, name).resolve() for name in
        ('checkout', 'apparatus', 'engine', 'payload', 'output'))
    out.mkdir(parents=True, exist_ok=False)
    request_path = apparatus / '.github/megaflora-008-presentation.json'
    request = json.loads(request_path.read_text())
    require(request['source_commit'] == SOURCE and request['order'] == list(ORDER)
            and request['original_deadline_seconds'] == 1200 and request['semantic_ticks'] == 4096,
            'frozen registration differs')
    require(subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=root, text=True).strip() == SOURCE,
            'checkout differs from selected source')
    require(digest(engine) == ENGINE, 'engine payload differs')
    require(digest(payload / 'Godot_v4.7-stable_win64.exe') == ENGINE_EXECUTED
            == request['executed_engine_sha256'], 'actual child engine payload differs')
    observer = request['lossless_observer']
    require(digest(apparatus / observer['apparatus_path']) == observer['sha256'], 'lossless observer differs')
    runtime = payload / 'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll'
    require(digest(runtime) == NATIVE, 'native payload differs')
    require(digest(payload / 'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll') == request['sealed_payload']['rapier_sha256'], 'actual Rapier payload differs')
    require(digest(payload / 'candidate-manifest.json') == request['sealed_payload']['manifest_sha256'], 'sealed package manifest differs')
    for name, expected in request['frozen_inputs_lf_sha256'].items():
        raw = (root / name).read_bytes().replace(b'\r\n', b'\n')
        require(hashlib.sha256(raw).hexdigest() == expected, 'input changed: ' + name)
        require((payload / name).read_bytes().replace(b'\r\n', b'\n') == raw, 'actual packaged input differs: ' + name)
    report = {'schema': 'cybersand.megaflora008.presentation-abba.v1', 'request': request,
              'request_sha256': digest(request_path), 'source_commit': SOURCE,
              'native_sha256': NATIVE, 'engine_sha256': ENGINE,
              'executed_engine_sha256': ENGINE_EXECUTED,
              'apparatus_commit': os.environ.get('GITHUB_SHA'), 'mode': args.mode, 'runs': [],
              'status': 'incomplete', 'full_eight_scene_portable_consumer_required': True}
    write(out / 'review.json', report)
    for index, role in enumerate(('pixels',) if args.mode == 'pixels' else ORDER):
        label = f'{index:02d}-{role}'
        evidence = out / label
        evidence.mkdir()
        private = out / ('private-' + label)
        private.mkdir()
        for name in ('godot', 'examples', 'materials'):
            shutil.copytree(payload / name, private / name, ignore=shutil.ignore_patterns('.godot'))
        project = private / 'godot'
        for name in ('megaflora_008_app.gd', 'megaflora_008_witnesses.gd'):
            target = 'test_living_landscapes_008_app.gd' if name.endswith('_app.gd') else name
            shutil.copy2(apparatus / '.github/qualification' / name, project / 'tests' / target)
        profile = private / 'profile'
        profile.mkdir()
        flag = 1 if role in ('pixels', 'candidate') else 0
        env = clean_environment(profile, flag)
        imported = run([engine, '--headless', '--audio-driver', 'Dummy', '--path', project,
                        '--editor', '--import', '--quit'], private, env, evidence / 'import.log', 300)
        require(imported['returncode'] == 0, 'private import failed')
        flags = [engine, '--audio-driver', 'Dummy', '--rendering-method', 'gl_compatibility',
                 '--rendering-driver', 'opengl3_angle', '--max-fps', '30', '--path', project]
        if role == 'pixels':
            captures = evidence / 'pixels'
            captures.mkdir()
            env['CYBERSAND_SHADER_CAPTURE'] = str(captures)
            env['CYBERSAND_SHADER_NONCE'] = os.urandom(16).hex()
            result = run(flags + ['--script', 'res://tests/test_material_presentation_render.gd'],
                         private, env, evidence / 'pixels.log', 1200)
            require(result['returncode'] == 0, 'original presentation pixel test failed')
            report['pixels'] = review_pixels(evidence / 'pixels.log', captures)
            report['pixels']['execution'] = result
            report['glow'] = glow_proof(root, apparatus, project, private, evidence, flags, env)
        else:
            env['MEGAFLORA_007_SCENE'] = SCENE
            env['MEGAFLORA_APP_EVIDENCE_DIR'] = str(evidence)
            result = run(flags + ['--script', 'res://tests/test_living_landscapes_008_app.gd'],
                         private, env, evidence / 'application.log', 2400)
            require(result['returncode'] == 0, 'full functional Valley process failed')
            value = json.loads((evidence / 'megaflora-app-readback.json').read_text())
            window = review_window(value)
            report['runs'].append({'role': role, 'order': index, 'certificate_enabled': bool(flag),
                'environment': {k: env[k] for k in ('CYBERSAND_WORKBENCH_EMPTY_EFFECTS', 'APPDATA', 'LOCALAPPDATA', 'PATH')},
                'execution': result, 'window': window,
                'readback_sha256': digest(evidence / 'megaflora-app-readback.json')})
        require(digest(runtime) == NATIVE and digest(engine) == ENGINE, 'immutable source runtime/engine changed')
        require(digest(project / 'addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll') == NATIVE, 'actual private runtime changed')
        shutil.rmtree(private)
        write(out / 'review.json', report)
    if args.mode == 'pixels':
        report['status'] = 'passed'
        write(out / 'review.json', report)
        return 0
    controls = [x['window']['elapsed_seconds'] for x in report['runs'] if x['role'] == 'control']
    candidates = [x['window']['elapsed_seconds'] for x in report['runs'] if x['role'] == 'candidate']
    require(len(controls) == len(candidates) == 2, 'complete ABBA population missing')
    report['candidate_over_control_elapsed'] = statistics.median(candidates) / statistics.median(controls)
    report['candidate_original_deadlines_passed'] = all(x <= 1200 for x in candidates)
    report['control_original_deadlines_passed'] = [x <= 1200 for x in controls]
    report['status'] = 'passed' if report['candidate_original_deadlines_passed'] and report['candidate_over_control_elapsed'] < 1 else 'failed'
    report['scope'] = 'Existing conservative presentation option only; controls retain actual deadline outcomes. No native/scientific or complete portable admission follows from this focused comparison.'
    write(out / 'review.json', report)
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
