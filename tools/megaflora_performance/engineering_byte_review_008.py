#!/usr/bin/env python3
"""Reread bounded original engineering bytes and join complete hosted inspection.

The full 2.96 GB producer artifact was inspected by the separately pinned hosted
reader. This tool downloads no substitute archive and claims local custody only
for the exact original bytes contained in its bounded proof artifact.
"""
import argparse
import fnmatch
import hashlib
import importlib.util
import io
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]


def need(test, message):
    if not test:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def git(*args):
    return subprocess.check_output(['git', '-C', str(ROOT), *args])


def module(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


def blobs(source, paths):
    paths = list(paths)
    raw = subprocess.check_output(['git', '-C', str(ROOT), 'cat-file', '--batch'],
        input=''.join(source + ':' + path + '\n' for path in paths).encode())
    stream = io.BytesIO(raw)
    result = {}
    for path in paths:
        header = stream.readline().decode().strip().split()
        need(len(header) == 3 and header[1] == 'blob', 'Missing frozen input: ' + path)
        result[path] = stream.read(int(header[2]))
        need(stream.read(1) == b'\n', 'Malformed frozen Git input stream')
    need(not stream.read(), 'Unexpected frozen Git input tail')
    return result


def review(args):
    reader_path = '.github/qualification/megaflora_archive_review_008.py'
    host = module(ROOT / reader_path, 'engineering008_registered_reader')
    report = {'schema': 'cybersand.megaflora008.local-engineering-byte-review.v1', 'status': 'INCOMPLETE',
              'source_commit': host.SOURCE, 'artifact_id': args.artifact_id, 'workflow_run': args.run,
              'artifact_sha256': args.sha, 'complete_original_archive_downloaded_locally': False,
              'complete_original_archive_inspected_on_independent_host': False,
              'new_application_execution': False, 'native_rebuild_performed': False,
              'physical_owner_acceptance': False, 'runtime_publication_eligible': False}
    try:
        need(sha(args.outer.read_bytes()) == args.sha, 'Bounded outer artifact digest differs')
        with zipfile.ZipFile(args.outer) as outer:
            need(len(outer.namelist()) == len(set(outer.namelist())), 'Duplicate proof artifact member')
            full_raw = outer.read('full-archive-review.json')
            full = json.loads(full_raw)
            need(full['status'] == 'PASS-COMPLETE-HOSTED-ENGINEERING-ARCHIVE-BYTES' and
                 full['source_commit'] == host.SOURCE and full['source_tree'] == host.TREE and
                 full['producer_artifact'] == host.ARTIFACT and full['producer_outer_sha256'] == host.OUTER_SHA and
                 full['producer_outer_bytes'] == host.OUTER_BYTES and full['producer_commit'] == host.PRODUCER,
                 'Complete hosted inspection has another producer/source or did not pass')
            need(full['reader_commit'] == args.reader_commit and full['reader_git_path'] == reader_path and
                 str(full['workflow_run']) == str(args.run) and
                 full['reader_sha256'] == sha(git('show', args.reader_commit + ':' + reader_path)),
                 'Hosted reader bytes differ from their authenticated execution commit')
            artifact = json.loads(outer.read('producer-artifact-api.json'))
            job = json.loads(outer.read('producer-job-api.json'))
            need(artifact['id'] == host.ARTIFACT and artifact['digest'] == 'sha256:' + host.OUTER_SHA and
                 artifact['size_in_bytes'] == host.OUTER_BYTES and artifact['workflow_run']['head_sha'] == host.PRODUCER and
                 job['id'] == host.JOB and job['run_id'] == host.RUN and job['head_sha'] == host.PRODUCER and
                 job['status'] == 'completed' and job['conclusion'] == 'success', 'Original producer API custody differs')
            raw = outer.read(full['bounded_raw_proof']['file'])
            need(len(raw) == full['bounded_raw_proof']['bytes'] and sha(raw) == full['bounded_raw_proof']['sha256'],
                 'Bounded original byte subset differs')
            sidecar = json.loads(outer.read(host.SIDECAR))
            need(sidecar == full['archive_identity'] and full['original_archive_unchanged'] is True,
                 'Original immutable archive identity changed during hosted inspection')
        with zipfile.ZipFile(io.BytesIO(raw)) as z:
            expected_members = full['bounded_raw_proof']['original_members']
            additional = full['bounded_raw_proof']['additional_members']
            need(len(z.namelist()) == len(set(z.namelist())) and
                 set(z.namelist()) == set(expected_members) | set(additional), 'Bounded member population differs')
            m_raw = z.read(host.MANIFEST)
            m = json.loads(m_raw)
            need(sha(m_raw) == sidecar['package_manifest_sha256'] and m['source_commit'] == host.SOURCE and
                 m['source_tree'] == host.TREE and m['native_sha256'] == host.NATIVE_SHA,
                 'Locally reread original manifest/source/runtime differs')
            for name, expected in expected_members.items():
                need(not z.getinfo(name).is_dir() and z.getinfo(name).file_size == expected['bytes'],
                     'Original bounded member length differs: ' + name)
                with z.open(name) as stream:
                    actual = hashlib.file_digest(stream, 'sha256').hexdigest()
                need(actual == expected['sha256'] == (sha(m_raw) if name == host.MANIFEST else m['files_sha256'][name]),
                     'Original bounded raw bytes or sealed manifest differ: ' + name)
            for name, expected in additional.items():
                need(sha(z.read(name)) == expected, 'Frozen Git proof member differs')
            full_payload = full['complete_payload_review']
            need(full_payload['status'] == 'passed' and full_payload['all_original_members_rehashed'] is True and
                 full_payload['payload_files'] == len(m['files_sha256']) and
                 full_payload['archive_sha256'] == sidecar['archive_sha256'] and
                 full_payload['package_manifest_sha256'] == sha(m_raw), 'Hosted complete payload population differs')
            c = json.loads(z.read('qualification/candidate/material-audition-candidate.json'))
            need(c['source_commit'] == host.SOURCE and c['source_tree'] == host.TREE and c['native_sha256'] == host.NATIVE_SHA,
                 'Local candidate identity differs')
            policy_path = 'tools/ci/run_material_audition_qualification.py'
            need((ROOT / policy_path).read_bytes() == git('show', host.SOURCE + ':' + policy_path), 'Frozen source policy changed')
            policy = module(ROOT / policy_path, 'engineering008_frozen_custody_policy')
            normalize = lambda path, content: content.replace(b'\r\n', b'\n') if PurePosixPath(path).suffix in policy.TEXT_SUFFIXES or PurePosixPath(path).name in policy.TEXT_FILENAMES else content
            tracked = git('ls-tree', '-r', '--name-only', host.SOURCE).decode().splitlines()
            population = {p for p in tracked if any(p.startswith(d + '/') for d in (*policy.SOURCE_DIRS, 'materials')) and
                          not p.endswith('.uid') and not fnmatch.fnmatch(p, 'godot/addons/**/bin/*') and
                          p not in ('godot/addons/cybersand_native/runtime-provenance.json',
                                    'godot/addons/cybersand_native/retained-runtime-provenance.reference.json')}
            need(population == set(c['execution_inputs']) and len(population) == 2990, 'Complete original source population differs')
            frozen = blobs(host.SOURCE, population | {host.RAPIER})
            for path, expected in c['execution_inputs'].items():
                need(sha(normalize(path, frozen[path])) == expected == sha(normalize(path, z.read('source/' + path))),
                     'Original raw/canonical/Git source input differs: ' + path)
            native_population = {p for p in population if p.startswith(('native/include/', 'native/src/', 'godot/native_extension/')) and PurePosixPath(p).suffix in policy.NATIVE_SUFFIXES}
            need(native_population == set(c['native_inputs']) and len(native_population) == 132 and
                 all(c['native_inputs'][p] == c['execution_inputs'][p] for p in native_population), 'Complete native subset differs')
            for path in ('source/' + c['artifact'], 'qualification/candidate/' + PurePosixPath(c['artifact']).name):
                need(m['files_sha256'][path] == host.NATIVE_SHA, 'Actual delivered native runtime copy differs')
            for path, expected in host.ENGINE.items():
                need(m['files_sha256'][path] == expected and path in expected_members, 'Actual pinned engine bytes missing')
            pointer = z.read('frozen-git/Rapier.pointer')
            match = re.fullmatch(rb'version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize (\d+)\n', pointer)
            need(pointer == frozen[host.RAPIER] and match is not None and
                 m['files_sha256']['source/' + host.RAPIER] == match[1].decode() and
                 z.getinfo('source/' + host.RAPIER).file_size == int(match[2]), 'Pinned Rapier pointer/runtime custody differs')
            profile = json.loads(z.read(host.PROFILE))
            hook_path = ROOT / '.github/qualification/megaflora_delivery_008_sitecustomize.py'
            need(sha(hook_path.read_bytes()) == host.HOOK_SHA == sha(z.read(host.HOOK)), 'Exact observer hook bytes differ')
            hook = module(hook_path, 'engineering008_exact_observer')
            need(profile == m['engineering_observer_contract_008'] == full['engineering_observer_contract'] and
                 profile['original_extension'] == list(hook.ORIGINAL) and profile['additional_frames'] == list(hook.LIVING) and
                 profile['observer_modules'] == list(hook.OBSERVER_MODULES) and profile['required_frame_count'] == 48 and
                 profile['original_required_frame_count'] == 40 and profile['packaging_apparatus_commit'] == host.PRODUCER,
                 'Exact original40-plus-eight observer population differs')
            report.update(status='PASS-BOUNDED-LOCAL-AND-COMPLETE-HOSTED-ARCHIVE-CUSTODY', native_sha256=host.NATIVE_SHA,
                archive_identity=sidecar, manifest_sha256=sha(m_raw), complete_original_archive_inspected_on_independent_host=True,
                complete_payload_review=full_payload, full_hosted_review_sha256=sha(full_raw), reader_commit=args.reader_commit,
                local_reader_sha256=sha(Path(__file__).read_bytes()),
                source_execution_inputs_verified_locally=2990, native_inputs_verified_locally=132,
                original_members_rehashed_locally=len(expected_members), bounded_raw_proof=full['bounded_raw_proof'],
                raw_source_contract_review=full['frozen_source_review'], engineering_observer_contract=profile,
                scope='Complete outer/inner/all-member inspection occurred on the separately pinned hosted reader. This local review independently rehashed every exported original byte and the complete source/runtime/engine/observer join. Original extracted application consumers remain separately required; unexported compiler/Python/Git-history bytes are not claimed as locally downloaded.')
    except BaseException as error:
        report.update(status='FAIL-ENGINEERING-BYTE-REVIEW', error=str(error))
        raise
    finally:
        args.output.write_text(json.dumps(report, sort_keys=True, indent=2) + '\n')
    print(json.dumps({k: report[k] for k in ('status', 'source_commit', 'native_sha256')}, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('outer', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    for name in ('sha', 'run', 'artifact-id', 'reader-commit'):
        parser.add_argument('--' + name, required=True)
    review(parser.parse_args())
