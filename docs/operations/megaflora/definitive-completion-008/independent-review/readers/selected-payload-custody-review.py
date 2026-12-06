#!/usr/bin/env python3
"""Authenticate actual retained payloads of the rejected selected-baseline trial.

The inherited original matched campaigns publish build receipts only; these
separately registered selection diagnostics retained both actual executables
and source staging. This additional read distinguishes those custody scopes.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import zipfile

p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--directory', type=Path, required=True)
p.add_argument('--output', type=Path, required=True)
a = p.parse_args()
sha = lambda raw: hashlib.sha256(raw).hexdigest()
source = 'a4c76d2b780c73363845674ff4fe8f8e96f9f733'
control = '5e8e6b2f80a40c41bad7323a9f3a13754389f167'
receipts = []
population = set()
for path in sorted(a.directory.glob('*.review.json')):
    review_raw = path.read_bytes()
    review = json.loads(review_raw)
    if review.get('kind') != 'matched' or review['reduction']['control_source'] != control:
        continue
    assert review['candidate_source'] == source
    full_raw = path.with_suffix('.full.json').read_bytes()
    assert sha(full_raw) == review['full_review_sha256']
    full = json.loads(full_raw)
    assert full['native_source_custody_verified'] and full['raw_and_work_ledgers_verified']
    archive = a.directory / (str(review['artifact_id']) + '.zip')
    raw = archive.read_bytes()
    assert sha(raw) == review['archive_sha256']
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        assert len(z.namelist()) == len(set(z.namelist()))
        reports = [n for n in z.namelist() if n.endswith('/report.json')]
        assert reports == ['matched/report.json']
        report_raw = z.read(reports[0])
        assert sha(report_raw) == review['source_report_sha256']
        report = json.loads(report_raw)
        payloads = {}
        for role, commit in (('control', control), ('candidate', source)):
            declared, build = report['source_inputs'][role], report['builds'][role]
            assert declared['commit'] == commit and build['source'] == declared
            for name, digest in declared['inputs'].items():
                assert sha(z.read(f'matched/sources/{role}/{name}')) == digest
            assert sha(z.read(f'matched/sources/{role}/native/bench/megaflora_scale.cpp')) == build['apparatus_sha256']
            binary = z.read(f'matched/build/{role}/megaflora-scale')
            portable = z.read(f'matched/portable-native/{role}-megaflora-scale')
            assert sha(binary) == sha(portable) == build['binary_sha256']
            for process in build['processes']:
                assert process['returncode'] == 0 and not process.get('timed_out', False)
                assert sha(z.read(f'matched/build/{role}/' + PurePosixPath(process['log']).name)) == process['log_sha256']
            for group in report['groups']:
                for run in group['runs']:
                    if run['role'] == role:
                        assert run['process']['command'][0] == build['processes'][-1]['command'][-1]
            payloads[role] = {'source_commit': commit, 'native_inputs_checked': len(declared['inputs']),
                              'binary_bytes': len(binary), 'binary_sha256': sha(binary),
                              'portable_copy_identical': True, 'actual_build_logs_authenticated': True}
        for group in report['groups']:
            key = group['case'], group['workers']
            assert key not in population and group['qualified_comparison']
            population.add(key)
        receipts.append({'artifact_id': review['artifact_id'], 'archive_sha256': sha(raw),
                         'independent_review_sha256': sha(review_raw), 'full_review_sha256': sha(full_raw),
                         'source_report_sha256': sha(report_raw), 'payloads': payloads})
families = ['botanical-forest-' + size for size in ('512x512', '1024x1024', '2048x1024', '4096x1024', '8192x1024')]
families += ['botanical-fungal-' + size for size in ('512x512', '1024x1024', '8192x1024')]
families += ['botanical-rested-cut-recovery-2048x1024']
assert population == {(case, workers) for case in families for workers in (1, 4)} and len(receipts) == 18
result = {'schema': 'cybersand.megaflora-008.selected-payload-custody-review.v1',
          'status': 'ACTUAL-RETAINED-PAYLOADS-AUTHENTICATED', 'source_commit': source, 'control_source': control,
          'candidate_selected': False, 'native_execution_repeated': False,
          'registered_groups': 18, 'actual_executables_checked': 36, 'identical_portable_copies_checked': 36,
          'reader_sha256': sha(Path(__file__).read_bytes()), 'receipts': receipts,
          'scope': 'Only the explicitly registered selection diagnostics retained these source/executable bytes. Inherited original matched artifacts retain producer build/execution receipts and binary identities instead.'}
assert not a.output.exists()
a.output.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
print(json.dumps({'status': result['status'], 'groups': 18, 'actual_executables': 36}))
