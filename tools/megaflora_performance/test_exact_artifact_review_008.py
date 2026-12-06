"""ZIP reads preserve the original exact-reader mutation predicates."""
import gzip
import io
import json
from pathlib import PurePosixPath
import unittest
import zipfile
import exact_artifact_review_008 as subject


class OriginalReaderThroughZIP(unittest.TestCase):
    def archive(self, corrupt=False):
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, 'w') as z:
            z.writestr('case/trace.csv', 'tick,restored_physical_equal\n0,1\n')
            z.writestr('case/summary.json', json.dumps({'ticks': 0, 'observations': 1, 'trace_every': 16}))
            inventory = {}
            for name in ('tick-0.cells', 'tick-0.cyps'):
                raw = name.encode()
                packed = gzip.compress(raw)
                inventory[name] = {'retained_as': name + '.gz', 'retained_sha256': subject.digest(packed),
                                   'sha256': subject.digest(raw), 'bytes': len(raw)}
                z.writestr('case/' + name + '.gz', packed + b'changed' if corrupt else packed)
            z.writestr('case/snapshot-inventory.json', json.dumps(inventory))
        stream.seek(0)
        return zipfile.ZipFile(stream)

    def test_original_inspect_reads_every_retained_member(self):
        with self.archive() as z:
            rows, summary, files = subject.compare.inspect(subject.Member(z, PurePosixPath('case')))
            self.assertEqual(1, len(rows))
            self.assertEqual(0, summary['ticks'])
            self.assertEqual(2, len(files))

    def test_modified_compressed_bytes_are_refused_by_original_reader(self):
        with self.archive(corrupt=True) as z, self.assertRaises(ValueError):
            subject.compare.inspect(subject.Member(z, PurePosixPath('case')))


if __name__ == '__main__':
    unittest.main()
