"""Reject ambiguous/relabelled build requests; no application execution claimed."""
import unittest

import campaign_request


class CampaignRequestTests(unittest.TestCase):
    def fresh(self, phase='delivery'):
        return dict(schema=campaign_request.SCHEMA, request_sequence=1, phase=phase,
                    runtime_run=None, runtime_attempt=None, runtime_source=None)

    def test_fresh_campaign_cannot_relabel_a_retained_build(self):
        for phase in ('hold', 'build', 'delivery'):
            value = self.fresh(phase)
            campaign_request.validate(value)
            value.update(runtime_run=1, runtime_attempt=1, runtime_source='a' * 40)
            with self.subTest(phase=phase), self.assertRaises(ValueError):
                campaign_request.validate(value)

    def test_retained_qualification_requires_all_original_coordinates(self):
        value = self.fresh('qualify')
        with self.assertRaises(ValueError): campaign_request.validate(value)
        value.update(runtime_run=2, runtime_attempt=1, runtime_source='a' * 40)
        campaign_request.validate(value)
        for field, bad in (('runtime_run', True), ('runtime_attempt', 0),
                           ('runtime_source', 'a' * 39), ('runtime_source', 'latest')):
            with self.subTest(field=field, bad=bad), self.assertRaises(ValueError):
                campaign_request.validate({**value, field: bad})

    def test_unregistered_switches_and_boolean_sequences_refuse(self):
        for value in ({**self.fresh(), 'allow_dirty': True},
                      {**self.fresh(), 'request_sequence': True},
                      {**self.fresh(), 'phase': 'publish'},
                      {**self.fresh(), 'schema': 'foreign-v1'}):
            with self.subTest(value=value), self.assertRaises(ValueError):
                campaign_request.validate(value)


if __name__ == '__main__':
    unittest.main()
