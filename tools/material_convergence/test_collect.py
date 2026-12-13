"""Pagination and source identity controls for hosted admission metadata."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock
import collect


class Collection(unittest.TestCase):
    def test_second_page_is_retained(self):
        rows = [{'id': i} for i in range(1, 102)]
        client = Mock(); client.json.side_effect = [
            {'total_count': 101, 'jobs': rows[:100]}, {'total_count': 101, 'jobs': rows[100:]}]
        self.assertEqual(rows, collect.inventory(client, '/exact/attempt/2/jobs', 'jobs')['jobs'])
        self.assertEqual(2, client.json.call_count)

    def test_short_or_repeated_page_cannot_claim_completion(self):
        for payload in ({'total_count': 2, 'jobs': [{'id': 1}]},
                        {'total_count': 2, 'jobs': [{'id': 1}, {'id': 1}]}):
            client = Mock(); client.json.return_value = payload
            with self.assertRaises(ValueError): collect.inventory(client, '/jobs', 'jobs')

    def test_other_source_or_attempt_is_refused(self):
        with tempfile.TemporaryDirectory() as directory:
            client = Mock(); client.json.side_effect = [
                {'total_count': 0, 'artifacts': []}, {'id': 7, 'run_attempt': 1, 'head_sha': 'b'*40}]
            with self.assertRaisesRegex(ValueError, 'source/attempt'):
                collect.collect(client, 7, 1, 'a'*40, Path(directory)/'evidence')

    def test_prior_snapshot_is_never_overwritten(self):
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaisesRegex(ValueError, 'Retain earlier'):
                collect.collect(Mock(), 7, 1, 'a'*40, Path(directory))

if __name__ == '__main__': unittest.main()
