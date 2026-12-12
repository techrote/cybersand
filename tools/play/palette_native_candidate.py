"""Explicit palette overlay backed by the existing native candidate verifier.

This transports original build evidence; it creates no build authority and never
changes a committed runtime pointer or retained-runtime provenance document.
"""
from __future__ import annotations

import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

import palette_qualification_contract as c

NAMES = {'linux': 'libcybersand_native.linux.x86_64.so',
         'win32': 'cybersand_native.windows.x86_64.dll'}
DIRECTORY = 'source-built-native'
AUTHORITY = 'tools/mainline_feature/runtime_identity.py'


def origin(run_id: str | None, attempt: int | None) -> dict | None:
    c.require((run_id is None) == (attempt is None), 'Candidate run and attempt must be supplied together')
    if run_id is None:
        return None
    c.require(isinstance(run_id, str) and re.fullmatch(r'[1-9][0-9]*', run_id)
              and type(attempt) is int and attempt > 0, 'Invalid exact candidate run/attempt')
    return {'repository': 'techrote/cybersand', 'run_id': run_id, 'attempt': str(attempt)}


def paths(platform_name: str) -> tuple[str, ...]:
    c.require(platform_name in NAMES, 'Unregistered native candidate platform')
    return ('runtime-identity.json', NAMES[platform_name]) + (
        ('candidate-provenance.json',) if platform_name == 'win32' else ())


def ledger(directory: Path, platform_name: str) -> dict:
    return {name: {'sha256': c.sha(c.file(directory, name)),
                   'bytes': c.file(directory, name).stat().st_size}
            for name in paths(platform_name)}


def verify(root: Path, directory: Path, platform_name: str, source: str, tree: str,
           remaining, expected_origin: dict | None = None) -> tuple[dict, dict]:
    """Invoke the original complete input/toolchain/binary authority unchanged."""
    directory = directory.absolute()
    before = ledger(directory, platform_name)
    target = 'windows' if platform_name == 'win32' else 'linux'
    try:
        subprocess.run([sys.executable, str(root / AUTHORITY), 'verify', '--target', target,
                        '--directory', str(directory)], cwd=root, check=True,
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=remaining())
    except subprocess.CalledProcessError as error:
        detail = (error.stderr or b'').decode('utf-8', 'replace').strip().splitlines()
        raise ValueError('Original native candidate verifier refused: ' +
                         (detail[-1][:1000] if detail else 'nonzero exit')) from error
    manifest = json.loads(c.file(directory, 'runtime-identity.json').read_text(encoding='utf-8'))
    c.require(manifest.get('source_commit') == source and manifest.get('source_tree') == tree,
              'Palette native candidate differs from independently expected source/tree')
    c.require(manifest.get('target') == target and manifest.get('artifact') ==
              'godot/addons/cybersand_native/bin/' + NAMES[platform_name],
              'Palette native candidate targets another artifact')
    if expected_origin is not None:
        workflow = manifest.get('workflow', {})
        c.require(workflow.get('GITHUB_REPOSITORY') == expected_origin['repository']
                  and workflow.get('GITHUB_SHA') == source
                  and workflow.get('GITHUB_RUN_ID') == expected_origin['run_id']
                  and workflow.get('GITHUB_RUN_ATTEMPT') == expected_origin['attempt'],
                  'Palette candidate producer differs from the explicitly selected workflow run')
    c.require(ledger(directory, platform_name) == before, 'Native candidate changed during authentication')
    return manifest, before


def retain(root: Path, candidate: Path, output: Path, platform_name: str,
           source: str, tree: str, remaining, expected_origin: dict | None = None) -> dict:
    manifest, files = verify(root, candidate, platform_name, source, tree, remaining, expected_origin)
    destination = output / DIRECTORY
    destination.mkdir(exist_ok=False)
    for name in paths(platform_name):
        remaining()
        shutil.copyfile(c.file(candidate, name), destination / name)
    c.require(ledger(destination, platform_name) == files, 'Original native candidate copy changed')
    # Replace only this working checkout's native payload. Git pointers and
    # retained provenance remain untouched and still appear in the source tar.
    installed = root / manifest['artifact']
    c.require(installed.parent.resolve() == installed.parent and not installed.is_symlink(),
              'Native overlay destination is aliased')
    shutil.copyfile(destination / NAMES[platform_name], installed)
    c.require(c.sha(installed) == manifest['sha256'] and installed.stat().st_size == manifest['size'],
              'Installed palette native candidate differs from its authenticated build')
    return {'schema': 'palette-source-built-native-v1', 'directory': DIRECTORY,
            'authority': AUTHORITY, 'files': files, 'expected_origin': expected_origin,
            'source_commit': source, 'source_tree': tree, 'artifact': manifest['artifact'],
            'sha256': manifest['sha256'], 'bytes': manifest['size'], 'production_promotion': False}


def readback(root: Path, output: Path, report: dict, candidate: Path | None,
             remaining, expected_origin: dict | None = None) -> dict | None:
    """A report cannot choose candidate mode or supply its own expected bytes."""
    selection = report.get('native_candidate')
    if candidate is None:
        c.require(selection is None and expected_origin is None,
                  'Source-built palette evidence requires an explicitly supplied native candidate')
        return None
    c.require(isinstance(selection, dict) and selection.get('schema') == 'palette-source-built-native-v1'
              and selection.get('directory') == DIRECTORY and selection.get('authority') == AUTHORITY
              and selection.get('production_promotion') is False
              and selection.get('expected_origin') == expected_origin,
              'Palette native candidate selection or independent producer expectation differs')
    manifest, files = verify(root, candidate, report['platform'], report['source_commit'],
                             report['source_tree'], remaining, expected_origin)
    c.require(selection.get('files') == files and selection.get('source_commit') == manifest['source_commit']
              and selection.get('source_tree') == manifest['source_tree']
              and selection.get('artifact') == manifest['artifact']
              and selection.get('sha256') == manifest['sha256'] and selection.get('bytes') == manifest['size'],
              'Palette retained native selection differs from the independently supplied candidate')
    retained = output / DIRECTORY
    c.require({path.name for path in retained.iterdir()} == set(paths(report['platform']))
              and ledger(retained, report['platform']) == files,
              'Palette retained native binary/provenance differs from original candidate bytes')
    return manifest
