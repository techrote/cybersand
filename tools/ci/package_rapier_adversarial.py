#!/usr/bin/env python3
"""Retain original Rapier evidence bytes with a verifiable archive manifest.

Failed physics is valid evidence. Missing or changed evidence is a custody
failure: the packet is still written, explicitly marked invalid, and exits 1.
Large reproducible project/runtime copies are excluded; source inventories and
any staged-source archive remain. This utility never upgrades a physics result.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import zipfile

SCHEMA = 'cybersand.rapier-adversarial.packet.v1'


def sha(data):
    return hashlib.sha256(data).hexdigest()


def checked_path(root, relative):
    path = (root / relative).resolve()
    if not path.is_relative_to(root.resolve()):
        raise ValueError('Evidence reference escapes its campaign: ' + relative)
    return path


def inspect_campaign(root, policy_sources=()):
    root = root.resolve()
    errors = []
    record = {'name': root.name, 'original_path': str(root), 'completed': False,
              'physics_expectations_met': None, 'errors': errors}
    try:
        data = json.loads((root / 'campaign.json').read_text())
        if data.get('schema') != 'cybersand.rapier-adversarial.campaign.v1':
            errors.append('campaign_schema')
        for key, name in [('identity_sha256', 'identity.json'), ('policy_sha256', 'policy.json'), ('plan_sha256', 'plan.json')]:
            path = root / name
            if path.is_file() and sha(path.read_bytes()) == data.get(key):
                continue
            legacy_match = False
            if name == 'policy.json' and path.is_file():
                # Original v1 hashed source bytes but emitted sorted JSON.
                # Admit that historical format only with independently retained
                # source bytes matching the declared hash AND identical JSON.
                canonical = lambda b: json.dumps(json.loads(b), sort_keys=True, separators=(',', ':'), allow_nan=False)
                for source in policy_sources:
                    original = Path(source).read_bytes()
                    if sha(original) == data.get(key) and canonical(original) == canonical(path.read_bytes()):
                        record['legacy_policy_binding'] = {'source_file': Path(source).name,
                            'source_sha256': sha(original), 'emitted_sha256': sha(path.read_bytes()),
                            'meaning': 'Identical JSON values, original source hash independently verified; original files unchanged'}
                        legacy_match = True
                        break
            if not legacy_match:
                errors.append('campaign_binding:' + name)
        results = data.get('results', [])
        if not isinstance(results, list):
            raise ValueError('results must be an array')
        for row in results:
            directory = checked_path(root / 'cases', row['label'])
            for name, expected in row.get('artifact_hashes', {}).items():
                path = checked_path(directory, name)
                if not path.is_file() or sha(path.read_bytes()) != expected:
                    errors.append('case_binding:' + row['label'] + '/' + name)
        if data.get('source_drift'):
            errors.append('source_drift')
        record.update(completed=data.get('completed') is True,
                      requested_cases=data.get('requested_cases'), completed_cases=len(results),
                      counts=data.get('counts', {}), physics_expectations_met=data.get('all_expectations_met'))
        if data.get('completed') is not True or len(results) != data.get('requested_cases'):
            errors.append('incomplete_campaign')
    except (OSError, ValueError, KeyError, TypeError) as exc:
        errors.append('unreadable_campaign:' + str(exc))
    return record


def files_under(root):
    if root.is_file():
        yield root, root.name
        return
    for path in sorted(root.rglob('*')):
        relative = path.relative_to(root)
        if not path.is_file() or any(part in ('project', '.godot', '__pycache__') for part in relative.parts):
            continue
        if path.is_symlink() or not path.resolve().is_relative_to(root.resolve()):
            raise ValueError('Refusing evidence symlink: ' + str(path))
        yield path, relative.as_posix()


def package(campaigns, extras, output, note='', policy_sources=()):
    output = output.resolve()
    if output.exists():
        raise ValueError('Output exists; preserve it and use a new packet name')
    campaigns, extras = [Path(p).resolve() for p in campaigns], [Path(p).resolve() for p in extras]
    policy_sources = [Path(p).resolve() for p in policy_sources]
    for root in campaigns + extras + policy_sources:
        if not root.exists():
            raise ValueError('Missing selected input: ' + str(root))
        if root.is_dir() and output.is_relative_to(root):
            raise ValueError('Output must be outside every selected input directory')
    records = [inspect_campaign(root, policy_sources) for root in campaigns]
    errors = [f"{r['name']}:{error}" for r in records for error in r['errors']]
    manifest = {'schema': SCHEMA, 'note': note, 'custody_valid': not errors,
                'qualification_claim': False, 'errors': errors, 'campaigns': records,
                'exclusions': ['Reproducible staged project directories', 'Generated .godot and Python cache directories'],
                'files': {}}
    entries = []
    for category, roots in [('campaigns', campaigns), ('extras', extras), ('policy-sources', policy_sources)]:
        labels = set()
        for root in roots:
            if root.name in labels:
                raise ValueError('Duplicate input name within ' + category + ': ' + root.name)
            labels.add(root.name)
            for path, relative in files_under(root):
                name = category + '/' + root.name + '/' + relative if root.is_dir() else category + '/' + relative
                entries.append((path, name))
    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = output.with_name(output.name + '.partial')
    if temporary.exists():
        raise ValueError('Partial packet already exists; preserve it for inspection')
    with zipfile.ZipFile(temporary, 'x', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for path, name in entries:
            before = path.stat()
            data = path.read_bytes()
            after = path.stat()
            if (before.st_size, before.st_mtime_ns) != (after.st_size, after.st_mtime_ns):
                raise ValueError('Input changed during retention: ' + str(path))
            archive.writestr(name, data)
            manifest['files'][name] = {'bytes': len(data), 'sha256': sha(data)}
        archive.writestr('packet-manifest.json', json.dumps(manifest, indent=2, sort_keys=True, allow_nan=False) + '\n')
    temporary.replace(output)
    verified = verify(output)
    return {'path': str(output), 'bytes': output.stat().st_size, 'sha256': sha(output.read_bytes()),
            'files': len(entries), 'custody_valid': manifest['custody_valid'], 'archive_verified': verified['archive_verified'],
            'errors': errors + verified['errors']}


def verify(path):
    errors = []
    with zipfile.ZipFile(path) as archive:
        if archive.testzip() is not None:
            errors.append('zip_crc')
        manifest = json.loads(archive.read('packet-manifest.json'))
        if manifest.get('schema') != SCHEMA:
            errors.append('packet_schema')
        expected = set(manifest.get('files', {})) | {'packet-manifest.json'}
        if set(archive.namelist()) != expected or len(archive.namelist()) != len(expected):
            errors.append('archive_membership')
        for name, item in manifest.get('files', {}).items():
            if name.startswith('/') or '..' in Path(name).parts:
                errors.append('unsafe_member:' + name)
                continue
            try:
                data = archive.read(name)
                if len(data) != item.get('bytes') or sha(data) != item.get('sha256'):
                    errors.append('member_hash:' + name)
            except KeyError:
                errors.append('missing_member:' + name)
    return {'archive_verified': not errors, 'custody_valid': manifest.get('custody_valid') is True, 'errors': errors}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--campaign', type=Path, action='append', default=[])
    parser.add_argument('--extra', type=Path, action='append', default=[])
    parser.add_argument('--output', type=Path)
    parser.add_argument('--note', default='')
    parser.add_argument('--policy-source', type=Path, action='append', default=[], help='Original hash-matching policy source for historical v1 JSON formatting')
    parser.add_argument('--verify', type=Path)
    args = parser.parse_args(argv)
    if args.verify:
        result = verify(args.verify)
    else:
        if args.output is None or not (args.campaign or args.extra):
            parser.error('Select inputs and a new --output packet')
        result = package(args.campaign, args.extra, args.output, args.note, args.policy_source)
    print(json.dumps(result, indent=2, allow_nan=False))
    return 0 if result['archive_verified'] and result['custody_valid'] else 1


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile) as exc:
        print(json.dumps({'archive_verified': False, 'error': str(exc)}))
        raise SystemExit(2)
