#!/usr/bin/env python3
"""Restore the five pinned companion inputs required by repository custody.

This reproduces the documentation workflow's workspace/source layout without
checking out another whole repository. The files are historical documentation
inputs, not current executable or Web acceptance evidence. Existing different
files refuse before any write; no companion code is executed.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SOURCE = '6a58311982941b75f46e22109a0829e5acb83c7e'
FILES = {
    'SOURCE-PROVENANCE.json': '49b86e67fa7b753f7e0904923a66192aed0348c280a46ef6750c0392e193f30d',
    'docs/WEB_THREADING.md': '85b13f5d943ad6017fa4fa264bf8f9a54c9d49f80e40697a770d0524a3b9cd34',
    'docs/LOCAL_DEVELOPMENT.md': 'fafc00052588507c63380fbe312b875345699a5a145a4135ea81de461d0ab95d',
    'tools/dev.py': 'e9aaee35d135012f24b030acccb25d76f0e38893c58ff019138880f73f50f8ea',
    'validation/browser-results.json': 'de154dd896b78384069be360c0f9424efa2ade182e6729eca6a242fcf9839839',
}


def prepare(root):
    root = Path(root).resolve()
    tree = subprocess.check_output(['git', '-C', str(root), 'rev-parse', SOURCE + '^{tree}'], text=True).strip()
    admitted = {}
    for name, expected in FILES.items():
        raw = subprocess.check_output(['git', '-C', str(root), 'show', SOURCE + ':' + name])
        if hashlib.sha256(raw).hexdigest() != expected:
            raise ValueError('Pinned companion source differs: ' + name)
        target = root.parent / name
        if target.is_symlink() or (target.exists() and (not target.is_file() or target.read_bytes() != raw)):
            raise ValueError('Existing companion differs; preserve it and refuse: ' + str(target))
        admitted[name] = raw
    # Complete source/existing-file validation precedes all filesystem writes.
    for name, raw in admitted.items():
        target = root.parent / name
        if not target.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open('xb') as stream:
                stream.write(raw)
        if target.read_bytes() != raw:
            raise ValueError('Companion changed during preparation: ' + name)
    return {'schema': 'cybersand.documentation-companion-custody.v1', 'ok': True,
            'source': SOURCE, 'tree': tree, 'files_sha256': FILES,
            'scope': 'Pinned historical documentation inputs only; no companion code executed'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    result = prepare(ROOT)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(result))


if __name__ == '__main__':
    main()
