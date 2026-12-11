#!/usr/bin/env python3
"""Run the unchanged camera/erase control from the already-qualified 008 ZIP."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import time
import urllib.request

import package_windows as package

SOURCE = '5418b00bc9a997278a8f2eae5934d9c41676f2ca'
ARTIFACT = 16551429328
OUTER_SHA = 'a02df9e4c36522f3bfd37d4f671b887b11fc476ac64eb08c63930307d4426819'
INNER_SHA = 'ba70913209c319239a03bd5afb4de68ae15cb6f71927522ebf5664f0a7631b3f'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    package.require(not output.exists(), 'Use a fresh artifact-consumer directory')
    output.mkdir(parents=True)
    evidence = output / 'evidence'
    evidence.mkdir()
    report = {'schema': 'cybersand008.frozen-camera-qualification.v1', 'status': 'FAIL',
              'application_source': SOURCE, 'artifact': ARTIFACT,
              'outer_sha256': OUTER_SHA, 'inner_sha256': INNER_SHA,
              'qualification_source': os.environ.get('GITHUB_SHA'), 'processes': [],
              'original_test_modified': False, 'physical_acceptance': False,
              'merge_authorized': False}
    errors = []
    extracted = output / 'fresh-extracted'

    def save():
        package.write(evidence / 'FROZEN-CAMERA-QUALIFICATION.json', report)

    def run(name, command, env, timeout):
        started = time.monotonic()
        child = subprocess.Popen(command, cwd=extracted, env=env, stdin=subprocess.DEVNULL,
                                 stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                 text=True, encoding='utf-8', errors='replace')
        timed_out = False
        try:
            stdout, stderr = child.communicate(timeout=timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            terminated = subprocess.run(['taskkill.exe', '/PID', str(child.pid), '/T', '/F'],
                                        capture_output=True, text=True, timeout=30)
            (evidence / (name + '.termination.log')).write_text(
                terminated.stdout + terminated.stderr, encoding='utf-8')
            stdout, stderr = child.communicate(timeout=30)
        (evidence / (name + '.stdout.log')).write_text(stdout, encoding='utf-8')
        (evidence / (name + '.stderr.log')).write_text(stderr, encoding='utf-8')
        report['processes'].append({'name': name, 'command': command, 'pid': child.pid,
            'exit_code': child.returncode, 'timed_out': timed_out, 'watchdog_seconds': timeout,
            'elapsed_seconds': time.monotonic() - started})
        save()
        package.require(not timed_out and child.returncode == 0, name + ': unsuccessful termination')
        package.require(not re.search(r'^\s*(?:SCRIPT ERROR:|FATAL:)', stdout + '\n' + stderr,
                                      re.MULTILINE), name + ': script/fatal error')
        return stdout

    try:
        package.require(os.name == 'nt', 'Actual Windows execution is required')
        token = os.environ.get('GITHUB_TOKEN', '')
        package.require(token, 'Read-only artifact credential missing')
        request = urllib.request.Request(
            'https://api.github.com/repos/techrote/cybersand/actions/artifacts/' + str(ARTIFACT) + '/zip',
            headers={'Authorization': 'Bearer ' + token, 'Accept': 'application/vnd.github+json',
                     'User-Agent': 'cybersand008-frozen-camera'})
        outer = output / 'qualified-product-artifact.zip'
        with urllib.request.build_opener(package.SafeRedirect).open(request, timeout=180) as src, outer.open('xb') as dst:
            shutil.copyfileobj(src, dst)
        package.require(outer.stat().st_size == 110610622 and package.sha(outer) == OUTER_SHA,
                        'Qualified outer artifact identity differs')
        wrapper = output / 'wrapper'
        package.extract(outer, wrapper)
        prior = json.loads((wrapper / 'PORTABLE-QUALIFICATION.json').read_text())
        package.require(prior['status'] == 'PASS' and prior['source'] == SOURCE,
                        'Original portable qualification is not the required PASS')
        inner = wrapper / 'CYBERSAND-008-Cumulative-Stability-Windows.zip'
        package.require(inner.stat().st_size == 110576310 and package.sha(inner) == INNER_SHA,
                        'Qualified inner ZIP differs')
        package.extract(inner, extracted)
        manifest = package.verify_tree(extracted)
        package.require(manifest['source_commit'] == SOURCE, 'Frozen application source differs')
        package.write(evidence / 'PACKAGE.json', manifest)
        policy = json.loads((extracted / 'godot/tests/support/ci_execution_policy.json').read_text())
        limits = policy['watchdogs']
        package.require(limits['main_ack_seconds'] == 600 and limits['graphical_case_seconds'] == 1200
                        and limits['godot_import_seconds'] == 1200, 'Original execution policy changed')
        env = {k: v for k, v in os.environ.items()
               if not k.upper().startswith(('CYBERSAND_', 'MEGAFLORA_', 'ARCHITECTURE_'))
               and k.upper() != 'PSMODULEPATH'}
        profiles = json.loads((extracted / 'profiles.json').read_text())
        env.update(next(p['environment'] for p in profiles if p['name'] == 'candidate'))
        env.update(APPDATA=str(output / 'fresh-user/AppData'),
                   LOCALAPPDATA=str(output / 'fresh-user/LocalAppData'),
                   CYBERSAND_SOURCE_REVISION=SOURCE, CYBERSAND_TEST_ARTIFACT_DIR=str(evidence),
                   GODOT_SILENCE_ROOT_WARNING='1')
        engine = str(extracted / 'Godot_v4.7-stable_win64_console.exe')
        run('fresh-import', [engine, '--headless', '--editor', '--path', str(extracted / 'godot'),
                            '--import', '--quit'], env, limits['godot_import_seconds'])
        stdout = run('native-pixel-camera', [engine, '--audio-driver', 'Dummy', '--path',
            str(extracted / 'godot'), '--rendering-method', 'gl_compatibility',
            '--rendering-driver', 'opengl3_angle', '--resolution', '1920x1080',
            '--script', 'res://tests/test_native_pixel_camera.gd'], env, limits['graphical_case_seconds'])
        result = json.loads((evidence / 'native-pixel-camera.json').read_text())
        marker = 'NATIVE_PIXEL_CAMERA_RESULT '
        terminal = [json.loads(line[len(marker):]) for line in stdout.splitlines() if line.startswith(marker)]
        package.require(terminal == [result], 'Complete original terminal/receipt join failed')
        package.require(result['schema'] == 'native-pixel-camera-v1' and result['failures'] == []
                        and result['checks'] > 0, 'Original camera/erase assertions failed')
        package.require(result['source_revision'] == SOURCE and result['platform'] == 'Windows'
                        and result['headless'] is False, 'Actual frozen Windows graphical context differs')
        package.require(result['native_runtime_sha256'] == manifest['runtime']['native']['sha256'],
                        'Actual native runtime differs')
        package.require(result['engine_sha256'] in {v['sha256'] for v in manifest['engine'].values()},
                        'Actual engine differs')
        for resource, digest in result['source_hashes'].items():
            package.require(manifest['files_sha256'].get('godot/' + resource.removeprefix('res://')) == digest,
                            'Actual original control source differs: ' + resource)
        package.require(len(result['root_stretch_receipts']) == 6, 'Root-stretch population incomplete')
        follow = result['moving_follow_receipts']
        package.require(len(follow) == 12 and len({r['physics_step'] for r in follow}) == 12,
                        'Moving Follow population incomplete')
        watchdogs = result['execution_watchdogs']
        package.require(watchdogs['ok'] and watchdogs['scale'] == 1
                        and watchdogs['watchdogs']['main_ack_seconds'] == 600,
                        'Original native acknowledgement watchdog changed')
        line = [77 if x == y and 1 <= x <= 7 else 0 for y in range(9) for x in range(9)]
        before = hashlib.sha256(struct.pack('<81i', *line)).hexdigest()
        line[4 * 9 + 4] = 0
        after = hashlib.sha256(struct.pack('<81i', *line)).hexdigest()
        erase = [r['materials_sha256'] for r in result['native_receipts'] if r['region'] == [62, 99, 9, 9]]
        package.require(erase == [before, after], 'Exact native right-button erase readback differs')
        report.update(checks=result['checks'], root_stretch_phases=6, moving_follow_samples=12,
                      exact_native_erase_verified=True, native_runtime_sha256=result['native_runtime_sha256'],
                      execution_watchdogs=watchdogs, original_test_sha256=result['source_hashes']['res://tests/test_native_pixel_camera.gd'])
    except Exception as error:
        errors.append(type(error).__name__ + ': ' + str(error))
    finally:
        if (extracted / 'PACKAGE.json').is_file():
            try:
                package.verify_tree(extracted)
                report['immutable_package_unchanged'] = True
            except Exception as error:
                errors.append('Final immutable integrity: ' + str(error))
        report['errors'] = errors
        report['status'] = 'PASS' if not errors else 'FAIL'
        save()
    print(json.dumps(report), flush=True)
    return int(bool(errors))


if __name__ == '__main__':
    raise SystemExit(main())
