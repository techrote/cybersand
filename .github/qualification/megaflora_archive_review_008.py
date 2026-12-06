#!/usr/bin/env python3
"""Inspect the entire engineering archive and export bounded original byte proof.

Complete hosted inspection is distinct from local rereading of the bounded
subset. No source build or application execution occurs in either review.
"""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
import zipfile

SOURCE = '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
TREE = '8337bea4497d4e1b6f85be2099172ed579f6219b'
PRODUCER = '5310e6d6827f3960442592ae814aa1bd55d6b507'
RUN, JOB, ARTIFACT = 47638485900, 146049979464, 15983403779
OUTER_SHA = 'ff1bec270161ecc9477f4060e1e89c09f800ba42dc7aa3b139d2e5e968673a3e'
OUTER_BYTES = 2956139522
NATIVE_SHA = 'f9e8bb36ef31be87a480fac106c476750591cda94fffa3ed91578c7ecf42032d'
ARCHIVE = 'CyberSand-Megaflora-Engineering-008-Windows.zip'
SIDECAR = 'CyberSand-Megaflora-Engineering-008-Windows.identity.json'
MANIFEST = 'material-audition-evaluator.json'
READER_PATH = '.github/qualification/megaflora_archive_review_008.py'
PROFILE = 'dependencies/python/Lib/megaflora-observer-contract-008.json'
HOOK = 'dependencies/python/Lib/sitecustomize.py'
HOOK_SHA = '89c1057ff6bdace1bc76c4fcb14a83d546a652996d4bd06a999b72ff7088697d'
STAGER_SHA = 'e77fbf6c254ec3a72244e7e1a2e67436435b9e61881f47cf9c8bf2b8cfe21932'
CONTRACT_SHA = 'fe4ecef2b7ce82b7a48f4cb8b9314a3d47ea1d7ca222346955024ea50dd87dca'
RAPIER = 'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'
ENGINE = {'Godot_v4.7-stable_win64.exe': 'b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8',
          'Godot_v4.7-stable_win64_console.exe': 'd8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c'}


def need(test, message):
    if not test:
        raise ValueError(message)


def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def digest(data):
    return hashlib.sha256(data).hexdigest()


def write(path, value):
    temporary = path.with_suffix(path.suffix + '.tmp')
    temporary.write_text(json.dumps(value, sort_keys=True, indent=2) + '\n')
    temporary.replace(path)


def request(path):
    need(bool(os.environ.get('GH_TOKEN')), 'Read-only Actions token is required')
    return urllib.request.Request('https://api.github.com/repos/techrote/cybersand/' + path,
        headers={'Authorization': 'Bearer ' + os.environ['GH_TOKEN'], 'Accept': 'application/vnd.github+json',
                 'X-GitHub-Api-Version': '2022-11-28'})


def api(path):
    with urllib.request.urlopen(request(path), timeout=60) as response:
        return json.load(response)


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, message, headers, newurl):
        return None


def download_outer(destination):
    # Authenticate GitHub only; its signed blob redirect receives no token.
    try:
        urllib.request.build_opener(NoRedirect).open(request(f'actions/artifacts/{ARTIFACT}/zip'), timeout=60)
    except urllib.error.HTTPError as response:
        need(response.code in (301, 302, 303, 307, 308), 'Expected signed artifact redirect')
        location = response.headers.get('Location', '')
    else:
        raise ValueError('Expected the authenticated artifact download redirect')
    need(location.startswith('https://'), 'Artifact redirect is not HTTPS')
    h, total = hashlib.sha256(), 0
    with urllib.request.urlopen(location, timeout=120) as response, destination.open('wb') as output:
        while data := response.read(4 * 1024 * 1024):
            output.write(data)
            h.update(data)
            total += len(data)
            need(total <= OUTER_BYTES, 'Artifact exceeded its registered size')
    need(total == OUTER_BYTES and h.hexdigest() == OUTER_SHA, 'Complete outer artifact digest differs')


def frozen_publication(root):
    need(subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD']).decode().strip() == SOURCE,
         'Reader checkout is not the frozen product source')
    sys.path.insert(0, str(root / 'tools/material_convergence'))
    spec = importlib.util.spec_from_file_location('archive008_frozen_publication', root / 'tools/material_convergence/publication.py')
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def inspect_inner(pub, root, archive_path, identity, output, report):
    report['complete_payload_review'] = pub.evaluator.verify_archive_payload(
        archive_path, identity['archive_sha256'], SOURCE, identity['package_manifest_sha256'])
    print('Authenticated every original member', report['complete_payload_review']['payload_files'], flush=True)
    with zipfile.ZipFile(archive_path) as archive:
        manifest_raw = archive.read(MANIFEST)
        manifest = json.loads(manifest_raw)
        candidate = json.loads(archive.read('qualification/candidate/material-audition-candidate.json'))
        need(candidate['source_commit'] == SOURCE and candidate['source_tree'] == TREE and
             candidate['native_sha256'] == NATIVE_SHA and candidate['platform'] == 'windows',
             'Original archive candidate source/runtime differs')
        candidate_directory = archive_path.parent / 'candidate'
        candidate_directory.mkdir()
        for name in ('material-audition-candidate.json', 'toolchain.txt', PurePosixPath(candidate['artifact']).name):
            (candidate_directory / name).write_bytes(archive.read('qualification/candidate/' + name))
        need(pub.custody.verify(root, candidate_directory, 'windows') == candidate,
             'Complete original source/runtime inputs did not authenticate')
        report['frozen_source_review'] = pub.verify_archive_source_inputs(archive, manifest, candidate, pub.custody)
        need(len(candidate['execution_inputs']) == 2990 and len(candidate['native_inputs']) == 132,
             'Complete original input population differs')
        for path, expected in ENGINE.items():
            need(manifest['files_sha256'][path] == expected, 'Actual pinned engine payload differs')
        need(manifest['files_sha256']['source/' + candidate['artifact']] == NATIVE_SHA,
             'Source runtime copy differs from the authenticated candidate')
        pointer = pub.custody.git(root, 'show', SOURCE + ':' + RAPIER)
        parsed = re.fullmatch(rb'version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize (\d+)\n', pointer)
        need(parsed is not None and manifest['files_sha256']['source/' + RAPIER] == parsed[1].decode() and
             archive.getinfo('source/' + RAPIER).file_size == int(parsed[2]), 'Frozen Rapier pointer/payload join differs')
        profile = json.loads(archive.read(PROFILE))
        need(manifest['engineering_observer_contract_008'] == profile and
             profile['product_source_commit'] == SOURCE and profile['packaging_apparatus_commit'] == PRODUCER and
             profile['hook_sha256'] == HOOK_SHA == digest(archive.read(HOOK)) and
             profile['stager_sha256'] == STAGER_SHA and profile['original_contract_sha256'] == CONTRACT_SHA and
             profile['original_required_frame_count'] == 40 and profile['required_frame_count'] == 48 and
             digest(archive.read('source/' + profile['original_contract_path'])) == CONTRACT_SHA,
             'Original exact48 observer/frozen40 contract custody differs')
        need(not any(profile[k] for k in ('frozen_source_files_changed', 'native_or_application_bytes_changed',
             'pixel_and_publication_predicates_changed', 'watchdogs_changed')), 'Original observer changed a product predicate')
        names = {MANIFEST, PROFILE, HOOK, 'source/' + RAPIER, 'source/' + candidate['artifact']}
        names.update('source/' + path for path in candidate['execution_inputs'])
        names.update(name for name in archive.namelist() if name.startswith(('qualification/', 'native-comparison/'))
                     or '/' not in name)
        names = {name for name in names if not archive.getinfo(name).is_dir()}
        need(sum(archive.getinfo(name).file_size for name in names) < 448 * 1024 ** 2,
             'Complete bounded source/runtime/qualification proof exceeds registered capacity')
        proof = output / 'engineering-bounded-raw-proof.zip'
        with zipfile.ZipFile(proof, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as exported:
            for name in sorted(names):
                with archive.open(name) as original, exported.open(name, 'w', force_zip64=True) as target:
                    shutil.copyfileobj(original, target, 1024 * 1024)
            exported.writestr('frozen-git/Rapier.pointer', pointer)
        report['bounded_raw_proof'] = {'file': proof.name, 'sha256': sha(proof), 'bytes': proof.stat().st_size,
            'original_members': {name: {'sha256': digest(manifest_raw) if name == MANIFEST else manifest['files_sha256'][name],
                                       'bytes': archive.getinfo(name).file_size} for name in sorted(names)},
            'additional_members': {'frozen-git/Rapier.pointer': digest(pointer)},
            'scope': 'All2990 original source inputs, actual source/candidate DLLs, complete qualification logs/readbacks, native comparison bundle, actual engine executables, launcher/runtime root files, pinned Rapier pointer/payload, and exact48 observer bytes. Unexported compiler/Python/Git-history payloads were fully hashed by this hosted reader.'}
        need(proof.stat().st_size < 500 * 1024 ** 2, 'Bounded proof exceeds connector artifact capacity')
        report['engineering_observer_contract'] = profile
        report.update(native_sha256=NATIVE_SHA, execution_inputs_verified=2990, native_inputs_verified=132,
                      source_contract_raw_manifest_verified=True, original_archive_unchanged=sha(archive_path) == identity['archive_sha256'])
    need(report['original_archive_unchanged'], 'Original archive changed during read-only inspection')


def remote(args):
    root = args.checkout.resolve()
    args.output.mkdir(parents=True, exist_ok=False)
    report = {'schema': 'cybersand.megaflora008.full-engineering-archive-read.v1', 'status': 'running',
              'source_commit': SOURCE, 'source_tree': TREE, 'producer_commit': PRODUCER,
              'producer_run': RUN, 'producer_job': JOB, 'producer_artifact': ARTIFACT,
              'producer_outer_sha256': OUTER_SHA, 'producer_outer_bytes': OUTER_BYTES,
              'reader_commit': os.environ.get('GITHUB_SHA'), 'reader_git_path': READER_PATH,
              'reader_sha256': sha(__file__), 'workflow_run': os.environ.get('GITHUB_RUN_ID'),
              'workflow_attempt': os.environ.get('GITHUB_RUN_ATTEMPT'),
              'new_application_execution': False, 'native_rebuild_performed': False,
              'physical_owner_acceptance': False, 'runtime_publication_eligible': False,
              'scope': 'Complete hosted outer/inner/archive-member inspection; the separately downloadable bounded original bytes support local rereading. This is not a local download of the full engineering archive.'}
    try:
        artifact, job = api(f'actions/artifacts/{ARTIFACT}'), api(f'actions/jobs/{JOB}')
        need(artifact['id'] == ARTIFACT and artifact['size_in_bytes'] == OUTER_BYTES and
             artifact['digest'] == 'sha256:' + OUTER_SHA and not artifact['expired'] and
             artifact['workflow_run']['id'] == RUN and artifact['workflow_run']['head_sha'] == PRODUCER,
             'Registered archive API identity differs')
        need(job['id'] == JOB and job['run_id'] == RUN and job['head_sha'] == PRODUCER and
             job['status'] == 'completed' and job['conclusion'] == 'success', 'Original producer is not successful')
        write(args.output / 'producer-artifact-api.json', artifact)
        write(args.output / 'producer-job-api.json', job)
        pub = frozen_publication(root)
        with tempfile.TemporaryDirectory(prefix='megaflora008-archive-read-', dir=args.temporary) as directory:
            temporary = Path(directory)
            need(shutil.disk_usage(temporary).free >= 2 * OUTER_BYTES + 1024 ** 3,
                 'Insufficient temporary capacity for the original immutable archive')
            outer_path = temporary / 'original-actions-artifact.zip'
            download_outer(outer_path)
            print('Authenticated complete outer archive', OUTER_BYTES, OUTER_SHA, flush=True)
            with zipfile.ZipFile(outer_path) as outer:
                pub.evaluator.safe_members(outer)
                need(set(outer.namelist()) == {ARCHIVE, SIDECAR}, 'Unexpected original producer artifact members')
                identity_raw = outer.read(SIDECAR)
                identity = json.loads(identity_raw)
                need(identity['source_commit'] == SOURCE and identity['disposition'] == 'Draft/HOLD' and
                     identity['physical_owner_acceptance'] is False and identity['runtime_publication_eligible'] is False,
                     'Original engineering sidecar source or disposition differs')
                archive_path = temporary / ARCHIVE
                with outer.open(ARCHIVE) as source, archive_path.open('wb') as target:
                    shutil.copyfileobj(source, target, 1024 * 1024)
            need(archive_path.stat().st_size == identity['archive_bytes'] and sha(archive_path) == identity['archive_sha256'],
                 'Complete original inner archive digest differs')
            outer_path.unlink()
            (args.output / SIDECAR).write_bytes(identity_raw)
            report['archive_identity'] = identity
            inspect_inner(pub, root, archive_path, identity, args.output, report)
        report['status'] = 'PASS-COMPLETE-HOSTED-ENGINEERING-ARCHIVE-BYTES'
    except BaseException as error:
        report.update(status='FAIL-HOSTED-ARCHIVE-REVIEW', error=str(error))
        raise
    finally:
        write(args.output / 'full-archive-review.json', report)
    print(json.dumps({key: report[key] for key in ('status', 'source_commit', 'native_sha256')}, sort_keys=True))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--checkout', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--temporary', type=Path, required=True)
    remote(parser.parse_args())
