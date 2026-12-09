#!/usr/bin/env python3
"""Compare the actual a014 recovery's observation bytes with the two original ZIPs.

Only immutable archive data and the published pure readers are used. No engine,
native build, application or network process is started.
"""
import hashlib
import importlib.util
import io
import json
from pathlib import Path, PurePosixPath
import zipfile

BASE = Path('/tmp/cybersand-completion003-mature')
RETURNED = Path('/tmp/cybersand-completion003-publication/final-recovery-run48225549431')
OUT = BASE / 'returned-recovery-a014'
OUT.mkdir(exist_ok=False)
SOURCE = 'a014e556119981074d8020ff8daaec6cb354a836'
TREE = '11d4e73a4240155dd697a5d408202864c3c46c72'
OUTER_SHA = 'd9638241235274cff760c99efa3d9e6ac55a942e0e8caae4bb63683d80e340ac'
INNER_SHA = '0ca711fd54789cd710b7bac486796aab5d549a9d14d9e275150a581ef2dcfdbb'
APP = 'fdeaa353aa019c051f385111dea1f028a7e89961'

EXPECTED = {
    'linux': {
        'folder': 'linux-48215343226', 'original_bytes': 50099797,
        'original_sha256': 'ae9be36e2f4bc31996e5c20a30f1bf2054779cf3cd5025f53d33f589bbaacc82',
        'original_members': 440, 'retained_members': 437, 'thin_bytes': 4541840,
        'thin_sha256': '2ac98e6bdc27fb91a50e04b6742b587ac75a6dfe736d9c36e499593d86b04dfd',
        'reader_sha256': '2ebd7430988c2b2b3fa5f55daa06f9255c0ee51aaba216d069b71e0b9c283078',
        'observer': 'f612c037d59aba8bb307487cab8fa9bbbeaa3e33',
        'order': ['default', 'on'], 'seconds': [781.954, 781.604],
        'excluded': {
            'acquired/16242760258-original.zip': 'd81e83ec2ad02176525d53250bf882104e27ee1d224620373d0f9d53d96aca6c',
            'acquired/linux-runtime/libcybersand_native.linux.x86_64.so': '4972dd5a2addc801bf7fe35f35e168ca23aa9aa5bbe3e8faa56d1849d560bf0c',
            'acquired/linux-runtime/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so': 'e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e',
        },
    },
    'windows': {
        'folder': 'windows-48210500648', 'original_bytes': 19481624,
        'original_sha256': 'ef9679da8045c4e8a3477bd2e58ffa8e63a005a4711e66d5f10f97e4fa998f8b',
        'original_members': 465, 'retained_members': 461, 'thin_bytes': 7329183,
        'thin_sha256': '918533b518da62933ed7445e70b7620b4ecfb7b0da29e9d164b08831341a59cf',
        'reader_sha256': '973a5c1b17712040def635234b516ff6ac6127b948bce8e6c1df44ecf310888b',
        'observer': 'dabb036364f1e9fd6d7a79b58a585acac304a2a8',
        'order': ['on', 'off', 'off', 'on'], 'seconds': [1035.695, 1082.670, 1076.312, 1037.055],
        'excluded': {
            'acquired/16237719523-original.zip': 'acb46152b3b9ba0df1d87ad2408337a6db931941f57f61dd4099abe8da85fb85',
            'acquired/16237804423-original.zip': '79ea7a34f7bd382627bccf4288e9858a3e8374fd611854f03b32044c5531720f',
            'acquired/native-candidate-windows/cybersand_native.windows.x86_64.dll': 'de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26',
            'acquired/windows-lfs-runtime/payload/godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll': '8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22',
        },
    },
}


def sha_bytes(data):
    return hashlib.sha256(data).hexdigest()


def sha_file(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(chunk)
    return h.hexdigest()


def safe_member(name):
    p = PurePosixPath(name)
    assert name and not p.is_absolute() and '..' not in p.parts and '\\' not in name
    return p


outer = RETURNED / 'original-provider.zip'
inner = RETURNED / 'delta.zip'
assert outer.stat().st_size == 107469755 and sha_file(outer) == OUTER_SHA
assert inner.stat().st_size == 107333925 and sha_file(inner) == INNER_SHA
with zipfile.ZipFile(outer) as z:
    assert set(z.namelist()) == {'delta.zip', 'delta-manifest.sha256', 'producer-receipt.json'}
    assert z.read('producer-receipt.json') == (RETURNED / 'producer-receipt.json').read_bytes()
    producer = json.loads(z.read('producer-receipt.json'))
assert producer['status'] == 'passed' and producer['admission'] is False
assert producer['observer']['commit'] == SOURCE and producer['observer']['tree'] == TREE
assert producer['observer']['run_id'] == 48225549431 and producer['observer']['run_attempt'] == 1
assert producer['delta_sha256'] == INNER_SHA and producer['delta_bytes'] == inner.stat().st_size
assert producer['recovery']['status'] == 'passed'
assert len(producer['recovery']['heads']) == 13 and producer['recovery']['network_after_seed'] is False

manifest_rows = []
results = {}
with zipfile.ZipFile(inner) as archive:
    raw_manifest = archive.read('manifest.json')
    assert sha_bytes(raw_manifest) == producer['manifest_sha256']
    recovery_manifest = json.loads(raw_manifest)
    member_seals = {row['path']: row for row in recovery_manifest['files']}
    assert len(member_seals) == len(recovery_manifest['files'])
    identity = json.loads(archive.read('identity.json'))
    assert identity['observer'] == producer['observer'] and len(identity['heads']) == 13
    assert identity['heads']['published_candidate']['commit'] == '4ef3b80abec9ffb29186467ba11258abb538ef3b'
    assert identity['heads']['emission_experiment']['commit'] == APP
    for platform, wanted in EXPECTED.items():
        original_path = BASE / wanted['folder'] / 'original.zip'
        assert original_path.stat().st_size == wanted['original_bytes']
        assert sha_file(original_path) == wanted['original_sha256']
        filename = platform + '-original-mature-observations-thin.zip'
        member = 'source/evidence/tools/admission_003/completion_003/recovery/post-outage/mature/' + filename
        data = archive.read(member)
        assert len(data) == wanted['thin_bytes'] and sha_bytes(data) == wanted['thin_sha256']
        assert member_seals[member]['bytes'] == len(data) and member_seals[member]['sha256'] == sha_bytes(data)
        thin_path = OUT / filename
        thin_path.write_bytes(data)
        extraction = OUT / platform
        extraction.mkdir()
        retained_bytes = 0
        with zipfile.ZipFile(original_path) as original, zipfile.ZipFile(io.BytesIO(data)) as thin:
            original_names = original.namelist()
            names = thin.namelist()
            assert len(original_names) == len(set(original_names)) == wanted['original_members']
            assert len(names) == len(set(names)) == wanted['retained_members'] + 2
            added = {f'readback/original-{wanted["original_members"]}-member-authentication.json', 'readback/subset-manifest.json'}
            included = set(original_names) - set(wanted['excluded'])
            assert len(included) == wanted['retained_members'] and set(names) == included | added
            subset = json.loads(thin.read('readback/subset-manifest.json'))
            assert subset['derived_subset_not_original_artifact'] is True
            assert subset['included_original_member_count'] == wanted['retained_members']
            assert subset['original_sha256'] == wanted['original_sha256']
            assert {row['path']: row['sha256'] for row in subset['excluded_exact_members']} == wanted['excluded']
            for name in sorted(original_names):
                safe_member(name)
                info = original.getinfo(name)
                h = hashlib.sha256()
                size = 0
                with original.open(name) as a:
                    if name in included:
                        assert thin.getinfo(name).file_size == info.file_size
                        assert thin.getinfo(name).CRC == info.CRC
                        with thin.open(name) as b:
                            while True:
                                part = a.read(1024 * 1024)
                                other = b.read(1024 * 1024)
                                assert part == other, (platform, name, size)
                                if not part:
                                    break
                                size += len(part)
                                h.update(part)
                        retained_bytes += size
                    else:
                        for part in iter(lambda: a.read(1024 * 1024), b''):
                            size += len(part)
                            h.update(part)
                        assert h.hexdigest() == wanted['excluded'][name]
                assert size == info.file_size
                manifest_rows.append({'platform': platform, 'path': name, 'bytes': size,
                                      'sha256': h.hexdigest(), 'crc32': f'{info.CRC:08x}',
                                      'retained': name in included,
                                      'direct_byte_equality_checked': name in included})
            assert retained_bytes == subset['included_original_uncompressed_bytes']
            for name in sorted(names):
                safe_member(name)
                # These exact data files suffice for the original pure readers.
                # All other retained raw frames/packets were compared above.
                if name.endswith(('.json', '.log')):
                    path = extraction / name
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_bytes(thin.read(name))
            added_hashes = {name: {'bytes': len(thin.read(name)), 'sha256': sha_bytes(thin.read(name))} for name in sorted(added)}

        reader = BASE / 'analysis' / platform / 'tools/admission_003/completion_003/performance/emission_mature_comparison.py'
        assert sha_file(reader) == wanted['reader_sha256']
        spec = importlib.util.spec_from_file_location('recovered_original_' + platform, reader)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        prepared = module.read(extraction / 'prepared/prepared.json')
        report = module.read(extraction / 'observed/receipt.json')
        assert report['observer']['source'] == wanted['observer']
        assert report['source'] == APP and report['order'] == wanted['order']
        assert sha_file(extraction / 'prepared/prepared.json') == report['prepared_sha256']
        original_results = []
        replay = []
        for entry, state in zip(report['arms'], wanted['order']):
            folder = extraction / 'observed' / f'{entry["ordinal"]:02d}-{state}'
            scoped = module.read(folder / 'scoped-candidate.json')
            result = module.summarize_arm(folder, state, platform, prepared, prepared['controls'])
            assert result == entry['original_result'] and result['status'] == 'passed'
            injection = module.check_injection(extraction / 'observed' / f'{entry["ordinal"]:02d}-{state}-environment.json', scoped, state, entry['runner_returncode'])
            assert injection == entry['environment']
            process = scoped['cases'][1]['process']
            raw = (folder / '01-test_megaflora_performance_app' / process['log']).read_text()
            trace = module.emission_trace(raw, state, platform, scoped['cases'][1]['installed_world']['process_id'], True)
            assert trace == entry['emission_trace']
            original_results.append(result)
            replay.append({'state': state, 'seconds': result['seconds'], 'checks': result['checks'],
                           'natural_completion': result['process']['natural_completion'],
                           'all_three_original_pure_outputs_equal': True})
        module.comparable(original_results, platform)
        assert [row['seconds'] for row in replay] == wanted['seconds']
        results[platform] = {'original_bytes': wanted['original_bytes'], 'original_sha256': wanted['original_sha256'],
                             'original_members': wanted['original_members'], 'recovered_member': member,
                             'recovered_thin_bytes': len(data), 'recovered_thin_sha256': sha_bytes(data),
                             'retained_original_members': len(included), 'retained_original_bytes': retained_bytes,
                             'all_retained_bytes_compared_directly': True, 'all_original_members_streamed_crc_sha': True,
                             'only_exclusions': subset['excluded_exact_members'], 'added_metadata': added_hashes,
                             'original_reader_sha256': wanted['reader_sha256'], 'original_replays': replay,
                             'same_host_comparable_passed': True, 'derived_subset_not_original_artifact': True}

manifest_path = OUT / 'original-and-recovered-member-comparison.json'
manifest_path.write_text(json.dumps(manifest_rows, sort_keys=True, indent=2) + '\n')
result = {
    'schema': 'cybersand.s1.actual-returned-recovery-observation-verification.v1', 'status': 'passed',
    'actual_recovery_source': SOURCE, 'tree': TREE, 'run_id': 48225549431, 'run_attempt': 1,
    'producer_job_id': 148036238226, 'reviewer_job_id': 148037005907, 'producer_artifact_id': 16247392394,
    'outer_bytes': outer.stat().st_size, 'outer_sha256': OUTER_SHA,
    'inner_bytes': inner.stat().st_size, 'inner_sha256': INNER_SHA,
    'manifest_sha256': producer['manifest_sha256'], 'producer_extracted_files': producer['extracted_files'],
    'producer_recovered_heads': len(producer['recovery']['heads']),
    'producer_readable_delta_objects': producer['recovery']['delta_objects_readable'],
    'scope': 'Independent local rehash and direct comparison of recovered observation members with the actual authenticated original comparison ZIPs, followed by original pure result/injection/trace/comparable reader replay. Hosted bundle restoration belongs to its separately retained producer/reviewer receipts.',
    'platforms': results,
    'member_comparison': {'file': manifest_path.name, 'bytes': manifest_path.stat().st_size, 'sha256': sha_file(manifest_path), 'original_members': len(manifest_rows), 'directly_equal_retained_members': sum(row['retained'] for row in manifest_rows)},
    'script_sha256': sha_file(Path(__file__)),
    'new_application_execution': False, 'new_native_build': False, 'source_or_default_change': False,
    'causal_whole_case_gain_qualified': False, 'principal_transfer': False, 'physical_acceptance': False,
    'outcome_limits': ['All six original results remain specific to fdeaa.', 'The Windows whole-case difference remains descriptive: observed work and recovered census differ, and history-byte equality was not observed.', 'Both ON postcut p95 ACK tails remain worse.', 'Linux remains conservative no-reuse fallback with no gain ratio.', 'Principal P and all production defaults remain unchanged.'],
}
path = OUT / 'verification.json'
path.write_text(json.dumps(result, sort_keys=True, indent=2) + '\n')
print(json.dumps({'status': result['status'], 'report': str(path), 'report_bytes': path.stat().st_size,
                  'report_sha256': sha_file(path), 'member_comparison': result['member_comparison'],
                  'platforms': {key: {'members': value['retained_original_members'], 'bytes': value['retained_original_bytes'], 'replay': value['original_replays']} for key, value in results.items()}}))
