"""Separately reviewed source-ledger correction; frozen 6571 is unchanged."""
import hashlib
from pathlib import Path


def verify_archive_source_inputs(zipped, identity, candidate, custody):
    """Check actual raw members, then use exactly the native source ledger's rule."""
    from collections import Counter
    names = Counter(zipped.namelist())
    normalizations = []
    total_bytes = 0
    inputs = candidate['execution_inputs']
    custody.require(bool(inputs), 'Archive source input inventory is empty')
    for name, expected in sorted(inputs.items()):
        member = 'source/' + name
        custody.require(names[member] == 1, 'Missing or duplicate archive source input: ' + name)
        info = zipped.getinfo(member)
        custody.require(not info.is_dir(), 'Archive source input is a directory: ' + name)
        raw = zipped.read(member)
        raw_digest = hashlib.sha256(raw).hexdigest()
        custody.require(identity['files_sha256'].get(member) == raw_digest,
            'Archive source input differs from its exact raw manifest: ' + name)
        logical = raw
        if Path(name).suffix in custody.TEXT_SUFFIXES or Path(name).name in custody.TEXT_FILENAMES:
            logical = raw.replace(b'\r\n', b'\n')
        logical_digest = hashlib.sha256(logical).hexdigest()
        custody.require(logical_digest == expected,
            'Archive canonical source input differs from the authenticated candidate: ' + name)
        total_bytes += len(raw)
        if logical != raw:
            normalizations.append({'path': name, 'raw_sha256': raw_digest,
                'canonical_sha256': logical_digest, 'raw_bytes': len(raw),
                'canonical_bytes': len(logical), 'crlf_pairs': raw.count(b'\r\n')})
    return {'status': 'passed', 'checked_inputs': len(inputs), 'source_bytes': total_bytes,
        'raw_member_manifest_equality': True, 'canonical_input_equality': True,
        'normalizations': normalizations,
        'normalization_rule': 'Exactly custody.TEXT_SUFFIXES/TEXT_FILENAMES and CRLF-to-LF; no whitespace, BOM or bare-CR normalization.',
        'scope': 'Separately qualified canonical source-ledger successor; does not change or pass the frozen 6571 publication validator.'}
