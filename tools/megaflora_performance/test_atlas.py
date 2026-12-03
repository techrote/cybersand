"""Figure admission must reread immutable raw measurement bytes."""
import gzip
import hashlib
import json
from pathlib import Path
import tempfile
import unittest

import atlas


class AtlasRawCustody(unittest.TestCase):
    def test_retained_and_decompressed_identities_are_both_required(self):
        with tempfile.TemporaryDirectory(prefix="botanical-atlas-custody-") as temporary:
            root = Path(temporary); data = b"tick,native_ns\n1,100\n"
            packed = root / "ticks.csv.gz"; packed.write_bytes(gzip.compress(data, mtime=0))
            row = dict(path="ticks.csv", bytes=len(data), sha256=hashlib.sha256(data).hexdigest(),
                       retained_as=packed.name, retained_sha256=atlas.compare.digest(packed))
            inventory = root / "raw-inventory.json"; inventory.write_text(json.dumps([row]))
            atlas.raw_custody(root)
            packed.write_bytes(gzip.compress(b"tick,native_ns\n1,1\n", mtime=0))
            with self.assertRaisesRegex(ValueError, "Retained raw"):
                atlas.raw_custody(root)
            row["retained_sha256"] = atlas.compare.digest(packed); inventory.write_text(json.dumps([row]))
            with self.assertRaisesRegex(ValueError, "Original raw"):
                atlas.raw_custody(root)


if __name__ == "__main__":
    unittest.main()
