"""Negative controls for the explicit cumulative, fresh-source campaign."""
import copy
import unittest

import admission_request as admission


class AdmissionClosureRequestTests(unittest.TestCase):
    def request(self):
        return {'schema': 'objectshard-m4-admission-closure-campaign-v1',
                'request_sequence': 2, 'phase': 'build', 'runtime_source': None,
                'retained_runtime': None, 'runtime_publication': False,
                'merge_authorized': False,
                'full_integrated_qualification': admission.CLOSURE_SCOPE,
                'integrated_source': admission.CLOSURE_BASE,
                'accepted_main': admission.MAIN,
                'donors': copy.deepcopy(admission.CLOSURE_DONORS)}

    def test_complete_request_admitted(self):
        value = self.request()
        self.assertEqual(admission.validate_closure(value), value)

    def test_retained_bytes_and_unreviewed_ancestry_refused(self):
        for key, value in [('phase', 'retained'), ('runtime_source', 'a' * 40),
                           ('retained_runtime', {}), ('integrated_source', 'a' * 40),
                           ('accepted_main', 'b' * 40), ('donors', {})]:
            with self.subTest(key=key):
                request = self.request(); request[key] = value
                with self.assertRaises((ValueError, RuntimeError)):
                    admission.validate_closure(request)

    def test_no_implicit_publication_merge_or_owner_acceptance(self):
        for key, value in [('runtime_publication', True), ('merge_authorized', True),
                           ('full_integrated_qualification', 'passed'),
                           ('request_sequence', True), ('request_sequence', 1)]:
            with self.subTest(key=key, value=value):
                request = self.request(); request[key] = value
                with self.assertRaises((ValueError, RuntimeError)):
                    admission.validate_closure(request)


if __name__ == '__main__':
    unittest.main()
