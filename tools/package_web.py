#!/usr/bin/env python3
"""Seal a source-matched Web export with dependency-free Windows preview tools."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
REQUIRED = ('index.html', 'index.js', 'index.wasm', 'index.pck', 'build-info.json',
            'SHA256SUMS', 'THIRD_PARTY_NOTICES.md', 'LICENSE_STATUS.md')


def digest(path: Path) -> str:
    value = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            value.update(block)
    return value.hexdigest()


def verify_export(directory: Path) -> dict:
    for name in REQUIRED:
        path = directory / name
        if not path.is_file() or path.is_symlink():
            raise ValueError(f'Export lacks a regular required file: {name}')
    listed: set[str] = set()
    for line in (directory / 'SHA256SUMS').read_text(encoding='utf-8').splitlines():
        expected, name = line.split('  ', 1)
        path = directory / name
        if (Path(name).is_absolute() or '..' in Path(name).parts or name in listed
                or path.is_symlink() or not path.is_file() or digest(path) != expected):
            raise ValueError(f'Export checksum or path failed: {name}')
        listed.add(name)
    if set(REQUIRED) - {'SHA256SUMS'} - listed:
        raise ValueError('Required export files are absent from the checksum manifest')
    actual = {p.relative_to(directory).as_posix() for p in directory.rglob('*') if p.is_file()}
    if actual - listed - {'SHA256SUMS'}:
        raise ValueError('Export contains unsealed files: ' + ', '.join(sorted(actual - listed - {'SHA256SUMS'})))
    identity = json.loads((directory / 'build-info.json').read_text(encoding='utf-8'))
    if identity.get('profile') not in ('compat', 'threaded'):
        raise ValueError('Export has no supported runtime profile')
    return identity


def package(directory: Path, output: Path, evidence: Path | None = None) -> dict:
    directory, output = directory.resolve(), output.resolve()
    identity = verify_export(directory)
    profile = identity['profile']
    evidence_status = None
    evidence_scope = None
    if output.exists():
        raise ValueError('Refusing to overwrite an existing evaluator archive')
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='cybersand-web-package-') as temporary:
        folder = Path(temporary) / f'CyberSand-Web-{profile}'
        shutil.copytree(directory, folder)
        if verify_export(folder) != identity:
            raise ValueError('Export changed while preparing the evaluator snapshot')
        shutil.copy2(ROOT / 'tools/serve_web.py', folder / 'serve_web.py')
        shutil.copy2(ROOT / 'tools/web/Start-WebPreview.ps1', folder / 'Start-WebPreview.ps1')
        shutil.copytree(ROOT / 'tools/web/hosting', folder / 'hosting')
        (folder / 'Open CyberSand.cmd').write_bytes(b'@echo off\r\ncd /d "%~dp0"\r\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-WebPreview.ps1"\r\npause\r\n')
        (folder / 'open-cybersand.sh').write_text('#!/bin/sh\ncd -- "$(dirname -- "$0")"\nexec python3 serve_web.py --open\n', encoding='utf-8')
        (folder / 'open-cybersand.sh').chmod(0o755)
        (folder / 'OWNER-TESTING.txt').write_text(
            f'CYBERSAND WEB RENAISSANCE — {profile.upper()}\n\n'
            'Disposition: Draft/HOLD pending owner browser evaluation.\n'
            'Extract the entire ZIP into a writable folder. On Windows run Open CyberSand.cmd.\n'
            'The bundled PowerShell server needs no Python or development toolchain.\n'
            'On Linux/macOS run: python3 serve_web.py --open\n'
            'Do not open index.html as a file. The server provides the required cross-origin headers.\n\n'
            'Use Firefox first, then Chromium. Choose Development workbench. Paint Sand/Water, run/pause,\n'
            'change materials, inspect Water Lab, use a generator, and try the physical Actor Workshop.\n'
            'F2 returns to the launcher. Try Strata Theatre and a 1024/2048 authored world.\n'
            'A generator may have a smaller declared region than the selected world; its visible refusal is intentional.\n'
            'For 2048 choose New from generator > Size 2048 x 2048 > Profile strata-natural > Generate preview > Install into workbench.\n'
            'Save/download an authored start, reload the browser, then import it.\n'
            'In Persistent areas, Save & download checkpoint backs up the evolved native A/B/C worlds.\n'
            'Open persistent checkpoint in the launcher restores an independent copy; Continue imported profile resumes it.\n'
            'Persistent checkpoints require the same exact native runtime: retain this evaluator ZIP with the backup.\n'
            'Browser storage belongs to this origin and can be removed by clearing site data;\n'
            'keep the downloaded authored starts and persistent checkpoints. Private browsing may be temporary.\n'
            'Compatibility and threaded evaluators retain separate exact native persistent profiles.\n'
            'Continue with the same browser/evaluator and hostname/port; localhost and 127.0.0.1 are different origins.\n'
            'Unavailable desktop processes/model services are reported in the application.\n\n'
            'For a reproducible performance sample, place/select an actor, start Play and open Engine Lab,\n'
            'choose Measure while I fly, wait ten seconds, then Download latest capture. Completed pose traces can also be downloaded.\n'
            'Keep the original report with build-info.json and the matching evaluator; it declares exact packaged identities.\n'
            'Do not compare a paused scene, private test fixture, and ordinary gameplay as one timing measurement.\n\n'
            'Report browser/version, chosen profile, build-info source_commit, world/feature, steps,\n'
            'and screenshots. Automated Linux/Windows observations do not establish your GPU/feel acceptance.\n\n'
            'HOSTING: upload all export files, preserving relative paths. Use HTTPS and send\n'
            'Cross-Origin-Opener-Policy: same-origin\n'
            'Cross-Origin-Embedder-Policy: require-corp\n'
            'Cross-Origin-Resource-Policy: same-origin\n'
            'Serve .wasm as application/wasm and .pck as application/octet-stream.\n'
            'Ready-to-copy examples and curl verification: hosting/HOSTING.md.\n'
            'Check hosting/HOST-FILE-SIZES.json against the host per-file upload limit.\n'
            'No credentials or model-service keys belong in this static payload.\n', encoding='utf-8')
        if evidence:
            report = json.loads(evidence.read_text(encoding='utf-8'))
            if report.get('build_info') != identity:
                raise ValueError('Browser evidence does not identify this export')
            shutil.copy2(evidence, folder / 'browser-qualification.json')
            evidence_status = report.get('status')
            evidence_scope = report.get('qualification_scope')
        payload_sizes = {path.relative_to(folder).as_posix(): path.stat().st_size
                         for path in folder.rglob('*') if path.is_file() and path.name != 'SHA256SUMS'}
        largest_name = max(payload_sizes, key=payload_sizes.get)
        (folder / 'hosting/HOST-FILE-SIZES.json').write_text(json.dumps({
            'schema':'cybersand-static-host-file-sizes-v1',
            'profile':profile,'source_commit':identity['source_commit'],
            'scope':'All payload files except checksum/inventory self-references',
            'largest_payload':{'file':largest_name,'bytes':payload_sizes[largest_name]},
            'files':payload_sizes},indent=2)+'\n',encoding='utf-8')
        files = sorted(p for p in folder.rglob('*') if p.is_file() and p.name != 'SHA256SUMS')
        inventory = {p.relative_to(folder).as_posix(): {'sha256': digest(p), 'bytes': p.stat().st_size} for p in files}
        (folder / 'SHA256SUMS').write_text(''.join(f"{item['sha256']}  {name}\n" for name, item in inventory.items()), encoding='utf-8')
        with zipfile.ZipFile(output, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
            for path in sorted(folder.rglob('*')):
                if path.is_file(): archive.write(path, path.relative_to(folder.parent))
        # Independent extraction/readback verifies archive custody, not browser execution.
        with zipfile.ZipFile(output) as archive:
            for name, item in inventory.items():
                data = archive.read(folder.name + '/' + name)
                if len(data) != item['bytes'] or hashlib.sha256(data).hexdigest() != item['sha256']:
                    raise ValueError('Archive verification failed: ' + name)
    receipt = {'schema':'cybersand-web-evaluator-v1','profile':profile,'source_commit':identity['source_commit'],
               'build_info':identity,'archive':output.name,'bytes':output.stat().st_size,
               'sha256':digest(output),'files':inventory,'disposition':'Draft/HOLD',
               'browser_evidence_included':bool(evidence),'browser_evidence_status':evidence_status,
               'browser_evidence_scope':evidence_scope}
    output.with_suffix('.manifest.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
    return receipt


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--evidence', type=Path)
    args = parser.parse_args()
    receipt = package(args.directory,args.output,args.evidence)
    print(json.dumps({k:v for k,v in receipt.items() if k not in ('files','build_info')},indent=2))


if __name__ == '__main__': main()
