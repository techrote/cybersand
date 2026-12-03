import hashlib
import io
from pathlib import Path
import sys
import unittest
import warnings
import zipfile
from types import SimpleNamespace
from source_identity_successor import verify_archive_source_inputs


def require(condition, message):
    if not condition:
        raise ValueError(message)


class SourceIdentitySuccessorTests(unittest.TestCase):
    def archive(self, records):
        stream = io.BytesIO()
        with warnings.catch_warnings():
            warnings.simplefilter('ignore', UserWarning)
            with zipfile.ZipFile(stream, 'w') as zipped:
                for name, content in records:
                    zipped.writestr('source/' + name, content)
        stream.seek(0)
        return zipfile.ZipFile(stream)

    def fixture(self, name='tools/example.ps1', raw=b'a\r\nb\n', logical=b'a\nb\n'):
        custody = SimpleNamespace(TEXT_SUFFIXES={'.ps1', '.json', '.txt', '.cpp'},
            TEXT_FILENAMES={'LICENSE'}, require=require)
        identity = {'files_sha256': {'source/' + name: hashlib.sha256(raw).hexdigest()}}
        candidate = {'execution_inputs': {name: hashlib.sha256(logical).hexdigest()}}
        return self.archive([(name, raw)]), identity, candidate, custody

    def test_registered_text_and_exact_raw_manifest_both_pass(self):
        result = verify_archive_source_inputs(*self.fixture())
        self.assertEqual(result['normalizations'][0]['crlf_pairs'], 1)
        self.assertEqual(result['checked_inputs'], 1)

    def test_registered_filename_without_suffix_passes(self):
        self.assertEqual(verify_archive_source_inputs(*self.fixture('tools/LICENSE'))['checked_inputs'], 1)

    def test_binary_crlf_is_not_normalized(self):
        with self.assertRaises(ValueError):
            verify_archive_source_inputs(*self.fixture('godot/test.bin'))
        self.assertEqual(verify_archive_source_inputs(*self.fixture('godot/test.bin',
            raw=b'a\r\nb\n', logical=b'a\r\nb\n'))['normalizations'], [])

    def test_non_newline_text_changes_are_refused(self):
        for raw in (b'changed\r\nb\n', b'a \r\nb\n', b'\xef\xbb\xbfa\r\nb\n', b'a\rb\n'):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                verify_archive_source_inputs(*self.fixture(raw=raw))

    def test_raw_manifest_mismatch_is_refused(self):
        zipped, identity, candidate, custody = self.fixture()
        identity['files_sha256']['source/tools/example.ps1'] = '0'*64
        with self.assertRaises(ValueError):
            verify_archive_source_inputs(zipped, identity, candidate, custody)

    def test_missing_duplicate_and_directory_inputs_are_refused(self):
        for records in ([], [('tools/example.ps1', b'a\r\nb\n')]*2):
            zipped, identity, candidate, custody = self.fixture()
            with self.subTest(records=records), self.assertRaises(ValueError):
                verify_archive_source_inputs(self.archive(records), identity, candidate, custody)
        with self.assertRaises(ValueError):
            verify_archive_source_inputs(*self.fixture('tools/example.ps1/'))


if __name__ == '__main__':
    unittest.main()
