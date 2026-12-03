#!/usr/bin/env python3
"""Synthetic archive custody controls; these do not execute or qualify Windows."""
import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import warnings
import zipfile
import review_evaluator as review


def encoded(value):
    return (json.dumps(value, sort_keys=True) + '\n').encode()


def sha(data):
    return hashlib.sha256(data).hexdigest()


class EvaluatorCustody(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.archive = Path(self.temporary.name) / 'fixture.zip'
        self.source, self.tree = '1' * 40, '2' * 40
        self.qualification = {'source': self.source, 'ok': True, 'complete': True,
            'complete_case_registry': True, 'immutable_project_unchanged': True, 'host': 'Windows-test',
            'rows': [{'label': label, 'status': 'pass'} for label in ['import'] + [row[0] for row in review.application.CASES]]}
        self.payload = {'hosted-qualification.json': encoded(self.qualification)}
        runtime = {}
        for kind, name in [('rapier', 'backend-build.json'), ('native', 'native-candidate.json')]:
            library = 'addons/' + kind + '/fixture.dll'
            self.payload['godot/' + library] = ('synthetic nonexecutable ' + kind).encode()
            original = {'synthetic_fixture': kind}
            self.payload[name] = encoded(original)
            runtime[kind] = {'manifest': original, 'manifest_sha256': sha(self.payload[name]),
                'runtime_path': library, 'runtime_sha256': sha(self.payload['godot/' + library]),
                'candidate_source': self.source, 'candidate_tree': self.tree,
                'accepted_runtime_publication': False}
        self.manifest = {'schema': review.artifact.SCHEMA,
            'production_schema': 'cybersand.rapier-production.windows-evaluator.v1',
            'source_commit': self.source, 'source_tree': self.tree, 'disposition': 'Draft/HOLD',
            'owner_physical_acceptance': False, 'runtime': runtime}

    def write(self, duplicate=None):
        self.manifest['files_sha256'] = {name: sha(data) for name, data in self.payload.items()}
        self.manifest['qualification_sha256'] = sha(self.payload['hosted-qualification.json'])
        manifest = encoded(self.manifest)
        with zipfile.ZipFile(self.archive, 'w') as bundle:
            for name, data in self.payload.items():
                bundle.writestr(name, data)
            bundle.writestr(review.artifact.MANIFEST, manifest)
            bundle.writestr(review.artifact.SEAL, sha(manifest) + '\n')
            if duplicate:
                with warnings.catch_warnings():
                    warnings.simplefilter('ignore', UserWarning)
                    bundle.writestr(duplicate, self.payload[duplicate])
        return {'schema': 'cybersand.rapier-production.evaluator-delivery.v1', 'ok': True,
                'source': self.source, 'tree': self.tree, 'owner_physical_acceptance': False,
                'disposition': 'Draft/HOLD', 'zip': self.archive.name, 'sha256': review.admission.digest(self.archive),
                'bytes': self.archive.stat().st_size, 'manifest_sha256': sha(manifest)}

    def test_exact_custody_accepts_nonexecuted_fixture(self):
        manifest = review.validate_archive(self.archive, self.write(), self.source, self.tree)
        self.assertEqual(manifest['source_tree'], self.tree)

    def test_wrong_source_or_tree_refused(self):
        delivery = self.write()
        for source, tree in [('3' * 40, self.tree), (self.source, '4' * 40)]:
            with self.subTest(source=source, tree=tree), self.assertRaisesRegex(ValueError, 'Delivery receipt identity'):
                review.validate_archive(self.archive, delivery, source, tree)

    def test_duplicate_archive_member_refused_even_with_new_zip_digest(self):
        delivery = self.write('hosted-qualification.json')
        with self.assertRaisesRegex(ValueError, 'Duplicate evaluator ZIP entry'):
            review.validate_archive(self.archive, delivery, self.source, self.tree)

    def test_aggregate_pass_does_not_hide_missing_or_failed_process(self):
        original = copy.deepcopy(self.qualification)
        for treatment in ['missing', 'failed', 'duplicate']:
            changed = copy.deepcopy(original)
            if treatment == 'missing':
                changed['rows'].pop()
            elif treatment == 'failed':
                changed['rows'][-1]['status'] = 'fail'
            else:
                changed['rows'][-1] = dict(changed['rows'][0])
            self.payload['hosted-qualification.json'] = encoded(changed)
            delivery = self.write()
            with self.subTest(treatment=treatment), self.assertRaisesRegex(ValueError, 'application qualification rows'):
                review.validate_archive(self.archive, delivery, self.source, self.tree)

    def test_resealed_wrong_runtime_identity_refused(self):
        self.manifest['runtime']['native']['runtime_sha256'] = '0' * 64
        delivery = self.write()
        with self.assertRaisesRegex(ValueError, 'Delivered runtime differs'):
            review.validate_archive(self.archive, delivery, self.source, self.tree)

    def test_resealed_wrong_original_build_record_refused(self):
        self.payload['native-candidate.json'] = encoded({'synthetic_fixture': 'different source'})
        delivery = self.write()
        with self.assertRaisesRegex(ValueError, 'Packaged build record differs'):
            review.validate_archive(self.archive, delivery, self.source, self.tree)


if __name__ == '__main__':
    unittest.main()
