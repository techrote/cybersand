"""Stage immutable 7120160 Web evaluators without modifying payload bytes.
Usage: python stage_web_712.py <directory containing original ZIPs and manifests> <output directory>
"""
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import sys
import zipfile

SOURCE = '7120160bed54bf41e5716b2df268cd0517e1c162'
TREE = '62c73458cf7658f56535520aa137ed5512c324c4'
PROFILES = {
    'compat': ('cc44642f304900564a2c524595e023f3a7d28d03195400cfe67ab794f771b461', 'cybersand'),
    'threaded': ('d19082ed47a0ea920429ab2fdb8a41ef6f7a936cf5a6d0a21ab2f73f3c820e04', 'cybersand-threaded'),
}

def sha(data):
    return hashlib.sha256(data).hexdigest()

def stage(source, output, profile):
    expected, namespace = PROFILES[profile]
    name = 'CyberSand-Web-' + profile
    original = (source / (name + '.zip')).read_bytes()
    manifest = json.loads((source / (name + '.manifest.json')).read_text(encoding='utf-8'))
    if sha(original) != expected or manifest['sha256'] != expected or manifest['bytes'] != len(original) or manifest['profile'] != profile or manifest['source_commit'] != SOURCE:
        raise ValueError('Original evaluator identity mismatch: ' + profile)
    with zipfile.ZipFile(io.BytesIO(original)) as archive:
        files = {}
        for item in archive.infolist():
            if item.is_dir():
                continue
            path = PurePosixPath(item.filename)
            if path.is_absolute() or '..' in path.parts or path.parts[0] != name or len(path.parts) < 2 or '\\' in item.filename or (item.external_attr >> 16) & 0o170000 == 0o120000:
                raise ValueError('Unexpected archive member: ' + item.filename)
            relative = '/'.join(path.parts[1:])
            if relative in files:
                raise ValueError('Duplicate member: ' + relative)
            files[relative] = archive.read(item)
    sums = {}
    for line in files['SHA256SUMS'].decode().splitlines():
        digest, relative = line.split('  ', 1)
        if relative in sums:
            raise ValueError('Duplicate checksum: ' + relative)
        sums[relative] = digest
    if set(sums) != set(files) - {'SHA256SUMS'} or any(sha(files[k]) != v for k,v in sums.items()):
        raise ValueError('Unsealed or damaged payload')
    identity = json.loads(files['build-info.json'])
    if (identity['source_commit'], identity['source_tree'], identity['profile'], identity['has_local_changes']) != (SOURCE, TREE, profile, False):
        raise ValueError('Build identity mismatch')
    prefix = f'{namespace}/releases/{SOURCE}/{profile}/'
    target = output / f'CyberSand-Web-{profile}-static-{SOURCE[:12]}.zip'
    with zipfile.ZipFile(target, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for relative, data in sorted(files.items()):
            item = zipfile.ZipInfo(prefix + relative, (1980, 1, 1, 0, 0, 0))
            item.create_system = 3
            item.external_attr = 0o100644 << 16
            archive.writestr(item, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    with zipfile.ZipFile(target) as archive:
        if set(archive.namelist()) != {prefix + k for k in files} or any(archive.read(prefix + k) != v for k,v in files.items()):
            raise ValueError('Staging readback mismatch')
    return {'profile': profile, 'source_commit': SOURCE, 'source_tree': TREE, 'original_sha256': expected, 'staging_archive': target.name, 'staging_sha256': sha(target.read_bytes()), 'staging_bytes': target.stat().st_size, 'files': len(files), 'uncompressed_bytes': sum(map(len, files.values())), 'prefix': prefix, 'largest_file': max(files, key=lambda k:len(files[k])), 'largest_bytes': max(map(len, files.values())), 'status': 'byte-verified staging only; not deployment or browser qualification'}

if __name__ == '__main__':
    source, output = map(Path, sys.argv[1:])
    output.mkdir(parents=True, exist_ok=True)
    receipt = [stage(source, output, profile) for profile in PROFILES]
    (output / 'static-staging-receipt.json').write_text(json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(receipt, indent=2))
