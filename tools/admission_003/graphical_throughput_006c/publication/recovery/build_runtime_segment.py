#!/usr/bin/env python3
"""Package only the three pinned Linux runtime payloads and explicit provenance."""
from __future__ import annotations
import argparse
import hashlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import tarfile
import time
from inventory_sources import clean_environment, git
from verify_runtime_segment import BASE, BASE_TREE, ENGINE_NAME, ENGINE_SHA256, PINS, digest, engine_zip_identity, verify


def encoded(value):
    return (json.dumps(value, indent=2, sort_keys=True) + '\n').encode()


RECOVERY = '''# 006C pinned Linux runtime recovery

This segment contains exactly three binary payloads: the retained Godot 4.7
Linux ZIP and the original native/Rapier Linux shared libraries. Exact B
provenance, original Git LFS pointers and a complete manifest accompany them.
It is an Experimental / Draft / HOLD recovery segment, not a new runtime
selection, a Windows runtime, a host-system image or an application benchmark.

Use the standalone verifier from the authenticated source recovery bundle:

```sh
python3 verify_runtime_segment.py --archive 006C-linux-runtime.tar.zst --output runtime-verification.json
```

The verifier requires Python 3 and the zstandard Python package. It streams
every member, rejects unsafe/duplicate paths, verifies all full hashes and
modes, and temporarily spools only the 75.7 MB engine ZIP to verify its sole
144.2 MB extracted executable without writing that expanded executable.

After verification, extract the tar.zst into a fresh directory. Its `project/`
subdirectory contains the two shared libraries at their exact repository
paths. Copy those two files to the matching locations in an independently
recovered B or qualified 006C source checkout. Preserve the original source
tree and provenance; these are the bytes expected by its LFS pointers.

Extract `engine/Godot_v4.7-stable_linux.x86_64.zip` to a chosen engine directory
and make its sole executable mode 755. The executable must have SHA256
f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75
and `--version` must report `4.7.stable.official.5b4e0cb0f`.

The original Godot ZIP download receipt was not retained. Its custody is
explicitly established by complete ZIP byte identity and re-expansion to the
engine executable pinned in both authenticated B provenance records. No
download event, URL, signature or acquisition receipt is reconstructed.

A compatible Linux x86_64 system, required system libraries and a graphical
driver/display are still needed to run graphical fixtures. Those host
dependencies, user profiles, caches, display authentication and credentials
are not part of this minimal segment. The source recovery bundle and original
case receipts carry the application/observer identities and launch settings.
This archive supplies executable bytes, not additional performance claims.
'''


def build(args):
    workspace, repo, output = args.workspace.resolve(), args.repo.resolve(), args.output.resolve()
    assert output.is_relative_to(workspace) and output.name.startswith('runtime-segment')
    assert git(repo, 'rev-parse', BASE + '^{tree}').decode().strip() == BASE_TREE
    requirements_raw = args.requirements.read_bytes()
    requirements = json.loads(requirements_raw)
    assert requirements['baseline'] == BASE
    engine = workspace / 'runtime' / (ENGINE_NAME + '.zip')
    extracted = engine_zip_identity(engine)
    assert digest(workspace / 'runtime' / ENGINE_NAME) == ENGINE_SHA256
    version = subprocess.check_output([str(workspace / 'runtime' / ENGINE_NAME), '--version'],
        env=clean_environment()).decode().strip()
    assert version == extracted['version']
    payloads, records, components = {}, [], []
    def register(name, provider, mode=0o644, **extra):
        assert name not in payloads
        payloads[name] = provider
        size = len(provider) if isinstance(provider, bytes) else provider.stat().st_size
        sha = hashlib.sha256(provider).hexdigest() if isinstance(provider, bytes) else digest(provider)
        records.append({'path': name, 'bytes': size, 'sha256': sha, 'mode': mode, **extra})
    register('engine/' + engine.name, engine, role='actual retained engine ZIP; expanded executable matches B pin')
    engine_record = records[-1]
    for component, pin in PINS.items():
        provenance_path = 'godot/addons/' + component + '/runtime-provenance.linux.json'
        provenance_raw = git(repo, 'show', BASE + ':' + provenance_path)
        assert hashlib.sha256(provenance_raw).hexdigest() == pin['provenance_sha256']
        provenance = json.loads(provenance_raw)
        assert provenance['sha256'] == pin['sha256'] and provenance['size'] == pin['bytes']
        assert provenance['source_commit'] == pin['source_commit'] and provenance['godot_sha256'] == ENGINE_SHA256
        qualified = next(row for row in requirements['records'] if row['provenance_path'] == provenance_path)
        assert qualified['provenance_sha256'] == pin['provenance_sha256']
        assert qualified['sha256'] == pin['sha256'] and qualified['size'] == pin['bytes']
        binary_path = provenance['artifact']
        binary = repo / binary_path
        assert binary.is_file() and binary.stat().st_size == pin['bytes'] and digest(binary) == pin['sha256']
        pointer = git(repo, 'show', BASE + ':' + binary_path)
        assert pointer == ('version https://git-lfs.github.com/spec/v1\noid sha256:' + pin['sha256']
                          + '\nsize ' + str(pin['bytes']) + '\n').encode()
        names = {'name': component, 'binary_member': 'project/' + binary_path,
                 'provenance_member': 'provenance/' + component + '-linux.json',
                 'lfs_pointer_member': 'provenance/' + component + '-linux-lfs.pointer'}
        register(names['binary_member'], binary, 0o755, role='actual pinned original Linux shared library')
        register(names['provenance_member'], provenance_raw,
            baseline_git_path=provenance_path, baseline_git_blob=git(repo, 'rev-parse', BASE + ':' + provenance_path).decode().strip())
        register(names['lfs_pointer_member'], pointer,
            baseline_git_path=binary_path, baseline_git_blob=git(repo, 'rev-parse', BASE + ':' + binary_path).decode().strip())
        components.append(names)
    custody = {'schema': 'cybersand.006c.retained-engine-custody.v1',
        'ZIP_bytes': engine_record['bytes'], 'ZIP_sha256': engine_record['sha256'],
        'extracted_identity': extracted, 'observed_current_executable_version': version,
        'original_download_receipt_recovered': False,
        'custody_basis': 'Sole ZIP member full-byte equality to engine pinned by both authenticated B Linux provenance records; no invented acquisition event.'}
    register('provenance/engine-custody.json', encoded(custody))
    register('provenance/runtime-requirements.json', requirements_raw)
    register('tools/verify_runtime_segment.py', Path(__file__).with_name('verify_runtime_segment.py').read_bytes())
    register('RECOVERY.md', RECOVERY.encode())
    manifest = {'schema': 'cybersand.006c.linux-runtime-segment.v1',
        'baseline': BASE, 'baseline_tree': BASE_TREE, 'runtime_platform': 'linux-x86_64',
        'disposition': 'Experimental / Draft / HOLD', 'components': components,
        'engine': {'zip_member': engine_record['path'], 'extracted_identity': extracted},
        'files': sorted(records, key=lambda row: row['path']),
        'binary_payload_count': 3, 'binary_payload_bytes': engine_record['bytes'] + sum(pin['bytes'] for pin in PINS.values()),
        'explicit_allowlist_only': True, 'ambient_directories_recursively_archived': False,
        'builder_sha256': digest(Path(__file__)), 'verifier_sha256': digest(Path(__file__).with_name('verify_runtime_segment.py')),
        'compression': {'format': 'tar.zst', 'zstandard_level': 3, 'threads': 0, 'checksum': True,
                        'deterministic_tar_uid_gid_mtime': 0},
        'requirements_file_sha256': hashlib.sha256(requirements_raw).hexdigest()}
    if not args.build:
        return {'inventory': manifest, 'build_authorized_by_flag': False, 'estimated_archive_bytes_range': [90000000, 115000000]}
    assert not output.exists() or not any(output.iterdir()), 'use a fresh runtime segment directory'
    assert shutil.disk_usage(workspace).free >= 512 * 1024 * 1024
    output.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    archive = output / '006C-linux-runtime.tar.zst'
    import zstandard
    with archive.open('wb') as raw, zstandard.ZstdCompressor(level=3, threads=0, write_checksum=True,
            write_content_size=False).stream_writer(raw, closefd=False) as compressed:
        with tarfile.open(fileobj=compressed, mode='w|', format=tarfile.PAX_FORMAT) as tar:
            for row in manifest['files']:
                item = tarfile.TarInfo(row['path'])
                item.size, item.mode, item.mtime, item.uid, item.gid = row['bytes'], row['mode'], 0, 0, 0
                provider = payloads[row['path']]
                with (io.BytesIO(provider) if isinstance(provider, bytes) else provider.open('rb')) as source:
                    tar.addfile(item, source)
            raw_manifest = encoded(manifest)
            item = tarfile.TarInfo('MANIFEST.json')
            item.size, item.mode, item.mtime, item.uid, item.gid = len(raw_manifest), 0o644, 0, 0, 0
            tar.addfile(item, io.BytesIO(raw_manifest))
    (output / 'MANIFEST.json').write_bytes(raw_manifest)
    (output / 'RECOVERY.md').write_text(RECOVERY)
    result = verify(archive, output, manifest)
    result['build_and_verification_seconds'] = time.monotonic() - started
    result['build_tool_sha256'] = manifest['builder_sha256']
    result['requirements_file_sha256'] = manifest['requirements_file_sha256']
    result['no_application_or_previous_archive_writes'] = True
    (output / 'BUILD-VERIFIED.json').write_bytes(encoded(result))
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--workspace', type=Path, required=True)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--requirements', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--build', action='store_true')
    args = parser.parse_args()
    print(json.dumps(build(args), indent=2))
