"""Corrupt receipts and malformed ledgers cannot satisfy the platform join."""
import gzip
import io
import unittest
import zipfile

import cross_platform_008 as subject


class CrossPlatformReceiptIntegrity(unittest.TestCase):
    def archive(self, packed):
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as output:
            output.writestr('science/run/ticks.csv.gz', packed)
        stream.seek(0)
        return zipfile.ZipFile(stream)

    def receipt(self, raw, packed):
        return {'retained_as': 'ticks.csv.gz', 'retained_sha256': subject.digest(packed),
                'bytes': len(raw), 'sha256': subject.digest(raw)}

    def test_repacked_payload_does_not_bypass_raw_hash(self):
        original = b'tick,visited_cells\n1,100\n'
        altered = b'tick,visited_cells\n1,000\n'
        packed = gzip.compress(altered, mtime=0)
        entry = self.receipt(original, packed)
        with self.archive(packed) as archive, self.assertRaisesRegex(ValueError, 'raw member changed'):
            subject.sealed(archive, 'science/run', 'ticks.csv', entry)

    def test_compressed_hash_and_member_identity_are_enforced(self):
        raw = b'tick,visited_cells\n1,100\n'
        packed = gzip.compress(raw, mtime=0)
        entry = self.receipt(raw, packed)
        with self.archive(packed) as archive:
            with self.assertRaisesRegex(ValueError, 'compressed member changed'):
                subject.sealed(archive, 'science/run', 'ticks.csv',
                               dict(entry, retained_sha256='0' * 64))
            with self.assertRaisesRegex(ValueError, 'retained member name changed'):
                subject.sealed(archive, 'science/run', 'ticks.csv',
                               dict(entry, retained_as='../ticks.csv.gz'))
            self.assertEqual(raw, subject.sealed(archive, 'science/run', 'ticks.csv', entry))

    def test_duplicate_columns_and_ragged_rows_refuse(self):
        for raw in (b'tick,tick\n1,2\n', b'tick,cells\n1\n',
                    b'tick,cells\n1,2,3\n', b''):
            with self.subTest(raw=raw), self.assertRaises(ValueError):
                subject.csv_rows(raw)

    def test_only_newline_serialization_is_normalized_by_csv_reader(self):
        left = subject.csv_rows(b'tick,cells\n1,100\n')
        self.assertEqual(left, subject.csv_rows(b'tick,cells\r\n1,100\r\n'))
        self.assertNotEqual(left, subject.csv_rows(b'tick,cells\r\n1,101\r\n'))


if __name__ == '__main__':
    unittest.main()
