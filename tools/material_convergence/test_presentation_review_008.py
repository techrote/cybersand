import hashlib
from pathlib import Path
import tempfile
import unittest
import zipfile

import presentation_review_008 as review


class ActualByteRefusals(unittest.TestCase):
    def test_exact_raw_pair_and_one_bit_change(self):
        with tempfile.TemporaryDirectory() as directory:
            archive = Path(directory) / 'pixels.zip'
            raw = bytes(range(256))
            with zipfile.ZipFile(archive, 'w') as zipped:
                zipped.writestr('reference.raw', raw)
                zipped.writestr('matching.raw', raw)
                zipped.writestr('changed.raw', raw[:-1] + b'\xfe')
            expected = hashlib.sha256(archive.read_bytes()).hexdigest()
            with review.checked_archive(archive, expected) as zipped:
                self.assertEqual(review.exact_pair(zipped, 'reference.raw', 'matching.raw',
                    hashlib.sha256(raw).hexdigest(), len(raw))['bytes'], 256)
                with self.assertRaisesRegex(ValueError, 'raw pixel bytes differ'):
                    review.exact_pair(zipped, 'reference.raw', 'changed.raw')
                with self.assertRaisesRegex(ValueError, 'extent/format differs'):
                    review.exact_pair(zipped, 'reference.raw', 'matching.raw', size=128)
            with self.assertRaisesRegex(ValueError, 'outer archive digest differs'):
                review.checked_archive(archive, '0' * 64)


if __name__ == '__main__':
    unittest.main()
