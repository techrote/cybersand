"""Admit only the deliberately requested focused Draft/HOLD campaign."""
# Admit source caches before importing any repository helper. -B prevents new
# bytecode but does not prevent Python from executing an existing stale cache.
import os as _bootstrap_os
import sys as _bootstrap_sys
_bootstrap_sys.dont_write_bytecode = True
_bootstrap_sys.pycache_prefix = None
_bootstrap_os.environ.pop('PYTHONPYCACHEPREFIX', None)
_bootstrap_os.environ['PYTHONDONTWRITEBYTECODE'] = '1'
_bootstrap_source = _bootstrap_os.path.abspath(_bootstrap_os.path.join(_bootstrap_os.path.dirname(__file__), '../..'))
for _bootstrap_part in ('tools', 'godot'):
    for _bootstrap_directory, _bootstrap_dirs, _bootstrap_files in _bootstrap_os.walk(
            _bootstrap_os.path.join(_bootstrap_source, _bootstrap_part)):
        if any(_bootstrap_os.path.islink(_bootstrap_os.path.join(_bootstrap_directory, name))
               or getattr(_bootstrap_os.path, 'isjunction', lambda _path: False)(
                   _bootstrap_os.path.join(_bootstrap_directory, name))
               for name in (*_bootstrap_dirs, *_bootstrap_files)):
            raise RuntimeError('Linked source entry before helper imports: ' + _bootstrap_directory)
        if any(name.lower().endswith('.pyc') for name in _bootstrap_files):
            raise RuntimeError('Untracked executable Python cache before helper imports: ' + _bootstrap_directory)

import argparse
import importlib.util
import json
import os
from pathlib import Path
import re
import stat
import sys
import zipfile
from support import BASE_SOURCE, ROOT, common, require

REQUEST = '.github/objectshard-resilience-run.json'
BRANCH = 'integration/objectshard-m4-convergence-20261129'
REPOSITORY_ID = 1350077435


def validate(value):
    require(value.get('schema') == 'objectshard-m4-resilience-campaign-v1'
            and type(value.get('request_sequence')) is int and value['request_sequence'] > 0
            and value.get('runtime_publication') is False and value.get('merge_authorized') is False
            and value.get('full_integrated_qualification') == 'deferred until owner physical retest',
            'Unknown or expanded resilience request')
    if value.get('phase') == 'build':
        require(value.get('runtime_source') is None and value.get('retained_runtime') is None,
                'Fresh builds cannot borrow retained runtime identity')
    else:
        require(value.get('phase') == 'retained' and isinstance(value.get('runtime_source'), str)
                and re.fullmatch(r'[0-9a-f]{40}', value['runtime_source']), 'Unknown runtime selection')
        retained = value.get('retained_runtime', {})
        require(set(retained) == {'source_tree', 'run_id', 'run_attempt', 'artifacts'}
                and isinstance(retained['source_tree'], str)
                and re.fullmatch(r'[0-9a-f]{40}', retained['source_tree'])
                and all(type(retained[key]) is int and retained[key] > 0 for key in ('run_id', 'run_attempt'))
                and isinstance(retained['artifacts'], dict) and set(retained['artifacts']) == {'linux', 'windows'},
                'Incomplete retained runtime source or platform pins')
        for platform, artifact in retained['artifacts'].items():
            require(set(artifact) == {'id', 'job_id', 'name', 'sha256'}
                    and all(type(artifact[key]) is int and artifact[key] > 0 for key in ('id', 'job_id'))
                    and artifact['name'] == f"objectshard-resilience-runtime-{platform}-{retained['run_id']}-{retained['run_attempt']}"
                    and isinstance(artifact['sha256'], str) and re.fullmatch(r'[0-9a-f]{64}', artifact['sha256']),
                    'Incomplete or substituted original runtime artifact pin')
    return value


def validate_provider(value, platform, metadata):
    validate(value)
    require(value['phase'] == 'retained' and platform in ('linux', 'windows'), 'No retained platform requested')
    retained = value['retained_runtime']; pin = retained['artifacts'][platform]
    provider_run = metadata.get('workflow_run', {})
    require(metadata.get('id') == pin['id'] and metadata.get('name') == pin['name']
            and metadata.get('expired') is False and metadata.get('digest') == 'sha256:' + pin['sha256']
            and type(metadata.get('size_in_bytes')) is int and 0 < metadata['size_in_bytes'] <= 32 * 1024**2
            and provider_run.get('id') == retained['run_id'] and provider_run.get('head_sha') == value['runtime_source']
            and provider_run.get('head_branch') == BRANCH
            and provider_run.get('repository_id') == REPOSITORY_ID
            and provider_run.get('head_repository_id') == REPOSITORY_ID,
            'Retained runtime provider identity differs from committed pins')
    return pin


def validate_original_job(value, platform, job):
    validate(value)
    retained = value['retained_runtime']; pin = retained['artifacts'][platform]
    # The original workflow failed in later packaging. Only these explicitly
    # pinned successful build jobs are admitted; no whole-run success is claimed.
    require(job.get('id') == pin['job_id'] and job.get('name') == 'Exact candidate runtime ' + platform
            and job.get('run_id') == retained['run_id'] and job.get('run_attempt') == retained['run_attempt']
            and job.get('head_sha') == value['runtime_source'] and job.get('status') == 'completed'
            and job.get('conclusion') == 'success', 'Original runtime job identity or success differs')
    return job


def restore_runtime(value, platform, output, *, source=ROOT, existing_archive=None, metadata=None, job=None):
    """Retain original bytes and bind successor inputs with the unchanged reader."""
    validate(value)
    require(value['phase'] == 'retained' and platform in ('linux', 'windows') and not output.exists(),
            'Use a fresh retained runtime destination')
    retained = value['retained_runtime']; pin = retained['artifacts'][platform]
    source_identity = common.source_identity(source)
    common.git(source, 'merge-base', '--is-ancestor', value['runtime_source'], source_identity['source_commit'])
    require(common.git(source, 'rev-parse', value['runtime_source'] + '^{tree}').decode().strip() == retained['source_tree'],
            'Original retained source tree differs')
    # Reuse the bounded read-only GitHub client, which strips the repository
    # token from storage redirects. Native/dependency readers remain unchanged.
    archive = existing_archive or output.parent / (output.name + '-original.zip')
    if existing_archive is None:
        require(os.environ.get('GH_TOKEN'), 'Job-scoped artifact read token required')
        sys.path.insert(0, str(ROOT / 'tools/ci'))
        spec = importlib.util.spec_from_file_location('_resilience_artifact_transport',
                                                    ROOT / 'tools/ci/performance_history.py')
        transport = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(transport)
        api = transport.GitHub(os.environ['GH_TOKEN'], timeout=180)
        endpoint = '/repos/techrote/cybersand/actions/'
        job = api.json(endpoint + 'jobs/' + str(pin['job_id']))
        validate_original_job(value, platform, job)
        metadata = api.json(endpoint + 'artifacts/' + str(pin['id']))
        validate_provider(value, platform, metadata)
        raw = api.request(endpoint + 'artifacts/' + str(pin['id']) + '/zip', limit=32 * 1024**2)
        archive.parent.mkdir(parents=True, exist_ok=True)
        with archive.open('xb') as stream: stream.write(raw)
    validate_original_job(value, platform, job or {})
    validate_provider(value, platform, metadata or {})
    require(common.digest(archive) == pin['sha256'] and archive.stat().st_size == metadata['size_in_bytes'],
            'Retained runtime archive bytes differ from provider custody')
    expected = {'godot-cpp.log', *(f'runtime/{name}' for name in
                ('GODOT-CPP-BUILD.sh', 'GODOT-CPP-BUILD.log', 'GODOT-CPP-CXX.sh',
                 'GODOT-CPP-DEPENDENCY.json', 'PUBPRES-RUNTIME.json', 'build.log',
                 Path(common.NATIVE[platform]).name))}
    with zipfile.ZipFile(archive) as bundle:
        rows = bundle.infolist()
        require(len(rows) == len(expected) and {row.filename for row in rows} == expected
                and all(not row.is_dir() and not stat.S_ISLNK(row.external_attr >> 16)
                        and row.file_size <= 32 * 1024**2 for row in rows)
                and sum(row.file_size for row in rows) <= 64 * 1024**2,
                'Retained runtime archive inventory differs')
        require(bundle.testzip() is None, 'Original runtime archive CRC differs')
        output.mkdir(parents=True)
        for name in sorted(expected):
            target = output / name
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open('xb') as stream: stream.write(bundle.read(name))
        extraction = {'members': len(rows), 'uncompressed_bytes': sum(row.file_size for row in rows),
                      'crc_checked': True, 'exact_eight_file_inventory': True}
    original, checked = common.runtime_record(source, output / 'runtime', platform)
    require(original['source_commit'] == value['runtime_source'] and original['source_tree'] == retained['source_tree'],
            'Retained build receipt differs from pinned original source')
    receipt = {'schema': 'objectshard-resilience-retained-native-v1', 'status': 'passed',
               'application': source_identity, 'original_build': {'source_commit': original['source_commit'],
               'source_tree': original['source_tree']}, 'platform': platform, 'provider': metadata,
               'original_job': job, 'archive_sha256': common.digest(archive), 'extraction': extraction,
               'original_receipt_sha256': checked['manifest_sha256'], 'runtime_sha256': checked['binary_sha256'],
               'application_binding': checked['application_binding'],
               'scope': 'Original provider-bound runtime reused only across identical complete native/build inputs; '
                        'new application focused and extracted qualification must execute separately.'}
    common.write_json(output / 'runtime/RETAINED-ARTIFACT.json', receipt)
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--platform', choices=('linux', 'windows'))
    parser.add_argument('--restore-runtime', type=Path)
    args = parser.parse_args()
    source = common.admit_source(ROOT)
    require(source['source_commit'] == os.environ['GITHUB_SHA'] and os.environ['GITHUB_REF'] ==
            'refs/heads/' + BRANCH, 'Unexpected source or branch')
    common.git(ROOT, 'merge-base', '--is-ancestor', BASE_SOURCE, source['source_commit'])
    raw = common.git(ROOT, 'show', 'HEAD:' + REQUEST)
    require((ROOT / REQUEST).read_bytes() == raw, 'Campaign request differs from exact committed bytes')
    value = validate(json.loads(raw))
    if args.restore_runtime is not None:
        require(args.platform is not None, 'Select the retained runtime platform')
        restored = restore_runtime(value, args.platform, args.restore_runtime.resolve())
        print(json.dumps({'application': restored['application'], 'original_build': restored['original_build'],
                          'runtime_sha256': restored['runtime_sha256'], 'status': restored['status']}))
    if os.environ.get('GITHUB_OUTPUT'):
        with open(os.environ['GITHUB_OUTPUT'], 'a', encoding='utf-8') as stream:
            stream.write('phase=' + value['phase'] + '\n')
    print(json.dumps({'source': source, 'request': value, 'full_ci_claimed': False}))


if __name__ == '__main__': main()
