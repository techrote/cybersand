"""Bind executed application bytes, including production scripts, to Git HEAD.

HEAD/tree alone cannot identify a dirty working copy. Native overlays are checked
separately by the complete build-custody reader; all other tracked bytes must be
their committed blobs or an exact materialization of a committed LFS pointer.
Only the four already reviewed Rapier import descriptors may be regenerated.
"""
from __future__ import annotations

import hashlib
from pathlib import Path
import re
import shutil

from support import common, digest, lab, require


def canonicalize_checkout(source: Path) -> None:
    """Undo only the repository's explicit BAT/PowerShell checkout conversion.

    This never repairs edited source. Equality with the immutable Git blob is
    established before replacing CRLF with its canonical committed LF bytes.
    The packaged source uses the same canonical blobs.
    """
    for name, oid in lab.inventory(source).items():
        path = source / name
        if path.suffix not in ('.ps1', '.bat') or not path.is_file() or path.is_symlink():
            continue
        if lab.blob_oid(path) == oid:
            continue
        raw = lab.git(source, 'cat-file', 'blob', oid)
        if path.read_bytes().replace(b'\r\n', b'\n') == raw:
            path.write_bytes(raw)


def _generated(name: str, path: Path, tracked: dict) -> bool:
    if path.suffix.lower() == '.pyc': return False
    if name.startswith('godot/.godot/'):
        return True  # The runner deletes this cache before its editor import.
    if name.endswith('.uid') and name[:-4] in tracked:
        return bool(re.fullmatch(rb'uid://[a-z0-9]+\r?\n?', path.read_bytes()))
    if name.endswith('.import') and name[:-7] in tracked:
        # The descriptor belongs to a tracked asset, never an extra script or
        # extension. Its derived resources are rebuilt by the pinned editor.
        return Path(name[:-7]).suffix.lower() not in ('.gd', '.gdextension', '.py', '.dll', '.so')
    return False


def prepare_imports(source: Path) -> None:
    """Reset only disposable Godot import inputs after source admission.

    Import sidecars carry settings, so deleting only .godot is insufficient.
    Authored tracked UIDs and nonexempt import settings remain committed bytes.
    """
    original = lab.inventory(source)
    project = source / 'godot'
    cache = project / '.godot'
    require(not cache.is_symlink(), 'Linked Godot import cache')
    if cache.exists(): shutil.rmtree(cache)
    for path in project.rglob('*'):
        name = path.relative_to(source).as_posix()
        require(not path.is_symlink(), 'Linked Godot derived input: ' + name)
        if not path.is_file(): continue
        if name in lab.REGENERATED_RAPIER_IMPORTS:
            raw = lab.git(source, 'cat-file', 'blob', original[name])
            require(hashlib.sha256(raw).hexdigest() == lab.REGENERATED_RAPIER_IMPORTS[name],
                    'Unreviewed regenerated import: ' + name)
            path.unlink()
        elif name not in original and path.suffix in ('.import', '.uid'):
            require(_generated(name, path, original), 'Unknown derived import input: ' + name)
            path.unlink()


def import_settings(source: Path) -> dict:
    files = {}
    project = source / 'godot'
    for path in project.rglob('*.import'):
        name = path.relative_to(source).as_posix()
        if name.startswith('godot/.godot/'): continue
        require(path.is_file() and not path.is_symlink(), 'Invalid generated import settings: ' + name)
        raw = path.read_bytes().replace(b'\r\n', b'\n')
        # Godot creates a fresh per-import asset UID. The resource path and all
        # actual importer/dependency/parameter settings remain byte-exact.
        section = b''; kept = []; removed = 0
        for line in raw.splitlines(keepends=True):
            if line.strip().startswith(b'['): section = line.strip()
            if section == b'[remap]' and re.fullmatch(rb'uid="uid://[a-z0-9]+"\n', line):
                removed += 1
            else: kept.append(line)
        raw = b''.join(kept)
        require(removed <= 1, 'Ambiguous generated asset UID: ' + name)
        files[name] = hashlib.sha256(raw).hexdigest()
    return {'schema': 'objectshard-resilience-import-settings-v1', 'files_sha256': dict(sorted(files.items()))}


def verify_import_settings(source: Path, record: dict, *, complete=False) -> None:
    require(record.get('schema') == 'objectshard-resilience-import-settings-v1'
            and isinstance(record.get('files_sha256'), dict), 'Missing qualified importer settings')
    actual = import_settings(source)['files_sha256']; expected = record['files_sha256']
    require((set(lab.REGENERATED_RAPIER_IMPORTS) & set(lab.inventory(source))) <= set(expected),
            'Qualified reviewed importer settings are missing')
    require(set(actual) <= set(expected), 'Unqualified generated import settings')
    for name, wanted in actual.items():
        require(wanted == expected[name], 'Generated import settings differ from qualified source: ' + name)
    if complete: require(set(actual) == set(expected), 'Qualified generated import settings are incomplete')


def projection(source: Path, overlays: dict[str, str]) -> dict:
    source = source.resolve(strict=True)
    original = lab.inventory(source)
    require(set(overlays) <= set(original), 'Native overlay is not a tracked input')
    for name, oid in original.items():
        path = source / name
        require(not path.is_symlink(), 'Linked source input: ' + name)
        if name in lab.REGENERATED_RAPIER_IMPORTS:
            raw = lab.git(source, 'cat-file', 'blob', oid)
            require(hashlib.sha256(raw).hexdigest() == lab.REGENERATED_RAPIER_IMPORTS[name]
                    and path.with_suffix('').is_file(), 'Unreviewed regenerated import: ' + name)
            continue
        require(path.is_file(), 'Missing committed input: ' + name)
        if name in overlays:
            require(digest(path) == overlays[name], 'Native overlay changed: ' + name)
            continue
        if lab.blob_oid(path) == oid:
            continue
        pointer = lab.LFS_POINTER.fullmatch(lab.git(source, 'cat-file', 'blob', oid))
        require(pointer is not None and path.stat().st_size == int(pointer[2])
                and digest(path) == pointer[1].decode(), 'Executed source differs from committed bytes: ' + name)

    # Extra resources can be imported by Godot, and extra Python modules can
    # shadow committed qualification helpers. Check ignored files as well.
    for prefix in ('godot', 'tools'):
        folder = source / prefix
        if not folder.exists():
            continue
        for path in folder.rglob('*'):
            name = path.relative_to(source).as_posix()
            require(not path.is_symlink(), 'Linked application or tool input: ' + name)
            if not path.is_file() or name in original:
                continue
            if name == 'godot/override.cfg':
                require(path.read_text(encoding='utf-8') == common.OVERRIDE, 'Changed explicit render override')
            elif name == 'godot/addons/cybersand_native/bin/vcruntime140.dll':
                # Complete evaluator staging copies this identical app-local
                # dependency. It is bound by the authenticated outer manifest.
                manifest = source.parent / 'OBJECTSHARD-RESILIENCE-EVALUATOR.json'
                import json
                require(manifest.is_file(), 'Unbound extra VC runtime')
                record = json.loads(manifest.read_bytes())
                wanted = record.get('engine', {}).get('vc_runtime_sha256')
                require(wanted == record.get('files_sha256', {}).get('source/' + name)
                        and wanted == digest(path) == digest(source.parent / 'vcruntime140.dll'),
                        'Extra VC runtime differs from authenticated dependency')
            else:
                require(_generated(name, path, original), 'Untracked executable/application input: ' + name)
    return {'schema': 'objectshard-resilience-executed-source-v1',
            'tracked_file_count': len(original),
            'committed_inventory_sha256': hashlib.sha256(common.canonical(original)).hexdigest(),
            'native_overlays_sha256': dict(sorted(overlays.items())),
            'policy': 'all tracked blobs; exact LFS materializations; reviewed generated imports; no executable shadows'}


def verify(source: Path, runtime: dict) -> dict:
    overlays = {runtime['cybersand_runtime']['path']: runtime['cybersand_runtime']['sha256'],
                runtime['runtime_provenance']['path']: runtime['runtime_provenance']['sha256']}
    value = projection(source, overlays)
    # Exact committed extension descriptors bind both debug/release selections
    # to the native/Rapier bytes whose runtime receipts were independently read.
    bindings = {}
    for relative in ('godot/addons/cybersand_native/cybersand_native.gdextension',
                     'godot/addons/godot-rapier2d/godot-rapier2d.gdextension'):
        bindings[relative] = digest(source / relative)
    value['extension_descriptors_sha256'] = bindings
    return value
