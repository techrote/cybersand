#!/usr/bin/env python3
"""Authenticate and selectively retain the original927 palette backend cohorts.

This is a read-only custody operation. It neither executes a replacement fixture
nor changes a provider conclusion. The entire ZIP and every member are hashed;
large source/cache payloads remain in the authenticated original provider object.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import urllib.error
import urllib.parse
import urllib.request
import zipfile

REPOSITORY = 'techrote/cybersand'
SOURCE = '927cc44c46c9cfacd5017806d0f2bb51ea079a15'
TREE = 'd0a089b2f2d914bfb599963705f94f2f4524bb14'
RUN = 48416695554
ATTEMPT = 1
ORIGINALS = (
    {'cohort': 'linux-visual-0', 'platform': 'linux', 'group': 'visual', 'shard': 0,
     'artifact': 16339059177, 'job': 148707212542, 'bytes': 1271238625,
     'sha256': '7051bd63bc343ee3a4e5856b1d6bb49ba5e0f19f9388685eb80aae9db2bdb9c5'},
    {'cohort': 'linux-visual-1', 'platform': 'linux', 'group': 'visual', 'shard': 1,
     'artifact': 16341531980, 'job': 148707212552, 'bytes': 1296798732,
     'sha256': '075492e34b14fb1bf6f2744e750c86ca527099ae5b9a58aa1021d0127d1db555'},
    {'cohort': 'linux-main-cache-0', 'platform': 'linux', 'group': 'main-cache', 'shard': 0,
     'artifact': 16341472579, 'job': 148707212544, 'bytes': 1272183413,
     'sha256': 'dc44e5e9733ae06cbdfdeea8a5324c5e7ba996e57641cccadd136a65c10e9a1f'},
    {'cohort': 'win32-visual-0', 'platform': 'win32', 'group': 'visual', 'shard': 0,
     'artifact': 16340048712, 'job': 148707212533, 'bytes': 1269281961,
     'sha256': 'd798e2dbf093a29b7e263e5ff27f88f832b633e8d66dce7c18b5d0a91bc50342'},
    {'cohort': 'win32-visual-1', 'platform': 'win32', 'group': 'visual', 'shard': 1,
     'artifact': 16340173554, 'job': 148707212515, 'bytes': 1276841512,
     'sha256': '0d1ace1e603c60389be10a9d541e1b63aea41331fc3395c92f8d2f6a9acb97fb'},
    {'cohort': 'win32-main-cache-0', 'platform': 'win32', 'group': 'main-cache', 'shard': 0,
     'artifact': 16340966197, 'job': 148707212511, 'bytes': 1268852715,
     'sha256': '61f28cdb491cad7b27e71bf32f370c7fceaa907068fd198570f09e380598bc14'},
)
CASE_NAMES = {'main-cold', 'main-warm', 'compile-guard', 'bounded-oracle', 'material-render',
              'vapour-render', 'water-render', 'water-integration', 'atlas-baseline-full',
              'atlas-candidate-full', 'atlas-candidate-bounded'}
MAX_SELECTED_BYTES = 400 * 1024 * 1024


def require(condition, message):
    if not condition:
        raise ValueError(message)


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n', encoding='utf-8')


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def api(route, binary=False):
    require(route.startswith('repos/' + REPOSITORY + '/'), 'Unregistered API repository')
    token = os.environ.get('GH_TOKEN')
    require(bool(token), 'An authenticated read-only provider token is required')
    request = urllib.request.Request('https://api.github.com/' + route,
        headers={'Authorization': 'Bearer ' + token, 'Accept': 'application/vnd.github+json',
                 'X-GitHub-Api-Version': '2022-11-28'})
    try:
        response = urllib.request.build_opener(NoRedirect).open(request, timeout=90)
    except urllib.error.HTTPError as error:
        require(binary and error.code in (301, 302, 303, 307, 308), 'Provider read failed')
        location = error.headers.get('Location', '')
        require(urllib.parse.urlparse(location).scheme == 'https', 'Unsafe provider redirect')
        # Deliberately create a new unauthenticated request; never forward the
        # GitHub token to the provider's temporary artifact/log storage host.
        response = urllib.request.urlopen(location, timeout=90)
    if binary:
        return response
    with response:
        return json.load(response)


def member_name(info):
    name = info.filename
    path = PurePosixPath(name)
    require(bool(name) and not path.is_absolute() and '..' not in path.parts
            and '\\' not in name and ':' not in name and '\x00' not in name,
            'Unsafe original ZIP member')
    require(not stat.S_ISLNK(info.external_attr >> 16) and not info.flag_bits & 1,
            'Original archive contains a symlink or encrypted member')
    return name


def selected(name):
    parts = PurePosixPath(name).parts
    if any('cache' in part.lower() for part in parts):
        return False
    if len(parts) == 1:
        return name.endswith(('.json', '.log', '.txt', '.md'))
    # The original workflow uploads EVIDENCE_DIR, while the runner receives
    # EVIDENCE_DIR/qualification. Keep that exact original directory prefix.
    if parts[0] != 'qualification':
        return False
    return (len(parts) == 2 and name.endswith(('.json', '.log', '.txt', '.md'))
            or parts[1] == 'source-inputs' or parts[1] in CASE_NAMES)


def extract(archive_path, output):
    manifest = []
    with zipfile.ZipFile(archive_path) as archive:
        infos = archive.infolist()
        names = [member_name(info) for info in infos]
        require(len(names) == len(set(names)), 'Duplicate original ZIP members')
        require(sum(info.file_size for info in infos if not info.is_dir() and selected(info.filename))
                <= MAX_SELECTED_BYTES, 'Selected original evidence exceeds bounded volume')
        for info in infos:
            if info.is_dir():
                continue
            keep = selected(info.filename)
            destination = output / info.filename
            if keep:
                destination.parent.mkdir(parents=True, exist_ok=True)
            digest = hashlib.sha256()
            count = 0
            with archive.open(info) as member:
                target = destination.open('xb') if keep else None
                try:
                    while data := member.read(1024 * 1024):
                        digest.update(data); count += len(data)
                        if target:
                            target.write(data)
                finally:
                    if target:
                        target.close()
            require(count == info.file_size, 'Original member length mismatch')
            manifest.append({'path': info.filename, 'bytes': count, 'sha256': digest.hexdigest(),
                             'crc32': f'{info.CRC:08x}', 'retained': keep})
    return manifest


def source_archive_digest():
    require(subprocess.check_output(['git', 'rev-parse', SOURCE + '^{tree}'], text=True).strip() == TREE,
            'Independent927 source tree differs')
    digest = hashlib.sha256()
    with subprocess.Popen(['git', '-c', 'core.autocrlf=false', '-c', 'core.eol=lf',
                           'archive', '--format=tar', SOURCE], stdout=subprocess.PIPE,
                          env=os.environ | {'GIT_LFS_SKIP_SMUDGE': '1'}) as child:
        while data := child.stdout.read(1024 * 1024):
            digest.update(data)
        require(child.wait(timeout=300) == 0, 'Independent source archive failed')
    return digest.hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--cohort', choices=[item['cohort'] for item in ORIGINALS], required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    run = api(f'repos/{REPOSITORY}/actions/runs/{RUN}/attempts/{ATTEMPT}')
    require(run['id'] == RUN and run['run_attempt'] == ATTEMPT and run['head_sha'] == SOURCE
            and run['status'] == 'completed' and run['conclusion'] == 'success', 'Original run identity differs')
    write(args.output / 'original-run.json', run)
    source_digest = source_archive_digest()
    rows = []
    for expected in [item for item in ORIGINALS if item['cohort'] == args.cohort]:
        artifact = api(f"repos/{REPOSITORY}/actions/artifacts/{expected['artifact']}")
        require(artifact['id'] == expected['artifact'] and artifact['workflow_run']['id'] == RUN
                and artifact['workflow_run']['head_sha'] == SOURCE and artifact['expired'] is False
                and artifact['size_in_bytes'] == expected['bytes']
                and artifact['digest'] == 'sha256:' + expected['sha256']
                and artifact['name'] == f"palette-shader-cohort-{expected['platform']}-{expected['group']}-{expected['shard']}-{RUN}-{ATTEMPT}",
                'Original artifact identity differs')
        job = api(f"repos/{REPOSITORY}/actions/jobs/{expected['job']}")
        require(job['id'] == expected['job'] and job['run_id'] == RUN
                and job['run_attempt'] == ATTEMPT and job['head_sha'] == SOURCE
                and job['status'] == 'completed' and job['conclusion'] == 'success', 'Original producer differs')
        destination = args.output / f"original-{expected['artifact']}"
        destination.mkdir()
        write(destination / 'provider-artifact.json', artifact)
        write(destination / 'provider-job.json', job)
        with api(f"repos/{REPOSITORY}/actions/jobs/{expected['job']}/logs", binary=True) as response:
            log = response.read()
        require(str(expected['artifact']).encode() in log and expected['sha256'].encode() in log,
                'Original producer log does not bind artifact and digest')
        (destination / 'provider-job.log').write_bytes(log)
        archive_path = args.output / f"original-{expected['artifact']}.zip"
        digest = hashlib.sha256(); size = 0
        with api(f"repos/{REPOSITORY}/actions/artifacts/{expected['artifact']}/zip", binary=True) as response, archive_path.open('xb') as target:
            while data := response.read(1024 * 1024):
                target.write(data); digest.update(data); size += len(data)
                require(size <= expected['bytes'], 'Original artifact exceeded registered size')
        require(size == expected['bytes'] and digest.hexdigest() == expected['sha256'],
                'Original archive hash/size mismatch')
        manifest = extract(archive_path, destination)
        write(destination / 'complete-original-member-manifest.json', manifest)
        report = json.loads((destination / 'qualification/qualification.json').read_text())
        require(report['source_commit'] == SOURCE and report['source_tree'] == TREE
                and str(report['run_id']) == str(RUN) and int(report['run_attempt']) == ATTEMPT
                and report['platform'] == expected['platform'] and report['group'] == expected['group']
                and report['shard_index'] == expected['shard'] and report['status'] == 'passed'
                and report['source_archive_sha256'] == source_digest, 'Original case/source identity differs')
        source_member = [row for row in manifest if row['path'] == 'qualification/executed-source.tar']
        require(len(source_member) == 1 and source_member[0]['sha256'] == source_digest,
                'Original archived source differs from independently reconstructed927')
        rows.append(expected | {'members': len(manifest), 'retained_members': sum(row['retained'] for row in manifest),
                                 'source_archive_sha256': source_digest, 'provider_conclusion': 'success'})
        write(destination / 'authenticated-extraction-receipt.json', rows[-1])
        archive_path.unlink()
    write(args.output / 'extraction-receipt.json', {'schema': 'completion005-original927-palette-extraction-v1',
          'application_source': SOURCE, 'application_tree': TREE,
          'observer_source': subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip(),
          'original_run': RUN, 'original_attempt': ATTEMPT, 'originals': rows,
          'status': 'authenticated-extraction-only', 'qualification_status': 'provider-PASS retained; independent replay remains separate'})
    print(json.dumps({'status': 'authenticated-extraction-only', 'originals': rows}))


if __name__ == '__main__':
    main()
