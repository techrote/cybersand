"""Stage a source-bound cumulative Web evaluator without modifying payload bytes.
Usage: python stage_web_cumulative.py <package dir> <output dir> <commit> <tree> <profile>
"""
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import sys
import zipfile

PROFILES = {'compat': 'cybersand', 'threaded': 'cybersand-threaded'}

def sha(data):
    return hashlib.sha256(data).hexdigest()

def stage(source, output, commit, tree, profile):
    namespace = PROFILES[profile]
    name = 'CyberSand-Web-' + profile
    original = (source / (name + '.zip')).read_bytes()
    manifest = json.loads((source / (name + '.manifest.json')).read_text(encoding='utf-8'))
    expected = sha(original)
    if manifest['sha256'] != expected or manifest['bytes'] != len(original) or manifest['profile'] != profile or manifest['source_commit'] != commit:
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
    if (identity['source_commit'], identity['source_tree'], identity['profile'], identity['has_local_changes']) != (commit, tree, profile, False) or manifest['build_info'] != identity:
        raise ValueError('Build identity mismatch')
    prefix = f'{namespace}/releases/{commit}/{profile}/'
    target = output / f'CyberSand-Web-{profile}-static-{commit[:12]}.zip'
    with zipfile.ZipFile(target, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for relative, data in sorted(files.items()):
            item = zipfile.ZipInfo(prefix + relative, (1980, 1, 1, 0, 0, 0))
            item.create_system = 3
            item.external_attr = 0o100644 << 16
            archive.writestr(item, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    with zipfile.ZipFile(target) as archive:
        if set(archive.namelist()) != {prefix + k for k in files} or any(archive.read(prefix + k) != v for k,v in files.items()):
            raise ValueError('Staging readback mismatch')
    return {'profile': profile, 'source_commit': commit, 'source_tree': tree, 'original_sha256': expected, 'staging_archive': target.name, 'staging_sha256': sha(target.read_bytes()), 'staging_bytes': target.stat().st_size, 'files': len(files), 'uncompressed_bytes': sum(map(len, files.values())), 'prefix': prefix, 'largest_file': max(files, key=lambda k:len(files[k])), 'largest_bytes': max(map(len, files.values())), 'status': 'byte-verified staging only; not deployment or browser qualification'}

if __name__ == '__main__':
    if len(sys.argv) != 6:
        raise SystemExit(__doc__)
    source, output = map(Path, sys.argv[1:3])
    commit, tree, profile = sys.argv[3:]
    if profile not in PROFILES or any(len(x) != 40 or any(c not in '0123456789abcdef' for c in x) for x in (commit, tree)):
        raise ValueError('Explicit commit, tree and profile are required')
    output.mkdir(parents=True, exist_ok=True)
    receipt = [stage(source, output, commit, tree, profile)]
    (output / 'static-staging-receipt.json').write_text(json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(receipt, indent=2))
