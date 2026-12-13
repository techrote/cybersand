"""Verify the original full-cost artifact from its immutable multipart bytes."""
from pathlib import Path
import hashlib
import json
import zipfile
from archive_io import open_archive

root = Path(__file__).resolve().parent
receipt = json.loads((root / 'independent-download.json').read_text())
expected = {row['path']: row for row in receipt['members']}
seen = set()
with open_archive(root / 'original.zip', receipt['archive_sha256'], receipt['artifact']['size_in_bytes']) as stream:
    with zipfile.ZipFile(stream) as packed:
        for member in packed.infolist():
            if member.is_dir():
                continue
            if member.filename in seen or member.filename not in expected:
                raise ValueError('Original ZIP member set differs')
            seen.add(member.filename)
            row = expected[member.filename]
            digest = hashlib.sha256()
            length = 0
            with packed.open(member) as source:
                for block in iter(lambda: source.read(1024 * 1024), b''):
                    length += len(block)
                    digest.update(block)
            if length != row['bytes'] or digest.hexdigest() != row['sha256']:
                raise ValueError('Original decoded member differs')
if seen != set(expected):
    raise ValueError('Original ZIP members are missing')
print('PASS: original full-cost archive and', len(seen), 'individually hashed original members')
