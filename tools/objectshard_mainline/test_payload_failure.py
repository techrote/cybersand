"""Actual-file forensic reader controls; these are not application evidence."""
from __future__ import annotations

import copy
import hashlib
import json
import os
from pathlib import Path
import stat
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
import zipfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import extracted
import payload_failure


def digest(data):
    return hashlib.sha256(data).hexdigest()


def unit_payload():
    # Opaque bytes deliberately do not pretend to be a valid application index.
    return {
        payload_failure.INDEX: b'DIRC\x00unit-only-original-index\x00',
        'a-first.txt': b'original first file\n',
        'nested/missing.txt': b'original nested file\n',
        'z-last.txt': b'original last file\n',
        'keep.txt': b'unchanged payload\n',
    }


def unit_manifest(files):
    return {'source_commit': 'a' * 40, 'source_tree': 'b' * 40,
            'test_scope': 'reader-unit fixture, no engine execution',
            'files_sha256': {name: digest(data) for name, data in files.items()}}


def write_archive(path, files):
    with zipfile.ZipFile(path, 'x', zipfile.ZIP_DEFLATED) as bundle:
        for name, data in files.items():
            bundle.writestr(name, data)


def tree_bytes(root):
    result = {}
    for path in sorted(root.rglob('*')):
        name = path.relative_to(root).as_posix()
        if path.is_symlink():
            result[name] = ('symlink', os.readlink(path))
        elif path.is_file():
            result[name] = ('file', path.read_bytes())
        elif path.is_dir():
            result[name] = ('directory',)
    return result


class PayloadFailureTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.base = Path(temporary.name)
        self.installation = self.base / 'installation'
        self.output = self.base / 'evidence'
        self.archive = self.base / 'original.zip'
        self.files = unit_payload()
        self.manifest = unit_manifest(self.files)
        for name, data in self.files.items():
            path = self.installation / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        write_archive(self.archive, self.files)

    def capture(self):
        archive_before = self.archive.read_bytes()
        installation_before = tree_bytes(self.installation)
        expected_before = copy.deepcopy(self.manifest)
        summary = payload_failure.capture(
            self.installation, self.archive, self.manifest, self.output)
        record_path = self.base / summary['path']
        record = json.loads(record_path.read_bytes())
        self.assertEqual(digest(record_path.read_bytes()), summary['sha256'])
        self.assertEqual(self.manifest, expected_before)
        self.assertEqual(self.archive.read_bytes(), archive_before)
        self.assertEqual(tree_bytes(self.installation), installation_before)
        self.assertEqual(record['qualification_result'], 'not_a_qualification')
        self.assertEqual(summary['qualification_result'], 'not_a_qualification')
        self.assertTrue(record['expected_payload_census']['complete'])
        self.assertEqual(record['expected_payload_census']['observed_count'], len(self.files))
        self.assertLessEqual(record['current_index']['finished']['monotonic_ns'],
                             record['expected_payload_census']['started']['monotonic_ns'])
        return record

    def symlink(self, path, target, directory=False):
        try:
            path.symlink_to(target, target_is_directory=directory)
        except (NotImplementedError, OSError) as error:
            self.skipTest('Actual filesystem symlink unavailable: ' + str(error))

    def test_changed_index_keeps_both_exact_originals_without_repair(self):
        current = b'DIRC\x00unit-only-changed-stat-bytes\x00'
        (self.installation / payload_failure.INDEX).write_bytes(current)
        record = self.capture()
        self.assertEqual((self.output / 'current-index.bin').read_bytes(), current)
        self.assertEqual((self.output / 'archive-index.bin').read_bytes(),
                         self.files[payload_failure.INDEX])
        self.assertTrue(record['archive_index']['matches_admitted_manifest'])
        self.assertEqual(record['current_index']['sha256'], digest(current))
        self.assertEqual([row['path'] for row in record['expected_payload_census']['mismatches']],
                         [payload_failure.INDEX])

    def test_missing_current_index_is_evidence_not_an_empty_replacement(self):
        (self.installation / payload_failure.INDEX).unlink()
        record = self.capture()
        self.assertEqual(record['current_index']['state'], 'missing')
        self.assertFalse((self.output / 'current-index.bin').exists())
        self.assertTrue(record['archive_index']['matches_admitted_manifest'])
        self.assertEqual(record['expected_payload_census']['matched_count'], len(self.files) - 1)

    def test_full_census_continues_after_multiple_faults_and_excludes_regeneration(self):
        (self.installation / payload_failure.INDEX).write_bytes(b'changed index')
        (self.installation / 'a-first.txt').write_bytes(b'changed content')
        (self.installation / 'nested/missing.txt').unlink()
        (self.installation / 'z-last.txt').unlink()
        (self.installation / 'z-last.txt').mkdir()
        for name in ('source/godot/.godot/cache.bin', 'userdata/owner-result.json'):
            path = self.installation / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b'generated data outside the admitted payload')
        record = self.capture()
        census = record['expected_payload_census']
        self.assertEqual(census['expected_count'], 5)
        self.assertEqual(census['matched_count'], 1)
        mismatches = {row['path']: row['observed']['state'] for row in census['mismatches']}
        self.assertEqual(mismatches, {payload_failure.INDEX: 'regular',
            'a-first.txt': 'regular', 'nested/missing.txt': 'missing', 'z-last.txt': 'not_regular'})

    def test_current_index_symlink_is_not_followed(self):
        index = self.installation / payload_failure.INDEX
        index.unlink()
        target = self.base / 'external-index'
        target.write_bytes(b'external bytes must not be captured')
        self.symlink(index, target)
        record = self.capture()
        self.assertEqual(record['current_index']['state'], 'symlink')
        self.assertFalse((self.output / 'current-index.bin').exists())
        self.assertEqual(target.read_bytes(), b'external bytes must not be captured')

    def test_index_parent_symlink_is_not_followed(self):
        parent = self.installation / 'source/.git'
        (parent / 'index').unlink()
        parent.rmdir()
        target = self.base / 'external-git'
        target.mkdir()
        (target / 'index').write_bytes(b'external parent index')
        self.symlink(parent, target, directory=True)
        record = self.capture()
        self.assertEqual(record['current_index']['state'], 'symlink')
        self.assertEqual(record['current_index']['at'], 'source/.git')
        self.assertFalse((self.output / 'current-index.bin').exists())
        self.assertEqual((target / 'index').read_bytes(), b'external parent index')

    def test_non_directory_parent_remains_distinct_from_missing_index(self):
        parent = self.installation / 'source/.git'
        (parent / 'index').unlink()
        parent.rmdir()
        parent.write_bytes(b'not a directory')
        record = self.capture()
        self.assertEqual(record['current_index']['state'], 'non_directory_parent')
        self.assertEqual(record['current_index']['at'], 'source/.git')

    def test_windows_reparse_parent_stat_boundary_does_not_read_child(self):
        # Reader-unit injection only: Linux does not supply actual Windows junctions.
        original_lstat = Path.lstat
        parent = self.installation / 'source'
        visited = []

        def observed_lstat(path, *args, **kwargs):
            visited.append(path)
            value = original_lstat(path, *args, **kwargs)
            if path == parent:
                fields = payload_failure.metadata(value)
                fields.update(st_file_attributes=getattr(stat, 'FILE_ATTRIBUTE_REPARSE_POINT', 0x400),
                              st_reparse_tag=0xA0000003)
                return SimpleNamespace(**fields)
            return value

        with patch.object(Path, 'lstat', observed_lstat):
            result = payload_failure.current_file(self.installation, payload_failure.INDEX,
                                                 copy_to=self.base / 'must-not-exist.bin')
        self.assertEqual(result['state'], 'reparse_point')
        self.assertEqual(result['at'], 'source')
        self.assertEqual(result['metadata']['st_reparse_tag'], 0xA0000003)
        self.assertEqual(visited, [parent])
        self.assertNotIn('sha256', result)
        self.assertFalse((self.base / 'must-not-exist.bin').exists())

    def test_unreadable_archive_does_not_suppress_current_payload_census(self):
        self.archive.write_bytes(b'unit-only invalid ZIP')
        record = self.capture()
        self.assertEqual(record['archive_index']['state'], 'unavailable')
        self.assertIn('BadZipFile', record['archive_index']['error'])
        self.assertEqual(record['current_index']['state'], 'regular')
        self.assertEqual(record['expected_payload_census']['matched_count'], len(self.files))

    def test_archive_index_mismatch_is_recorded_without_rewriting_expectation(self):
        self.archive.unlink()
        archive_files = dict(self.files)
        archive_files[payload_failure.INDEX] = b'foreign archived index'
        write_archive(self.archive, archive_files)
        record = self.capture()
        self.assertEqual(record['archive_index']['state'], 'captured')
        self.assertFalse(record['archive_index']['matches_admitted_manifest'])
        self.assertEqual((self.output / 'archive-index.bin').read_bytes(), b'foreign archived index')
        self.assertEqual(record['archive_index']['expected_sha256'],
                         digest(self.files[payload_failure.INDEX]))

    def test_index_capture_limit_is_explicit_and_does_not_skip_payload_hash(self):
        with patch.object(payload_failure, 'MAX_INDEX_BYTES', 4):
            record = self.capture()
        self.assertEqual(record['current_index']['state'], 'exceeds_capture_limit')
        self.assertEqual(record['archive_index']['state'], 'unavailable')
        self.assertFalse((self.output / 'current-index.bin').exists())
        self.assertEqual(record['expected_payload_census']['matched_count'], len(self.files))

    def test_existing_or_in_installation_output_is_refused_without_mutation(self):
        self.output.mkdir()
        marker = self.output / 'retained-original'
        marker.write_bytes(b'retain')
        before = tree_bytes(self.installation)
        for output in (self.output, self.installation / 'new-evidence'):
            with self.subTest(output=output), self.assertRaisesRegex(ValueError, 'Preserve failure evidence'):
                payload_failure.capture(self.installation, self.archive, self.manifest, output)
        self.assertEqual(marker.read_bytes(), b'retain')
        self.assertEqual(tree_bytes(self.installation), before)


class ExtractedExceptionTests(unittest.TestCase):
    """Unit-only failures before the first engine call; no application is run."""
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.base = Path(temporary.name)
        self.installation = self.base / 'Owner (ObjectShard) Ω/nested/CyberSand Workbench'
        self.output = self.base / 'failure-observation'
        self.archive = self.base / 'original.zip'
        self.manifest = unit_manifest(unit_payload())
        files = unit_payload()
        files[extracted.evaluator.MANIFEST] = json.dumps(self.manifest).encode()
        write_archive(self.archive, files)
        self.args = SimpleNamespace(installation=self.installation, output=self.output,
                                    archive=self.archive, sha256=digest(self.archive.read_bytes()))
        self.original = OSError('unit-only original launcher failure; no engine invoked')
        self.addCleanup(patch.stopall)
        patch.object(extracted.sys, 'platform', 'win32').start()

        def unit_admission(archive, installation, expected):
            self.assertEqual(digest(archive.read_bytes()), expected)
            # Only the known internally constructed unit fixture is extracted.
            with zipfile.ZipFile(archive) as bundle:
                bundle.extractall(installation)
            return copy.deepcopy(self.manifest)

        patch.object(extracted.evaluator, 'extract', side_effect=unit_admission).start()
        patch.object(extracted.cold, 'execute_launcher', side_effect=self.original).start()

    def invoke_original_failure(self):
        with self.assertRaises(OSError) as caught:
            extracted.run(self.args)
        self.assertIs(caught.exception, self.original)
        return caught.exception

    def test_original_error_survives_successful_actual_file_capture(self):
        self.invoke_original_failure()
        result = json.loads((self.output / 'extracted-verification.json').read_bytes())
        self.assertEqual(result['status'], 'failed')
        self.assertEqual(result['error'], 'OSError: ' + str(self.original))
        self.assertTrue(result['failure_payload_evidence']['complete'])
        self.assertEqual(result['failure_payload_evidence']['qualification_result'], 'not_a_qualification')
        self.assertNotIn('payload_after_execution', result)
        self.assertEqual((self.output / 'payload-failure/current-index.bin').read_bytes(),
                         unit_payload()[payload_failure.INDEX])

    def test_secondary_capture_failure_preserves_original_exception(self):
        with patch.object(payload_failure, 'capture', side_effect=RuntimeError('unit diagnostic failure')):
            self.invoke_original_failure()
        result = json.loads((self.output / 'extracted-verification.json').read_bytes())
        self.assertEqual(result['status'], 'failed')
        self.assertEqual(result['error'], 'OSError: ' + str(self.original))
        self.assertEqual(result['failure_payload_evidence'],
                         {'status': 'unavailable_or_partial', 'error': 'RuntimeError: unit diagnostic failure'})

    def test_secondary_receipt_write_failure_adds_note_to_original_exception(self):
        original_write = extracted.write_json
        writes = []

        def interrupted_write(path, value):
            writes.append(value['status'])
            if len(writes) == 1:
                return original_write(path, value)
            raise OSError('unit receipt storage unavailable')

        with patch.object(extracted, 'write_json', side_effect=interrupted_write):
            error = self.invoke_original_failure()
        self.assertEqual(writes, ['running', 'failed'])
        self.assertIn('Could not preserve extracted failure receipt: OSError: unit receipt storage unavailable',
                      error.__notes__)
        self.assertTrue((self.output / 'payload-failure/payload-failure.json').is_file())


if __name__ == '__main__':
    unittest.main()
