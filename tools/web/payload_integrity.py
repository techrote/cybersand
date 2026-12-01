"""Verify portable Web files and declared application/native identity.

Copied beside the evaluator's Python server; standard library only. This checks
the payload as delivered, without a checkout, repair, migration or download.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path, PurePosixPath
import re

REQUIRED = (
    'index.html', 'index.js', 'index.wasm', 'index.side.wasm', 'index.pck',
    'build-info.json', 'web-application-source.json', 'SHA256SUMS',
    'THIRD_PARTY_NOTICES.md', 'LICENSE_STATUS.md',
)
UX_ASSETS = (
    'ux_lab.mjs', 'ux_lab.css', 'ux_display_input.mjs', 'ux_display_input.css',
    'ux_files.mjs', 'ux_files.css', 'ux_offline_share.mjs',
)


def digest(path: Path) -> str:
    result = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            result.update(block)
    return result.hexdigest()


def _file(root: Path, name: str) -> Path:
    if not isinstance(name, str) or '\\' in name or ':' in name:
        raise ValueError(f'Invalid payload path: {name!r}')
    relative = PurePosixPath(name)
    if relative.is_absolute() or not relative.parts or '..' in relative.parts or str(relative) != name:
        raise ValueError(f'Invalid payload path: {name!r}')
    path = root
    for component in relative.parts:
        path = path / component
        if path.is_symlink():
            raise ValueError(f'Payload path is linked: {name}')
    if not path.is_file():
        raise ValueError(f'Export lacks a regular required file: {name}')
    return path


def _object(path: Path, label: str) -> dict:
    data = json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(data, dict):
        raise ValueError(f'{label} must be a JSON object')
    return data


def _source_fields(value: dict) -> None:
    if not isinstance(value.get('source_commit'), str) or not re.fullmatch(r'[0-9a-f]{40}', value['source_commit']):
        raise ValueError('Export lacks an exact application source identity')
    tree = value.get('source_tree')
    if tree is not None and (not isinstance(tree, str) or not re.fullmatch(r'[0-9a-f]{40}', tree)):
        raise ValueError('Application source tree must be an exact identity or null')
    if value.get('has_local_changes') is not None and type(value['has_local_changes']) is not bool:
        raise ValueError('Application local-change declaration must be boolean or null')
    if value.get('profile') not in ('compat', 'threaded'):
        raise ValueError('Export has no supported runtime profile')


def verify_payload(directory: Path) -> dict:
    """Refuse damaged, mixed or incomplete files before packaging or serving."""
    root = directory.resolve()
    for name in REQUIRED:
        _file(root, name)
    sealed: dict[str, str] = {}
    for line in (root / 'SHA256SUMS').read_text(encoding='utf-8').splitlines():
        match = re.fullmatch(r'([0-9a-f]{64})  (.+)', line)
        if not match:
            raise ValueError('Invalid checksum manifest line')
        expected, name = match.groups()
        if name in sealed or name == 'SHA256SUMS' or digest(_file(root, name)) != expected:
            raise ValueError(f'Export checksum or path failed: {name}')
        sealed[name] = expected
    if set(REQUIRED) - {'SHA256SUMS'} - sealed.keys():
        raise ValueError('Required export files are absent from the checksum manifest')
    actual = {p.relative_to(root).as_posix() for p in root.rglob('*') if p.is_file()}
    extra = actual - sealed.keys() - {'SHA256SUMS'}
    if extra:
        raise ValueError('Export contains unsealed files: ' + ', '.join(sorted(extra)))

    identity = _object(root / 'build-info.json', 'Build identity')
    _source_fields(identity)
    profile = identity['profile']
    if identity.get('application_source_manifest') != 'web-application-source.json':
        raise ValueError('Export lacks the application source manifest declaration')
    application = _object(root / 'web-application-source.json', 'Application source manifest')
    _source_fields(application)
    for key in ('source_commit', 'source_tree', 'profile', 'has_local_changes'):
        if key not in identity or key not in application or application[key] != identity[key]:
            raise ValueError(f'Application source/runtime identity mismatch: {key}')
    inputs = application.get('inputs')
    if (not isinstance(inputs, dict) or not inputs or type(application.get('input_count')) is not int
            or application['input_count'] != len(inputs)):
        raise ValueError('Application source manifest has no complete input inventory')
    if any(not isinstance(name, str) or not isinstance(value, str) or not re.fullmatch(r'[0-9a-f]{64}', value)
           for name, value in inputs.items()):
        raise ValueError('Application source manifest has invalid input digests')
    inputs_hash = hashlib.sha256(json.dumps(inputs, sort_keys=True, separators=(',', ':')).encode()).hexdigest()
    if application.get('inputs_sha256') != inputs_hash or identity.get('application_inputs_sha256') != inputs_hash:
        raise ValueError('Application source manifest digest differs from this runtime')

    native = identity.get('water_runtime')
    if not isinstance(native, dict):
        raise ValueError('Native runtime identity must be a JSON object')
    expected_native = f'libcybersand_native.web.{"nothreads" if profile == "compat" else "threads"}.wasm'
    if (type(native.get('size')) is not int or native.get('profile') != profile or native.get('source_commit') != identity['source_commit']
            or native.get('artifact') != expected_native or native.get('sha256') != sealed.get(expected_native)
            or native.get('size') != _file(root, expected_native).stat().st_size):
        raise ValueError('Native runtime identity does not match the sealed application/profile')
    if identity.get('rapier') != 'disabled':
        expected = identity.get('rapier_sha256')
        if (not isinstance(identity.get('rapier'), str) or not identity['rapier']
                or not isinstance(expected, str) or not re.fullmatch(r'[0-9a-f]{64}', expected)
                or expected != sealed.get('godot_rapier.wasm')):
            raise ValueError('Rapier runtime identity does not match the sealed application')
        _file(root, 'godot_rapier.wasm')
    shell = identity.get('browser_shell')
    if shell is not None:
        assets = {'browser_shell.mjs':'cybersand-browser.js', 'browser_shell.css':'cybersand-browser.css'}
        if (not isinstance(shell, dict) or shell.get('schema') != 'cybersand-web-browser-shell-v1'
                or shell.get('assets') != list(assets.values()) or not isinstance(shell.get('inputs'), dict)):
            raise ValueError('Browser shell identity is invalid')
        for source, target in assets.items():
            expected = shell['inputs'].get(source)
            if (not isinstance(expected, str) or not re.fullmatch(r'[0-9a-f]{64}', expected)
                    or expected != sealed.get(target)):
                raise ValueError(f'Browser shell asset differs from declared source: {target}')
            _file(root, target)
        lab = shell.get('ux_lab')
        if lab is not None:
            if (not isinstance(lab, dict) or lab.get('schema') != 'cybersand-web-ux-assets-v1'
                    or lab.get('enabled_by') != 'web_ux=1' or lab.get('service_worker') is not False
                    or lab.get('reference_size') != [1280, 800]
                    or lab.get('assets') != list(UX_ASSETS)
                    or not isinstance(lab.get('inputs'), dict) or set(lab['inputs']) != set(UX_ASSETS)):
                raise ValueError('Browser UX experiment identity is invalid')
            for name in UX_ASSETS:
                expected = lab['inputs'][name]
                if (not isinstance(expected, str) or not re.fullmatch(r'[0-9a-f]{64}', expected)
                        or expected != sealed.get(name)):
                    raise ValueError(f'Browser UX experiment asset differs from declared source: {name}')
                _file(root, name)
    return identity
