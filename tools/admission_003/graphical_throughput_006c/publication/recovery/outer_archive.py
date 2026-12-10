#!/usr/bin/env python3
"""Plan, assemble, or independently verify the final 006C Zip64 recovery archive.

Planning is read-only. Building requires exact selected source identities and a
completed final source closure. No application directory is recursively archived.
"""
from __future__ import annotations
import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import time
import zipfile

BASE = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
BASE_TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
ROOTS = ['evidence', 'qualification-evidence', 'qualification-intake', 'render-evidence', 'intake', 'publication-evidence']
HISTORICAL_SOURCE = 'publication-evidence/source-closure/checkpoint6-v4'
AUTHENTICATED_ARTIFACT_TREES = {'qualification-evidence/atlas-recovery-cohort',
    'qualification-evidence/seq4-material-lab/006c-original-material-lab/material-lab-profile-evidence'}
OMIT_DIRECTORIES = {'profile', 'profiles', 'shader_cache', 'mesa_shader_cache_db', '__pycache__', '.git', '.godot'}
OMIT_FILES = {'xauthority', '.xauthority', 'display.xauthority', 'auth.cookie',
              'github-token', 'github_token', 'token.txt', 'credentials.json', '.env'}
STORED_SUFFIXES = {'.zip', '.gz', '.zst', '.xz', '.bz2', '.7z', '.png', '.jpg', '.jpeg', '.webp', '.mp4', '.bundle'}
NESTED = {
    'publication-evidence/publication-recovery-0738eba11.tar.gz':
        (79216201, '61918695d6e97531294deb8802165e674dc0fb560bb52b10fe6d56e80152faf8'),
    'publication-evidence/publication-body-addendum-1097ac85.tar.gz':
        (4968852, 'a67777595d0d16e9624f061ef996808d37cc82f2d44914bc6357188ef38cfbce'),
    'render-archive/006c-render-evidence.tar.zst':
        (2426255, '741395de4f9930c18f22588bb9d4bbe0e5f40a3971ad03d17164f35294061bed'),
    'publication-evidence/runtime-segment-v1/006C-linux-runtime.tar.zst':
        (96119145, '5f1c0d17dfcacf3520778d3320fbff0d50c6c88ddc41f6f3f02cd3610127a91f'),
}
HANDOFF_PATH = 'tools/admission_003/graphical_throughput_006c/006C-HANDOFF.json'
ASSESSMENT_PATH = 'tools/admission_003/graphical_throughput_006c/parent/CRITICAL-PATH-ASSESSMENT.md'
REPORT_PATH = 'tools/admission_003/graphical_throughput_006c/006C-REPORT.md'
MANIFEST_NAME = '006C-FINAL-MANIFEST.json'
REPLAY_INPUT = {'path': 'render-evidence/main-emission-02/adverse-both_histories_static-current.rg8',
    'bytes': 4194304, 'sha256': '5410ce1202b5729e5f49373995f21223c6e68d4e7a890dc64d5ae4fd69da130c'}
EXPLICIT_RECEIPTS = {
    'runtime/runtime-custody.json', 'render-archive/MANIFEST.json', 'render-archive/VERIFIED.json',
    'runtime/atlas-reader-deps/pillow-12.3.0.dist-info/sboms/auditwheel.cdx.json',
    'runtime/atlas-reader-deps/pillow-12.3.0.dist-info/sboms/pillow-12.3.0.cdx.json',
    'render-archive/archive-plan.json', 'publication-evidence/runtime-segment-v1/BUILD-VERIFIED.json',
    'publication-evidence/runtime-segment-v1/MANIFEST.json',
    'publication-evidence/runtime-segment-v1/strict-population-verification.json',
    *{'evidence/whole-original-bccb/' + arm + '/original/profiles/1/XDG_DATA_HOME/godot/app_userdata/'
      + 'Cyber Sand Reference Sandbox/workbench/setup-megaflora-performance-authored-start.json'
      for arm in ['00-B', '01-C', '02-C', '03-B']},
}


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def encoded(value):
    return (json.dumps(value, indent=2, sort_keys=True) + '\n').encode()


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        while block := stream.read(1 << 20):
            h.update(block)
    return h.hexdigest()


def safe_name(name):
    path = PurePosixPath(name)
    require(bool(name) and not path.is_absolute() and str(path) == name and '\\' not in name,
            'Unsafe archive path: ' + name)
    require(all(part not in ['', '.', '..'] and ':' not in part and '\0' not in part for part in path.parts),
            'Unsafe archive path component: ' + name)
    return path


def signature(path):
    value = path.lstat()
    require(stat.S_ISREG(value.st_mode), 'Only regular evidence files are allowed: ' + str(path))
    return stat_signature(value)


def stat_signature(value):
    return (value.st_dev, value.st_ino, value.st_size, value.st_mtime_ns, value.st_ctime_ns,
            stat.S_IMODE(value.st_mode))


def checked_source_prefix(name):
    path = safe_name(name)
    require(len(path.parts) >= 3 and path.parts[:2] == ('publication-evidence', 'source-closure')
            and name != HISTORICAL_SOURCE, 'Final source closure must be under its explicit publication evidence boundary')
    return name


def in_authenticated_tree(name):
    return any(name == root or name.startswith(root + '/') for root in AUTHENTICATED_ARTIFACT_TREES)


def path_lengths(names):
    return {'maximum_relative_path_characters': max(map(len, names), default=0),
            'relative_paths_over_240_characters': sum(len(name) > 240 for name in names),
            'relative_paths_over_260_characters': sum(len(name) > 260 for name in names)}


def permitted_member(name, source):
    path = safe_name(name)
    generated = {MANIFEST_NAME, '006C-RECOVERY-README.md', '006C-SELECTED-SOURCE.json',
                 '006C-HANDOFF.json', '006C-REPORT.md', '006C-CRITICAL-PATH-ASSESSMENT.md', 'recovery-tools/outer_archive.py'}
    if name in generated or name in EXPLICIT_RECEIPTS:
        return
    if in_authenticated_tree(name):
        require('.git' not in path.parts and path.name.lower() not in OMIT_FILES,
                'Authenticated artifact unexpectedly contains repository/authentication state; explicit review required')
        return
    require(not OMIT_DIRECTORIES.intersection(path.parts) and path.name.lower() not in OMIT_FILES,
            'Excluded profile/cache/authentication member appeared in archive: ' + name)
    if name.startswith(source + '/') or name.startswith(HISTORICAL_SOURCE + '/') or name in NESTED:
        return
    require(path.parts[0] in ROOTS, 'Unapproved outer archive root: ' + name)
    if path.parts[0] == 'publication-evidence':
        require(len(path.parts) > 1 and path.parts[1] != 'source-closure' and not path.parts[1].startswith('runtime-segment'),
                'Unapproved intermediate source/runtime member: ' + name)


def collect(workspace, source_closure):
    files, exclusions = {}, []
    source_closure = source_closure.resolve()
    require(source_closure.is_relative_to(workspace), 'Final source closure must be inside the workspace')
    checked_source_prefix(source_closure.relative_to(workspace).as_posix())
    def add(path):
        require(not path.is_symlink() and path.resolve().is_relative_to(workspace), 'Evidence path escaped workspace')
        name = path.relative_to(workspace).as_posix()
        safe_name(name)
        files[name] = {'path': path, 'signature': signature(path)}
    def visit(root, kind):
        if not root.exists():
            require(kind == 'future-final-source', 'Required evidence root is missing: ' + str(root))
            return
        require(root.is_dir() and not root.is_symlink(), 'Evidence root must be an ordinary directory')
        for current, directories, names in os.walk(root, followlinks=False):
            directory = Path(current)
            for name in sorted(list(directories)):
                child = directory / name
                relative = child.relative_to(workspace).as_posix()
                if in_authenticated_tree(relative):
                    require(name != '.git' and not child.is_symlink(), 'Authenticated tree contains unsupported repository/symlink state')
                elif name in OMIT_DIRECTORIES:
                    directories.remove(name)
                    exclusions.append({'path': relative, 'type': 'directory', 'reason': 'explicit profile/cache/repository-state exclusion'})
                elif kind == 'publication' and directory == root and (name == 'source-closure' or name.startswith('runtime-segment')):
                    directories.remove(name)
                    exclusions.append({'path': relative, 'type': 'directory',
                        'reason': 'only final source closure, named historical reference closure, and sealed runtime archive are explicitly re-included'})
                else:
                    require(not child.is_symlink(), 'Unapproved evidence directory symlink: ' + relative)
            for name in sorted(names):
                path = directory / name
                if name.lower() in OMIT_FILES:
                    require(not in_authenticated_tree(path.relative_to(workspace).as_posix()),
                            'Authentication-named file inside authenticated artifact cannot be silently omitted')
                    exclusions.append({'path': path.relative_to(workspace).as_posix(), 'type': 'file',
                                       'reason': 'explicit authentication/credential artifact exclusion; bytes not read'})
                else:
                    add(path)
    for name in ROOTS:
        visit(workspace / name, 'publication' if name == 'publication-evidence' else 'evidence')
    visit(source_closure, 'future-final-source')
    historical = workspace / HISTORICAL_SOURCE
    require(source_closure != historical, 'Historical checkpoint6 source closure cannot serve as final source')
    visit(historical, 'historical-reference')
    for name in NESTED:
        add(workspace / name)
    for name in sorted(EXPLICIT_RECEIPTS):
        add(workspace / name)
    folded = {}
    for name in files:
        key = name.casefold()
        require(key not in folded, 'Windows case-insensitive archive collision: ' + name)
        folded[key] = name
    return files, exclusions


def plan(workspace, source_closure):
    files, exclusions = collect(workspace, source_closure)
    groups = {}
    stored = 0
    for name, row in files.items():
        size = row['signature'][2]
        group = groups.setdefault(name.split('/')[0], {'files': 0, 'bytes': 0})
        group['files'] += 1
        group['bytes'] += size
        if Path(name).suffix.lower() in STORED_SUFFIXES:
            stored += size
    total = sum(row['signature'][2] for row in files.values())
    return {'schema': 'cybersand.006c.outer-archive-plan.v1', 'build_performed': False,
        'file_count': len(files), 'input_bytes': total, 'groups': groups,
        'already_compressed_input_bytes_to_store': stored,
        'heuristic_zip_bytes_range': [int(stored + (total - stored) * .05), int(stored + (total - stored) * .25)],
        'estimate_is_not_a_measured_compression_result': True,
        'windows_extraction_path_lengths': path_lengths(list(files)),
        'final_source_closure': source_closure.relative_to(workspace).as_posix(),
        'final_source_closure_present': source_closure.exists(),
        'historical_reference_source_closure': HISTORICAL_SOURCE,
        'historical_reference_bytes': sum(row['signature'][2] for name, row in files.items() if name.startswith(HISTORICAL_SOURCE + '/')),
        'explicit_source_receipt_dependencies': sorted(EXPLICIT_RECEIPTS),
        'authenticated_artifact_trees_preserved_without_cache_profile_or_hidden_filters': sorted(AUTHENTICATED_ARTIFACT_TREES),
        'complete_original_qualification_ZIPs_preserved': [name for name in files if name.startswith('qualification-intake/') and name.endswith('.zip')],
        'nested_archives': {name: {'bytes': row[0], 'sha256': row[1]} for name, row in NESTED.items()},
        'exclusions': exclusions,
        'incomplete_source_closure_directories_excluded': [p.name for p in sorted((workspace / 'publication-evidence/source-closure').iterdir())
            if p.is_dir() and p.resolve() not in [source_closure, (workspace / HISTORICAL_SOURCE).resolve()]],
        'compression': 'Zip64; DEFLATE level6 for raw/text, ZIP_STORED for already compressed suffixes',
        'generated_documents': ['006C-RECOVERY-README.md', '006C-SELECTED-SOURCE.json', '006C-HANDOFF.json', '006C-REPORT.md',
                                '006C-CRITICAL-PATH-ASSESSMENT.md', 'recovery-tools/outer_archive.py', MANIFEST_NAME]}


def git(repo, *args):
    environment = dict(os.environ, GIT_NO_LAZY_FETCH='1', GIT_NO_REPLACE_OBJECTS='1', GIT_OPTIONAL_LOCKS='0')
    for key in ['GIT_DIR', 'GIT_COMMON_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_OBJECT_DIRECTORY', 'GIT_ALTERNATE_OBJECT_DIRECTORIES']:
        environment.pop(key, None)
    return subprocess.check_output(['git', *args], cwd=repo, env=environment)


def selected_source(workspace, source_closure, repo, head, tree):
    require(re.fullmatch(r'[0-9a-f]{40}', head) and re.fullmatch(r'[0-9a-f]{40}', tree), 'Exact40-character selected identities required')
    require(git(repo, 'rev-parse', head + '^{tree}').decode().strip() == tree, 'Selected commit/tree mismatch')
    receipt = json.loads((source_closure / 'BUILD-VERIFIED.json').read_text())
    require(receipt['passed'] and receipt['final_selection'] and receipt['application_head'] == head
            and receipt['application_tree'] == tree, 'Source closure is not the declared final selected source')
    manifest = json.loads((source_closure / 'bundle-manifest.json').read_text())
    require(manifest['final_selection'] and manifest['application_head'] == head and manifest['application_tree'] == tree,
            'Source bundle manifest disagrees with final selection')
    require(manifest['baseline'] == BASE and manifest['baseline_tree'] == BASE_TREE, 'Unexpected baseline prerequisite')
    for row in receipt['files']:
        safe_name(row['path'])
        path = source_closure / row['path']
        require(path.resolve().is_relative_to(source_closure) and not path.is_symlink(), 'Source output escaped its closure')
        require(path.is_file() and path.stat().st_size == row['bytes'] and digest(path) == row['sha256'],
                'Final source-build output drifted: ' + row['path'])
    inventory = json.loads((source_closure / 'source-inventory.json').read_text())
    for row in inventory['receipts']:
        safe_name(row['path'])
        path = workspace / row['path']
        require(path.resolve().is_relative_to(workspace) and not path.is_symlink(), 'Source receipt escaped workspace')
        require(path.is_file() and path.stat().st_size == row['bytes'] and digest(path) == row['sha256'],
                'Source-inventoried receipt changed before outer build: ' + row['path'])
    return {'commit': head, 'tree': tree, 'baseline_prerequisite': BASE, 'baseline_tree': BASE_TREE,
        'source_closure': source_closure.relative_to(workspace).as_posix(),
        'source_bundle': manifest['bundle'], 'source_packet_commit': manifest['source_packet_commit'],
        'source_packet_is_an_application': False, 'disposition': 'Experimental / Draft / HOLD',
        'final_source_build_receipt_sha256': digest(source_closure / 'BUILD-VERIFIED.json')}


class BudgetFile:
    def __init__(self, stream, limit, reserve, workspace):
        self.stream, self.limit, self.reserve, self.workspace = stream, limit, reserve, workspace
        self.extent, self.next_check = 0, 0
    def write(self, raw):
        end = self.stream.tell() + len(raw)
        require(end <= self.limit, 'Archive reached explicit disk budget; partial ZIP retained for inspection')
        if end >= self.next_check:
            require(shutil.disk_usage(self.workspace).free >= self.reserve, 'Archive stopped to preserve required free disk reserve')
            self.next_check = end + (16 << 20)
        self.extent = max(self.extent, end)
        return self.stream.write(raw)
    def seek(self, *args): return self.stream.seek(*args)
    def tell(self): return self.stream.tell()
    def flush(self): return self.stream.flush()


def zip_info(name, mode, stored):
    info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
    info.create_system = 3
    info.external_attr = (stat.S_IFREG | mode) << 16
    info.compress_type = zipfile.ZIP_STORED if stored else zipfile.ZIP_DEFLATED
    info._compresslevel = 6
    return info


def build(args):
    started = time.monotonic()
    workspace, repo = args.workspace.resolve(), args.repo.resolve()
    source_closure, output = args.source_closure.resolve(), args.output.resolve()
    require(output.is_relative_to(workspace) and all(not output.is_relative_to(workspace / root) for root in ROOTS),
            'Final archive output must be outside every included evidence root')
    require(not output.is_relative_to(source_closure), 'Archive output cannot be inside the final source closure')
    require(not output.exists() or not any(output.iterdir()), 'Use a fresh final archive output directory')
    selected = selected_source(workspace, source_closure, repo, args.selected_head, args.selected_tree)
    files, exclusions = collect(workspace, source_closure)
    preview = plan(workspace, source_closure)
    source_inventory = json.loads((source_closure / 'source-inventory.json').read_text())
    missing_receipts = [row['path'] for row in source_inventory['receipts'] if row['path'] not in files]
    require(not missing_receipts, 'Inventoried receipt bytes need an explicit archival provider before build: ' + repr(missing_receipts))
    generated = {
        '006C-HANDOFF.json': git(repo, 'show', args.selected_head + ':' + HANDOFF_PATH),
        '006C-REPORT.md': git(repo, 'show', args.selected_head + ':' + REPORT_PATH),
        '006C-CRITICAL-PATH-ASSESSMENT.md': git(repo, 'show', args.selected_head + ':' + ASSESSMENT_PATH),
        '006C-SELECTED-SOURCE.json': encoded(selected),
        'recovery-tools/outer_archive.py': Path(__file__).read_bytes(),
    }
    exports = {name: {'repository_path': path, 'git_blob': git(repo, 'rev-parse', args.selected_head + ':' + path).decode().strip()}
               for name, path in [('006C-HANDOFF.json', HANDOFF_PATH), ('006C-REPORT.md', REPORT_PATH),
                                  ('006C-CRITICAL-PATH-ASSESSMENT.md', ASSESSMENT_PATH)]}
    readme = f'''# CYBERSAND 006C final recovery snapshot

Disposition: **Experimental / Draft / HOLD**. The selected donor source is
`{selected['commit']}`, tree `{selected['tree']}`. Read `006C-REPORT.md`,
`006C-HANDOFF.json` and `006C-CRITICAL-PATH-ASSESSMENT.md` for measured scope, adverse results and remaining
admission gates. This archive does not make PR966 Ready or claim physical GPU admission.

The outer file is a standard Zip64 archive for Windows extraction. Original
workspace-relative evidence paths are preserved. `006C-FINAL-MANIFEST.json`
records every payload's full SHA256, size and mode. Verify the full archive with
the trusted source copy of `recovery-tools/outer_archive.py verify --archive
ARCHIVE.zip --output verification.json` before using its contents.

Authenticated evidence preserves long relative paths. Use a short extraction
root and an extractor that supports long paths; the manifest records the actual
maximum and counts. The root report, handoff and selected-source summary are
accessible without traversing the retained cache trees. Member names have not
been shortened or renamed to conceal this extraction boundary.

Final source recovery is in `{selected['source_closure']}`. Its Git bundle
requires exact B `{BASE}`, tree `{BASE_TREE}`; the compact B source snapshot
explicitly omits historical payloads and does not replace that prerequisite.
Source-only packet commits contain recovery data, not executed applications.
The final source README explains exact Git import, patch and payload restoration.

`{HISTORICAL_SOURCE}` is retained in full as a historical reference for its
independent audit. It is an intermediate snapshot, not the selected final source.
Its recorded review evolution and subsequently recovered historical reader/report
bytes remain explicit in the evidence. Other incomplete intermediate source builds
are excluded by name in the manifest; original application failures are retained.

Four prior sealed archives remain byte-identical nested files. The two publication
tar.gz files can be opened with a gzip/tar-capable tool. The render and Linux-runtime
tar.zst files require Zstandard/tar support (for example a compatible archiver or
the provided Python verifiers with the zstandard package). Their embedded manifests
recover earlier raw images removed only after independently verified duplicate
custody. Pruning receipts and adverse/reference evidence are retained.

The minimal Linux runtime supplies the actual pinned engine ZIP and native/Rapier
shared libraries. It is not a Windows runtime or system image. The engine acquisition
receipt is explicitly unavailable; extracted bytes match authenticated B pins.
Complete original qualification ZIPs are retained under `qualification-intake/`,
including authenticated cache/profile/source members. This preserves their full
original artifact populations even when transient expanded caches are omitted.
Named MaterialLab profile-evidence copies remain part of that original custody.
The authenticated atlas-recovery-cohort tree and copied MaterialLab profile-evidence
tree are preserved without cache/profile/hidden-file filtering.
Four exact authored-start fixture JSONs and a small explicit set of archive/runtime
receipt dependencies are individually retained at their original paths; the rest
of the ambient profile trees are excluded. Display authentication, credentials,
repository working directories and Git object stores are not archived.

The unavailable inline outer whole-original controller is not reconstructed.
Its supplemental telemetry remains unqualified; retained original case samplers
and actual launch/configuration records support the reported quantitative results.

For the paused Main publication replay, set `CYBERSAND_PUBLICATION_INPUT` to the
recovered file `{REPLAY_INPUT['path']}`. Its {REPLAY_INPUT['bytes']} bytes have
SHA256 `{REPLAY_INPUT['sha256']}`, exactly matching the original retained RG8
input. This avoids dependence on the earlier scratch-only input pathname.
That replay remains a zero-native-work presentation comparison, not new native
Mature simulation qualification.
'''
    generated['006C-RECOVERY-README.md'] = readme.encode()
    require(not set(generated).intersection(files), 'Generated archive document collides with an evidence path')
    output.mkdir(parents=True, exist_ok=True)
    reserve = args.reserve_mib << 20
    free = shutil.disk_usage(workspace).free
    limit = min(args.maximum_archive_mib << 20, free - reserve)
    require(limit > preview['already_compressed_input_bytes_to_store'] + (32 << 20), 'Insufficient archive headroom')
    partial = output / 'CYBERSAND-006C-Recovery.zip.partial'
    records = []
    with partial.open('w+b') as stream:
        budget = BudgetFile(stream, limit, reserve, workspace)
        with zipfile.ZipFile(budget, 'w', allowZip64=True, compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zipped:
            providers = {**files, **{name: {'bytes': raw} for name, raw in generated.items()}}
            for name in sorted(providers):
                safe_name(name)
                permitted_member(name, selected['source_closure'])
                row = providers[name]
                if 'path' in row:
                    require(signature(row['path']) == row['signature'], 'Evidence changed before archival: ' + name)
                    mode, size = row['signature'][5] & 0o777, row['signature'][2]
                    fd = os.open(row['path'], os.O_RDONLY | getattr(os, 'O_NOFOLLOW', 0))
                    source = os.fdopen(fd, 'rb')
                    require(stat_signature(os.fstat(fd)) == row['signature'], 'Opened evidence object changed: ' + name)
                else:
                    mode, size, source = 0o644, len(row['bytes']), io.BytesIO(row['bytes'])
                stored = Path(name).suffix.lower() in STORED_SUFFIXES
                h, written = hashlib.sha256(), 0
                with source, zipped.open(zip_info(name, mode, stored), 'w', force_zip64=True) as sink:
                    while block := source.read(1 << 20):
                        h.update(block)
                        written += len(block)
                        sink.write(block)
                    if 'path' in row:
                        require(stat_signature(os.fstat(source.fileno())) == row['signature'], 'Open evidence object changed during read: ' + name)
                require(written == size, 'Evidence byte count changed while reading: ' + name)
                if 'path' in row:
                    require(signature(row['path']) == row['signature'], 'Evidence changed during archival: ' + name)
                actual = {'path': name, 'bytes': size, 'sha256': h.hexdigest(), 'mode': mode,
                          'compression': 'stored' if stored else 'deflate6'}
                if name in NESTED:
                    require((size, actual['sha256']) == NESTED[name], 'Previously sealed archive differs: ' + name)
                if name == REPLAY_INPUT['path']:
                    require(size == REPLAY_INPUT['bytes'] and actual['sha256'] == REPLAY_INPUT['sha256'], 'Original replay input provider differs')
                records.append(actual)
            again, _ = collect(workspace, source_closure)
            require(set(again) == set(files), 'Evidence file population changed during archival')
            require(all(again[name]['signature'] == row['signature'] for name, row in files.items()),
                    'An evidence file changed after its archive stream was read')
            manifest = {'schema': 'cybersand.006c.final-outer-archive.v1', 'selected_source': selected,
                'files': records, 'payload_count': len(records), 'payload_bytes': sum(row['bytes'] for row in records),
                'nested_archives': preview['nested_archives'], 'exclusions': exclusions,
                'complete_original_qualification_ZIPs_preserved': preview['complete_original_qualification_ZIPs_preserved'],
                'explicit_source_receipt_dependencies': sorted(EXPLICIT_RECEIPTS),
                'authenticated_artifact_trees_preserved_without_cache_profile_or_hidden_filters': sorted(AUTHENTICATED_ARTIFACT_TREES),
                'historical_reference_source_closures': [HISTORICAL_SOURCE],
                'incomplete_source_closure_directories_excluded': preview['incomplete_source_closure_directories_excluded'],
                'builder_sha256': hashlib.sha256(generated['recovery-tools/outer_archive.py']).hexdigest(), 'stable_file_population_and_metadata': True,
                'archive_format': 'Zip64', 'deflate_level': 6, 'stored_suffixes': sorted(STORED_SUFFIXES),
                'maximum_compressed_bytes': limit, 'reserved_free_disk_bytes': reserve,
                'generated_git_exports': exports,
                'fixed_publication_replay_input': REPLAY_INPUT,
                'windows_extraction_path_lengths': path_lengths([row['path'] for row in records] + [MANIFEST_NAME]),
                'manifest_self_hash_is_external': True}
            raw_manifest = encoded(manifest)
            with zipped.open(zip_info(MANIFEST_NAME, 0o644, False), 'w', force_zip64=True) as sink:
                sink.write(raw_manifest)
    (output / MANIFEST_NAME).write_bytes(raw_manifest)
    check = verify(partial, manifest, args.selected_head, args.selected_tree)
    final = output / 'CYBERSAND-006C-Recovery.zip'
    partial.rename(final)
    check.update({'archive': final.name, 'build_and_verification_seconds': time.monotonic() - started,
                  'output_outside_evidence_roots': True, 'no_application_or_prior_archive_writes': True})
    (output / 'BUILD-VERIFIED.json').write_bytes(encoded(check))
    return check


def verify(archive, expected_manifest=None, expected_head=None, expected_tree=None):
    with zipfile.ZipFile(archive) as zipped:
        members = zipped.infolist()
        names = [member.filename for member in members]
        require(len(names) == len(set(names)) == len({name.casefold() for name in names}), 'Duplicate/colliding ZIP member')
        require(names.count(MANIFEST_NAME) == 1, 'Exactly one final manifest is required')
        require(zipped.getinfo(MANIFEST_NAME).file_size <= 64 << 20, 'Final manifest exceeds explicit read budget')
        raw_manifest = zipped.read(MANIFEST_NAME)
        manifest = json.loads(raw_manifest)
        require(manifest['schema'] == 'cybersand.006c.final-outer-archive.v1', 'Unrecognized final archive schema')
        if expected_manifest is not None:
            require(manifest == expected_manifest, 'External/embedded final manifests differ')
        records = {row['path']: row for row in manifest['files']}
        require(len(records) == len(manifest['files']) and set(names) == set(records) | {MANIFEST_NAME}, 'ZIP payload population differs')
        observed = {}
        checked_source_prefix(manifest['selected_source']['source_closure'])
        for member in members:
            permitted_member(member.filename, manifest['selected_source']['source_closure'])
            require(not member.is_dir() and not member.flag_bits & 1, 'Directories/encrypted members are not allowed')
            mode = member.external_attr >> 16
            require(stat.S_ISREG(mode) and member.date_time == (1980, 1, 1, 0, 0, 0), 'Unexpected member type/time')
            require(member.compress_type in [zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED], 'Unexpected ZIP compression method')
            h, size = hashlib.sha256(), 0
            with zipped.open(member) as stream:
                while block := stream.read(1 << 20):
                    h.update(block)
                    size += len(block)
            require(size == member.file_size, 'ZIP member size mismatch')
            observed[member.filename] = {'bytes': size, 'sha256': h.hexdigest()}
            if member.filename != MANIFEST_NAME:
                row = records[member.filename]
                require(size == row['bytes'] and h.hexdigest() == row['sha256'] and stat.S_IMODE(mode) == row['mode'],
                        'Manifest mismatch: ' + member.filename)
                require(row['compression'] == ('stored' if member.compress_type == zipfile.ZIP_STORED else 'deflate6'),
                        'Compression record mismatch')
        selected = manifest['selected_source']
        require(selected['baseline_prerequisite'] == BASE and selected['baseline_tree'] == BASE_TREE, 'Incorrect B prerequisite')
        require(re.fullmatch(r'[0-9a-f]{40}', selected['commit']) and re.fullmatch(r'[0-9a-f]{40}', selected['tree']), 'Invalid selected source identity')
        if expected_head is not None:
            require(selected['commit'] == expected_head, 'Unexpected selected commit')
        if expected_tree is not None:
            require(selected['tree'] == expected_tree, 'Unexpected selected tree')
        source = checked_source_prefix(selected['source_closure'])
        build_receipt = json.loads(zipped.read(source + '/BUILD-VERIFIED.json'))
        source_manifest = json.loads(zipped.read(source + '/bundle-manifest.json'))
        require(build_receipt['passed'] and build_receipt['final_selection'] and source_manifest['final_selection'],
                'Final archive cannot substitute an intermediate source closure')
        for value in [build_receipt, source_manifest]:
            require(value['application_head'] == selected['commit'] and value['application_tree'] == selected['tree'],
                    'Final source identity join failed')
        require(source_manifest['baseline'] == BASE and source_manifest['baseline_tree'] == BASE_TREE,
                'Source bundle prerequisite differs')
        require(selected['source_packet_commit'] == source_manifest['source_packet_commit']
                and selected['source_packet_is_an_application'] is False
                and source_manifest['source_packet_is_an_application'] is False,
                'Source-only packet identity or application scope differs')
        require(observed[source + '/BUILD-VERIFIED.json']['sha256'] == selected['final_source_build_receipt_sha256'],
                'Final source build receipt hash differs')
        for row in build_receipt['files']:
            safe_name(row['path'])
            require(observed[source + '/' + row['path']] == {'bytes': row['bytes'], 'sha256': row['sha256']},
                    'Source-build payload hash join failed: ' + row['path'])
        inventory = json.loads(zipped.read(source + '/source-inventory.json'))
        for row in inventory['receipts']:
            safe_name(row['path'])
            require(observed.get(row['path']) == {'bytes': row['bytes'], 'sha256': row['sha256']},
                    'Source-inventoried receipt bytes are not preserved: ' + row['path'])
        bundle = source_manifest['bundle']
        require(bundle == selected['source_bundle'], 'Selected source bundle differs')
        require(observed[source + '/' + bundle['file']] == {'bytes': bundle['bytes'], 'sha256': bundle['sha256']}, 'Source bundle bytes differ')
        require(manifest['nested_archives'] == {name: {'bytes': value[0], 'sha256': value[1]} for name, value in NESTED.items()},
                'Nested immutable archive inventory differs')
        for name, expected in manifest['nested_archives'].items():
            require(observed[name] == expected, 'Nested immutable archive bytes differ: ' + name)
        require(json.loads(zipped.read('006C-SELECTED-SOURCE.json')) == selected, 'Readable selected-source export differs')
        require(observed['recovery-tools/outer_archive.py']['sha256'] == manifest['builder_sha256'], 'Packaged recovery tool source differs')
        require(set(manifest['generated_git_exports']) == {'006C-HANDOFF.json', '006C-REPORT.md', '006C-CRITICAL-PATH-ASSESSMENT.md'}, 'Git document export population differs')
        for name, expected_path in [('006C-HANDOFF.json', HANDOFF_PATH), ('006C-REPORT.md', REPORT_PATH),
                                    ('006C-CRITICAL-PATH-ASSESSMENT.md', ASSESSMENT_PATH)]:
            export = manifest['generated_git_exports'][name]
            raw = zipped.read(name)
            require(export['repository_path'] == expected_path and hashlib.sha1(('blob ' + str(len(raw)) + '\0').encode() + raw).hexdigest() == export['git_blob'],
                    'Exact Git document blob identity differs: ' + name)
        require(set(manifest['explicit_source_receipt_dependencies']) == EXPLICIT_RECEIPTS,
                'Explicit source receipt dependency population differs')
        require(set(manifest['authenticated_artifact_trees_preserved_without_cache_profile_or_hidden_filters']) == AUTHENTICATED_ARTIFACT_TREES,
                'Authenticated complete artifact tree policy differs')
        require(set(manifest['complete_original_qualification_ZIPs_preserved']) ==
                {name for name in records if name.startswith('qualification-intake/') and name.endswith('.zip')},
                'Complete original qualification ZIP population differs')
        require(manifest['fixed_publication_replay_input'] == REPLAY_INPUT
                and observed[REPLAY_INPUT['path']] == {'bytes': REPLAY_INPUT['bytes'], 'sha256': REPLAY_INPUT['sha256']},
                'Exact original RG8 replay input provider differs')
        require(manifest['windows_extraction_path_lengths'] == path_lengths(names), 'Observed path-length accounting differs')
        require(manifest['payload_count'] == len(records) and manifest['payload_bytes'] == sum(row['bytes'] for row in records.values()),
                'Payload totals disagree')
    return {'schema': 'cybersand.006c.final-outer-archive-verification.v1', 'passed': True,
        'archive': archive.name, 'bytes': archive.stat().st_size, 'sha256': digest(archive),
        'manifest_sha256': hashlib.sha256(raw_manifest).hexdigest(), 'members': len(members),
        'uncompressed_payload_bytes': manifest['payload_bytes'],
        'selected_commit': selected['commit'], 'selected_tree': selected['tree'],
        'all_regular_unique_safe_members_size_sha256_mode_and_CRC_verified': True,
        'final_source_build_and_bundle_hash_joins_verified': True, 'four_nested_archives_byte_identical': True,
        'all_source_inventory_receipt_bytes_preserved_and_joined': len(inventory['receipts']),
        'scope': 'Whole outer ZIP integrity and source-identity joins; semantic Git bundle verification and numerical/performance qualification remain their separately retained receipts.'}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest='command', required=True)
    for command in ['plan', 'build']:
        child = modes.add_parser(command)
        child.add_argument('--workspace', type=Path, required=True)
        child.add_argument('--source-closure', type=Path, required=True)
        child.add_argument('--output', type=Path, required=True)
        if command == 'build':
            child.add_argument('--repo', type=Path, required=True)
            child.add_argument('--selected-head', required=True)
            child.add_argument('--selected-tree', required=True)
            child.add_argument('--maximum-archive-mib', type=int, default=768)
            child.add_argument('--reserve-mib', type=int, default=256)
    child = modes.add_parser('verify')
    child.add_argument('--archive', type=Path, required=True)
    child.add_argument('--output', type=Path, required=True)
    child.add_argument('--manifest', type=Path)
    child.add_argument('--selected-head')
    child.add_argument('--selected-tree')
    args = parser.parse_args()
    if args.command == 'plan':
        result = plan(args.workspace.resolve(), args.source_closure.resolve())
        args.output.write_bytes(encoded(result))
    elif args.command == 'build':
        result = build(args)
    else:
        expected = json.loads(args.manifest.read_text()) if args.manifest else None
        result = verify(args.archive, expected, args.selected_head, args.selected_tree)
        args.output.write_bytes(encoded(result))
    print(json.dumps({key: value for key, value in result.items() if key not in ['exclusions', 'nested_archives']}, indent=2))
