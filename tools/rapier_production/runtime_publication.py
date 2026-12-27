#!/usr/bin/env python3
"""Prepare review-only Draft/HOLD runtime provenance from original CI archives.

No runtime, ref, LFS object or historical manifest is modified. Public validators
raise ValueError on refusal and return verified identities on success. Recorded
application qualification remains scoped to its exact historical source; future
application edits do not inherit that acceptance. Preparation alone additionally
requires an unchanged application frontier except the eight publication paths.
"""
from __future__ import annotations
import argparse
import ast
import copy
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess
import tarfile
import zipfile

import run_candidate_adversarial as admission
import native_runtime
import application_cases

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = 'cybersand.rapier-production.runtime-provenance.v1'
KINDS = {'backend': 'source-matched-rapier-production-cumulative-draft-runtime',
         'native': 'source-matched-rapier-production-native-draft-runtime'}
RUNTIMES = {
    'backend': {'linux': 'godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so',
                'windows': 'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'},
    'native': {'linux': 'godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so',
               'windows': 'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll'}}
PROVENANCE = {
    'backend': {'linux': 'godot/addons/godot-rapier2d/runtime-provenance.linux.json',
                'windows': 'godot/addons/godot-rapier2d/runtime-provenance.windows.json'},
    'native': {'linux': 'godot/addons/cybersand_native/runtime-provenance.linux.json',
               'windows': 'godot/addons/cybersand_native/runtime-provenance.json'}}
PUBLICATION_FILES = sorted(path for group in (RUNTIMES, PROVENANCE)
                           for variants in group.values() for path in variants.values())
APPLICATION = 'tools/rapier_production/qualify_application.py'
DEFAULT_SELECTION = 'tools/rapier_production/runtime-selection.json'
SELECTION_PATHS = frozenset((DEFAULT_SELECTION, 'tools/cumulative_mechanical/runtime-selection.json'))
GODOT = '4.7.stable.official.5b4e0cb0f'
require = admission.require


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), allow_nan=False).encode()


MAX_MANIFEST_BYTES = 2 * 1024 * 1024  # Match the unchanged Godot publication observer.


def compact_manifest_bytes(manifest):
    """Serialize all provenance, without weakening the bounded reader."""
    raw = canonical(manifest) + b'\n'
    require(len(raw) <= MAX_MANIFEST_BYTES, 'Complete runtime provenance exceeds observer byte capacity')
    require(payload(raw) == manifest, 'Runtime provenance changed during compact serialization')
    return raw


def json_hash(value):
    return admission.sha(canonical(value))


def payload(raw):
    def pairs(values):
        result = {}
        for key, value in values:
            require(key not in result, 'Duplicate evidence key: ' + key)
            result[key] = value
        return result
    def nonfinite(value):
        raise ValueError('Nonfinite evidence: ' + value)
    return json.loads(raw, object_pairs_hook=pairs, parse_constant=nonfinite)


def sha_value(value, label):
    require(isinstance(value, str) and admission.SHA256.fullmatch(value), 'Invalid SHA256: ' + label)


def exact_source(root, source, tree):
    require(isinstance(source, str) and admission.SHA1.fullmatch(source), 'Source must be an exact commit')
    require(admission.git(root, 'rev-parse', source + '^{tree}') == tree, 'Declared source tree mismatch')


def original_archive(metadata, expected_source):
    require(isinstance(metadata, dict) and type(metadata.get('id')) is int and metadata['id'] > 0
        and type(metadata.get('size_in_bytes')) is int and metadata['size_in_bytes'] > 0
        and isinstance(metadata.get('name'), str) and bool(metadata['name'])
        and isinstance(metadata.get('expired'), bool), 'Missing original artifact metadata')
    digest = metadata.get('digest', '')
    require(digest.startswith('sha256:'), 'Original artifact digest missing')
    sha_value(digest[7:], 'original archive')
    run = metadata.get('workflow_run', {})
    require(type(run.get('id')) is int and run['id'] > 0 and run.get('head_sha') == expected_source,
            'Original artifact source or run mismatch')
    expected = 'https://api.github.com/repos/techrote/cybersand/actions/artifacts/' + str(metadata['id'])
    require(metadata.get('url') == expected and metadata.get('archive_download_url') == expected + '/zip',
            'Original artifact repository identity mismatch')


def case_registry(root, source):
    tree = ast.parse(admission.blob(root, source, APPLICATION).decode('utf-8'))
    values = [ast.literal_eval(node.value) for node in tree.body if isinstance(node, ast.Assign)
              and any(isinstance(target, ast.Name) and target.id == 'CASES' for target in node.targets)]
    require(len(values) == 1 and isinstance(values[0], list) and values[0], 'Qualified application registry missing')
    rows = [list(row) for row in values[0]]
    require(all(len(row) == 4 and isinstance(row[0], str) and isinstance(row[1], str)
        and (row[2] is None or isinstance(row[2], str)) and type(row[3]) is bool for row in rows)
        and len({row[0] for row in rows}) == len(rows), 'Malformed application registry')
    return rows


def check_result_map(value, expected, label):
    require(isinstance(value, dict) and set(value) == set(expected), 'Incomplete result source map: ' + label)
    for path, digest in value.items():
        admission.safe_relative(path)
        sha_value(digest, label + '/' + path)


def source_hashes(root, source, paths, normalize=False):
    # Use one Git process for the complete inventory. Starting one per file
    # stalls the Windows desktop launcher on hundreds of small headers.
    paths = list(paths)
    requests = bytearray()
    for path in paths:
        admission.safe_relative(path)
        require('\n' not in path and '\r' not in path, 'Invalid Git source path')
        requests.extend(f'{source}:{path}\n'.encode())
    blobs = io.BytesIO(subprocess.check_output(
        ['git', '-C', str(root), 'cat-file', '--batch'], input=bytes(requests)))
    result = {}
    for path in paths:
        fields = blobs.readline().split()
        require(len(fields) == 3 and fields[1] == b'blob' and fields[2].isdigit(),
                'Missing Git source blob: ' + path)
        raw = blobs.read(int(fields[2]))
        require(len(raw) == int(fields[2]) and blobs.read(1) == b'\n', 'Truncated source: ' + path)
        result[path] = admission.sha(raw.replace(b'\r\n', b'\n') if normalize else raw)
    require(not blobs.read(1), 'Unexpected Git source data')
    return result


def verify_backend_record(root, record, inputs, platform):
    require(record.get('schema_version') == 1 and record.get('variant') == 'production-repair'
        and record.get('platform') == platform and record.get('experimental_translated_ccd') is None,
        'Cumulative production backend record required; experimental variants cannot publish')
    source = record.get('source_sha')
    exact_source(root, source, record.get('source_tree'))
    expected = source_hashes(root, source, admission.source_inputs(root, source, True))
    require(inputs == expected, 'Backend source input coverage or hashes differ')
    for path, digest in expected.items():
        require(admission.digest(root / path) == digest, 'Current compiled backend input differs: ' + path)
    lock = payload(admission.blob(root, source, admission.LOCK))
    require(record.get('build_inputs') == lock and record.get('build_lock_sha256') == expected[admission.LOCK]
        and lock.get('addon_tag') == 'v0.35.2' and lock.get('crate_version') == '0.35.1', 'Selected backend lock differs')
    require(record.get('join_source_sha256') == lock['patched_join_source_sha256']
        and type(record.get('join_regression_exit')) is int and record['join_regression_exit'] == 0,
        'Cooperative BVH join result missing or failed')
    require(type(record.get('core_probe_exit')) is int and record['core_probe_exit'] == 0
        and record.get('core_probe_variant') == 'boundary-repair'
        and record.get('core_probe_sha256') == expected[admission.APPARATUS + '/core_boundary_probe.rs'],
        'Original corrected-core boundary witness differs or failed')
    require(record.get('godot_version') == GODOT, 'Selected Godot version differs')
    sha_value(record.get('godot_sha256'), 'backend engine')
    compiler = record.get('rustc', '')
    require(isinstance(compiler, str) and '\nrelease: ' + lock['rust_toolchain'] + '\n' in compiler,
            'Pinned backend compiler identity missing')
    for key in ('addon_patch_applied', 'retirement_patch_applied', 'boundary_patches_applied', 'production_patches_applied'):
        require(record.get(key) is True, 'Cumulative correction absent: ' + key)
    for key, name in [('addon_patch_sha256', 'addon-0.35.2-shape-replacement-ownership.patch'),
                      ('retirement_patch_sha256', 'addon-0.35.2-retired-object-shape-owners.patch')]:
        require(record.get(key) == expected[admission.APPARATUS + '/patches/' + name], 'Backend correction hash differs')
        raw = admission.blob(root, source, admission.APPARATUS + '/patches/' + name)
        blob = hashlib.sha1(b'blob ' + str(len(raw)).encode() + b'\0' + raw).hexdigest()
        require(record.get(key.replace('_sha256', '_blob')) == blob, 'Backend correction Git blob differs')
    require(record.get('addon_base_source_blob') == 'eb098da26fbeb7df3960926cfe734342b0fa686b'
        and record.get('retirement_base_source_blob') == '3bda2d705f0d8e81101e5d043f7465189ce12f0a',
        'Selected shape or retirement base source differs')
    sha_value(record.get('addon_result_source_sha256'), 'shape ownership result')
    sha_value(record.get('retirement_result_source_sha256'), 'retirement result')
    boundary = payload(admission.blob(root, source, admission.APPARATUS + '/patch-applicability.json'))
    production = payload(admission.blob(root, source, admission.APPARATUS + '/production-applicability.json'))
    for key, spec in [('boundary', boundary), ('production', production)]:
        patches = {name: expected[admission.APPARATUS + '/patches/' + name] for name in spec['patches']}
        require(record.get(key + '_patch_sha256') == patches, key + ' patch map differs')
        if key == 'production':
            require(patches == spec['patch_sha256'] and record.get('production_applicability_sha256')
                == expected[admission.APPARATUS + '/production-applicability.json'], 'Production applicability differs')
        check_result_map(record.get(key + '_addon_result_sha256'), spec['addon_sources'], key + ' addon')
    check_result_map(record.get('boundary_core_result_sha256'), boundary['core_tag_sources'], 'boundary core')
    for path in set(boundary['addon_sources']) & set(production['addon_sources']):
        require(record['boundary_addon_result_sha256'][path] == record['production_addon_result_sha256'][path],
                'Inconsistent final patched addon identity')
    require(record.get('upstream_cargo_lock_sha256') == lock['upstream_cargo_lock_sha256'], 'Upstream dependency lock differs')
    artifacts = record.get('artifacts', {})
    required = {Path(RUNTIMES['backend'][platform]).name, 'Cargo.lock', 'join-regression.log', 'core-boundary.json', 'core-boundary.log'}
    require(isinstance(artifacts, dict) and required <= set(artifacts), 'Backend original artifact inventory incomplete')
    for name, digest in artifacts.items():
        require(Path(admission.safe_relative(name)).name == name, 'Backend artifacts must be flat filenames')
        sha_value(digest, 'backend artifact')
    require(artifacts['Cargo.lock'] == record.get('resolved_cargo_lock_sha256'), 'Resolved dependency lock differs')
    for name in boundary['patches'] + production['patches'] + [
            'addon-0.35.2-shape-replacement-ownership.patch', 'addon-0.35.2-retired-object-shape-owners.patch']:
        require(artifacts.get(name) == expected[admission.APPARATUS + '/patches/' + name], 'Original patch artifact differs')
    return source


def verify_native_record(root, record, inputs, platform):
    require(record.get('schema') == 'cybersand.rapier-production.native-candidate.v1'
        and record.get('platform') == platform and record.get('accepted_runtime_publication') is False,
        'Original source-exact native candidate record required')
    source = record.get('source_commit')
    exact_source(root, source, record.get('source_tree'))
    _, _, current = native_runtime.native_candidate_identity.source(root)
    require(inputs == record.get('source_inputs') == current, 'Native compiled source coverage or hashes differ')
    require(source_hashes(root, source, inputs, normalize=True) == inputs, 'Native declared build source differs')
    require(record.get('artifact') == Path(RUNTIMES['native'][platform]).name, 'Native platform filename differs')
    expected = native_runtime.inputs(root, source)
    require(record.get('build_inputs') == expected == native_runtime.inputs(root, admission.git(root, 'rev-parse', 'HEAD')),
            'Native build tooling differs from current source')
    for path, digest in expected.items():
        require(admission.digest(root / path) == digest, 'Current native build input differs: ' + path)
    native_runtime.verify_toolchain(record.get('toolchain'), platform)
    return source


def runtime_file(root, relative, digest, size, platform):
    """Ordinary repository validation may see a pinned, unmaterialized LFS file."""
    path = root / relative
    require(path.is_file(), 'Published runtime file is missing: ' + relative)
    with path.open('rb') as stream:
        prefix = stream.read(160)
    if prefix.startswith(b'version https://git-lfs.github.com/spec/v1\n'):
        expected = 'version https://git-lfs.github.com/spec/v1\noid sha256:' + digest + '\nsize ' + str(size) + '\n'
        require(path.read_bytes() == expected.encode(), 'Published LFS identity differs from tested bytes')
        return 'pinned LFS identity; execution is evidenced by the original qualification'
    require(path.stat().st_size == size and admission.digest(path) == digest, 'Published runtime differs from tested bytes')
    native_runtime.verify_executable(path, platform)
    return 'materialized and hash-verified'


def verify_application_record(root, qualified, platform):
    require(qualified.get('schema') == 'cybersand.rapier-production.application-publication-evidence.v1'
        and qualified.get('ok') is True and qualified.get('complete') is True
        and qualified.get('complete_case_registry') is True and qualified.get('immutable_project_unchanged') is True
        and qualified.get('owner_physical_acceptance') is False and qualified.get('disposition') == 'Draft/HOLD'
        and qualified.get('actual_web_execution') is False, 'Complete Draft/HOLD application evidence required')
    source = qualified.get('source')
    exact_source(root, source, qualified.get('tree'))
    require(qualified.get('platform') == platform and qualified.get('host', '').startswith('Windows' if platform == 'windows' else 'Linux'),
            'Application execution platform mismatch')
    require(qualified.get('engine', {}).get('version') == GODOT, 'Application engine version mismatch')
    sha_value(qualified['engine'].get('sha256'), 'qualified engine')
    original_archive(qualified.get('original_artifact'), source)
    for key in ('application_manifest_sha256', 'source_custody_sha256', 'project_inventory_sha256'):
        sha_value(qualified.get(key), key)
    plan = case_registry(root, source)
    require(qualified.get('plan') == plan, 'Application registry does not match its exact qualified source')
    expected_labels = ['import'] + [case[0] for case in plan]
    rows = qualified.get('rows', [])
    require(isinstance(rows, list) and [row.get('label') for row in rows] == expected_labels,
            'Missing, duplicate, reordered or partial application process registry')
    files = qualified.get('row_artifacts', {})
    require(set(files) == set(expected_labels), 'Application process artifact coverage differs')
    for index, row in enumerate(rows):
        label = row['label']
        require(row.get('status') == 'pass' and type(row.get('returncode')) is int and row['returncode'] == 0
            and row.get('joined') is True and row.get('marker_present') is True and row.get('diagnostics') == []
            and not row.get('timed_out') and not row.get('terminal_error'), 'Unsuccessful actual application process: ' + label)
        sha_value(row.get('log_sha256'), label + ' log')
        sha_value(files[label].get('process_sha256'), label + ' original process')
        require(files[label].get('log_sha256') == row['log_sha256'], 'Application log binding differs')
        command = row.get('command', [])
        require(isinstance(command, list) and all(isinstance(value, str) for value in command)
            and '--path' in command and '--audio-driver' in command, 'Missing actual application command')
        if index == 0:
            require('--editor' in command and '--quit' in command and '--headless' in command, 'Actual import process missing')
            continue
        _, script, marker, owned = plan[index - 1]
        require(application_cases.matches(command, script, owned), 'Application process or ownership route differs')
        require(files[label].get('script_sha256') == admission.sha(admission.blob(root, source, application_cases.source_path(script))),
                'Qualified test source differs')
        if marker:
            terminal = row.get('terminal_report', {})
            failures = terminal.get('failures', [])
            require(terminal.get('ok') is True and (failures == [] or type(failures) is int and failures == 0),
                    'Forged PASS or failed terminal report: ' + label)
            require(files[label].get('terminal_sha256') == json_hash(terminal), 'Terminal report binding differs')
    runtimes = qualified.get('runtimes', {})
    require(set(runtimes) == {'backend', 'native'}, 'Both actual qualified runtimes are required')
    for kind, runtime in runtimes.items():
        require(runtime.get('artifact') == RUNTIMES[kind][platform] and type(runtime.get('size')) is int
            and runtime['size'] > 1024, 'Qualified runtime platform or size differs')
        sha_value(runtime.get('sha256'), 'qualified runtime')
        sha_value(runtime.get('build_manifest_sha256'), 'qualified build manifest')
        exact_source(root, runtime.get('build_source'), runtime.get('build_tree'))
    return source


def source_selection(root, source, path, expected_sha256):
    """Authenticate an explicitly selected, committed programme selection."""
    require(isinstance(path, str) and path in SELECTION_PATHS,
            'Runtime selection is outside the reviewed programme paths')
    sha_value(expected_sha256, 'source runtime selection')
    raw = admission.blob(root, source, path)
    require(admission.sha(raw) == expected_sha256, 'Runtime selection changed before actual qualification')
    selected = payload(raw)
    require(isinstance(selected, dict)
        and selected.get('schema') == 'cybersand.rapier-production.runtime-selection.v1'
        and selected.get('disposition') == 'Draft/HOLD'
        and selected.get('owner_physical_acceptance') is False, 'Runtime selection disposition differs')
    return selected


def verify_selection_binding(root, source, binding, platform, kind, custody):
    require(isinstance(binding, dict) and set(binding) == {'path', 'sha256'},
            'Exact runtime selection source binding required')
    selected = source_selection(root, source, binding['path'], binding['sha256'])['platforms'][platform]
    require(set(selected) == {'backend', 'native'}, 'Both selected runtime kinds are required')
    row, metadata = selected[kind], custody['original_artifact']
    require(row.get('source') == metadata['workflow_run']['head_sha']
        and row.get('run_id') == metadata['workflow_run']['id']
        and row.get('artifact_id') == metadata['id'] and row.get('artifact_name') == metadata['name']
        and row.get('zip_sha256') == metadata['digest'][7:], 'Published runtime differs from source-selected artifact')
    if 'manifest_member' in row:
        require(row['manifest_member'] == custody['original_manifest_member'],
                'Published manifest differs from source-selected member')


def publication_frontier(root, qualified_source, head=None):
    head = head or admission.git(root, 'rev-parse', 'HEAD')
    changed = set(admission.git(root, 'diff', '--name-only', qualified_source, head).splitlines())
    require(changed <= set(PUBLICATION_FILES), 'Application or qualification source changed before publication: ' + ', '.join(sorted(changed - set(PUBLICATION_FILES))))
    working = set(admission.git(root, 'diff', '--name-only', 'HEAD').splitlines())
    require(working <= set(PUBLICATION_FILES), 'Uncommitted source changed before publication')
    added = admission.git(root, 'ls-files', '--others', '--exclude-standard', '--',
        'godot', 'native', 'tools', 'research', 'third_party', '.github').splitlines()
    added = [p for p in added if not p.startswith('godot/.godot/') and '/__pycache__/' not in p
             and not p.endswith(('.pyc', '.uid', '.import'))]
    require(not added, 'Untracked application or qualification source before publication')
    return {'source': head, 'tree': admission.git(root, 'rev-parse', head + '^{tree}'),
            'qualified_source': qualified_source, 'allowed_files': PUBLICATION_FILES}


def _verify_provenance(root, manifest, platform, kind, installed=True):
    root = Path(root).resolve()
    if isinstance(manifest, (str, Path)):
        manifest = admission.strict_json(manifest)
    require(platform in ('linux', 'windows') and isinstance(manifest, dict)
        and manifest.get('schema') == SCHEMA and manifest.get('schema_version') == 1
        and manifest.get('kind') == KINDS[kind] and manifest.get('platform') == platform
        and manifest.get('disposition') == 'Draft/HOLD' and manifest.get('owner_physical_acceptance') is False
        and manifest.get('mainline_promotion') is False, 'Unsupported runtime publication identity or disposition')
    if kind == 'native' and 'status' in manifest:
        require(manifest['status'] == 'validated-development-runtime',
                'Native development qualification status differs')
    require(manifest.get('artifact') == RUNTIMES[kind][platform] and type(manifest.get('size')) is int
        and manifest['size'] > 1024, 'Published runtime path or size mismatch')
    sha_value(manifest.get('sha256'), 'published runtime')
    record = manifest.get('build_record', {})
    source = (verify_backend_record if kind == 'backend' else verify_native_record)(root, record, manifest.get('source_inputs'), platform)
    require(manifest.get('build_commit') == source and manifest.get('source_commit') == source
        and manifest.get('source_tree') == record.get('source_tree'), 'Published build source aliases differ')
    require(manifest.get('build_record_canonical_sha256') == json_hash(record), 'Original build record changed')
    custody = manifest.get('build_custody', {})
    original_archive(custody.get('original_artifact'), source)
    sha_value(custody.get('original_manifest_sha256'), 'original build manifest')
    member = custody.get('original_manifest_member')
    admission.safe_relative(member)
    original_text = custody.get('original_manifest_text', '')
    require(isinstance(original_text, str) and payload(original_text) == record
        and admission.sha(original_text.encode('utf-8')) == custody['original_manifest_sha256'],
        'Original build manifest bytes or content changed')
    require(custody.get('files_sha256', {}).get(member) == custody['original_manifest_sha256'],
            'Original build manifest archive binding differs')
    qualified = manifest.get('application_qualification', {})
    qualified_source = verify_application_record(root, qualified, platform)
    if 'runtime_selection' in manifest:
        verify_selection_binding(root, qualified_source, manifest['runtime_selection'], platform, kind, custody)
    runtime = qualified['runtimes'][kind]
    require(runtime['sha256'] == manifest['sha256'] and runtime['size'] == manifest['size']
        and runtime['build_source'] == source and runtime['build_tree'] == manifest['source_tree']
        and runtime['build_manifest_sha256'] == custody['original_manifest_sha256'],
        'Published runtime differs from the actually qualified candidate')
    require(manifest.get('godot_version') == GODOT and manifest.get('godot_sha256') == qualified['engine']['sha256'],
            'Published engine differs from actual qualification')
    if kind == 'backend':
        require(record['godot_sha256'] == qualified['engine']['sha256']
            and record['artifacts'][Path(manifest['artifact']).name] == manifest['sha256'],
            'Backend engine or artifact differs from qualification')
        prefix = str(PurePosixPath(member).parent)
        for name, digest in record['artifacts'].items():
            path = name if prefix == '.' else prefix + '/' + name
            require(custody['files_sha256'].get(path) == digest, 'Backend original artifact binding differs: ' + path)
    else:
        require(record['sha256'] == manifest['sha256'] and record['size'] == manifest['size'], 'Native build artifact differs')
        prefix = str(PurePosixPath(member).parent)
        path = record['artifact'] if prefix == '.' else prefix + '/' + record['artifact']
        require(custody['files_sha256'].get(path) == manifest['sha256'], 'Native original artifact binding differs')
    frontier = manifest.get('preparation_frontier', {})
    require(frontier.get('allowed_files') == PUBLICATION_FILES and frontier.get('qualified_source') == qualified_source,
            'Publication exception scope was changed')
    exact_source(root, frontier.get('source'), frontier.get('tree'))
    changes = set(admission.git(root, 'diff', '--name-only', qualified_source, frontier['source']).splitlines())
    require(changes <= set(PUBLICATION_FILES), 'Published preparation had unqualified application edits')
    materialization = runtime_file(root, manifest['artifact'], manifest['sha256'], manifest['size'], platform) if installed else 'review-only; installed runtime not changed'
    current_changes = set(admission.git(root, 'diff', '--name-only', qualified_source, 'HEAD').splitlines()) - set(PUBLICATION_FILES)
    return {'kind': kind, 'platform': platform, 'sha256': manifest['sha256'], 'build_source': source,
            'qualified_application_source': qualified_source, 'application_qualification_matches_current': not current_changes,
            'materialization': materialization, 'owner_physical_acceptance': False, 'disposition': 'Draft/HOLD'}


def verify_backend_provenance(root, manifest, platform):
    return verify_provenance(root, manifest, platform, 'backend')


def verify_native_provenance(root, manifest, platform):
    return verify_provenance(root, manifest, platform, 'native')


def verify_provenance(root, manifest, platform, kind):
    try:
        return _verify_provenance(root, manifest, platform, kind)
    except (OSError, KeyError, TypeError, AttributeError, subprocess.SubprocessError) as error:
        raise ValueError('Malformed or unavailable runtime provenance: ' + str(error)) from error


class OriginalArchive:
    def __init__(self, source):
        self.zip = zipfile.ZipFile(source)
        entries = self.zip.infolist()
        require(len(entries) <= 50000 and sum(item.file_size for item in entries) <= 2 * 1024**3,
                'Original archive exceeds bounded evidence envelope')
        names = set()
        for item in entries:
            path = PurePosixPath(item.filename)
            require(not path.is_absolute() and '..' not in path.parts and '\\' not in item.filename
                and ':' not in item.filename and path.as_posix() == item.filename.rstrip('/')
                and ((item.external_attr >> 16) & 0o170000) != 0o120000, 'Nonlocal or linked original archive member')
            require(item.filename.rstrip('/').casefold() not in names, 'Duplicate original archive member')
            names.add(item.filename.rstrip('/').casefold())
        require(self.zip.testzip() is None, 'Original archive CRC failure')
        self.names = {item.filename for item in entries if not item.is_dir()}

    def read(self, member):
        admission.safe_relative(member)
        require(member in self.names, 'Missing original evidence member: ' + member)
        return self.zip.read(member)

    def json(self, member):
        return payload(self.read(member))

    def unique(self, basename, expected_sha256=None):
        selected = [name for name in self.names if PurePosixPath(name).name == basename]
        if expected_sha256 is not None:
            sha_value(expected_sha256, 'qualified original manifest')
            selected = [name for name in selected if admission.sha(self.read(name)) == expected_sha256]
        require(len(selected) == 1, 'Original archive has missing or ambiguous ' + basename)
        return selected[0]

    def inventory(self):
        return {name: admission.sha(self.read(name)) for name in sorted(self.names)}


def archive_metadata_bytes(raw, metadata, source):
    original_archive(metadata, source)
    require(len(raw) == metadata['size_in_bytes'] and admission.sha(raw) == metadata['digest'][7:],
            'Original archive bytes differ from API metadata')


def qualified_manifest_member(archive, row, admitted, kind, platform):
    basename = 'rapier-build.json' if kind == 'backend' else 'native-candidate.json'
    sha_value(admitted.get('manifest_sha256'), 'actually qualified build manifest')
    if 'manifest_member' not in row:
        # Preserve historical strict uniqueness where no member was selected
        # by the frozen application source before qualification.
        return archive.unique(basename, admitted['manifest_sha256'])
    member = admission.safe_relative(row['manifest_member'])
    require(PurePosixPath(member).name == basename, 'Selected original manifest basename differs')
    library = Path(RUNTIMES[kind][platform]).name
    expected_suffix = '/' + str(PurePosixPath('candidates') / kind / PurePosixPath(member).parent / library)
    actual_library = admitted.get('library')
    require(isinstance(actual_library, str) and ('/' + actual_library.replace('\\', '/').lstrip('/')).endswith(expected_suffix),
            'Qualified library location differs from the source-selected original manifest')
    require(admission.sha(archive.read(member)) == admitted['manifest_sha256'],
            'Source-selected original manifest differs from actually qualified bytes')
    return member


def verify_project(root, qualified, platform):
    source = qualified['source']
    raw = subprocess.check_output(['git', '-C', str(root), '-c', 'core.autocrlf=false',
        '-c', 'core.eol=' + ('crlf' if platform == 'windows' else 'lf'), 'archive', '--format=tar', source, 'godot'],
        env={**os.environ, 'GIT_LFS_SKIP_SMUDGE': '1'})
    expected = {}
    with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
        for member in archive.getmembers():
            if not member.isfile() or member.name.startswith('godot/.godot/'):
                continue
            relative = member.name.removeprefix('godot/')
            expected[relative] = admission.sha(archive.extractfile(member).read())
    for runtime in (qualified['runtime_admission'], qualified['native_source']):
        require(runtime.get('candidate_source') == source and runtime.get('candidate_tree') == qualified['custody']['tree'],
                'Qualified runtime admission describes another application source')
        expected[runtime['runtime_path']] = runtime['runtime_sha256']
    require(qualified.get('project_sha256') == expected, 'Actual qualified project differs from exact committed inputs and admitted runtimes')


def literal_assignment(raw, function, name):
    module = ast.parse(raw.decode('utf-8'))
    target = next((node for node in module.body if isinstance(node, ast.FunctionDef) and node.name == function), None)
    require(target is not None, 'Source custody function missing')
    values = [ast.literal_eval(node.value) for node in target.body if isinstance(node, ast.Assign)
              and any(isinstance(item, ast.Name) and item.id == name for item in node.targets)]
    require(len(values) == 1, 'Source custody scope missing')
    return values[0]


def verify_source_custody(root, qualified, platform):
    source = qualified['source']
    before, after = qualified.get('custody', {}), qualified.get('custody_after', {})
    exact_source(root, source, before.get('tree'))
    for custody in (before, after):
        require(custody.get('head') == source and custody.get('tree') == before['tree']
            and custody.get('required_clean') is True and custody.get('clean_against_head') is True
            and custody.get('changed_tracked_source') == [] and custody.get('untracked_source') == [],
            'Qualified application source custody is incomplete or dirty')
    require(before.get('sha256') == after.get('sha256'), 'Application inputs changed during qualification')
    scopes = literal_assignment(admission.blob(root, source, 'tools/rapier_synthesis/qualify.py'), 'source_custody', 'roots')
    scopes += list(literal_assignment(admission.blob(root, source, APPLICATION), 'source_custody', 'scopes'))
    paths = admission.git(root, 'ls-tree', '-r', '--name-only', source, '--', *scopes).splitlines()
    paths = [p for p in paths if not p.startswith('godot/.godot/') and '/__pycache__/' not in p and not p.endswith('.pyc')]
    require(set(before.get('sha256', {})) == set(paths) and before.get('file_count') == len(paths)
        and after.get('file_count') == len(paths), 'Incomplete qualified source inventory')
    scopes = [scope for scope in scopes if any(p == scope or p.startswith(scope + '/') for p in paths)]
    raw = subprocess.check_output(['git', '-C', str(root), 'archive', '--format=tar', source, *scopes],
        env={**os.environ, 'GIT_LFS_SKIP_SMUDGE': '1'})
    with tarfile.open(fileobj=io.BytesIO(raw)) as archive:
        files = {item.name: archive.extractfile(item).read() for item in archive.getmembers() if item.isfile()}
    require(set(files) >= set(paths), 'Qualified source archive incomplete')
    for path in paths:
        expected = before['sha256'][path]
        data = files[path]
        if admission.sha(data) == expected:
            continue
        # An LFS checkout may materialize either platform or retain its pointer.
        pointer = re.fullmatch(rb'version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n', data)
        if pointer and pointer[1].decode() == expected:
            continue
        # Windows text checkout conversion is accepted only when Git's actual
        # attributes prescribe these exact bytes. No arbitrary normalization.
        if platform == 'windows' and not pointer:
            filtered = subprocess.check_output(['git', '-C', str(root), '-c', 'core.autocrlf=false',
                '-c', 'core.eol=crlf', 'cat-file', '--filters', source + ':' + path],
                env={**os.environ, 'GIT_LFS_SKIP_SMUDGE': '1'})
            if admission.sha(filtered) == expected:
                continue
        raise ValueError('Actual qualified source bytes differ from Git: ' + path)


def build_from_archive(outer, acquisition, kind, qualified):
    row = acquisition['archives'][kind]
    source = row['source']
    metadata = row['metadata']
    original_archive(metadata, source)
    require(row.get('artifact_id') == metadata['id'] and row.get('artifact_name') == metadata['name']
        and row.get('run_id') == metadata['workflow_run']['id'] and row.get('zip_sha256') == metadata['digest'][7:]
        and row.get('zip') == kind + '-original.zip', 'Original runtime acquisition identity differs')
    raw = outer.read('candidates/' + row['zip'])
    archive_metadata_bytes(raw, metadata, source)
    archive = OriginalArchive(io.BytesIO(raw))
    inventory = archive.inventory()
    require(inventory == row.get('files_sha256'), 'Original runtime archive inventory differs')
    admitted = qualified['runtime_admission' if kind == 'backend' else 'native_source']
    # One original archive may contain separately labelled research variants.
    # Select the exact bytes admitted by the actual application, never whichever
    # manifest happens to appear first or shares the production basename.
    member = qualified_manifest_member(archive, row, admitted, kind, acquisition['platform'])
    manifest_raw = archive.read(member)
    record = payload(manifest_raw)
    require(record == admitted.get('manifest') and admission.sha(manifest_raw) == admitted.get('manifest_sha256'),
            'Actually qualified build manifest differs from original archive')
    require(record.get('source_sha' if kind == 'backend' else 'source_commit') == source,
            'Original runtime artifact build source mismatch')
    library = Path(RUNTIMES[kind][acquisition['platform']]).name
    prefix = PurePosixPath(member).parent
    library_member = str(prefix / library)
    runtime_bytes = archive.read(library_member)
    require(len(runtime_bytes) == admitted['runtime_size'] and admission.sha(runtime_bytes) == admitted['runtime_sha256'],
            'Actual application runtime differs from original built bytes')
    require(len(runtime_bytes) > 1024, 'Original runtime is incomplete')
    if acquisition['platform'] == 'linux':
        require(runtime_bytes[:6] == b'\x7fELF\x02\x01' and int.from_bytes(runtime_bytes[18:20], 'little') == 62,
                'Original runtime is not Linux x86_64')
    else:
        offset = int.from_bytes(runtime_bytes[60:64], 'little')
        require(runtime_bytes[:2] == b'MZ' and 64 <= offset <= len(runtime_bytes) - 6
            and runtime_bytes[offset:offset + 6] == b'PE\x00\x00\x64\x86', 'Original runtime is not Windows x86_64')
    if kind == 'backend':
        for name, digest in record['artifacts'].items():
            require(inventory.get(str(prefix / name)) == digest, 'Backend original artifact hash differs: ' + name)
        join = archive.read(str(prefix / 'join-regression.log')).decode('utf-8', errors='strict')
        require('test result: ok. 3 passed; 0 failed;' in join and all(name in join for name in (
            'cybersand_disconnected_sender_still_fails', 'cybersand_outside_pool_preserves_received_value',
            'cybersand_queued_task_progresses_with_other_worker_occupied')), 'Original cooperative BVH execution incomplete')
        core = archive.json(str(prefix / 'core-boundary.json'))
        require(core.get('ok') is True and len(core.get('rows', [])) == 9,
                'Original corrected-core actual execution incomplete')
    return record, {'original_artifact': metadata, 'original_manifest_member': member,
        'original_manifest_sha256': admission.sha(manifest_raw), 'original_manifest_text': manifest_raw.decode('utf-8'),
        'files_sha256': inventory}


def application_from_archive(root, outer, metadata, member, platform):
    raw = outer.read(member)
    q = payload(raw)
    require(q.get('schema') == 'cybersand.rapier-production.application-qualification.v1'
        and q.get('scope') == 'committed-source' and not q.get('error'), 'Original full application qualification missing')
    verify_source_custody(root, q, platform)
    verify_project(root, q, platform)
    evidence = {key: copy.deepcopy(q[key]) for key in ('source', 'host', 'ok', 'complete', 'complete_case_registry',
        'immutable_project_unchanged', 'owner_physical_acceptance', 'disposition', 'actual_web_execution', 'engine', 'plan', 'rows')}
    evidence.update(schema='cybersand.rapier-production.application-publication-evidence.v1', platform=platform,
        tree=q['custody']['tree'], original_artifact=metadata, original_manifest_member=member,
        application_manifest_sha256=admission.sha(raw), source_custody_sha256=json_hash(q['custody']['sha256']),
        project_inventory_sha256=json_hash(q['project_sha256']), row_artifacts={}, runtimes={})
    prefix = PurePosixPath(member).parent
    plan = case_registry(root, q['source'])
    require(q.get('plan') == plan and [row.get('label') for row in q.get('rows', [])] == ['import'] + [p[0] for p in plan],
            'Full actual application registry does not match its source')
    for index, row in enumerate(q['rows']):
        label = row['label']
        process_raw = outer.read(str(prefix / (label + '.process.json')))
        require(payload(process_raw) == row, 'Original process receipt differs from application report: ' + label)
        log_raw = outer.read(str(prefix / (label + '.log')))
        log = log_raw.decode('utf-8', errors='replace')
        require(admission.sha(log_raw) == row.get('log_sha256')
            and not any(re.match(r'\s*(ERROR:|SCRIPT ERROR:|FATAL:)', line) for line in log.splitlines()),
            'Original application log differs or contains engine errors: ' + label)
        files = {'process_sha256': admission.sha(process_raw), 'log_sha256': admission.sha(log_raw)}
        if index:
            _, script, marker, _ = plan[index - 1]
            files['script_sha256'] = admission.sha(admission.blob(root, q['source'], application_cases.source_path(script)))
            if marker:
                lines = [line[len(marker) + 1:] for line in log.splitlines() if line.startswith(marker + ' ')]
                require(len(lines) == 1 and payload(lines[0]) == row.get('terminal_report'),
                        'Actual terminal log does not match successful process report: ' + label)
                files['terminal_sha256'] = json_hash(row['terminal_report'])
        evidence['row_artifacts'][label] = files
    for kind, key in [('backend', 'runtime_admission'), ('native', 'native_source')]:
        admitted = q[key]
        record = admitted['manifest']
        require(admitted.get('accepted_runtime_publication') is False, 'Application did not use an explicitly admitted candidate')
        evidence['runtimes'][kind] = {'artifact': 'godot/' + admitted['runtime_path'],
            'sha256': admitted['runtime_sha256'], 'size': admitted['runtime_size'],
            'build_manifest_sha256': admitted['manifest_sha256'], 'build_tree': record['source_tree'],
            'build_source': record['source_sha' if kind == 'backend' else 'source_commit']}
    verify_application_record(root, evidence, platform)
    return q, evidence


def prepare(root, archive_path, metadata, platform, output, member='application/application-qualification.json',
            selection_path=DEFAULT_SELECTION):
    root, output = Path(root).resolve(), Path(output).resolve()
    require(platform in RUNTIMES['native'] and not output.exists(), 'Preparation requires a new review directory')
    require(selection_path in SELECTION_PATHS, 'Runtime selection is outside the reviewed programme paths')
    require(not output.is_relative_to(root) or output.is_relative_to(root / 'build'),
            'Review output must be outside source or under build/')
    outer = OriginalArchive(archive_path)
    source = outer.json(member)['source']
    original_archive(metadata, source)
    require(Path(archive_path).stat().st_size == metadata['size_in_bytes']
        and admission.digest(archive_path) == metadata['digest'][7:], 'Original application archive bytes differ from API metadata')
    frontier = publication_frontier(root, source)
    qualified, evidence = application_from_archive(root, outer, metadata, member, platform)
    acquisition = outer.json('candidates/artifact-custody.json')
    require(acquisition.get('schema') == 'cybersand.rapier-production.artifact-acquisition.v1'
        and acquisition.get('ok') is True and acquisition.get('platform') == platform
        and set(acquisition.get('archives', {})) == {'backend', 'native'}, 'Original runtime acquisition incomplete')
    selection_binding = {'path': selection_path, 'sha256': acquisition.get('selection_sha256')}
    selected = source_selection(root, source, selection_path, selection_binding['sha256'])['platforms'][platform]
    require(set(selected) == {'backend', 'native'}, 'Both selected runtime kinds are required')
    manifests = {}
    for kind in ('backend', 'native'):
        row = acquisition['archives'][kind]
        require({key: row.get(key) for key in selected[kind]} == selected[kind],
                'Acquired runtime differs from qualified source selection')
        record, custody = build_from_archive(outer, acquisition, kind, qualified)
        runtime = evidence['runtimes'][kind]
        inputs = (qualified['runtime_admission']['backend_input_sha256'] if kind == 'backend'
                  else record['source_inputs'])
        manifest = {'schema': SCHEMA, 'schema_version': 1, 'kind': KINDS[kind], 'platform': platform,
            'disposition': 'Draft/HOLD', 'owner_physical_acceptance': False, 'mainline_promotion': False,
            'artifact': runtime['artifact'], 'sha256': runtime['sha256'], 'size': runtime['size'],
            'source_commit': runtime['build_source'], 'build_commit': runtime['build_source'],
            'source_tree': runtime['build_tree'], 'source_inputs': inputs, 'build_record': record,
            'build_record_canonical_sha256': json_hash(record), 'build_custody': custody,
            'godot_version': evidence['engine']['version'], 'godot_sha256': evidence['engine']['sha256'],
            'application_qualification': evidence, 'preparation_frontier': frontier,
            'runtime_selection': selection_binding,
            'qualification_scope': 'Recorded application source only; subsequent application changes require fresh qualification.'}
        if kind == 'native':
            # Compatibility with existing hosted-development consumers. This
            # label does not replace the stricter source/runtime evidence above
            # or imply physical owner acceptance or mainline promotion.
            manifest['status'] = 'validated-development-runtime'
        _verify_provenance(root, manifest, platform, kind, installed=False)
        manifests[kind] = manifest
    # Recheck the frontier after reading originals before writing review files.
    require(publication_frontier(root, source) == frontier, 'Source changed while preparing review manifests')
    output.mkdir(parents=True, exist_ok=False)
    files = {}
    for kind, manifest in manifests.items():
        name = kind + '-' + platform + '.json'
        raw = compact_manifest_bytes(manifest)
        (output / name).write_bytes(raw)
        files[name] = admission.sha(raw)
    receipt = {'schema': 'cybersand.rapier-production.publication-preparation.v1', 'ok': True,
        'platform': platform, 'disposition': 'Draft/HOLD', 'owner_physical_acceptance': False,
        'original_artifact': metadata, 'frontier': frontier, 'manifests_sha256': files,
        'runtime_selection': selection_binding,
        'runtime_paths_modified': False, 'publication_performed': False}
    (output / 'preparation-receipt.json').write_text(json.dumps(receipt, sort_keys=True, indent=2) + '\n', encoding='utf-8')
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--platform', choices=['linux', 'windows'], required=True)
    parser.add_argument('--application-archive', type=Path, required=True)
    parser.add_argument('--artifact-metadata', type=Path, required=True, help='Unmodified GitHub artifact metadata object')
    parser.add_argument('--qualification-member', default='application/application-qualification.json')
    parser.add_argument('--runtime-selection', choices=sorted(SELECTION_PATHS), default=DEFAULT_SELECTION,
                        help='Exact committed programme selection used by the original acquisition')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    try:
        receipt = prepare(args.root, args.application_archive, admission.strict_json(args.artifact_metadata),
                          args.platform, args.output, args.qualification_member, args.runtime_selection)
    except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        parser.exit(2, 'Runtime publication preparation refused: ' + str(error) + '\n')
    print(json.dumps(receipt, sort_keys=True))


if __name__ == '__main__':
    main()
