"""Restore and authenticate the unchanged original largest-forest hosted ZIP."""
import argparse
import hashlib
import json
from pathlib import Path
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('output', type=Path)
args = parser.parse_args()
root = Path(__file__).resolve().parent
manifest = json.loads((root / 'archive-parts.json').read_text())
if args.output.exists():
    raise ValueError('Choose a new output path; original evidence must not be overwritten')
digest, count = hashlib.sha256(), 0
with args.output.open('xb') as stream:
    for row in manifest['segments']:
        if Path(row['path']).name != row['path']:
            raise ValueError('Segment must be a direct file')
        part = (root / row['path']).read_bytes()
        if len(part) != row['bytes'] or hashlib.sha256(part).hexdigest() != row['sha256']:
            raise ValueError('Segment identity differs: ' + row['path'])
        stream.write(part)
        digest.update(part)
        count += len(part)
if count != manifest['original_bytes'] or digest.hexdigest() != manifest['original_sha256']:
    raise ValueError('Restored original archive identity differs')
with zipfile.ZipFile(args.output) as archive:
    if archive.testzip() is not None or len(archive.namelist()) != len(set(archive.namelist())):
        raise ValueError('Original archive CRC or member uniqueness check failed')
print(json.dumps({'bytes':count,'sha256':digest.hexdigest(),'original_failure_preserved':True}))
