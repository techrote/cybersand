#!/usr/bin/env python3
"""Stream-verify the explicitly bounded 006C Linux runtime segment."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import tarfile
import tempfile
import zipfile

BASE = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
BASE_TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
ENGINE_NAME = 'Godot_v4.7-stable_linux.x86_64'
ENGINE_SHA256 = 'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75'
ENGINE_SOURCE = '5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88'
ENGINE_BYTES = 144186224
PINS = {
    'cybersand_native': {'sha256': '4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c',
        'bytes': 6728272, 'source_commit': '5feaf97c9bde0525b360bbb3f25a978d75aaddc6',
        'provenance_sha256': 'cb9942c0d1e37d501405d21b092c1160b8486878c2ca25a16df537d78cc24756'},
    'godot-rapier2d': {'sha256': 'e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e',
        'bytes': 117219088, 'source_commit': 'ec3755372b78ab6929c86492b8e2a9eeeb3cfe52',
        'provenance_sha256': '2b8c6f19d6bd6b0438349408b6373f961987b30e3f45b04da6f6026f6770eed9'},
}
WINDOWS_PINS = {
    'cybersand_native': {
        'artifact': 'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll',
        'provenance_path': 'godot/addons/cybersand_native/runtime-provenance.json',
        'provenance_sha256': '194cb0175f52668195d311dc5c0f8ec97c085a40d2c78cd759ab9cbb464b9284',
        'sha256': 'de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26', 'size': 7892480},
    'godot-rapier2d': {
        'artifact': 'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll',
        'provenance_path': 'godot/addons/godot-rapier2d/runtime-provenance.windows.json',
        'provenance_sha256': 'e3cb737d72a4ef8f97319cb15976b87aed3297b02f693e2e9664730a86bfbc55',
        'sha256': '8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22', 'size': 9985536},
}


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        while block := stream.read(1 << 20):
            h.update(block)
    return h.hexdigest()


def engine_zip_identity(path):
    with zipfile.ZipFile(path) as zipped:
        assert zipped.namelist() == [ENGINE_NAME], 'unexpected engine ZIP member population'
        member = zipped.getinfo(ENGINE_NAME)
        assert member.file_size == ENGINE_BYTES and member.external_attr >> 16 == 0o100755
        h, size = hashlib.sha256(), 0
        with zipped.open(member) as stream:
            while block := stream.read(1 << 20):
                h.update(block)
                size += len(block)
        assert size == ENGINE_BYTES and h.hexdigest() == ENGINE_SHA256
    return {'member': ENGINE_NAME, 'bytes': size, 'sha256': h.hexdigest(), 'mode': '100755',
            'source_hash': ENGINE_SOURCE, 'version': '4.7.stable.official.5b4e0cb0f'}


def verify(archive, temporary_parent, expected_manifest=None):
    if not __debug__:
        raise RuntimeError('Run runtime verification without Python optimization; assertions are required.')
    import zstandard
    observed, retained, manifest = {}, {}, None
    engine_path = 'engine/' + ENGINE_NAME + '.zip'
    with tempfile.TemporaryDirectory(prefix='006c-runtime-verify-', dir=temporary_parent) as temp:
        engine_zip = Path(temp) / 'engine.zip'
        with archive.open('rb') as raw, zstandard.ZstdDecompressor().stream_reader(raw) as decoded:
            with tarfile.open(fileobj=decoded, mode='r|') as tar:
                for member in tar:
                    name = PurePosixPath(member.name)
                    assert member.isfile() and member.name not in observed
                    assert not name.is_absolute() and '..' not in name.parts
                    assert str(name) == member.name and all(part not in ['', '.'] for part in name.parts)
                    assert member.uid == member.gid == member.mtime == 0 and member.mode in [0o644, 0o755]
                    source = tar.extractfile(member)
                    h, size, pieces = hashlib.sha256(), 0, []
                    copy = engine_zip.open('wb') if member.name == engine_path else None
                    try:
                        while block := source.read(1 << 20):
                            h.update(block)
                            size += len(block)
                            if copy:
                                copy.write(block)
                            elif member.name.startswith(('provenance/', 'tools/')) or member.name in ['MANIFEST.json', 'RECOVERY.md']:
                                assert size <= 4 * 1024 * 1024
                                pieces.append(block)
                    finally:
                        if copy:
                            copy.close()
                    assert size == member.size
                    observed[member.name] = {'path': member.name, 'bytes': size, 'sha256': h.hexdigest(), 'mode': member.mode}
                    if pieces:
                        retained[member.name] = b''.join(pieces)
                    if member.name == 'MANIFEST.json':
                        manifest = json.loads(retained[member.name])
        assert manifest and manifest['schema'] == 'cybersand.006c.linux-runtime-segment.v1'
        assert manifest['baseline'] == BASE and manifest['baseline_tree'] == BASE_TREE
        assert manifest['runtime_platform'] == 'linux-x86_64' and manifest['disposition'] == 'Experimental / Draft / HOLD'
        if expected_manifest is not None:
            assert manifest == expected_manifest
        records = {row['path']: row for row in manifest['files']}
        assert len(records) == len(manifest['files']) and set(observed) == set(records) | {'MANIFEST.json'}
        for name, row in records.items():
            assert observed[name] == {key: row[key] for key in ['path', 'bytes', 'sha256', 'mode']}
            assert not any(fragment in name.lower() for fragment in ['xauthority', 'cookie', 'credential', 'profile'])
        assert len(manifest['components']) == 2 and {row['name'] for row in manifest['components']} == set(PINS)
        expected_requirement_records = []
        expected_recommendations = [{'workspace_path': 'runtime/' + ENGINE_NAME + '.zip',
            'bytes': records[engine_path]['bytes'], 'extracted_engine_sha256': ENGINE_SHA256,
            'engine_source_hash': ENGINE_SOURCE,
            'archive_byte_digest_and_extracted_binary_must_be_verified_by_final_archiver': True}]
        allowed_members = {engine_path, 'provenance/runtime-requirements.json', 'provenance/engine-custody.json',
                           'tools/verify_runtime_segment.py', 'RECOVERY.md'}
        for component in manifest['components']:
            pin = PINS[component['name']]
            binary = records[component['binary_member']]
            assert binary['bytes'] == pin['bytes'] and binary['sha256'] == pin['sha256']
            provenance_raw = retained[component['provenance_member']]
            assert hashlib.sha256(provenance_raw).hexdigest() == pin['provenance_sha256']
            provenance = json.loads(provenance_raw)
            assert provenance['size'] == pin['bytes'] and provenance['sha256'] == pin['sha256']
            assert provenance['source_commit'] == pin['source_commit'] and provenance['godot_sha256'] == ENGINE_SHA256
            expected_requirement_records.append({
                'provenance_path': 'godot/addons/' + component['name'] + '/runtime-provenance.linux.json',
                'provenance_sha256': pin['provenance_sha256'],
                **{key: provenance[key] for key in ['artifact', 'source_commit', 'source_tree', 'sha256', 'size', 'godot_sha256', 'godot_version']}})
            expected_requirement_records.append({**WINDOWS_PINS[component['name']],
                'source_commit': pin['source_commit'], 'source_tree': provenance['source_tree'],
                'godot_sha256': 'd8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c',
                'godot_version': '4.7.stable.official.5b4e0cb0f'})
            expected_recommendations.append({'workspace_path': 'cybersand/' + provenance['artifact'],
                'bytes': pin['bytes'], 'sha256': pin['sha256']})
            assert component['binary_member'] == 'project/' + provenance['artifact']
            assert component['provenance_member'] == 'provenance/' + component['name'] + '-linux.json'
            assert component['lfs_pointer_member'] == 'provenance/' + component['name'] + '-linux-lfs.pointer'
            allowed_members.update(component[key] for key in ['binary_member', 'provenance_member', 'lfs_pointer_member'])
            pointer = retained[component['lfs_pointer_member']]
            expected_pointer = ('version https://git-lfs.github.com/spec/v1\n'
                + 'oid sha256:' + pin['sha256'] + '\nsize ' + str(pin['bytes']) + '\n').encode()
            assert pointer == expected_pointer
            for kind in ['provenance', 'lfs_pointer']:
                row = records[component[kind + '_member']]
                raw_bytes = retained[row['path']]
                assert hashlib.sha1(('blob ' + str(len(raw_bytes)) + '\0').encode() + raw_bytes).hexdigest() == row['baseline_git_blob']
        assert set(records) == allowed_members, 'runtime segment contains an unapproved payload'
        assert manifest['engine']['zip_member'] == engine_path
        extracted = engine_zip_identity(engine_zip)
        assert extracted == manifest['engine']['extracted_identity']
        assert records[engine_path]['sha256'] == digest(engine_zip)
        custody = json.loads(retained['provenance/engine-custody.json'])
        assert custody['ZIP_sha256'] == records[engine_path]['sha256'] and custody['ZIP_bytes'] == records[engine_path]['bytes']
        assert custody['extracted_identity'] == extracted and not custody['original_download_receipt_recovered']
        required = json.loads(retained['provenance/runtime-requirements.json'])
        assert hashlib.sha256(retained['provenance/runtime-requirements.json']).hexdigest() == manifest['requirements_file_sha256']
        assert required['baseline'] == BASE
        assert len(required['records']) == 4 and len({row['provenance_path'] for row in required['records']}) == 4
        assert {row['provenance_path']: row for row in required['records']} == \
            {row['provenance_path']: row for row in expected_requirement_records}
        assert len(required['linux_runtime_segment_recommended']) == 3 and \
            len({row['workspace_path'] for row in required['linux_runtime_segment_recommended']}) == 3
        assert {row['workspace_path']: row for row in required['linux_runtime_segment_recommended']} == \
            {row['workspace_path']: row for row in expected_recommendations}
        assert required['native_source_commit'] == PINS['cybersand_native']['source_commit']
        assert required['rapier_source_commit'] == PINS['godot-rapier2d']['source_commit']
        assert required['native_source_tree_in_B'] == required['native_source_tree_at_compiled_pin'] == '53c97551ee3a45e1eb655ea6cb750ebc2b0b3a4b'
    return {'schema': 'cybersand.006c.linux-runtime-segment-verification.v1', 'passed': True,
        'archive': archive.name, 'bytes': archive.stat().st_size, 'sha256': digest(archive),
        'manifest_sha256': observed['MANIFEST.json']['sha256'], 'members': len(observed),
        'uncompressed_member_bytes': sum(row['bytes'] for row in observed.values()),
        'every_member_size_sha256_and_mode_verified': True,
        'native_and_rapier_actual_bytes_match_exact_B_provenance_and_LFS_pointers': True,
        'exact_three_unique_Linux_recommendations_and_four_provenance_summaries_join': True,
        'engine_ZIP_only_member_reexpanded_and_hash_verified': extracted,
        'ambient_profile_or_credentials_included': False,
        'scope': 'Pinned Linux executable bytes and provenance; not a system image, Windows runtime, graphical benchmark, or new qualification.'}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--manifest', type=Path)
    args = parser.parse_args()
    expected = json.loads(args.manifest.read_text()) if args.manifest else None
    result = verify(args.archive, args.output.parent, expected)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result, indent=2))
