"""Reconstruct authenticated original independent frontier observations."""
import hashlib
import json
from pathlib import Path, PurePosixPath
import sys
import zipfile

root = Path(__file__).resolve().parent
if len(sys.argv) != 2:
    raise SystemExit('usage: extract_raw.py NEW_DIRECTORY')
target = Path(sys.argv[1]).resolve()
if target.exists():
    raise SystemExit('Existing destinations are refused; keep original evidence intact')
archive = root / 'raw-evidence.zip'
identity = json.loads((root / 'archive-identity.json').read_text())
if archive.stat().st_size != identity['bytes'] or hashlib.sha256(archive.read_bytes()).hexdigest() != identity['sha256']:
    raise SystemExit('Archive identity differs')
with zipfile.ZipFile(archive) as zipped:
    manifest_bytes = zipped.read('raw-inventory.json')
    if manifest_bytes != (root / 'raw-inventory.json').read_bytes():
        raise SystemExit('Member inventory differs')
    members = json.loads(manifest_bytes)['members']
    seen = set()
    for row in members:
        path = PurePosixPath(row['campaign']) / row['path']
        if path.is_absolute() or '..' in path.parts or '\\' in str(path) or ':' in str(path) or str(path) in seen:
            raise SystemExit('Invalid or duplicate member path')
        seen.add(str(path))
    target.mkdir(parents=True)
    for row in members:
        raw = zipped.read('blobs/' + row['sha256'])
        if len(raw) != row['bytes'] or hashlib.sha256(raw).hexdigest() != row['sha256']:
            raise SystemExit('Original member bytes differ')
        path = target / row['campaign'] / row['path']
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(raw)
print('Reconstructed', len(members), 'authenticated original files')
