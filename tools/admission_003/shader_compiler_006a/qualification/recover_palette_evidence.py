#!/usr/bin/env python3
"""Recover existing original palette evidence without rerunning qualification.

The original provider ZIP is downloaded and hashed on the recovery host. Every
member is CRC-read and hashed. Only qualification/executed-source.tar is omitted
from the compact copy, after matching both its original seal and a fresh exact
Git archive stream. Every scientific capture, report, log and cache is retained.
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
import tempfile
import urllib.error
import urllib.parse
import urllib.request
import zipfile


REPOSITORY = 'techrote/cybersand'
SOURCE_TAR = 'qualification/executed-source.tar'
POPULATIONS = ('linux-visual-0', 'linux-visual-1', 'linux-main-cache-0',
               'win32-visual-0', 'win32-visual-1', 'win32-main-cache-0')


def require(value, message):
    if not value:
        raise ValueError(message)


def strict(raw):
    def pairs(items):
        result = {}
        for key, value in items:
            require(key not in result, 'Duplicate JSON key')
            result[key] = value
        return result
    return json.loads(raw, object_pairs_hook=pairs,
        parse_constant=lambda value: (_ for _ in ()).throw(ValueError('Nonfinite JSON')))


def api(path, *, redirect=False):
    require(path.startswith('/repos/' + REPOSITORY + '/actions/'), 'Unexpected API scope')
    token = os.environ.get('GITHUB_TOKEN')
    require(bool(token), 'Actions-read token unavailable')
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl): return None
    request = urllib.request.Request('https://api.github.com' + path, headers={
        'Authorization': 'Bearer ' + token, 'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28', 'User-Agent': 'cybersand-006a-evidence-recovery'})
    try:
        with urllib.request.build_opener(NoRedirect).open(request, timeout=60) as response:
            require(not redirect, 'Artifact redirect missing')
            return strict(response.read())
    except urllib.error.HTTPError as error:
        if not redirect or error.code != 302: raise RuntimeError('GitHub read failed with HTTP ' + str(error.code)) from None
        location = error.headers.get('Location', '')
        parsed = urllib.parse.urlparse(location)
        require(parsed.scheme == 'https' and parsed.hostname is not None
                and parsed.hostname.endswith(('.blob.core.windows.net', '.actions.githubusercontent.com', '.githubusercontent.com')),
                'Unexpected artifact storage redirect')
        return location


def stream_hash(stream):
    digest = hashlib.sha256(); count = 0
    while chunk := stream.read(1024 * 1024):
        digest.update(chunk); count += len(chunk)
    return count, digest.hexdigest()


def recover(repo: Path, request: dict, population: str, output: Path):
    require(request.get('schema') == 'cybersand.006a.original-palette-recovery-request.v1'
            and request.get('qualification_rerun') is False and request.get('publish_runtime') is False,
            'Exact read-only recovery request required')
    require(population in POPULATIONS, 'Unknown original population')
    run, attempt, source = request['original_run'], request['original_attempt'], request['original_source']
    require(type(run) is int and type(attempt) is int and attempt > 0 and re.fullmatch('[0-9a-f]{40}', source),
            'Invalid original source/run/attempt')
    tree = subprocess.check_output(['git', '-C', str(repo), 'rev-parse', source + '^{tree}']).decode().strip()
    require(tree == request['original_tree'], 'Original Git tree differs')
    expected_name = f'palette-shader-cohort-{population}-{run}-{attempt}'
    require(not output.exists(), 'Refuse existing recovery directory')
    output.mkdir(parents=True)
    receipt = {'schema': 'cybersand.006a.original-palette-recovery.v1', 'status': 'running',
        'original_source': source, 'original_tree': tree, 'original_run': run, 'population': population,
        'qualification_rerun': False, 'qualification_admission': False, 'excluded_members': [SOURCE_TAR],
        'recovery_source': subprocess.check_output(['git', '-C', str(repo), 'rev-parse', 'HEAD']).decode().strip(),
        'helper_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}
    def save(): (output / 'RECOVERY-CUSTODY.json').write_text(json.dumps(receipt, indent=2) + '\n')
    save()
    try:
        data = api(f'/repos/{REPOSITORY}/actions/runs/{run}/artifacts?per_page=100')
        require(data.get('total_count', 101) <= 100, 'Artifact listing needs explicit pagination')
        rows = [row for row in data['artifacts'] if row['name'] == expected_name]
        require(len(rows) == 1, 'Original completed artifact missing or duplicated')
        provider = rows[0]
        expected_provider = request['artifacts'][population]
        require({key: provider[key] for key in ('id', 'name', 'size_in_bytes', 'digest')} == expected_provider,
                'Provider artifact differs from independently registered metadata')
        require(provider['expired'] is False and provider['workflow_run']['id'] == run
                and provider['workflow_run']['head_sha'] == source and provider['size_in_bytes'] <= 2 * 1024**3,
                'Original provider identity, lifetime or bounded recovery size differs')
        require(re.fullmatch('sha256:[0-9a-f]{64}', provider.get('digest', '')) is not None, 'Provider SHA256 unavailable')
        receipt['provider'] = provider; save()
        with tempfile.TemporaryDirectory(prefix='006a-original-palette-', dir=output.parent) as temp:
            original_zip = Path(temp) / 'original-provider.zip'
            location = api(f'/repos/{REPOSITORY}/actions/artifacts/{provider["id"]}/zip', redirect=True)
            # This request deliberately has no Authorization header. The token
            # used for GitHub metadata is never forwarded to signed storage.
            digest = hashlib.sha256(); total = 0
            with urllib.request.urlopen(urllib.request.Request(location, headers={'Accept-Encoding': 'identity'}), timeout=60) as remote, original_zip.open('xb') as target:
                while chunk := remote.read(1024 * 1024):
                    total += len(chunk); require(total <= provider['size_in_bytes'], 'Original ZIP exceeded provider size')
                    digest.update(chunk); target.write(chunk)
            require(total == provider['size_in_bytes'] and 'sha256:' + digest.hexdigest() == provider['digest'],
                    'Original provider ZIP digest or length differs')
            receipt['original_archive_sha256_verified'] = digest.hexdigest()
            members = []; kept = []
            with zipfile.ZipFile(original_zip) as original, zipfile.ZipFile(output / 'scientific-evidence.zip', 'x',
                    compression=zipfile.ZIP_DEFLATED, compresslevel=6, allowZip64=True) as compact:
                names = original.namelist(); require(len(names) == len(set(names)), 'Duplicate original member')
                require(sum(row.file_size for row in original.infolist()) <= 16 * 1024**3,
                        'Expanded artifact exceeds bounded recovery size')
                require(SOURCE_TAR in names, 'Expected complete original source archive missing')
                report = strict(original.read('qualification/qualification.json'))
                manifest = strict(original.read('qualification/manifest.json'))
                require(report['source_commit'] == source and report['source_tree'] == tree, 'Original report source differs')
                receipt['original_qualification_status'] = report.get('status')
                receipt['original_qualification_errors'] = report.get('errors')
                for item in original.infolist():
                    path = PurePosixPath(item.filename)
                    require(not path.is_absolute() and '..' not in path.parts and not stat.S_ISLNK(item.external_attr >> 16), 'Unsafe original member')
                    if item.is_dir(): continue
                    h = hashlib.sha256(); count = 0
                    with original.open(item) as source_stream:
                        if item.filename == SOURCE_TAR:
                            count, value = stream_hash(source_stream)
                        else:
                            with compact.open(item.filename, 'w', force_zip64=True) as dest:
                                while chunk := source_stream.read(1024 * 1024):
                                    h.update(chunk); count += len(chunk); dest.write(chunk)
                            value = h.hexdigest(); kept.append(item.filename)
                    require(count == item.file_size, 'Original member size differs')
                    members.append({'path': item.filename, 'bytes': count, 'sha256': value})
                actual = {row['path'].removeprefix('qualification/'): row for row in members
                          if row['path'].startswith('qualification/') and row['path'] != 'qualification/manifest.json'}
                require(set(manifest['files']) == set(actual), 'Original complete manifest population differs')
                for name, identity in manifest['files'].items():
                    require(identity == {key: actual[name][key] for key in ('bytes', 'sha256')}, 'Original sealed member differs: ' + name)
                tar_identity = actual['executed-source.tar']
                require(tar_identity['sha256'] == report['source_archive_sha256'], 'Original source archive seal differs')
            archive_log = Path(temp) / 'git-archive.log'
            with archive_log.open('wb') as log:
                process = subprocess.Popen(['timeout', '--signal=TERM', '--kill-after=5s', '600s',
                    'git', '-C', str(repo), '-c', 'core.autocrlf=false', '-c', 'core.eol=lf',
                    'archive', '--format=tar', source], stdout=subprocess.PIPE, stderr=log,
                    env=os.environ | {'GIT_LFS_SKIP_SMUDGE': '1'})
                require(process.stdout is not None, 'Git archive stream unavailable')
                count, value = stream_hash(process.stdout)
                require(process.wait(timeout=60) == 0, 'Fresh exact Git archive failed')
            receipt['source_archive_comparison'] = {
                'original': tar_identity, 'reconstructed_bytes': count, 'reconstructed_sha256': value,
                'export_environment': {'GIT_LFS_SKIP_SMUDGE': '1'},
                'matches_original_export_source_environment': True}
            save()
            require(count == tar_identity['bytes'] and value == tar_identity['sha256'], 'Fresh expected Git source archive differs')
            receipt.update(all_original_members=members, retained_original_members=kept,
                omitted_source_archive={'path': SOURCE_TAR, 'bytes': count, 'sha256': value,
                    'independent_exact_git_archive_stream_matches': True,
                    'recovery_command': 'GIT_LFS_SKIP_SMUDGE=1 git -c core.autocrlf=false -c core.eol=lf archive --format=tar ' + source})
            with (output / 'scientific-evidence.zip').open('rb') as stream:
                compact_bytes, compact_sha = stream_hash(stream)
            receipt.update(status='verified-recovery-only', compact_bytes=compact_bytes, compact_sha256=compact_sha,
                original_manifest_verified=True, qualification_admission=False)
            save()
    except Exception as error:
        receipt.update(status='failed', error=type(error).__name__ + ': ' + str(error)); save(); raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--request', type=Path, required=True)
    parser.add_argument('--population', choices=POPULATIONS, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    recover(args.repo.resolve(), strict(args.request.read_bytes()), args.population, args.output.resolve())


if __name__ == '__main__': main()
