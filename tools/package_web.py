#!/usr/bin/env python3
"""Seal a source-matched Web export with dependency-free Windows preview tools."""
from __future__ import annotations

import argparse
import json
from pathlib import Path, PurePosixPath
import shutil
import stat
import tempfile
import zipfile

try:
    from web.payload_integrity import digest, verify_payload
except ModuleNotFoundError:
    from tools.web.payload_integrity import digest, verify_payload

ROOT = Path(__file__).resolve().parents[1]


def verify_export(directory: Path) -> dict:
    return verify_payload(directory)


ZIP_TIME = (1980, 1, 1, 0, 0, 0)
WEB = ROOT / 'tools/web'
LAUNCHER = (
    '@echo off\r\nsetlocal DisableDelayedExpansion\r\n'
    'cd /d "%~dp0"\r\n'
    'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-WebPreview.ps1" %*\r\n'
    'if errorlevel 1 pause\r\n'
)
SHELL = '#!/bin/sh\ncd -- "$(dirname -- "$0")" || exit 1\nexec python3 serve_web.py --open "$@"\n'


def _json(value: dict) -> bytes:
    return (json.dumps(value, indent=2, sort_keys=True) + '\n').encode()


def _names(folder: Path) -> list[str]:
    return sorted(p.relative_to(folder).as_posix() for p in folder.rglob('*') if p.is_file())


def _sums(files: dict) -> bytes:
    return ''.join(f"{row['sha256']}  {name}\n" for name, row in files.items()).encode()


def _sidecars(output: Path) -> tuple[Path, Path]:
    return output.with_suffix('.manifest.json'), output.with_suffix('.sha256')


def _external_sums(output: Path, receipt: Path) -> bytes:
    return ''.join(f'{digest(path)}  {path.name}\n' for path in (output, receipt)).encode()


def _inventory(folder: Path) -> dict:
    return {name: {'sha256': digest(folder / name), 'bytes': (folder / name).stat().st_size}
            for name in _names(folder) if name != 'SHA256SUMS'}


def _evidence(folder: Path, identity: dict) -> dict:
    path = folder / 'browser-qualification.json'
    report = {}
    if path.exists():
        report = json.loads(path.read_text(encoding='utf-8'))
        if report.get('build_info') != identity:
            raise ValueError('Browser evidence does not identify this export')
    return {'browser_evidence_included': path.exists(), 'browser_evidence_status': report.get('status'),
            'browser_evidence_scope': report.get('qualification_scope')}


def _mode(name: str) -> int:
    return stat.S_IFREG | (0o755 if name == 'open-cybersand.sh' else 0o644)


def verify_package(output: Path) -> dict:
    """Check both external receipts and independently re-read the sealed application."""
    output = output.resolve()
    receipt_path, sums = _sidecars(output)
    if sums.read_bytes() != _external_sums(output, receipt_path):
        raise ValueError('Archive or manifest checksum mismatch')
    receipt = json.loads(receipt_path.read_text(encoding='utf-8'))
    if (receipt.get('schema') != 'cybersand-web-evaluator-v1' or receipt.get('disposition') != 'Draft/HOLD'
            or receipt.get('profile') not in ('compat', 'threaded') or receipt.get('archive') != output.name
            or receipt.get('bytes') != output.stat().st_size or receipt.get('sha256') != digest(output)):
        raise ValueError('Archive receipt mismatch')
    prefix = 'CyberSand-Web-' + receipt['profile'] + '/'
    with tempfile.TemporaryDirectory(prefix='cybersand-readback-') as temporary:
        folder = Path(temporary)
        with zipfile.ZipFile(output) as archive:
            names = [item.filename for item in archive.infolist()]
            if names != sorted(names) or len({name.casefold() for name in names}) != len(names):
                raise ValueError('Duplicate or unordered ZIP members')
            for item in archive.infolist():
                name = item.filename.removeprefix(prefix)
                parts = PurePosixPath(name)
                if (not item.filename.startswith(prefix) or not parts.parts or parts.is_absolute()
                        or '..' in parts.parts or '\\' in name or ':' in name or parts.as_posix() != name
                        or item.date_time != ZIP_TIME or item.external_attr >> 16 != _mode(name)
                        or item.compress_type != zipfile.ZIP_DEFLATED):
                    raise ValueError('Invalid evaluator ZIP member: ' + item.filename)
                path = folder / parts
                path.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(item) as source, path.open('xb') as target:
                    shutil.copyfileobj(source, target)
        identity = verify_export(folder)
        if (identity != receipt.get('build_info') or identity['profile'] != receipt['profile']
                or identity['source_commit'] != receipt.get('source_commit')):
            raise ValueError('Evaluator source or runtime mismatch')
        files = _inventory(folder)
        if files != receipt.get('files') or _sums(files) != (folder / 'SHA256SUMS').read_bytes():
            raise ValueError('Evaluator inventory or SHA256SUMS mismatch')
        required = {'Open CyberSand.cmd', 'Start-WebPreview.ps1', 'OWNER-TESTING.txt',
                    'open-cybersand.sh', 'serve_web.py', 'payload_integrity.py', 'hosting/HOST-FILE-SIZES.json'}
        if required - files.keys() or any(receipt.get(k) != v for k, v in _evidence(folder, identity).items()):
            raise ValueError('Evaluator delivery files or optional evidence mismatch')
    return receipt


def _prepare(directory: Path, folder: Path, identity: dict, evidence: Path | None) -> dict:
    shutil.copytree(directory, folder)
    if verify_export(folder) != identity:
        raise ValueError('Export changed while preparing the evaluator snapshot')
    # Preserve the sealed runtime's Python preview when already bundled.
    for source in (ROOT / 'tools/serve_web.py', WEB / 'payload_integrity.py'):
        if not (folder / source.name).exists():
            shutil.copyfile(source, folder / source.name)
    (folder / 'Open CyberSand.cmd').write_bytes(LAUNCHER.encode('ascii'))
    (folder / 'open-cybersand.sh').write_bytes(SHELL.encode('ascii'))
    for name in ('Start-WebPreview.ps1', 'OWNER-TESTING.txt'):
        text = (WEB / name).read_text(encoding='utf-8')
        text = text.replace('@PROFILE@', identity['profile'].upper()).replace('@SOURCE@', identity['source_commit'])
        (folder / name).write_bytes(text.replace('\n', '\r\n').encode())
    (folder / 'hosting').mkdir()
    for example in ('HOSTING.md', '_headers.example', 'nginx.conf.example'):
        (folder / 'hosting' / example).write_bytes((WEB / 'hosting' / example).read_text(encoding='utf-8').encode())
    if evidence:
        shutil.copyfile(evidence, folder / 'browser-qualification.json')
    evidence_fields = _evidence(folder, identity)
    sizes = {name: (folder / name).stat().st_size for name in _names(folder) if name != 'SHA256SUMS'}
    largest = max(sizes, key=sizes.get)
    (folder / 'hosting/HOST-FILE-SIZES.json').write_bytes(_json({
        'schema': 'cybersand-static-host-file-sizes-v1',
        'profile': identity['profile'], 'source_commit': identity['source_commit'],
        'scope': 'All payload files except checksum/inventory self-references',
        'largest_payload': {'file': largest, 'bytes': sizes[largest]}, 'files': sizes}))
    inventory = _inventory(folder)
    (folder / 'SHA256SUMS').write_bytes(_sums(inventory))
    return {'files': inventory, **evidence_fields}


def package(directory: Path, output: Path, evidence: Path | None = None) -> dict:
    directory, output = directory.resolve(), output.resolve()
    if output.suffix.lower() != '.zip' or output.is_relative_to(directory):
        raise ValueError('Choose a .zip path outside the sealed export')
    if any(p.exists() for p in (output, *_sidecars(output))):
        raise ValueError('Refusing to overwrite an existing evaluator archive or receipt')
    identity = verify_export(directory)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='cybersand-web-package-') as temporary:
        folder = Path(temporary) / ('CyberSand-Web-' + identity['profile'])
        inventory = _prepare(directory, folder, identity, evidence)
        staged = folder.parent / output.name
        manifest, sums = _sidecars(staged)
        with zipfile.ZipFile(staged, 'x') as archive:
            for name in _names(folder):
                # ZIP metadata is independent of filesystem order, time zone, mtimes and umask.
                entry = zipfile.ZipInfo(folder.name + '/' + name, date_time=ZIP_TIME)
                entry.create_system = 3
                entry.external_attr = _mode(name) << 16
                archive.writestr(entry, (folder / name).read_bytes(),
                                 compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)
        receipt = {'schema': 'cybersand-web-evaluator-v1', 'profile': identity['profile'],
                   'source_commit': identity['source_commit'], 'build_info': identity, 'archive': output.name,
                   'bytes': staged.stat().st_size, 'sha256': digest(staged), 'disposition': 'Draft/HOLD', **inventory}
        manifest.write_bytes(_json(receipt))
        sums.write_bytes(_external_sums(staged, manifest))
        verify_package(staged)
        for path in (staged, manifest, sums):
            with path.open('rb') as source, (output.parent / path.name).open('xb') as target:
                shutil.copyfileobj(source, target)
    return receipt


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument('--directory', type=Path)
    mode.add_argument('--verify', type=Path, metavar='ARCHIVE')
    parser.add_argument('--output', type=Path)
    parser.add_argument('--evidence', type=Path)
    parser.add_argument('--check-reproducible', action='store_true',
                        help='Seal twice in separate folders and require byte-identical ZIP and receipts')
    args = parser.parse_args()
    if args.verify:
        if args.output or args.evidence or args.check_reproducible:
            parser.error('--verify accepts only the existing archive path')
        receipt = verify_package(args.verify)
    else:
        if not args.output:
            parser.error('--directory requires --output')
        receipt = package(args.directory, args.output, args.evidence)
        if args.check_reproducible:
            with tempfile.TemporaryDirectory(prefix='cybersand-repeat-') as temporary:
                repeat = Path(temporary) / args.output.name
                package(args.directory, repeat, args.evidence)
                for path in (args.output, *_sidecars(args.output)):
                    if digest(path) != digest(repeat.parent / path.name):
                        raise ValueError('Repeated evaluator output differs: ' + path.name)
                print('Two independent packages matched byte for byte, including both receipts.')
    print(json.dumps({k:v for k,v in receipt.items() if k not in ('files','build_info')},indent=2))


if __name__ == '__main__':
    main()
