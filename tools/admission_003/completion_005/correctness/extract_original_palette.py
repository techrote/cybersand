#!/usr/bin/env python3
"""Authenticate and selectively retain the two original Q Linux backend artifacts.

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
SOURCE = '3be9720fdae430086f5cc2b96c4241f6fa57e5d5'
TREE = '20ab9a6ac9f48d7e437bf476e2f62f9fd65105f0'
RUN = 48310005084
ATTEMPT = 1
ORIGINALS = (
    {'artifact': 16288886428, 'job': 148326268936, 'shard': 0, 'bytes': 1271236420,
     'sha256': 'abbb5a6ef0cd8c353ace1fc21a3dda4c8aec440ccf0ede1a586c769ee7bca913'},
    {'artifact': 16289660283, 'job': 148326268942, 'shard': 1, 'bytes': 1296399532,
     'sha256': 'a03165f82341d8a0a73db352feb9831398c86409032bc207750cc99c7e27e46f'},
)
CASE_NAMES = {'compile-guard', 'bounded-oracle', 'material-render', 'vapour-render',
              'water-render', 'water-integration', 'atlas-baseline-full', 'atlas-candidate-full'}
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
            'Independent Q source tree differs')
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
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    run = api(f'repos/{REPOSITORY}/actions/runs/{RUN}/attempts/{ATTEMPT}')
    require(run['id'] == RUN and run['run_attempt'] == ATTEMPT and run['head_sha'] == SOURCE
            and run['status'] == 'completed' and run['conclusion'] == 'failure', 'Original run identity differs')
    write(args.output / 'original-run.json', run)
    source_digest = source_archive_digest()
    rows = []
    for expected in ORIGINALS:
        artifact = api(f"repos/{REPOSITORY}/actions/artifacts/{expected['artifact']}")
        require(artifact['id'] == expected['artifact'] and artifact['workflow_run']['id'] == RUN
                and artifact['workflow_run']['head_sha'] == SOURCE and artifact['expired'] is False
                and artifact['size_in_bytes'] == expected['bytes']
                and artifact['digest'] == 'sha256:' + expected['sha256']
                and artifact['name'] == f"palette-shader-cohort-linux-visual-{expected['shard']}-{RUN}-{ATTEMPT}",
                'Original artifact identity differs')
        job = api(f"repos/{REPOSITORY}/actions/jobs/{expected['job']}")
        require(job['id'] == expected['job'] and job['run_id'] == RUN
                and job['run_attempt'] == ATTEMPT and job['head_sha'] == SOURCE
                and job['status'] == 'completed' and job['conclusion'] == 'failure', 'Original producer differs')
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
                and report['platform'] == 'linux' and report['group'] == 'visual'
                and report['shard_index'] == expected['shard'] and report['status'] == 'failed'
                and report['source_archive_sha256'] == source_digest, 'Original case/source identity differs')
        source_member = [row for row in manifest if row['path'] == 'qualification/executed-source.tar']
        require(len(source_member) == 1 and source_member[0]['sha256'] == source_digest,
                'Original archived source differs from independently reconstructed Q')
        rows.append(expected | {'members': len(manifest), 'retained_members': sum(row['retained'] for row in manifest),
                                 'source_archive_sha256': source_digest, 'provider_conclusion': 'failure'})
        write(destination / 'authenticated-extraction-receipt.json', rows[-1])
        archive_path.unlink()
    write(args.output / 'extraction-receipt.json', {'schema': 'completion005-original-palette-extraction-v1',
          'application_source': SOURCE, 'application_tree': TREE,
          'observer_source': subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip(),
          'original_run': RUN, 'original_attempt': ATTEMPT, 'originals': rows,
          'status': 'authenticated-extraction-only', 'qualification_status': 'FAIL-retained'})
    print(json.dumps({'status': 'authenticated-extraction-only', 'originals': rows}))


if __name__ == '__main__':
    main()
