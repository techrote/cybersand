#!/usr/bin/env python3
"""Verify that concrete manifest/header/pack corruption is refused."""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path
import tempfile
from inventory_sources import digest
from verify_bundle import verify


def check(repo, bundle, manifest, output):
    original = bundle.read_bytes()
    assert len(original) == manifest['bundle']['bytes']
    assert hashlib.sha256(original).hexdigest() == manifest['bundle']['sha256']
    header_end = original.index(b'\n\n') + 2
    assert original[header_end:header_end + 4] == b'PACK'
    rows = []
    with tempfile.TemporaryDirectory(prefix='006c-integrity-controls-', dir=output.parent) as temp:
        temporary = Path(temp)
        for name in ['wrong_application_tree', 'wrong_embedded_source_plan_digest',
                     'duplicate_bundle_ref', 'pack_byte_flip', 'truncated_pack']:
            altered = copy.deepcopy(manifest)
            raw = original
            if name == 'wrong_application_tree':
                altered['application_tree'] = '0' * 40
            elif name == 'wrong_embedded_source_plan_digest':
                altered['source_plan_sha256'] = '0' * 64
            elif name == 'duplicate_bundle_ref':
                ref = next(line for line in original[:header_end].splitlines()
                           if b' refs/006c-recovery/' in line)
                raw = original[:header_end - 1] + ref + b'\n\n' + original[header_end:]
            elif name == 'pack_byte_flip':
                changed = bytearray(original)
                changed[header_end + 16] ^= 1
                raw = bytes(changed)
            elif name == 'truncated_pack':
                raw = original[:-11]
            altered['bundle']['bytes'] = len(raw)
            altered['bundle']['sha256'] = hashlib.sha256(raw).hexdigest()
            path = temporary / (name + '.bundle')
            path.write_bytes(raw)
            try:
                verify(repo, path, altered, temporary)
            except (AssertionError, BrokenPipeError) as error:
                rows.append({'control': name, 'refused': True,
                    'error_type': type(error).__name__, 'error': str(error)[:400],
                    'mutated_bundle_bytes': len(raw), 'mutated_bundle_sha256': altered['bundle']['sha256']})
            else:
                raise AssertionError('corrupt recovery evidence was accepted: ' + name)
    result = {'schema': 'cybersand.006c.recovery-integrity-controls.v1', 'passed': True,
        'original_bundle_sha256': digest(bundle), 'original_bundle_unchanged': bundle.read_bytes() == original,
        'verifier_sha256': digest(Path(__file__).parent / 'verify_bundle.py'),
        'control_source_sha256': digest(Path(__file__)), 'controls': rows,
        'scope': 'Deterministic mutations of the exact retained bundle/manifest; no new application experiment.'}
    output.write_text(json.dumps(result, indent=2) + '\n')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--bundle', type=Path, required=True)
    parser.add_argument('--manifest', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    print(json.dumps(check(args.repo, args.bundle, json.loads(args.manifest.read_text()), args.output), indent=2))
