#!/usr/bin/env python3
"""Separately diagnose the frozen raw/canonical source-ledger mismatch on actual ZIP bytes."""
from __future__ import annotations
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import tarfile
import zipfile
import review
import review_owner_archive as owner
from source_identity_successor import verify_archive_source_inputs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-root', type=Path, required=True)
    parser.add_argument('--owner-evidence', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    root = args.source_root.resolve(strict=True)
    original = args.owner_evidence.resolve(strict=True)
    output = args.output.resolve()
    review.require(not output.exists(), 'Use a new diagnostic output directory')
    output.mkdir(parents=True)
    result = {'schema': 'cybersand.material-convergence.source-contract-successor-diagnostic.v1',
        'status': 'running', 'source_commit': review.SOURCE, 'source_tree': review.TREE,
        'review_source': os.environ.get('GITHUB_SHA'), 'review_run_id': os.environ.get('GITHUB_RUN_ID'),
        'review_attempt': os.environ.get('GITHUB_RUN_ATTEMPT'),
        'frozen_publication_status': 'failed', 'frozen_publication_failure_run': 47040170858,
        'frozen_publication_failure_job': 144026307457,
        'production_patch_applied': False, 'runtime_publication_eligible': False,
        'actual_target_execution_repeated': False, 'physical_owner_acceptance': False,
        'disposition': 'Draft/HOLD'}
    try:
        for expression, expected in (('HEAD', review.SOURCE), ('HEAD^{tree}', review.TREE)):
            review.require(subprocess.check_output(['git', '-C', str(root), 'rev-parse', expression],
                text=True).strip() == expected, 'Source-contract diagnostic requires the exact frozen source')
        for name in ('tools/material_convergence/publication.py', 'tools/ci/run_material_audition_qualification.py'):
            expected = subprocess.check_output(['git', '-C', str(root), 'show', review.SOURCE + ':' + name])
            review.require((root / name).read_bytes() == expected, 'A frozen production validator was changed')
        prior = json.loads((original / 'review.json').read_text())
        review.require(prior.get('status') == 'passed' and prior.get('source_commit') == review.SOURCE and
            prior.get('source_tree') == review.TREE and prior.get('outer_archive', {}).get('sha256') == owner.ARTIFACT['sha256'],
            'The complete original owner-archive byte review must pass first')
        sealed = json.loads((original / owner.SIDECAR).read_text())
        archive = original / owner.INNER
        owner.validate_identity(sealed, archive.stat().st_size)
        review.require(review.sha(archive) == sealed['archive_sha256'], 'Original inner ZIP changed before diagnosis')
        publication = review.private_module('unchanged_source_contract_publication', root / 'tools/material_convergence/publication.py')
        custody = publication.custody
        frozen = custody.source_identity(root)
        review.require(len(frozen['execution_inputs']) == 2907 and len(frozen['native_inputs']) == 128,
            'Complete original source inventory is required')
        candidate_dir = output / 'candidate'
        candidate_dir.mkdir()
        with zipfile.ZipFile(archive) as zipped:
            identity_raw = zipped.read(publication.evaluator.MANIFEST)
            review.require(hashlib.sha256(identity_raw).hexdigest() == sealed['package_manifest_sha256'],
                'Raw owner manifest changed')
            identity = json.loads(identity_raw)
            for name in (custody.MANIFEST, 'cybersand_native.windows.x86_64.dll', 'toolchain.txt'):
                member = 'qualification/candidate/' + name
                raw = zipped.read(member)
                review.require(hashlib.sha256(raw).hexdigest() == identity['files_sha256'][member],
                    'Bundled candidate raw member changed: ' + name)
                (candidate_dir / name).write_bytes(raw)
            candidate = custody.verify(root, candidate_dir, 'windows')
            review.require(candidate['source_commit'] == review.SOURCE and candidate['source_tree'] == review.TREE and
                candidate['native_sha256'] == review.RUNTIMES['windows'] and candidate['run_id'] == str(review.RUN) and
                candidate['run_attempt'] == '1' and candidate['toolchain_drift'] is False,
                'Bundled candidate belongs to another source, build or attempt')
            mismatches = [{'path': name, 'raw_manifest_sha256': identity['files_sha256'].get('source/' + name),
                'canonical_execution_sha256': digest} for name, digest in sorted(candidate['execution_inputs'].items())
                if identity['files_sha256'].get('source/' + name) != digest]
            review.require(len(mismatches) == 34, 'The exact frozen guard failure has changed')
            correction = verify_archive_source_inputs(zipped, identity, candidate, custody)
            review.require(correction['checked_inputs'] == 2907 and
                {row['path'] for row in correction['normalizations']} == {row['path'] for row in mismatches},
                'Canonical comparison did not explain exactly the original raw-ledger mismatches')
            with tarfile.open(output / 'original-crlf-members.tar.gz', 'w:gz') as retained:
                for row in correction['normalizations']:
                    raw = zipped.read('source/' + row['path'])
                    entry = tarfile.TarInfo('source/' + row['path'])
                    entry.size = len(raw)
                    retained.addfile(entry, io.BytesIO(raw))
            result['canonical_source_comparison'] = correction
            result['frozen_raw_guard_mismatches'] = mismatches
            result['source_identity'] = {key: candidate[key] for key in ('source_commit', 'source_tree', 'native_sha256', 'run_id', 'run_attempt')}
            review.write(output / 'candidate-manifest.json', candidate)
        review.require(review.sha(archive) == sealed['archive_sha256'], 'Original inner ZIP changed during diagnosis')
        result.update(status='passed', archive_sha256=sealed['archive_sha256'],
            archive_bytes=sealed['archive_bytes'], package_manifest_sha256=sealed['package_manifest_sha256'],
            original_source_member_archive_sha256=review.sha(output / 'original-crlf-members.tar.gz'),
            reserialized_candidate_manifest_sha256=review.sha(output / 'candidate-manifest.json'),
            bundled_candidate_manifest_sha256=review.sha(candidate_dir / custody.MANIFEST),
            helper_sha256=review.sha(Path(__file__).with_name('source_identity_successor.py')),
            unapplied_patch_sha256=review.sha(Path(__file__).with_name('publication-source-identity-successor.patch')),
            scope='The standalone successor verifies actual archived raw bytes and the existing canonical source policy. Frozen 6571 publication remains FAILED; this is not a complete modified publication replay, runtime publication, target execution or owner acceptance.')
    except BaseException as error:
        result.update(status='failed', error_type=type(error).__name__, error=str(error))
        raise
    finally:
        review.write(output / 'review.json', result)
        review.emit_file('MATERIAL_SOURCE_CONTRACT_DIAGNOSTIC_JSON', output / 'review.json')


if __name__ == '__main__':
    main()
