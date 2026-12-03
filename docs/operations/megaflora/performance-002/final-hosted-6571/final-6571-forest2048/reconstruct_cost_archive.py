#!/usr/bin/env python3
"""Reconstruct the exact original hosted ZIP from transparently split bytes."""
from pathlib import Path
import argparse, hashlib, json

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--manifest', type=Path, default=Path(__file__).with_name('original.zip.segments.json'))
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
manifest = json.loads(args.manifest.read_text())
if args.output.exists(): raise ValueError('Choose a fresh output path')
digest = hashlib.sha256(); count = 0
try:
    with args.output.open('xb') as stream:
        for item in manifest['segments']:
            if Path(item['file']).name != item['file']: raise ValueError('Unsafe segment path')
            data = args.manifest.with_name(item['file']).read_bytes()
            if len(data) != item['bytes'] or hashlib.sha256(data).hexdigest() != item['sha256']:
                raise ValueError('Segment identity mismatch: ' + item['file'])
            stream.write(data); digest.update(data); count += len(data)
    if count != manifest['original_bytes'] or digest.hexdigest() != manifest['original_sha256']:
        raise ValueError('Reconstructed original ZIP differs')
except BaseException:
    args.output.unlink(missing_ok=True)
    raise
print('Verified original hosted ZIP', count, digest.hexdigest())
