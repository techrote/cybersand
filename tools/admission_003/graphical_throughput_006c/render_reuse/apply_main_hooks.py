#!/usr/bin/env python3
"""Apply the positional parent hook artifact only to the exact frozen B file.

Run before any other Main edits. Later publication/context patches and the
separate JSON proof edit plan require their own semantic integration review.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import subprocess

BASE = 'dac4662748d63901a17630e69a2068789861598c8670af96e81f0d03dbcd98e0'
PATCH = '53e8cbb132bd21c5cabb083deb41379b85d361853ed48db6d25d7604f6d90653'


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('repository', type=Path)
    args = parser.parse_args()
    root = args.repository.resolve(strict=True)
    source = root / 'godot/scripts/main.gd'
    patch = Path(__file__).with_name('main-hooks.patch').resolve(strict=True)
    if sha(source) != BASE:
        raise SystemExit('Refused: main.gd differs from frozen B; positional hooks require semantic integration.')
    if sha(patch) != PATCH:
        raise SystemExit('Refused: hook artifact differs from reviewed patch.')
    subprocess.run(['git', 'apply', '--check', '--unidiff-zero', str(patch)], cwd=root, check=True)
    subprocess.run(['git', 'apply', '--unidiff-zero', str(patch)], cwd=root, check=True)
    print(json.dumps({'base_main_sha256': BASE, 'patch_sha256': PATCH,
                      'hooked_main_sha256': sha(source), 'scope': 'hooks only; integration still requires parse/runtime review'}))


if __name__ == '__main__':
    main()
