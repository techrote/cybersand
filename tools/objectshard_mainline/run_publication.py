#!/usr/bin/env python3
"""Replay accepted PUBPRES graphical assertions on the admitted M4 integration.

The historical fixture inventory, subprocess owner, semantic readers and
negative controls are unchanged. This wrapper declares the separate integration
admission and uses its explicit native overlay; it does not transfer a previous
application's pass to the current source.
"""
from __future__ import annotations

import importlib.util
import hashlib
import json
from pathlib import Path
import sys

import common


def main() -> int:
    source = common.admit_source(common.ROOT)
    scopes = ('tools/objectshard_mainline', 'tools/pubpres_mainline', 'tools/pubpres_playability_build',
              'tools/pubpres_final_recovery', 'tools/pubpres_final', 'tools/pubpres_playability', 'tools/pubpres003')
    driver_inputs = {}
    for name in common.git(common.ROOT, 'ls-tree', '-r', '--name-only', 'HEAD', '--', *scopes).decode().splitlines():
        if Path(name).suffix != '.py':
            continue
        expected = hashlib.sha256(common.git(common.ROOT, 'show', 'HEAD:' + name).replace(b'\r\n', b'\n')).hexdigest()
        actual = hashlib.sha256((common.ROOT / name).read_bytes().replace(b'\r\n', b'\n')).hexdigest()
        common.require(actual == expected, 'Publication helper differs from committed source: ' + name)
        driver_inputs[name] = expected
    common.require('tools/objectshard_mainline/run_publication.py' in driver_inputs,
                   'The integration publication wrapper must be committed source')
    inherited_path = common.ROOT / 'tools/pubpres_mainline/run_focused.py'
    sys.path.insert(0, str(inherited_path.parent))
    spec = importlib.util.spec_from_file_location('_objectshard_publication_cases', inherited_path)
    inherited = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(inherited)
    inherited.common = common
    status = inherited.main()
    output = Path(sys.argv[sys.argv.index('--output') + 1]).resolve()
    summary = output / 'SUMMARY.json'
    report = json.loads(summary.read_bytes())
    report['integration_admission'] = {
        'mission': common.MISSION, 'source': source,
        'wrapper_sha256': common.digest(Path(__file__)),
        'inherited_driver_sha256': common.digest(inherited_path),
        'driver_inputs_lf_sha256': driver_inputs,
        'assertions': 'unchanged accepted PUBPRES inventory and readers',
        'physical_acceptance': 'HOLD',
    }
    common.write_json(summary, report)
    return status


if __name__ == '__main__':
    raise SystemExit(main())
