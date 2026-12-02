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

try:
    from web.payload_integrity import digest, verify_payload
except ModuleNotFoundError:
    from tools.web.payload_integrity import digest, verify_payload

ROOT = Path(__file__).resolve().parents[1]


def verify_export(directory: Path) -> dict:
    return verify_payload(directory)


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
        shutil.copy2(ROOT / 'tools/web/payload_integrity.py', folder / 'payload_integrity.py')
        shutil.copy2(ROOT / 'tools/web/Start-WebPreview.ps1', folder / 'Start-WebPreview.ps1')
        shutil.copytree(ROOT / 'tools/web/hosting', folder / 'hosting')
        (folder / 'Open CyberSand.cmd').write_bytes(b'@echo off\r\ncd /d "%~dp0"\r\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-WebPreview.ps1"\r\npause\r\n')
        (folder / 'open-cybersand.sh').write_text('#!/bin/sh\ncd -- "$(dirname -- "$0")"\nexec python3 serve_web.py --open\n', encoding='utf-8')
        (folder / 'open-cybersand.sh').chmod(0o755)
        if (identity.get('browser_shell') or {}).get('ux_lab') is not None:
            (folder / 'Open CyberSand UX Lab.cmd').write_bytes(b'@echo off\r\ncd /d "%~dp0"\r\npowershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-WebPreview.ps1" -UXLab\r\npause\r\n')
            (folder / 'open-cybersand-ux-lab.sh').write_text('#!/bin/sh\ncd -- "$(dirname -- "$0")"\nexec python3 serve_web.py --open --ux-lab\n', encoding='utf-8')
            (folder / 'open-cybersand-ux-lab.sh').chmod(0o755)
            lab_guide = (ROOT / 'tools/web/UX-LAB-START.txt').read_text(encoding='utf-8')
            (folder / 'UX-LAB-START.txt').write_text(
                lab_guide.replace('@PROFILE@', profile.upper()).replace('@SOURCE@', identity['source_commit']),
                encoding='utf-8')
        owner_guide = (ROOT / 'tools/web/OWNER-TESTING.txt').read_text(encoding='utf-8')
        (folder / 'OWNER-TESTING.txt').write_text(
            owner_guide.replace('@PROFILE@', profile.upper()).replace('@SOURCE@', identity['source_commit']),
            encoding='utf-8')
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
