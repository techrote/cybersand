#!/usr/bin/env python3
"""Verify existing portable products and ordinary play as separate stages.

No compilation, source checkout, runtime acquisition or original admission
campaign is performed. Supplemental benchmarking remains an independent owner
entrypoint and cannot suppress recovered products.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import time
import urllib.parse
import urllib.request
import zipfile


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n', encoding='utf-8')


def read_json(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


class SafeRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        result = super().redirect_request(req, fp, code, msg, headers, newurl)
        if result is not None and urllib.parse.urlsplit(req.full_url).netloc != urllib.parse.urlsplit(newurl).netloc:
            result.remove_header('Authorization')
        return result


def safe_members(archive):
    """Reject Windows path escapes, aliases and links before extraction."""
    seen = set()
    reserved = re.compile(r'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)', re.IGNORECASE)
    for member in archive.infolist():
        name = member.filename
        path = PurePosixPath(name)
        if (not name or '\\' in name or ':' in name or path.is_absolute() or
                any(part in ('', '.', '..') or part.endswith((' ', '.')) or reserved.match(part)
                    for part in name.rstrip('/').split('/'))):
            raise ValueError('Unsafe Windows ZIP member: ' + name)
        if stat.S_ISLNK(member.external_attr >> 16):
            raise ValueError('ZIP symlink is not a portable input: ' + name)
        key = name.rstrip('/').casefold()
        if key in seen:
            raise ValueError('Duplicated or Windows-aliased ZIP member: ' + name)
        seen.add(key)
    return archive.infolist()


def check_file(path, expected):
    if not path.is_file():
        raise ValueError('Missing fixed input: ' + str(path))
    if expected.get('bytes') is not None and path.stat().st_size != expected['bytes']:
        raise ValueError('Fixed input byte count differs: ' + str(path))
    if sha(path) != expected['sha256']:
        raise ValueError('Fixed input SHA256 differs: ' + str(path))


def request(path):
    data = read_json(path)
    if data.get('schema') != 'cybersand.windows-delivery-recovery.request.v1' or data.get('merge_authorized') is not False:
        raise ValueError('Recovery request identity or HOLD disposition changed')
    if set(data['arms']) != {'accepted-main', 'published-B', 'selected-007'}:
        raise ValueError('Recovery must retain exactly the requested source arms')
    for name, arm in data['arms'].items():
        if not re.fullmatch('[0-9a-f]{40}', arm['source']) or not re.fullmatch('[0-9a-f]{64}', arm['sha256']):
            raise ValueError('Incomplete fixed source/archive identity: ' + name)
        if arm.get('tree') is not None and not re.fullmatch('[0-9a-f]{40}', arm['tree']):
            raise ValueError('Incomplete fixed tree identity: ' + name)
        if arm['file'] != 'CYBERSAND-007-' + name + '-Windows.zip':
            raise ValueError('Unexpected standalone package name')
        if not arm.get('launch_profiles') or any(not re.fullmatch('[a-z0-9-]+', p) for p in arm['launch_profiles']):
            raise ValueError('Invalid launch profile inventory')
    return data


def acquire(config, arm_name, output):
    arm = config['arms'][arm_name]
    artifact = config['artifact']
    outer = output / 'original-artifact.zip'
    if not outer.exists():
        token = os.environ.get('GITHUB_TOKEN', '')
        if not token:
            raise ValueError('Read-only Actions artifact credential unavailable')
        url = 'https://api.github.com/repos/techrote/cybersand/actions/artifacts/' + str(artifact['id']) + '/zip'
        req = urllib.request.Request(url, headers={'Authorization': 'Bearer ' + token,
            'Accept': 'application/vnd.github+json', 'User-Agent': 'cybersand007-existing-package-recovery'})
        with urllib.request.build_opener(SafeRedirect).open(req, timeout=120) as response, outer.open('xb') as stream:
            shutil.copyfileobj(response, stream)
    check_file(outer, artifact)
    package_path = output / arm['file']
    member = 'packages/' + arm['file']
    with zipfile.ZipFile(outer) as archive:
        safe_members(archive)
        if archive.namelist().count(member) != 1:
            raise ValueError('Pinned outer artifact has no unique standalone package')
        if not package_path.exists():
            with archive.open(member) as source, package_path.open('xb') as target:
                shutil.copyfileobj(source, target)
        check_file(package_path, arm)
        originals = output / 'original-receipts'
        for item in archive.infolist():
            if item.filename.startswith('receipts/' + arm_name + '/') or item.filename in ('request.json', 'resolved-request.json', 'windows-execution.json'):
                if item.is_dir():
                    continue
                target = originals / item.filename
                target.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(item) as source, target.open('xb') as destination:
                    shutil.copyfileobj(source, destination)
    return {'status': 'PASS', 'artifact': artifact, 'archive': {**arm, 'path': str(package_path)},
            'scope': 'Exact existing package recovery; no bytes regenerated'}


def inspect_package(package_path, arm, extracted):
    check_file(package_path, arm)
    with zipfile.ZipFile(package_path) as archive:
        members = safe_members(archive)
        bad = archive.testzip()
        if bad is not None:
            raise ValueError('ZIP CRC failed: ' + bad)
        manifest_bytes = archive.read('PACKAGE.json')
        digest = hashlib.sha256(manifest_bytes).hexdigest()
        if archive.read('PACKAGE.sha256').decode('ascii').strip() != digest:
            raise ValueError('Package manifest identity differs')
        manifest = json.loads(manifest_bytes)
        if manifest['source_commit'] != arm['source'] or (arm.get('tree') and manifest['source_tree'] != arm['tree']):
            raise ValueError('Application source/tree differs from fixed request')
        if manifest.get('merge_authorized') is not False or manifest.get('physical_gpu_acceptance') is not False:
            raise ValueError('Experimental package acceptance flags changed')
        bootstrap = {'godot/.godot/.gdignore', 'godot/.godot/extension_list.cfg',
                     'godot/.godot/global_script_class_cache.cfg'}
        allowed = set(manifest['files_sha256']) | bootstrap | {'PACKAGE.json', 'PACKAGE.sha256'}
        actual = {item.filename for item in members if not item.is_dir()}
        if actual != allowed:
            raise ValueError('Package inventory differs: missing=' + repr(sorted(allowed - actual)) +
                             ' extra=' + repr(sorted(actual - allowed)))
        for name, expected in manifest['files_sha256'].items():
            with archive.open(name) as stream:
                if hashlib.file_digest(stream, 'sha256').hexdigest() != expected:
                    raise ValueError('Immutable packaged input differs: ' + name)
        for name, expected in manifest['source_files'].items():
            with archive.open(name) as stream:
                if hashlib.file_digest(stream, 'sha256').hexdigest() != expected:
                    raise ValueError('Exact source-file join differs before import: ' + name)
        if extracted.exists():
            raise ValueError('Preserve earlier extraction; choose a fresh output')
        extracted.mkdir(parents=True)
        for member in members:
            archive.extract(member, extracted)
    for name, expected in manifest['files_sha256'].items():
        if sha(extracted / name) != expected:
            raise ValueError('Extracted immutable input differs: ' + name)
    return manifest, {'status': 'PASS', 'archive_crc': 'PASS', 'safe_unique_windows_paths': 'PASS',
        'archive_and_extracted_immutable_files': len(manifest['files_sha256']),
        'manifest_sha256': digest, 'source_commit': manifest['source_commit'],
        'source_tree': manifest['source_tree'], 'runtime': manifest['runtime']}


def run_owned(command, cwd, log, timeout):
    began = time.monotonic()
    environment = {key: value for key, value in os.environ.items()
        if key.upper() not in ('GITHUB_TOKEN', 'GH_TOKEN') and key.lower() != 'psmodulepath'}
    timed_out = False
    with log.open('xb') as stream:
        process = subprocess.Popen(command, cwd=cwd, env=environment, stdin=subprocess.DEVNULL,
            stdout=stream, stderr=subprocess.STDOUT,
            creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if sys.platform == 'win32' else 0)
        try:
            process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            if sys.platform == 'win32':
                subprocess.run(['taskkill', '/PID', str(process.pid), '/T', '/F'],
                    stdout=stream, stderr=stream, timeout=15, check=False)
            else:
                process.kill()
            process.wait(timeout=15)
    receipt = {'command': command, 'returncode': process.returncode, 'timed_out': timed_out,
        'seconds': time.monotonic() - began, 'log': str(log), 'log_sha256': sha(log),
        'native_powershell_module_path_reset': True,
        'status': 'PASS' if process.returncode == 0 and not timed_out else 'FAIL'}
    with log.open('rb') as stream:
        stream.seek(max(0, log.stat().st_size - 4096))
        receipt['diagnostic_tail'] = stream.read().decode('utf-8', errors='replace')
    write_json(log.with_suffix('.process.json'), receipt)
    return receipt


def batch_command(extracted, name, *arguments):
    # Exercise the actual double-click entrypoint. Closed stdin prevents its
    # failure pause from blocking indefinitely.
    # Supply cmd's complete raw command line: wrapping an already quoted /c
    # expression in a Python argv list would apply C-runtime quote escaping a
    # second time, which cmd does not interpret as a C-runtime argument vector.
    executable = subprocess.list2cmdline([os.environ.get('COMSPEC', 'cmd.exe')])
    payload = subprocess.list2cmdline([str(extracted / name), *arguments])
    return executable + ' /d /s /c "' + payload + '"'


def validate_ready(ready, source):
    # Preserve checkpoint5's validation of the original producer's real schema.
    if ready.get('source') != source or ready.get('workbench_installed') is not True:
        raise ValueError('Ordinary-play source or mounted Workbench differs')
    for name in ('world_generation', 'uploaded_revision', 'snapshot_serial', 'native_tick', 'authored_actor_count'):
        if type(ready.get(name)) is not int or ready[name] < 0:
            raise ValueError('Invalid ordinary completed publication: ' + name)
    if ready.get('pending_hard_chunks') != 0 or ready.get('physics_required') is not (ready['authored_actor_count'] > 0):
        raise ValueError('Ordinary-play physical installation is incomplete')
    if ready['physics_required'] and ready.get('rapier_initialized') is not True:
        raise ValueError('Required ordinary-play Rapier owner unavailable')
    if ready.get('material_publication', {}).get('driver') != 'opengl3_angle':
        raise ValueError('Ordinary application did not use ANGLE')


def integrity(config, arm_name, output):
    arm = config['arms'][arm_name]
    extracted = output / 'extracted'
    manifest, result = inspect_package(output / arm['file'], arm, extracted)
    write_json(output / 'receipts' / 'PACKAGE.json', manifest)
    shutil.copyfile(extracted / 'profiles.json', output / 'receipts' / 'profiles.json')
    if sys.platform == 'win32':
        result['packaged_003VERIFY'] = run_owned(batch_command(extracted, '003VERIFY.bat'),
            extracted, output / 'receipts' / 'verify.log', 90)
        if result['packaged_003VERIFY']['status'] != 'PASS':
            result['status'] = 'FAIL'
    else:
        result['packaged_003VERIFY'] = {'status': 'NOT RUN', 'reason': 'Windows execution required'}
    return result


def launch(config, arm_name, output):
    if sys.platform != 'win32':
        raise RuntimeError('Actual Windows launch requires Windows')
    arm = config['arms'][arm_name]
    extracted = output / 'extracted'
    if read_json(output / 'receipts' / 'B-integrity.json').get('status') != 'PASS':
        raise ValueError('Integrity stage did not pass')
    manifest = read_json(extracted / 'PACKAGE.json')
    for name, digest in manifest['files_sha256'].items():
        if sha(extracted / name) != digest:
            raise ValueError('Required input changed since extraction: ' + name)
    profiles = read_json(extracted / 'profiles.json')
    results = []
    for profile in arm['launch_profiles']:
        if len([item for item in profiles if item['name'] == profile]) != 1:
            raise ValueError('Requested profile is missing or ambiguous')
        folder = output / 'receipts' / ('play-' + profile)
        folder.mkdir(parents=True)
        ready_path = extracted / 'logs' / 'ordinary-play-ready.json'
        if ready_path.exists():
            raise ValueError('Stale readiness receipt exists before a fresh launch')
        row = {'profile': profile, 'ordinary_windows_launch': 'FAIL', 'workbench_readiness': 'NOT RUN',
            'natural_retirement': 'NOT RUN', 'water_controls': 'NOT RUN',
            'scope': 'Extracted 000PLAY.bat -Smoke with original readiness producer'}
        try:
            arguments = ['-Smoke', '-Workers', '1']
            default_route = profile == manifest['default_profile']
            if not default_route:
                arguments += ['-Profile', profile]
            row['default_profile_route'] = default_route
            row['requested_workers_control'] = 1
            row['process'] = run_owned(batch_command(extracted, '000PLAY.bat', *arguments),
                extracted, folder / 'ordinary-play.log', 300)
            if row['process']['status'] != 'PASS':
                raise RuntimeError('Ordinary packaged process failed; see retained process log')
            row['ordinary_windows_launch'] = 'PASS'
            ready = read_json(ready_path)
            validate_ready(ready, arm['source'])
            row.update(readiness=ready, workbench_readiness='PASS', natural_retirement='PASS', status='PASS')
        except Exception as error:
            row.update(error=type(error).__name__ + ': ' + str(error), status='FAIL')
        finally:
            logs = extracted / 'logs'
            if logs.exists():
                shutil.copytree(logs, folder / 'application-logs')
            if ready_path.exists():
                # Preserve the emitted receipt before clearing only that mutable
                # output, so the next profile cannot consume a stale success.
                ready_path.unlink()
            write_json(folder / 'launch.json', row)
            results.append(row)
    return {'status': 'PASS' if all(item['status'] == 'PASS' for item in results) else 'FAIL',
        'profiles': results, 'supplemental_benchmark': 'NOT RUN',
        'original_formal_qualification': 'NOT RUN', 'physical_owner_performance': 'NOT RUN',
        'merge_authorized': False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--request', type=Path, required=True)
    parser.add_argument('--arm', choices=['accepted-main', 'published-B', 'selected-007'], required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--stage', choices=['acquire', 'integrity', 'launch'], required=True)
    args = parser.parse_args()
    args.output = args.output.resolve()
    args.output.mkdir(parents=True, exist_ok=True)
    config = request(args.request)
    stage_file = {'acquire': 'A-acquisition.json', 'integrity': 'B-integrity.json', 'launch': 'C-launch.json'}[args.stage]
    receipt_path = args.output / 'receipts' / stage_file
    if receipt_path.exists():
        raise ValueError('Preserve prior receipt; use a new output directory')
    receipt = {'status': 'FAIL', 'stage': args.stage, 'arm': args.arm, 'merge_authorized': False,
        'physical_acceptance': False, 'original_gate_acceptance': False}
    try:
        receipt.update(globals()[args.stage](config, args.arm, args.output))
    except Exception as error:
        receipt['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        write_json(receipt_path, receipt)
        print(json.dumps(receipt, indent=2))
    return 0 if receipt['status'] == 'PASS' else 1


if __name__ == '__main__':
    raise SystemExit(main())
