"""Create a complete separate evaluator from an authenticated original ZIP.

The shipped copy of this module uses only Python's standard library. It reads
the immutable original archive and a closed update directory, writes a fresh
temporary sibling, verifies every resulting byte, and invokes the existing
complete evaluator verifier before renaming that sibling into place.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import zipfile

BASE_ARCHIVE_SHA256 = '3b7ca40720429c3e9e78c738e93086b5103dbd48fde0c083a36b91126a31cb6c'
BASE_MANIFEST_SHA256 = 'cbed5b36e9d7525622ecdfbef9d5df081a86b7a689f9fa8fa31b4eb879555c6c'
BASE_SOURCE = '7c247eb927c474c33d4fb7fd9e16697e3b959f67'
BASE_MANIFEST = 'OBJECTSHARD-MAINLINE-EVALUATOR.json'
TARGET_MANIFEST = 'OBJECTSHARD-RESILIENCE-EVALUATOR.json'
UPDATE_MANIFEST = 'RESILIENCE-UPDATE.json'
SCHEMA = 'objectshard-m4-authenticated-sibling-update-v1'
MAX_FILES = 100000
MAX_EXPANDED = 4 * 1024**3
MAX_MEMBER = 1024**3
HEX64 = re.compile(r'[0-9a-f]{64}')
HEX40 = re.compile(r'[0-9a-f]{40}')


def require(value, why):
    if not value:
        raise RuntimeError(why)


def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def raw_sha(raw):
    return hashlib.sha256(raw).hexdigest()


def _retry_private_readonly(root, retried, function, target, error):
    """Retry one owned regular file once; do not suppress other I/O failures."""
    path = Path(target).absolute()
    if (not isinstance(error, PermissionError) or function not in (os.unlink, os.remove)
            or not path.is_relative_to(root) or path == root or path in retried):
        raise error
    mode = path.lstat().st_mode
    if (not stat.S_ISREG(mode) or mode & stat.S_IWUSR or path.is_symlink()
            or getattr(path, 'is_junction', lambda: False)()):
        raise error
    retried.add(path)
    os.chmod(path, mode | stat.S_IWUSR)
    function(target)


def remove_private_tree(path):
    """Remove only a disposable staging tree, including Windows Git packs."""
    root = Path(path).absolute()
    require(root.is_dir() and not root.is_symlink()
            and not getattr(root, 'is_junction', lambda: False)(), 'Invalid private staging tree')
    retried = set()
    def retry(function, target, error):
        _retry_private_readonly(root, retried, function, target, error)
    if sys.version_info >= (3, 12):
        shutil.rmtree(root, onexc=retry)
    else:
        shutil.rmtree(root, onerror=lambda function, target, info: retry(function, target, info[1]))


def safe(name):
    require(isinstance(name, str) and 0 < len(name) <= 1024, 'Invalid update path')
    path = PurePosixPath(name)
    require(not path.is_absolute() and path.as_posix() == name
            and not any(c in name for c in ('\\', ':', '\x00'))
            and all(ord(c) >= 32 and ord(c) != 127 for c in name)
            and all(part not in ('', '.', '..') and part == part.rstrip(' .')
                    and not re.fullmatch(r'(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])', part.split('.')[0])
                    for part in name.split('/')), 'Unsafe update path: ' + name)
    return name


def hash_map(value):
    require(isinstance(value, dict) and 0 < len(value) <= MAX_FILES, 'Missing bounded update inventory')
    for name, digest in value.items():
        safe(name)
        require(isinstance(digest, str) and HEX64.fullmatch(digest), 'Invalid payload digest: ' + name)
    require(len(value) == len({name.casefold() for name in value}), 'Case-colliding update inventory')
    return value


def zip_inventory(bundle):
    rows = bundle.infolist()
    require(0 < len(rows) <= MAX_FILES and len(rows) == len({i.filename.casefold() for i in rows}),
            'Duplicate, excessive or case-colliding ZIP entries')
    for row in rows:
        safe(row.filename)
        require(not row.is_dir() and not stat.S_ISLNK(row.external_attr >> 16)
                and 0 <= row.file_size <= MAX_MEMBER, 'Non-file or oversized ZIP entry')
    require(sum(row.file_size for row in rows) <= MAX_EXPANDED, 'Expanded ZIP budget exceeded')
    return {row.filename: row for row in rows}


def copy_checked(stream, destination, expected, expected_size=None):
    destination.parent.mkdir(parents=True, exist_ok=True)
    digest = hashlib.sha256()
    count = 0
    with destination.open('xb') as output:
        while block := stream.read(1024 * 1024):
            count += len(block)
            require(count <= MAX_MEMBER, 'Payload member exceeds byte budget')
            digest.update(block)
            output.write(block)
    require(digest.hexdigest() == expected and (expected_size is None or count == expected_size),
            'Copied payload identity differs: ' + destination.name)
    return count


def command(source):
    require(HEX40.fullmatch(source), 'Missing update application identity')
    return ('@echo off\r\nsetlocal DisableDelayedExpansion\r\n'
            'set "PYTHONHOME="\r\nset "PYTHONPATH="\r\nset "PYTHONPYCACHEPREFIX="\r\n'
            'set "PYTHONNOUSERSITE=1"\r\nset "PYTHONDONTWRITEBYTECODE=1"\r\n'
            'set "CYBERSAND_UPDATE_BASE=%~1"\r\n'
            'if not defined CYBERSAND_UPDATE_BASE set /p "CYBERSAND_UPDATE_BASE=Original sequence-17 inner ZIP path: "\r\n'
            'set "CYBERSAND_UPDATE_OUTPUT=%~dp0CyberSand-M4-Resilience-' + source[:12] + '"\r\n'
            'if not "%~2"=="" set "CYBERSAND_UPDATE_OUTPUT=%~2"\r\n'
            '"%~dp0runner\\python\\python.exe" -I -B -X utf8 "%~dp0apply_update.py" '
            '--base-archive "%CYBERSAND_UPDATE_BASE%" --output "%CYBERSAND_UPDATE_OUTPUT%"\r\n'
            'set "CYBERSAND_UPDATE_RESULT=%errorlevel%"\r\n'
            'if /i not "%~3"=="--no-pause" pause\r\n'
            'exit /b %CYBERSAND_UPDATE_RESULT%\r\n').encode('ascii')


def read_update(folder):
    folder = folder.resolve(strict=True)
    require(not folder.is_symlink(), 'Linked update directory')
    record = json.loads((folder / UPDATE_MANIFEST).read_bytes())
    require(record.get('schema') == SCHEMA and record.get('base_archive_sha256') == BASE_ARCHIVE_SHA256
            and record.get('base_manifest_sha256') == BASE_MANIFEST_SHA256
            and record.get('base_source') == BASE_SOURCE and record.get('original_modified') is False
            and record.get('physical_owner_accepted') is False
            and HEX40.fullmatch(str(record.get('source_commit', '')))
            and HEX40.fullmatch(str(record.get('source_tree', ''))), 'Unknown update or changed scope')
    entries = hash_map(record.get('update_files_sha256'))
    target = hash_map(record.get('target_files_sha256'))
    borrowed = record.get('borrowed_files_sha256')
    payload = record.get('payload_files_sha256')
    require(isinstance(borrowed, dict) and isinstance(payload, dict)
            and set(borrowed).isdisjoint(payload) and {**borrowed, **payload} == target,
            'Incomplete or overlapping target partition')
    require(record.get('target_manifest_sha256') == target.get(TARGET_MANIFEST)
            and TARGET_MANIFEST in payload and TARGET_MANIFEST + '.sha256' in payload,
            'Target manifest must be supplied and authenticated')
    require({name.removeprefix('payload/'): digest for name, digest in entries.items()
             if name.startswith('payload/')} == payload, 'Update payload inventory differs')
    require({'apply_update.py', 'Apply Update.cmd', 'READ-UPDATE.md', 'runner/python/python.exe'} <= set(entries),
            'Incomplete standalone update runner')
    require({name.removeprefix('runner/python/'): digest for name, digest in entries.items()
             if name.startswith('runner/python/')} ==
            {name.removeprefix('dependencies/python/'): digest for name, digest in target.items()
             if name.startswith('dependencies/python/')}, 'Portable update Python differs from complete evaluator')
    actual = {}
    total = 0
    for path in folder.rglob('*'):
        require(not path.is_symlink() and not getattr(path, 'is_junction', lambda: False)(),
                'Linked update entry refused')
        if path.is_file() and path.relative_to(folder).as_posix() != UPDATE_MANIFEST:
            total += path.stat().st_size
            require(len(actual) < MAX_FILES and path.stat().st_size <= MAX_MEMBER and total <= MAX_EXPANDED,
                    'Update directory exceeds file/byte budgets')
            actual[safe(path.relative_to(folder).as_posix())] = sha(path)
    require(actual == entries, 'Changed or unexpected update files')
    require((folder / 'Apply Update.cmd').read_bytes() == command(record['source_commit']),
            'Changed updater command')
    raw = (folder / 'payload' / TARGET_MANIFEST).read_bytes()
    require(raw_sha(raw) == record['target_manifest_sha256'], 'Target manifest bytes differ')
    manifest = json.loads(raw)
    require(manifest.get('schema') == 'objectshard-m4-resilience-evaluator-v1'
            and manifest.get('mission') == 'M4-RESILIENCE-001'
            and manifest.get('source_commit') == record['source_commit']
            and manifest.get('source_tree') == record['source_tree']
            and manifest.get('physical_owner_evaluated') is False and manifest.get('merge_authorized') is False
            and manifest.get('objectshard_default_enabled') is False
            and manifest.get('qualification_scope') == 'focused resilience only; full admission deferred',
            'Target application or acceptance scope differs')
    require(hash_map(manifest.get('files_sha256')) == {n: h for n, h in target.items()
                if n not in (TARGET_MANIFEST, TARGET_MANIFEST + '.sha256')},
            'Target complete evaluator inventory differs')
    require(manifest.get('file_count') == len(target)-2
            and type(manifest.get('expanded_bytes')) is int and 0 < manifest['expanded_bytes'] <= MAX_EXPANDED,
            'Target count or byte budget differs')
    return record, manifest


def materialize(folder, base_archive, output, *, run_verifier=True):
    started = time.monotonic()
    folder = Path(folder).resolve(strict=True)
    base_archive = Path(base_archive).resolve(strict=True)
    output = Path(output).absolute()
    require(not output.exists() and not output.is_symlink(), 'Choose a fresh evaluator output folder')
    require(not folder.is_relative_to(output) and base_archive != output,
            'Output cannot contain or replace its authenticated inputs')
    record, target_manifest = read_update(folder)
    require(base_archive.is_file() and sha(base_archive) == BASE_ARCHIVE_SHA256,
            'Select the unchanged original sequence-17 inner evaluator ZIP')
    output.parent.mkdir(parents=True, exist_ok=True)
    # A private sibling is never the user's existing evaluator or output.
    temporary = Path(tempfile.mkdtemp(prefix='.cybersand-resilience-incomplete-', dir=output.parent))
    try:
        with zipfile.ZipFile(base_archive) as base:
            original_entries = zip_inventory(base)
            raw = base.read(BASE_MANIFEST)
            require(raw_sha(raw) == BASE_MANIFEST_SHA256, 'Original manifest differs')
            original = json.loads(raw)
            require(original.get('source_commit') == BASE_SOURCE, 'Original application differs')
            original_files = hash_map(original.get('files_sha256'))
            require(set(original_entries) == {*original_files, BASE_MANIFEST, BASE_MANIFEST + '.sha256'},
                    'Original archive inventory differs')
            require(all(original_files.get(n) == digest for n, digest in record['borrowed_files_sha256'].items()),
                    'Borrowed bytes are not in the authenticated original payload')
            total = 0
            for name, digest in sorted(record['target_files_sha256'].items()):
                destination = temporary / safe(name)
                if name in record['borrowed_files_sha256']:
                    with base.open(name) as stream:
                        total += copy_checked(stream, destination, digest, original_entries[name].file_size)
                else:
                    path = folder / 'payload' / name
                    with path.open('rb') as stream:
                        total += copy_checked(stream, destination, digest, path.stat().st_size)
                require(total <= MAX_EXPANDED, 'Result exceeds complete evaluator budget')
        for name, expected in record['target_files_sha256'].items():
            require(sha(temporary / name) == expected, 'Result differs after copy: ' + name)
        require(total - (temporary / TARGET_MANIFEST).stat().st_size
                - (temporary / (TARGET_MANIFEST + '.sha256')).stat().st_size == target_manifest['expanded_bytes'],
                'Complete evaluator expanded-byte identity differs')
        require(not output.exists(), 'Output appeared during construction; no existing path will be replaced')
        if run_verifier:
            require(os.name == 'nt', 'Actual portable verifier requires Windows')
            argv = [str(temporary / 'dependencies/python/python.exe'), '-B', '-X', 'utf8',
                    str(temporary / 'source/tools/objectshard_resilience/launcher.py'),
                    'verify', '--package', str(temporary)]
            result = subprocess.run(argv, cwd=temporary, stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT, timeout=600,
                                    env={**os.environ, 'PYTHONDONTWRITEBYTECODE': '1',
                                         'PYTHONNOUSERSITE': '1', 'PYTHONPATH': '', 'PYTHONHOME': ''})
            print(result.stdout.decode('utf-8', errors='replace'), end='', flush=True)
            require(result.returncode == 0, 'Complete existing evaluator verifier refused the reconstructed payload')
            for name, expected in record['target_files_sha256'].items():
                require(sha(temporary / name) == expected, 'Result changed during verifier: ' + name)
        require(sha(base_archive) == BASE_ARCHIVE_SHA256, 'Original archive changed during read-only update')
        require(not output.exists(), 'Output appeared during verification; refusing to replace it')
        temporary.rename(output)
        result = {'schema': SCHEMA, 'status': 'passed', 'source_commit': record['source_commit'],
                  'source_tree': record['source_tree'], 'target_manifest_sha256': record['target_manifest_sha256'],
                  'target_files': len(record['target_files_sha256']), 'expanded_bytes': total,
                  'borrowed_files': len(record['borrowed_files_sha256']),
                  'replacement_files': len(record['payload_files_sha256']),
                  'original_archive_unchanged': True, 'actual_complete_verifier_executed': run_verifier,
                  'physical_owner_accepted': False, 'wall_seconds': time.monotonic() - started,
                  'output': str(output)}
        print(json.dumps(result), flush=True)
        return result
    finally:
        if temporary.exists():
            remove_private_tree(temporary)


def unpack(archive, output, expected_sha256):
    require(not output.exists() and sha(archive) == expected_sha256, 'Update archive/output identity differs')
    with zipfile.ZipFile(archive) as bundle:
        entries = zip_inventory(bundle)
        require(UPDATE_MANIFEST in entries and bundle.testzip() is None, 'Update archive CRC/manifest differs')
        output.mkdir(parents=True)
        for name in sorted(entries):
            destination = output / safe(name)
            destination.parent.mkdir(parents=True, exist_ok=True)
            with bundle.open(name) as source, destination.open('xb') as target:
                shutil.copyfileobj(source, target)
    read_update(output)
    return output


def stage_reusable_source(source, source_commit, destination, lab):
    """Retain authenticated original Git objects plus a standard successor bundle.

    The caller has already verified the full original evaluator. New checkout
    configuration still comes from the existing clean source stager; only its
    fresh object database is replaced. Existing source, ancestry and no-external-
    history validators run again before returning. No reader is weakened.
    """
    with tempfile.TemporaryDirectory(prefix='cybersand-resilience-history-') as value:
        temporary = Path(value)
        objects = temporary / 'original-objects'
        shutil.copytree(destination / '.git/objects', objects)
        original_objects = {p.relative_to(objects).as_posix(): sha(p) for p in objects.rglob('*') if p.is_file()}
        require(original_objects, 'Authenticated original source objects missing')
        bundle = temporary / 'successor.bundle'
        lab.git(source, 'merge-base', '--is-ancestor', BASE_SOURCE, source_commit)
        require(lab.git(source, 'rev-parse', 'HEAD').decode().strip() == source_commit,
                'Successor bundle source changed')
        lab.git(source, 'bundle', 'create', str(bundle), 'HEAD', '^' + BASE_SOURCE)
        bundle_sha = sha(bundle)
        bundle_bytes = bundle.stat().st_size
        remove_private_tree(destination)
        repository = lab.stage_source(source, source_commit, destination)
        remove_private_tree(destination / '.git/objects')
        shutil.copytree(objects, destination / '.git/objects')
        # Git bundle verifies prerequisite connectivity against live refs.
        # During this private staging operation HEAD must first anchor the
        # authenticated base; the successor is not imported yet.
        for name in ('HEAD', lab.PORTABLE_SOURCE_REF):
            (destination / '.git' / name).write_bytes((BASE_SOURCE + '\n').encode('ascii'))
        lab.git(destination, 'bundle', 'verify', str(bundle))
        lab.git(destination, 'bundle', 'unbundle', str(bundle))
        for name in ('HEAD', lab.PORTABLE_SOURCE_REF):
            (destination / '.git' / name).write_bytes((source_commit + '\n').encode('ascii'))
        for name, digest in original_objects.items():
            require(sha(destination / '.git/objects' / name) == digest, 'Original Git object bytes changed')
        lab.verify_source(destination, repository, expected_source=source_commit,
                          expected_tree=repository['source_tree'], materialized_lfs={})
        repository['source_object_reuse'] = {
            'scope': 'authenticated original HEAD ancestry plus standard successor Git bundle; complete source/fsck reverified',
            'base_source': BASE_SOURCE, 'base_archive_sha256': BASE_ARCHIVE_SHA256,
            'base_manifest_sha256': BASE_MANIFEST_SHA256, 'original_objects_sha256': original_objects,
            'successor_bundle_sha256': bundle_sha, 'successor_bundle_bytes': bundle_bytes,
            'original_modified': False}
        return repository


def build(evaluator, original, output, archive):
    """Called only after the unchanged complete Windows verifier has passed."""
    require(not output.exists() and not archive.exists(), 'Fresh update output/archive required')
    manifest = json.loads((evaluator / TARGET_MANIFEST).read_bytes())
    target = dict(hash_map(manifest['files_sha256']))
    for name in (TARGET_MANIFEST, TARGET_MANIFEST + '.sha256'):
        target[name] = sha(evaluator / name)
    original_files = hash_map(original['files_sha256'])
    borrowed = {name: digest for name, digest in target.items() if original_files.get(name) == digest}
    payload = {name: digest for name, digest in target.items() if name not in borrowed}
    output.mkdir(parents=True)
    for name in payload:
        destination = output / 'payload' / safe(name)
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(evaluator / name, destination)
    shutil.copytree(evaluator / 'dependencies/python', output / 'runner/python')
    shutil.copyfile(Path(__file__), output / 'apply_update.py')
    (output / 'Apply Update.cmd').write_bytes(command(manifest['source_commit']))
    guide = ('# Create the corrected evaluator from your original ZIP\n\n'
             'Application: `' + manifest['source_commit'] + '`\n\n'
             'Extract this update into a new writable folder. Drag the original inner ZIP\n'
             '`CyberSand-ObjectShard-Mainline-Windows-7c247eb927c4.zip` onto **Apply Update.cmd**,\n'
             'or double-click the command and enter that ZIP path. The ZIP SHA-256 must be\n'
             '`' + BASE_ARCHIVE_SHA256 + '`. The original ZIP/evaluator/saves are never written.\n\n'
             'The command creates a separate `CyberSand-M4-Resilience-' + manifest['source_commit'][:12] + '`\n'
             'folder, authenticates all resulting files, and runs the existing full integrity verifier.\n'
             'If any check fails, no completed evaluator folder is installed. Keep the original ZIP\n'
             'available until this finishes. No network, compiler or system Python installation is needed.\n\n'
             'Open the new folder and follow its **READ-ME.md** five-minute Lava/Water/editing guide.\n'
             'Structures remains OFF in **Open Workbench.cmd**. The explicit structural launchers opt in.\n'
             'Draft/HOLD: focused qualification does not grant owner acceptance or final admission.\n')
    (output / 'READ-UPDATE.md').write_text(guide, encoding='utf-8')
    entries = {p.relative_to(output).as_posix(): sha(p) for p in output.rglob('*') if p.is_file()}
    record = {'schema': SCHEMA, 'base_archive_sha256': BASE_ARCHIVE_SHA256,
              'base_manifest_sha256': BASE_MANIFEST_SHA256, 'base_source': BASE_SOURCE,
              'source_commit': manifest['source_commit'], 'source_tree': manifest['source_tree'],
              'target_manifest_sha256': target[TARGET_MANIFEST], 'original_modified': False,
              'physical_owner_accepted': False, 'borrowed_files_sha256': borrowed,
              'payload_files_sha256': payload, 'target_files_sha256': target,
              'update_files_sha256': entries}
    (output / UPDATE_MANIFEST).write_text(json.dumps(record, sort_keys=True, indent=2) + '\n', encoding='utf-8')
    read_update(output)
    archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(archive, 'x', zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for name in sorted([*entries, UPDATE_MANIFEST]):
            bundle.write(output / name, name)
    receipt = {'schema': SCHEMA, 'source_commit': manifest['source_commit'], 'source_tree': manifest['source_tree'],
               'archive_sha256': sha(archive), 'archive_bytes': archive.stat().st_size,
               'target_manifest_sha256': target[TARGET_MANIFEST],
               'borrowed_files': len(borrowed), 'replacement_files': len(payload),
               'original_modified': False, 'independent_windows_execution': 'pending'}
    Path(str(archive) + '.json').write_text(json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
    Path(str(archive) + '.sha256').write_text(receipt['archive_sha256'] + '  ' + archive.name + '\n', encoding='ascii')
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--base-archive', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    materialize(Path(__file__).resolve().parent, Path(args.base_archive.strip().strip('"')), args.output)
    return 0


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except Exception as error:
        print('UPDATE FAILED: ' + str(error), flush=True)
        raise SystemExit(1)
