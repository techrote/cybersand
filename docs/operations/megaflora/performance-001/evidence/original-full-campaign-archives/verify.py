"""Verify every original archive byte and decoded member from published parts."""
from pathlib import Path
import json
import zipfile
from archive_io import open_archive

root = Path(__file__).resolve().parent
identities = json.loads((root / 'archive-identities.json').read_text())['campaigns']
count = 0
for row in identities:
    expected = row['retained_archive']
    with open_archive(root / expected['file'], expected['sha256'], expected['bytes']) as stream:
        with zipfile.ZipFile(stream) as packed:
            members = [x for x in packed.infolist() if not x.is_dir()]
            if len(members) != expected['verified_original_members']:
                raise ValueError('Original member count differs')
            total = 0
            for member in members:
                # Reading to EOF also checks the original ZIP member CRC.
                with packed.open(member) as source:
                    for block in iter(lambda: source.read(1024 * 1024), b''):
                        total += len(block)
                count += 1
            if total != expected['verified_uncompressed_bytes']:
                raise ValueError('Original expanded byte count differs')
print('PASS:', len(identities), 'original archive SHA-256 values and', count, 'original decoded members')
