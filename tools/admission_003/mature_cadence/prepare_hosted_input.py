"""Prepare separately owned hosted inputs; default/--help starts no processes.

No engine extraction, version probe, import, Case or diagnostic is run here.
"""
from __future__ import annotations
import argparse
import datetime as dt
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from unittest.mock import patch
import zipfile
import run_diagnostic as c
from isolated_processes import IsolatedPopen

ENGINE_URL = 'https://github.com/godotengine/godot-builds/releases/download/4.7-stable/Godot_v4.7-stable_win64.exe.zip'
ENGINE_SIZE = 83764371
ENGINE_SHA512 = ('41645a908eb3181d6f2d1201ed7b6d6f095f6a23aaed8903d5d255277cc8d142814f3e'
                 '6817f865b3cac142c39b8aff99280091d3bbdaa301517730b3ba0522b9')
REPO = 'repos/techrote/cybersand'


def child_env(base=None):
    source = os.environ if base is None else base
    # Inherited Git index/common/object paths can redirect writes despite -C.
    env = {k: v for k, v in source.items()
           if not k.upper().startswith(('CYBERSAND_', 'ARCHITECTURE_', 'MEGAFLORA_', 'GODOT_', 'GIT_'))}
    env.update(PYTHONDONTWRITEBYTECODE='1', PYTHONUTF8='1', PYTHONIOENCODING='utf-8', GIT_LFS_SKIP_SMUDGE='1')
    return env


def validate_paths(setup, controller_output, runner_temp):
    root = Path(runner_temp).resolve();setup = Path(setup).absolute();controller_output = Path(controller_output).absolute()
    for path in (setup, controller_output):
        c.require(path.resolve() == path and path.is_relative_to(root) and path != root and not path.exists(),
                  'Setup/controller paths must be new, non-aliased descendants of RUNNER_TEMP')
        c.require(not path.is_relative_to(c.APPARATUS) and not c.APPARATUS.is_relative_to(path), 'Output overlaps apparatus checkout')
    c.require(not setup.is_relative_to(controller_output) and not controller_output.is_relative_to(setup), 'Setup and controller outputs must be separate')
    return setup, controller_output


def deadline_value(value):
    deadline = dt.datetime.fromisoformat(value.replace('Z', '+00:00'))
    c.require(deadline.tzinfo is not None, 'Timezone-bound enclosing deadline required')
    seconds = (deadline - dt.datetime.now(dt.timezone.utc)).total_seconds()
    c.require(0 < seconds <= 3600, 'Enclosing sixty-minute deadline expired/invalid')
    return deadline


def run(command, deadline, *, stdout_path=None, allowance=300):
    remaining = (deadline - dt.datetime.now(dt.timezone.utc)).total_seconds()
    c.require(remaining > 0, 'Preparation deadline exhausted')
    timeout = min(allowance, remaining)
    if stdout_path is None:
        result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=timeout, env=child_env())
    else:
        with Path(stdout_path).open('xb') as stream:
            result = subprocess.run(command, stdout=stream, stderr=subprocess.PIPE, timeout=timeout, env=child_env())
    # Child stderr may contain service URLs. Do not print/store it or credentials.
    c.require(result.returncode == 0, 'Preparation command failed (exit ' + str(result.returncode) + ')')


def apparatus_identity():
    commit = c.git(c.APPARATUS, 'rev-parse', 'HEAD').decode().strip()
    tree = c.git(c.APPARATUS, 'rev-parse', 'HEAD^{tree}').decode().strip()
    c.require(re.fullmatch('[0-9a-f]{40}', commit) and re.fullmatch('[0-9a-f]{40}', tree) and commit != c.SOURCE,
              'Separately committed actual apparatus identity required')
    prefix = c.HERE.relative_to(c.APPARATUS).as_posix()
    members = c.git(c.APPARATUS, 'ls-files', '-z', '--', prefix).split(b'\0')
    files = {}
    for member in members:
        if not member:continue
        path = c.APPARATUS / member.decode('utf-8');relative = path.relative_to(c.HERE).as_posix()
        c.require(path.resolve() == path.absolute() and path.is_file() and not path.is_symlink(), 'Apparatus member absent/aliased')
        files[relative] = c.sha(path)
    c.require(c.REQUIRED_APPARATUS | {'prepare_hosted_input.py', 'test_prepare_input.py'} <= set(files), 'Committed helper inventory incomplete')
    identity = {'apparatus_commit': commit, 'apparatus_tree': tree, 'apparatus_files': files}
    observed = c.apparatus_snapshot(identity)
    c.require(observed['matched'], 'Apparatus committed-byte check failed')
    return identity, observed


def clone_measured(setup, deadline):
    destination = setup / 'measured-K'
    run(['git', 'clone', '--shared', '--no-checkout', '--', str(c.APPARATUS), str(destination)], deadline)
    run(['git', '-C', str(destination), 'config', '--local', 'core.longpaths', 'true'], deadline)
    run(['git', '-C', str(destination), 'lfs', 'install', '--local'], deadline)
    run(['git', '-C', str(destination), 'checkout', '--detach', c.SOURCE], deadline)
    c.require(c.git(destination, 'rev-parse', 'HEAD').decode().strip() == c.SOURCE
              and c.git(destination, 'rev-parse', 'HEAD^{tree}').decode().strip() == c.TREE, 'Fresh measured clone identity differs')
    return destination


def acquire_artifact(kind, setup, deadline):
    artifact_id, _size, _digest = c.ARTIFACTS[kind]
    folder = setup / 'producer-artifacts' / kind;folder.mkdir(parents=True)
    metadata = folder / 'artifact-api.json';archive = folder / 'artifact-original.zip'
    endpoint = REPO + '/actions/artifacts/' + str(artifact_id)
    run(['gh', 'api', endpoint, '--allow-escape-sequences'], deadline, stdout_path=metadata)
    run(['gh', 'api', endpoint + '/zip', '--allow-escape-sequences'], deadline, stdout_path=archive)
    item = {'path': str(archive), 'metadata': str(metadata), 'metadata_sha256': c.sha(metadata)}
    # The controller's unchanged authentication orders API identity, ZIP size/hash
    # and CRC before any payload parsing/extraction.
    extracted = folder / 'extracted';api = c.verify_artifact(kind, item, extracted)
    return item, extracted, {'artifact_id': artifact_id, 'metadata_sha256': item['metadata_sha256'],
                            'archive_sha256': c.sha(archive), 'bytes': archive.stat().st_size,
                            'api_digest': api['digest'], 'zip_crc_checked': True}


def materialize(source, native, rapier, setup):
    api = c.load_original_modules(source)
    identity = importlib.import_module('native_candidate_identity')
    c.require(Path(identity.__file__).resolve() == (source / 'tools/ci/native_candidate_identity.py').resolve(), 'Native verifier loaded from wrong source')
    native_identity = identity.verify(source, native)
    c.require(native_identity['sha256'] == c.PINS[c.NATIVE], 'Native candidate differs from selected pinned runtime')
    target = source / c.NATIVE
    c.require(target.is_file() and not target.is_symlink() and target.resolve() == target.absolute(), 'Native destination is not owned regular input')
    shutil.copyfile(native / Path(c.NATIVE).name, target)
    installed = api.lfs.install(source, [c.RAPIER], [c.RAPIER], c.SOURCE, c.PRODUCER_RUN, 1,
                                rapier, setup / 'rapier-installation.json', allowance_seconds=300)
    c.require(installed.get('status') == 'passed', 'Original Rapier installation did not pass')
    result = c.verify_runtime_original(api, source, native, rapier)
    tracked = c.source_snapshot(source)  # Clean K and materialized 659/8643 required.
    return api, result, tracked


def acquire_engine(setup, deadline, api):
    c.require(api.windows.GODOT_SHA512 == ENGINE_SHA512 and api.windows.GODOT_VERSION == '4.7.stable.official.5b4e0cb0f', 'Original engine pin differs')
    archive = setup / 'Godot_v4.7-stable_win64.exe.zip'
    run(['curl.exe', '--fail', '--location', '--retry', '3', '--connect-timeout', '60', '--max-time', '1200',
         '--output', str(archive), ENGINE_URL], deadline, allowance=1230)
    with archive.open('rb') as stream:digest = hashlib.file_digest(stream, 'sha512').hexdigest()
    c.require(archive.stat().st_size == ENGINE_SIZE and digest == ENGINE_SHA512, 'Official engine archive size/hash differs')
    with zipfile.ZipFile(archive) as bundle:c.require(bundle.testzip() is None, 'Official engine ZIP CRC failed')
    return archive, {'url': ENGINE_URL, 'bytes': ENGINE_SIZE, 'sha512': digest, 'zip_crc_checked': True,
                     'engine_extracted_or_executed': False}


def prepare(args):
    c.require(sys.platform == 'win32', 'Actual Windows hosted setup required')
    run_id = os.environ.get('GITHUB_RUN_ID', '');attempt = os.environ.get('GITHUB_RUN_ATTEMPT', '')
    c.require(re.fullmatch('[1-9][0-9]*', run_id) and re.fullmatch('[1-9][0-9]*', attempt), 'Actual hosted run/attempt required')
    c.require(os.environ.get('RUNNER_TEMP'), 'Actual RUNNER_TEMP required')
    deadline = deadline_value(args.deadline_utc)
    setup, controller_output = validate_paths(args.setup_root, args.controller_output, os.environ['RUNNER_TEMP'])
    setup.mkdir(parents=True);adapter = IsolatedPopen(setup, subprocess.Popen)
    report = {'schema': 'cybersand.mature-cadence.hosted-preparation.v1', 'status': 'preparing', 'errors': [],
              'actual_run_id': run_id, 'actual_run_attempt': attempt, 'controller_output': str(controller_output),
              'engine_calls': 0, 'application_admission_credit': False, 'disposition': 'Experimental / Draft / HOLD'}
    identity = None
    def forward(*a, **kw):
        kw['env'] = child_env(kw.get('env'));return adapter(*a, **kw)
    try:
        with patch.object(subprocess, 'Popen', new=forward):
            identity, report['apparatus_before'] = apparatus_identity()
            source = clone_measured(setup, deadline);report['source_root'] = str(source)
            artifacts = {};extracted = {};report['artifacts'] = {}
            for kind in c.ARTIFACTS:
                artifacts[kind], extracted[kind], report['artifacts'][kind] = acquire_artifact(kind, setup, deadline)
            api, report['runtime_identity'], tracked = materialize(source, extracted['native'], extracted['rapier'], setup)
            report['tracked_source_and_runtime'] = tracked
            archive, report['engine_archive'] = acquire_engine(setup, deadline, api)
            data = {'schema': 'cybersand.mature-cadence.controller-input.v1', 'source_commit': c.SOURCE, 'source_tree': c.TREE,
                    'producer_run': c.PRODUCER_RUN, 'producer_attempt': 1, 'actual_run_id': run_id, 'actual_run_attempt': attempt,
                    **identity, 'source_inputs': {c.SCRIPT: c.FIXTURE, c.RECIPE: c.RECIPE_SHA}, 'artifacts': artifacts,
                    'godot_archive': {'path': str(archive)}, 'execution_seconds': 3300,
                    'enclosing_deadline_utc': deadline.isoformat()}
            c.validate_request(data)
            path = setup / 'controller-input.json';c.save(path, data)
            report.update(input=str(path), input_sha256=c.sha(path), status='passed')
            (setup / 'controller-input.sha256').write_text(report['input_sha256'] + '\n', encoding='ascii')
    except Exception as error:
        report['status'] = 'failed';report['errors'].append(type(error).__name__ + ': ' + str(error))
    finally:
        if identity is not None:
            with patch.object(subprocess, 'Popen', new=forward):report['apparatus_after'] = c.apparatus_snapshot(identity)
            if not report['apparatus_after']['matched']:report['status'] = 'failed';report['errors'].append('Apparatus changed during setup')
        report['process_environment_observer_errors'] = adapter.diagnostic_errors
        if adapter.diagnostic_errors:report['status'] = 'failed'
        c.save(setup / 'prepare-result.json', report)
    # This small machine-readable result contains no environment or service output.
    print(json.dumps({k: report[k] for k in ('status', 'controller_output', 'source_root', 'input', 'input_sha256') if k in report}))
    return int(report['status'] != 'passed')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--prepare', action='store_true');parser.add_argument('--setup-root', type=Path)
    parser.add_argument('--controller-output', type=Path);parser.add_argument('--deadline-utc')
    args = parser.parse_args(argv)
    if not args.prepare:
        print(json.dumps({'status': 'source-plan-only', 'engine_calls': 0, 'network_calls': 0, 'disposition': 'Experimental / Draft / HOLD'}));return 0
    c.require(args.setup_root and args.controller_output and args.deadline_utc, 'Explicit new paths and enclosing UTC deadline required')
    return prepare(args)


if __name__ == '__main__':
    raise SystemExit(main())
