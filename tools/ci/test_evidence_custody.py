"""Real disposable promisor repositories; no external service or owner data."""
from __future__ import annotations

import importlib.util
import copy
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('evidence_custody', ROOT/'tools/docs/evidence_custody.py')
subject = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(subject)


class PromisorCustody(unittest.TestCase):
    def git(self, directory, *arguments, input=None, env=None):
        return subprocess.check_output(['git', '-C', str(directory), *arguments], input=input,
                                       stderr=subprocess.PIPE, env=env)

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='custody-promisor-')
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.origin = self.root/'origin'
        self.origin.mkdir()
        self.git(self.origin, 'init', '--quiet')
        self.git(self.origin, 'config', 'uploadpack.allowFilter', 'true')
        self.git(self.origin, 'config', 'uploadpack.allowAnySHAInWant', 'true')
        self.payload = b'Immutable disposable evidence specimen.\n'
        (self.origin/'evidence.md').write_bytes(self.payload)
        self.git(self.origin, 'add', 'evidence.md')
        self.git(self.origin, '-c', 'user.name=Custody Test', '-c', 'user.email=custody@invalid.example',
                 'commit', '--quiet', '-m', 'Disposable specimen')
        self.blob = self.git(self.origin, 'rev-parse', 'HEAD:evidence.md').decode().strip()
        self.commit = self.git(self.origin, 'rev-parse', 'HEAD').decode().strip()
        self.clone = self.root/'partial'
        # file:// makes Git use its actual local upload-pack filter/transport.
        # The external network is never needed by this fixture.
        self.git(self.root, 'clone', '--quiet', '--filter=blob:none', '--no-checkout',
                 self.origin.as_uri(), str(self.clone))
        self.assertEqual(self.presence(), self.blob+' missing')

    def presence(self):
        return self.git(self.clone, 'cat-file', '--batch-check', input=(self.blob+'\n').encode(),
                        env=os.environ | {'GIT_NO_LAZY_FETCH': '1'}).decode().strip()

    def fetch_children(self, trace):
        events = [json.loads(line) for line in trace.read_text().splitlines()]
        return [event['argv'] for event in events
                if event.get('event') == 'child_start' and 'fetch' in event.get('argv', [])]

    def assert_missing_without_transport(self, action):
        trace = self.root/'guarded-trace.jsonl'
        # A caller cannot accidentally re-enable fetching through its inherited
        # environment; the custody helper controls this read-only boundary.
        with patch.dict(os.environ, {'GIT_TRACE2_EVENT': str(trace), 'GIT_NO_LAZY_FETCH': '0'}):
            with self.assertRaisesRegex(ValueError, 'unavailable locally'):
                action()
        self.assertEqual(self.fetch_children(trace), [])
        self.assertEqual(self.presence(), self.blob+' missing')

    def test_missing_tree_blob_refuses_without_implicit_transport(self):
        self.assert_missing_without_transport(lambda: subject.tree(self.clone, self.commit, 'evidence.md'))

    def test_missing_batch_blob_refuses_without_implicit_transport(self):
        self.assert_missing_without_transport(lambda: subject.read_blobs(self.clone, [{'git_blob': self.blob}]))

    def test_unguarded_git_control_really_fetches_the_promised_blob(self):
        trace = self.root/'unguarded-trace.jsonl'
        data = self.git(self.clone, 'cat-file', 'blob', self.blob,
                        env=os.environ | {'GIT_TRACE2_EVENT': str(trace), 'GIT_NO_LAZY_FETCH': '0'})
        self.assertEqual(data, self.payload)
        self.assertTrue(self.fetch_children(trace))
        self.assertNotIn('missing', self.presence())

    def test_explicit_targeted_fetch_restores_verified_local_reads(self):
        head = self.git(self.clone, 'rev-parse', 'HEAD')
        self.git(self.clone, 'fetch', '--no-tags', '--no-write-fetch-head', '--stdin', 'origin',
                 input=(self.blob+'\n').encode())
        rows = subject.tree(self.clone, self.commit, 'evidence.md')
        self.assertEqual(rows, [{'path': 'evidence.md', 'git_blob': self.blob, 'bytes': len(self.payload)}])
        self.assertEqual(subject.read_blobs(self.clone, rows), {self.blob: self.payload})
        self.assertEqual(self.git(self.clone, 'rev-parse', 'HEAD'), head)


class ManifestCustody(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='custody-manifest-')
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.repo = self.root/'source'
        self.repo.mkdir()
        self.git('init', '-q')
        self.git('config', 'user.name', 'Custody Test')
        self.git('config', 'user.email', 'custody@example.invalid')
        self.payload = b'Original evidence bytes\r\nwith exact whitespace.\n'
        (self.repo/'evidence.txt').write_bytes(self.payload)
        self.git('add', '.')
        self.git('commit', '-qm', 'Immutable evidence fixture')
        self.commit = self.git('rev-parse', 'HEAD').strip()
        self.manifest = subject.create(self.repo, self.commit, ['evidence.txt'])

    def git(self, *args):
        return subprocess.check_output(['git', '-C', str(self.repo), *args], text=True)

    def test_real_manifest_extracts_exact_bytes_despite_changed_checkout(self):
        (self.repo/'evidence.txt').write_text('New unrelated working bytes\n')
        output = self.root/'recovered.txt'
        receipt = subject.extract(self.repo, self.manifest, 'evidence.txt', output, expected_commit=self.commit)
        self.assertEqual(output.read_bytes(), self.payload)
        self.assertEqual(receipt['status'], 'passed')
        self.assertEqual(receipt['remote_availability'], 'not-checked')
        self.assertEqual((self.repo/'evidence.txt').read_text(), 'New unrelated working bytes\n')

    def test_existing_target_preserved_and_temporary_retired(self):
        output = self.root/'recovered.txt'
        output.write_bytes(b'Existing valid target')
        with self.assertRaises(FileExistsError):
            subject.extract(self.repo, self.manifest, 'evidence.txt', output, expected_commit=self.commit)
        self.assertEqual(output.read_bytes(), b'Existing valid target')
        self.assertEqual(list(self.root.glob('.recovered.txt.*')), [])

    def test_failed_publication_cleans_stage_and_subsequent_extract_succeeds(self):
        output = self.root/'recovered.txt'
        with patch.object(subject.os, 'link', side_effect=PermissionError('controlled link refusal')):
            with self.assertRaises(PermissionError):
                subject.extract(self.repo, self.manifest, 'evidence.txt', output, expected_commit=self.commit)
        self.assertFalse(output.exists())
        self.assertEqual(list(self.root.glob('.recovered.txt.*')), [])
        subject.extract(self.repo, self.manifest, 'evidence.txt', output, expected_commit=self.commit)
        self.assertEqual(output.read_bytes(), self.payload)

    def test_incomplete_staged_output_cannot_be_published(self):
        output = self.root/'recovered.txt'
        with patch.object(Path, 'read_bytes', return_value=b'truncated'):
            with self.assertRaisesRegex(OSError, 'readback differs'):
                subject.extract(self.repo, self.manifest, 'evidence.txt', output, expected_commit=self.commit)
        self.assertFalse(output.exists())
        self.assertEqual(list(self.root.glob('.recovered.txt.*')), [])

    def test_committed_output_reports_cleanup_failure_truthfully(self):
        output = self.root/'recovered.txt'
        with patch.object(Path, 'unlink', side_effect=PermissionError('controlled retirement refusal')):
            receipt = subject.extract(self.repo, self.manifest, 'evidence.txt', output, expected_commit=self.commit)
        self.assertEqual(output.read_bytes(), self.payload)
        self.assertTrue(receipt['output']['committed'])
        self.assertEqual(receipt['output']['cleanup'], 'retained-stage')
        staged = Path(receipt['output']['retained_stage'])
        self.assertEqual(staged.read_bytes(), self.payload)
        staged.unlink()

    def test_failed_publication_preserves_primary_failure_if_cleanup_also_fails(self):
        output = self.root/'recovered.txt'
        with patch.object(subject.os, 'link', side_effect=PermissionError('primary publication refusal')):
            with patch.object(Path, 'unlink', side_effect=PermissionError('secondary cleanup refusal')):
                with self.assertRaises(subject.CustodyOutputError) as caught:
                    subject.extract(self.repo, self.manifest, 'evidence.txt', output, expected_commit=self.commit)
        self.assertFalse(output.exists())
        self.assertIn('primary publication refusal', caught.exception.primary_error)
        staged = Path(caught.exception.retained_stage)
        self.assertEqual(staged.read_bytes(), self.payload)
        staged.unlink()

    def test_independent_commit_pin_blocks_manifest_source_substitution(self):
        with self.assertRaisesRegex(ValueError, 'expected commit'):
            subject.verify(self.repo, self.manifest, expected_commit='f'*40)

    def test_changed_hash_size_blob_or_provenance_is_refused(self):
        for field, value in [('sha256','0'*64), ('bytes',1), ('git_blob','f'*40), ('immutable_url','https://example.invalid/other')]:
            with self.subTest(field=field):
                altered = copy.deepcopy(self.manifest)
                altered['items'][0][field] = value
                with self.assertRaisesRegex(ValueError, 'differs from independently'):
                    subject.verify(self.repo, altered, expected_commit=self.commit)

    def test_mutable_or_abbreviated_source_identifiers_are_refused(self):
        for ref in ['HEAD', 'main', self.commit[:12], '--help']:
            with self.subTest(ref=ref), self.assertRaisesRegex(ValueError, 'full lowercase immutable'):
                subject.create(self.repo, ref, ['evidence.txt'])

    def test_missing_file_cannot_fall_back_to_live_checkout(self):
        (self.repo/'new.txt').write_text('Not in pinned commit')
        with self.assertRaisesRegex(subject.EvidenceUnavailable, 'absent from the immutable'):
            subject.create(self.repo, self.commit, ['new.txt'])

    def test_duplicate_nonliteral_and_escaping_paths_are_refused(self):
        with self.assertRaisesRegex(ValueError, 'unique explicit'):
            subject.create(self.repo, self.commit, ['evidence.txt', 'evidence.txt'])
        for path in ['../evidence.txt', '/evidence.txt', 'a/../evidence.txt', './evidence.txt', '.git/config', ':(glob)*']:
            with self.subTest(path=path), self.assertRaises(ValueError):
                subject.create(self.repo, self.commit, [path])

    def test_symlink_is_not_verified_as_its_target_bytes(self):
        try:
            (self.repo/'alias.txt').symlink_to('evidence.txt')
        except OSError as exc:
            self.skipTest(str(exc))
        self.git('add', '.')
        self.git('commit', '-qm', 'Symlink fixture')
        commit = self.git('rev-parse', 'HEAD').strip()
        with self.assertRaisesRegex(ValueError, 'regular file'):
            subject.create(self.repo, commit, ['alias.txt'])

    def test_lfs_pointer_is_reported_as_unavailable_payload(self):
        (self.repo/'pointer.txt').write_text('version https://git-lfs.github.com/spec/v1\noid sha256:'+'0'*64+'\nsize 1234\n')
        self.git('add', '.')
        self.git('commit', '-qm', 'Pointer fixture')
        commit = self.git('rev-parse', 'HEAD').strip()
        with self.assertRaisesRegex(subject.EvidenceUnavailable, 'payload is not verified'):
            subject.create(self.repo, commit, ['pointer.txt'])

    def test_unregistered_extract_path_and_legacy_schema_are_refused(self):
        with self.assertRaisesRegex(ValueError, 'not in the verified'):
            subject.extract(self.repo, self.manifest, 'other.txt', self.root/'new', expected_commit=self.commit)
        with self.assertRaisesRegex(ValueError, 'Unsupported custody manifest'):
            subject.verify(self.repo, {'schema': 1}, expected_commit=self.commit)

    def test_duplicate_manifest_json_key_is_rejected(self):
        with self.assertRaisesRegex(ValueError, 'Duplicate custody JSON'):
            json.loads('{"schema": 1, "schema": 2}', object_pairs_hook=subject.unique_pairs)

    def test_aggregate_payload_bound_refuses_before_materializing_blobs(self):
        original_git = subject.git
        calls = []
        def tracked_git(*args):
            calls.append(args[1:])
            return original_git(*args)
        with patch.object(subject, 'MAX_TOTAL_BYTES', len(self.payload)-1), patch.object(subject, 'git', side_effect=tracked_git):
            with self.assertRaisesRegex(ValueError, 'aggregate payload bound'):
                subject.create(self.repo, self.commit, ['evidence.txt'])
        self.assertFalse(any(args[:2] == ('cat-file', 'blob') for args in calls))


if __name__ == '__main__':
    unittest.main()
