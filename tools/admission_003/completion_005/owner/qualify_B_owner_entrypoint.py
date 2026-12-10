#!/usr/bin/env python3
"""Execute Windows owner-entry apparatus controls without any application launch."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

import owner_batch_with_body as owner

SOURCE = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
OWNER_HELPER_SHA = '42c9bfdad973c972e837fa8ce90011ee09c57684751d2e34d9eece212659b6df'
HERE = Path(__file__).resolve().parent
PARSER = r'''param([Parameter(Mandatory=$true)][string]$SourceScript)
$ErrorActionPreference = 'Stop'
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($SourceScript,[ref]$tokens,[ref]$errors)
if ($errors.Count -ne 0) { $errors | Out-String | Write-Error; exit 1 }
@{parsed=$true; errors=$errors.Count; tokens=$tokens.Count; physicalExecution=$false; shellVersion=$PSVersionTable.PSVersion.ToString()} | ConvertTo-Json -Compress
'''


def temporary_path_witness():
    """Observe the unmodified unit fixture's raw and canonical Windows paths."""
    with tempfile.TemporaryDirectory() as temporary:
        raw_root = Path(temporary)
        raw_work = raw_root / 'work'
        raw_work.mkdir()
        child = raw_work / 'partial.log'
        child.write_bytes(b'original failed process evidence\n')
        expected = owner.identity(child)
        actual_bytes = child.resolve(strict=True).read_bytes()
        actual = {'bytes': len(actual_bytes), 'sha256': hashlib.sha256(actual_bytes).hexdigest()}
        return {'raw_temporary_root': str(raw_root), 'resolved_temporary_root': str(raw_root.resolve(strict=True)),
                'raw_work_root': str(raw_work), 'resolved_work_root': str(raw_work.resolve(strict=True)),
                'raw_child': str(child), 'resolved_child': str(child.resolve(strict=True)),
                'is_file': child.is_file(), 'is_symlink': child.is_symlink(),
                'resolved_child_inside_raw_work': child.resolve(strict=True).is_relative_to(raw_work),
                'resolved_child_inside_resolved_work': child.resolve(strict=True).is_relative_to(raw_work.resolve(strict=True)),
                'expected_identity': expected, 'independently_recomputed_identity': actual,
                'scope': 'Diagnostic only; production path behavior and all22 control predicates are unchanged.'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--expected-observer', required=True)
    parser.add_argument('--application', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    owner.require(os.name == 'nt', 'Actual Windows is required for entry-point qualification')
    observer = HERE.parents[3]
    owner.require(owner.git(observer, 'rev-parse', 'HEAD').decode().strip() == args.expected_observer,
                  'Observer source differs')
    application = args.application.resolve(strict=True)
    owner.require(owner.git(application, 'rev-parse', 'HEAD').decode().strip() == SOURCE
                  and owner.git(application, 'rev-parse', 'HEAD^{tree}').decode().strip() == TREE,
                  'Reference application source/tree differs')
    owner.require(owner.digest(HERE / 'owner_batch_with_body.py') == OWNER_HELPER_SHA, 'Reviewed helper changed')
    output = args.output.resolve()
    owner.require(not output.exists(), 'Fresh apparatus output required')
    output.mkdir(parents=True)
    receipt = output / 'owner-entrypoint-qualification.json'
    report = {'schema': 'cybersand.completion005.owner-entrypoint-windows-qualification.v1',
              'observer': {'source': args.expected_observer,
                           'tree': owner.git(observer, 'rev-parse', 'HEAD^{tree}').decode().strip()},
              'application': {'source': SOURCE, 'tree': TREE}, 'status': 'running', 'errors': [],
              'source_files': {p.name: owner.identity(p) for p in sorted(HERE.glob('*.py'))},
              'cases': [], 'physical_acceptance': False, 'application_executed': False,
              'scope': 'Actual Windows preparation, extraction, parsing and adversarial launch rejection of the reference B packet only. Original21 application routes and body23 are not executed.'}
    owner.write_json(receipt, report)
    try:
        fixtures = HERE / 'fixtures-B'
        fixture = owner.strict_json(fixtures / 'B-owner-fixture-custody.json')
        owner.require(fixture['application_source'] == SOURCE and fixture['application_tree'] == TREE,
                      'Reference fixture source differs')
        actual_files = {p.relative_to(fixtures).as_posix() for p in fixtures.rglob('*') if p.is_file()
                        and p.name != 'B-owner-fixture-custody.json'}
        owner.require(actual_files == set(fixture['files']), 'Reference fixture population differs')
        for name, expected in fixture['files'].items():
            owner.require(owner.identity(fixtures / owner.safe_relative(name)) == expected,
                          'Reference fixture changed: ' + name)
        report['temporary_path_witness'] = temporary_path_witness()
        owner.write_json(receipt, report)
        suite = unittest.defaultTestLoader.discover(str(HERE), pattern='test_owner_batch_with_body.py')
        with (output / 'adverse-unit-controls.log').open('w', encoding='utf-8') as log:
            result = unittest.TextTestRunner(stream=log, verbosity=2).run(suite)
        report['unit_controls'] = {'tests_run': result.testsRun, 'failures': len(result.failures),
                                  'errors': len(result.errors), 'skipped': [reason for _, reason in result.skipped]}
        owner.require(result.testsRun == 22 and result.wasSuccessful(), 'Owner adverse controls failed or population differs')
        short = output / 'kit-short'
        owner.prepare(argparse.Namespace(repo=application, original_kit=fixtures / 'B-original21',
            pins=fixtures / 'B-owner-refresh-pins.json', output=short))
        archive = output / 'B-reference-owner-entry.zip'
        with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as zipped:
            for path in sorted(short.rglob('*')):
                if path.is_file():
                    zipped.write(path, path.relative_to(short).as_posix())
        spaced = output / 'independently extracted owner packet'
        with zipfile.ZipFile(archive) as zipped:
            owner.require(zipped.testzip() is None, 'Reference archive CRC failed')
            names = zipped.namelist()
            owner.require(len(names) == len(set(names)) == 10, 'Reference archive population differs')
            for name in names:
                owner.safe_relative(name)
                target = spaced / name
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(zipped.read(name))
        report['archive'] = owner.identity(archive)
        unrelated = output / 'unrelated-working-directory'; unrelated.mkdir()
        parser_script = output / 'parse-owner-entry.ps1'
        parser_script.write_text(PARSER, encoding='utf-8')
        shells = [shutil.which('powershell'), shutil.which('pwsh')]
        owner.require(all(shells) and len(set(shells)) == 2, 'Both Windows PowerShell and PowerShell7 are required')
        for kit in (short, spaced):
            owner.verify_outer(kit)
            for shell in shells:
                for relative in ('Run-Owner-Batch.ps1', 'original21/Run-Owner-Batch.ps1'):
                    label = f"parse-{kit.name}-{Path(shell).stem}-{relative.replace('/', '-')}"
                    command = [shell, '-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass',
                               '-File', str(parser_script), '-SourceScript', str(kit / relative)]
                    process = subprocess.run(command, cwd=unrelated, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                             timeout=30, check=False)
                    (output / (label + '.stdout.log')).write_bytes(process.stdout)
                    (output / (label + '.stderr.log')).write_bytes(process.stderr)
                    owner.require(process.returncode == 0, 'Actual PowerShell parser rejected ' + label)
                    parsed = json.loads(process.stdout.decode('utf-8-sig').strip())
                    owner.require(parsed['parsed'] is True and parsed['errors'] == 0 and parsed['physicalExecution'] is False,
                                  'PowerShell parser receipt differs')
                    report['cases'].append({'name': label, 'returncode': process.returncode, 'parsed': parsed})
                for member in ('owner_batch_with_body.py', 'owner-supplement.json'):
                    target = kit / member
                    original = target.read_bytes()
                    label = f"reject-{kit.name}-{Path(shell).stem}-{member}"
                    work = output / ('must-not-exist-' + str(len(report['cases'])))
                    try:
                        target.write_bytes(original + b'\nchanged after sealing\n')
                        command = [shell, '-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass',
                                   '-File', str(kit / 'Run-Owner-Batch.ps1'), '-WorkRoot', str(work), '-Python', sys.executable]
                        process = subprocess.run(command, cwd=unrelated, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                                 timeout=30, check=False)
                        (output / (label + '.stdout.log')).write_bytes(process.stdout)
                        (output / (label + '.stderr.log')).write_bytes(process.stderr)
                        rejection = 'The authenticated original21 plus body23 batch changed'
                        actual_output = process.stdout + process.stderr
                        owner.require(process.returncode != 0 and not work.exists(),
                                      'Changed owner identity was not rejected before acquisition')
                        owner.require(rejection.encode('utf-8') in actual_output
                                      or rejection.encode('utf-16-le') in actual_output,
                                      'Nonzero shell exit was not the actual authenticated identity refusal')
                        report['cases'].append({'name': label, 'returncode': process.returncode,
                                                'work_root_created': False, 'identity_rejected': True,
                                                'original_identity_rejection_message_observed': True})
                    finally:
                        target.write_bytes(original)
                    owner.verify_outer(kit)
            owner.require(owner.verify_outer(kit) == owner.verify_outer(short), 'Relocated packet identity differs')
        owner.require(len(report['cases']) == 16, 'Actual Windows apparatus population incomplete')
        owner.require(owner.digest(HERE / 'owner_batch_with_body.py') == OWNER_HELPER_SHA
                      and not owner.git(observer, 'diff', 'HEAD', '--', HERE.relative_to(observer).as_posix()),
                      'Owner observer changed during qualification')
        report['status'] = 'passed'
    except Exception as error:
        report['status'] = 'failed'; report['errors'].append(type(error).__name__ + ': ' + str(error))
    owner.write_json(receipt, report)
    print(json.dumps({'status': report['status'], 'cases': len(report['cases']), 'receipt': str(receipt),
                      'physical_acceptance': False, 'application_executed': False}))
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
