"""Negative controls for explicit original-artifact/native-input reuse."""
from __future__ import annotations
import copy
import unittest

import request


def retained_request():
    # Pure selector fixture, independent of whether the next committed request
    # asks for a fresh build or retained binaries. No provider execution claim.
    return {'schema': 'objectshard-m4-resilience-campaign-v1', 'request_sequence': 1,
            'phase': 'retained', 'runtime_source': 'a' * 40,
            'runtime_publication': False, 'merge_authorized': False,
            'full_integrated_qualification': 'deferred until owner physical retest',
            'retained_runtime': {'source_tree': 'b' * 40, 'run_id': 41, 'run_attempt': 1,
                'artifacts': {platform: {'id': index + 10, 'job_id': index + 20,
                    'name': f'objectshard-resilience-runtime-{platform}-41-1',
                    'sha256': ('c' if platform == 'linux' else 'd') * 64}
                    for index, platform in enumerate(('linux', 'windows'))}}}


def provider(value, platform='windows'):
    retained = value['retained_runtime']; pin = retained['artifacts'][platform]
    return {'id': pin['id'], 'name': pin['name'], 'digest': 'sha256:' + pin['sha256'],
            'expired': False, 'size_in_bytes': 2821977,
            'workflow_run': {'id': retained['run_id'], 'head_sha': value['runtime_source'],
                             'head_branch': request.BRANCH, 'repository_id': request.REPOSITORY_ID,
                             'head_repository_id': request.REPOSITORY_ID}}


class RetainedSelection(unittest.TestCase):
    def test_complete_platform_pins_are_required_and_build_cannot_borrow_them(self):
        value = retained_request()
        self.assertEqual(request.validate(value), value)
        for field, changed in [('phase', 'publish'), ('phase', 'build'),
                               ('runtime_source', None), ('runtime_source', 'not-a-commit'),
                               ('runtime_publication', True), ('merge_authorized', True)]:
            with self.subTest(field=field, changed=changed), self.assertRaises(Exception):
                request.validate({**value, field: changed})
        for missing in ('source_tree', 'run_id', 'run_attempt', 'artifacts'):
            changed = copy.deepcopy(value); del changed['retained_runtime'][missing]
            with self.subTest(missing=missing), self.assertRaises(Exception): request.validate(changed)
        for platform in ('linux', 'windows'):
            for field, replacement in [('id', True), ('id', 0), ('name', 'stale'), ('sha256', 'bad')]:
                changed = copy.deepcopy(value)
                changed['retained_runtime']['artifacts'][platform][field] = replacement
                with self.subTest(platform=platform, field=field), self.assertRaises(Exception):
                    request.validate(changed)

    def test_provider_source_run_digest_repository_and_expiry_are_independent(self):
        value = retained_request(); metadata = provider(value)
        self.assertEqual(request.validate_provider(value, 'windows', metadata),
                         value['retained_runtime']['artifacts']['windows'])
        for field, changed in [('id', metadata['id'] + 1), ('name', 'wrong'), ('expired', True),
                               ('digest', 'sha256:' + '0' * 64), ('size_in_bytes', 0),
                               ('size_in_bytes', 33 * 1024**2)]:
            with self.subTest(field=field), self.assertRaises(Exception):
                request.validate_provider(value, 'windows', {**metadata, field: changed})
        for field, changed in [('id', 1), ('head_sha', '0' * 40), ('head_branch', 'main'),
                               ('repository_id', 1), ('head_repository_id', 1)]:
            altered = copy.deepcopy(metadata); altered['workflow_run'][field] = changed
            with self.subTest(field=field), self.assertRaises(Exception):
                request.validate_provider(value, 'windows', altered)
        with self.assertRaises(Exception): request.validate_provider(value, 'linux', metadata)
        changed_source = {**value, 'runtime_source': '7c247eb927c474c33d4fb7fd9e16697e3b959f67'}
        with self.assertRaises(Exception): request.validate_provider(changed_source, 'windows', metadata)

    def test_only_the_exact_successful_original_build_job_is_admitted(self):
        value = retained_request(); retained = value['retained_runtime']
        job = {'id': retained['artifacts']['windows']['job_id'], 'name': 'Exact candidate runtime windows',
               'run_id': retained['run_id'], 'run_attempt': retained['run_attempt'],
               'head_sha': value['runtime_source'], 'status': 'completed', 'conclusion': 'success'}
        self.assertEqual(request.validate_original_job(value, 'windows', job), job)
        for field, changed in [('id', 1), ('name', 'Exact candidate runtime linux'), ('run_id', 1),
                               ('run_attempt', 2), ('head_sha', '0' * 40), ('status', 'in_progress'),
                               ('conclusion', 'failure'), ('conclusion', 'cancelled'), ('conclusion', 'skipped')]:
            with self.subTest(field=field, changed=changed), self.assertRaises(Exception):
                request.validate_original_job(value, 'windows', {**job, field: changed})


if __name__ == '__main__': unittest.main()
