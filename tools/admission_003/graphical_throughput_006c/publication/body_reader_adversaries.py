#!/usr/bin/env python3
"""Corrupt copied receipts and require the live-body evidence reader to refuse."""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import shutil
import tempfile
from read_body_replay import read


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('directory', type=Path)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    controls = []
    mutations = [
        ('missing_step', lambda d: d['rows'].pop()),
        ('duplicate_step', lambda d: d['rows'][1].__setitem__('index', 0)),
        ('different_camera', lambda d: d['rows'][1]['after'].__setitem__('zoom', 2.0)),
        ('different_geometry', lambda d: d['after'].__setitem__('geometry_sha256', '0' * 64)),
        ('enabled_cache', lambda d: d['after']['world_shader']['parameters'].__setitem__('palette_cache_enabled', True)),
        ('wrong_active_texture', lambda d: d['after']['histories']['current']['image'].__setitem__('sha256', '0' * 64)),
        ('unbounded_raw_path', lambda d: d['after']['histories']['current']['image'].__setitem__('file', '../outside.bin')),
    ]
    for name, mutate in mutations:
        with tempfile.TemporaryDirectory(prefix='006c-body-receipt-', dir=args.directory.parent) as temporary:
            root = Path(temporary) / 'tape'
            shutil.copytree(args.directory, root, copy_function=os.link)
            path = root / '01-C/live-body-fixed-steps.json'
            data = json.loads(path.read_text())
            mutate(data)
            # Replace the hard link before modifying a copied receipt. Original
            # raw files and original metadata are never mutated by this test.
            path.unlink()
            path.write_text(json.dumps(data))
            result = read(root)
            controls.append({'name': name, 'refused': not result['passed'], 'errors': result['errors']})
    with tempfile.TemporaryDirectory(prefix='006c-body-shader-', dir=args.directory.parent) as temporary:
        root = Path(temporary) / 'tape'
        shutil.copytree(args.directory, root, copy_function=os.link)
        path = root / 'shader-source.gdshader'
        source = path.read_text()
        path.unlink()
        path.write_text('#define CYBER_FULL_HISTORY_TRANSPORT\n' + source)
        result = read(root)
        controls.append({'name': 'unsupported_shader_source', 'refused': not result['passed'], 'errors': result['errors']})
    report = {'schema': 'cybersand.006c.body-reader-adversaries.v1',
              'passed': all(control['refused'] for control in controls), 'controls': controls}
    output = json.dumps(report, indent=2) + '\n'
    if args.output:
        args.output.write_text(output)
    print(output)
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
