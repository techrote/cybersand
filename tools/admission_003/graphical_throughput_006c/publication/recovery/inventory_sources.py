#!/usr/bin/env python3
"""Read 006C receipts and propose source-recovery refs without changing Git."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

BASE = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
BASE_TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
RECEIPT_ROOTS = ['evidence', 'intake', 'runtime', 'render-archive', 'render-evidence',
                 'qualification-evidence', 'publication-evidence']
SKIP_PARTS = {'profile', 'shader_cache', 'mesa_shader_cache_db', '__pycache__',
              'source-closure-preparation', 'source-closure'}
HEX40 = re.compile(r'(?<![0-9a-f])[0-9a-f]{40}(?![0-9a-f])')
HEX64 = re.compile(r'[0-9a-f]{64}')
SOURCE_KEYS = {'source', 'sources', 'source_hashes', 'source_files', 'production',
               'source_inputs',
               'source_sha256', 'observer_sha256', 'probe_sha256', 'shader_code_sha256',
               'shader_sha256', 'helper_sha256', 'expected_probe_sha256', 'actual_probe_sha256',
               'independent_reader_sha256', 'reader_sha256', 'original_reader_sha256'}
REQUIRED_COMMITS = {
    BASE: 'frozen application B prerequisite',
    '86a624506da702edd1c18de6d8632fcba4c20c8b': 'hosted scan-only measured source',
    'af87ef98bf09f21efb32b8c0a2ab1c46b77c2634': 'hosted combined production source',
    '79448d4c779d556b0a97a1b196e611c70b2a8a37': 'measured fixed-native Steps local commit',
    'ea64b2de0b11f8d2edbdcdff9b0c3cc4ee0bb547': 'measured full-original phase local commit',
    'a230893d240f0994f1eb0e0621688e40d21341d7': 'measured gallery boundary local commit',
    'bde1651a7f2c596b8236dd5b1b0c444438cef0f2': 'immutable whole-original C worktree source',
}
EXTRA_SOURCE_DIRECTORIES = [
    'qualification-evidence/fixed-steps-02-source',
    'qualification-evidence/review-history',
    'qualification-evidence/reader-source-history',
    'qualification-evidence/atlas-runtime-source-addendum',
    'render-evidence/cross-mission',
    'publication-evidence/recovered-source-blobs',
]
AUTHENTICATED_INPUT_PREFIX = 'qualification-evidence/atlas-recovery-cohort/executed-inputs/'
AUTHENTICATED_INPUT_INDEX = 'qualification-evidence/atlas-recovery-cohort/complete-executed-source-index.json'
AUTHENTICATED_INPUT_INDEX_SHA256 = '82b682d84cdf21e62cac902cd73bbddbaf42ab001b7b74f4202aec0f19b7fd73'
COMPILED_PROVENANCE_INPUTS = {
    'godot/addons/cybersand_native/runtime-provenance.json',
    'godot/addons/cybersand_native/runtime-provenance.linux.json',
    'godot/addons/godot-rapier2d/runtime-provenance.windows.json',
    'godot/addons/godot-rapier2d/runtime-provenance.linux.json',
}


def clean_environment():
    environment = dict(os.environ, GIT_NO_LAZY_FETCH='1', GIT_NO_REPLACE_OBJECTS='1', GIT_OPTIONAL_LOCKS='0')
    for key in ['GIT_DIR', 'GIT_COMMON_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE',
                'GIT_OBJECT_DIRECTORY', 'GIT_ALTERNATE_OBJECT_DIRECTORIES']:
        environment.pop(key, None)
    return environment


def git(repo: Path, *args, input_bytes=None):
    result = subprocess.run(['git', *args], cwd=repo, env=clean_environment(),
                            input=input_bytes, capture_output=True, check=True)
    return result.stdout


def digest(path: Path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        while block := stream.read(1 << 20):
            h.update(block)
    return h.hexdigest()


def pointer(parts):
    return '/' + '/'.join(str(part).replace('~', '~0').replace('/', '~1') for part in parts)


def walk_values(value, path=()):
    if isinstance(value, dict):
        for key, item in value.items():
            yield from walk_values(item, path + (key,))
    elif isinstance(value, list):
        for index, item in enumerate(value):
            yield from walk_values(item, path + (index,))
    elif isinstance(value, str):
        yield path, value


def object_types(repo, identities):
    values = sorted(identities)
    result = git(repo, 'cat-file', '--batch-check=%(objectname) %(objecttype) %(objectsize)',
                 input_bytes=('\n'.join(values) + '\n').encode()).decode().splitlines()
    out = {}
    for requested, row in zip(values, result):
        pieces = row.split()
        out[requested] = {'type': pieces[1], 'bytes': int(pieces[2]) if len(pieces) == 3 else None}
    return out


def commit_headers(repo, identities):
    if not identities:
        return {}
    payload = git(repo, 'cat-file', '--batch', input_bytes=('\n'.join(identities) + '\n').encode())
    offset = 0
    result = {}
    for expected in identities:
        end = payload.index(b'\n', offset)
        header = payload[offset:end].decode().split()
        assert header[0] == expected and header[1] == 'commit'
        size = int(header[2])
        value = payload[end + 1:end + 1 + size].decode(errors='replace')
        offset = end + 1 + size + 1
        headers, _, message = value.partition('\n\n')
        lines = headers.splitlines()
        result[expected] = {'tree': next(line[5:] for line in lines if line.startswith('tree ')),
                            'parents': [line[7:] for line in lines if line.startswith('parent ')],
                            'subject': message.splitlines()[0] if message else ''}
    return result


def deduplicate_occurrences(rows):
    """Retain all receipt locations while sharing repeated context fields."""
    grouped = {}
    for row in rows:
        key = (row['pointer'], row.get('key'), row.get('kind'))
        value = grouped.setdefault(key, {'pointer': row['pointer'], 'receipts': []})
        if 'key' in row:
            value['key'] = row['key']
        if 'kind' in row:
            value['kind'] = row['kind']
        if row['receipt'] not in value['receipts']:
            value['receipts'].append(row['receipt'])
    return list(grouped.values())


def inventory(workspace: Path, repo: Path):
    occurrences, source_hashes, state_hashes, receipts, skipped = {}, {}, {}, [], []
    input_declarations, input_payloads, authenticated_inputs = {}, [], {}
    input_index_path = workspace / AUTHENTICATED_INPUT_INDEX
    if input_index_path.exists():
        assert digest(input_index_path) == AUTHENTICATED_INPUT_INDEX_SHA256, 'unrecognized authenticated source-input index'
        input_index = json.loads(input_index_path.read_bytes())
        assert input_index['schema'] == 'cybersand.006c.complete-executed-source-index.v1'
        authenticated_inputs = {row['path']: row for row in input_index['members'] if row.get('retained')}
    for root_name in RECEIPT_ROOTS:
        root = workspace / root_name
        for path in sorted(root.rglob('*.json')):
            relative = path.relative_to(workspace).as_posix()
            if SKIP_PARTS.intersection(path.relative_to(root).parts) or not path.is_file():
                continue
            before = path.stat()
            if before.st_size > 64 * 1024 * 1024:
                skipped.append({'path': relative, 'reason': 'receipt exceeds explicit64MiB read budget'})
                continue
            raw = path.read_bytes()
            after = path.stat()
            if (before.st_size, before.st_mtime_ns) != (after.st_size, after.st_mtime_ns):
                skipped.append({'path': relative, 'reason': 'active receipt changed while read; refresh after completion'})
                continue
            try:
                data = json.loads(raw)
            except (ValueError, UnicodeError) as error:
                skipped.append({'path': relative, 'reason': 'incomplete/unrecognized JSON: ' + str(error)[:160]})
                continue
            raw_sha256 = hashlib.sha256(raw).hexdigest()
            source_input_role = None
            if relative.startswith(AUTHENTICATED_INPUT_PREFIX):
                git_path = relative.removeprefix(AUTHENTICATED_INPUT_PREFIX)
                expected_input = authenticated_inputs[git_path]
                assert expected_input['type'] == '0' and expected_input['bytes'] == len(raw)
                assert expected_input['sha256'] == raw_sha256, 'authenticated source-input bytes changed: ' + relative
                source_input_role = 'consumed_compiled_runtime_provenance' if git_path in COMPILED_PROVENANCE_INPUTS else 'authenticated_source_or_configuration_payload'
                input_payloads.append({'path': relative, 'git_path': git_path, 'bytes': len(raw), 'sha256': raw_sha256,
                    'role': source_input_role, 'authenticated_index_sha256': AUTHENTICATED_INPUT_INDEX_SHA256})
            receipts.append({'path': relative, 'bytes': len(raw), 'sha256': raw_sha256,
                             'role': source_input_role or 'mission_evidence_or_review_receipt'})
            for parts, value in walk_values(data):
                for identity in sorted(set(HEX40.findall(value))):
                    occurrences.setdefault(identity, []).append({'receipt': relative, 'pointer': pointer(parts),
                        'kind': 'exact_scalar' if value == identity else 'embedded_text_reference'})
                if HEX64.fullmatch(value) and any(str(part) in SOURCE_KEYS for part in parts):
                    if source_input_role == 'authenticated_source_or_configuration_payload':
                        # The original source tar contains fixture/configuration
                        # JSONs. Their nested historical/reference declarations
                        # are not new006C execution receipts. Preserve them as
                        # declarations; the source-file bytes remain authenticated
                        # against the exact original tar+Git index. Genuine
                        # compiled native/Rapier provenance is explicitly exempt.
                        input_declarations.setdefault(value, []).append({'receipt': relative,
                            'pointer': pointer(parts), 'key': str(parts[-1]) if parts else ''})
                        continue
                    parent = data
                    for part in parts[:-1]:
                        parent = parent[part]
                    # The original flagship fixture uses source_sha256 for its
                    # native material input state, not for executed source code.
                    # Preserve those distinct identities instead of pretending
                    # they are missing files or silently dropping unknown keys.
                    is_architecture_state = (parts and parts[-1] == 'source_sha256'
                        and '/architecture-context/architecture/collaborative/flagships/' in relative
                        and relative.endswith('-previews.json') and isinstance(parent, dict)
                        and {'stage_id', 'preview_sha256', 'projected_sha256', 'budget', 'module_contacts'} <= parent.keys())
                    selected = state_hashes if is_architecture_state else source_hashes
                    selected.setdefault(value, []).append({'receipt': relative, 'pointer': pointer(parts),
                                                            'key': str(parts[-1]) if parts else ''})
    # The same proven preview-state digest is copied into the original native
    # session/workflow receipts. Move only those corroborated occurrences; a
    # matching value in a source-file table remains a source-file obligation.
    for identity in state_hashes:
        retained = []
        for row in source_hashes.get(identity, []):
            copied_state = (row.get('key') == 'source_sha256'
                and '/architecture-context/architecture/collaborative/flagships/' in row['receipt']
                and row['receipt'].endswith(('-session.json', '-workflow.json')))
            if copied_state:
                state_hashes[identity].append(row)
            else:
                retained.append(row)
        if identity in source_hashes:
            if retained:
                source_hashes[identity] = retained
            else:
                del source_hashes[identity]
    worktrees = []
    for paragraph in git(repo, 'worktree', 'list', '--porcelain').decode().strip().split('\n\n'):
        rows = dict(line.split(' ', 1) for line in paragraph.splitlines() if ' ' in line)
        if 'HEAD' in rows:
            worktrees.append({'path': rows['worktree'], 'head': rows['HEAD'], 'branch': rows.get('branch')})
            occurrences.setdefault(rows['HEAD'], []).append({'receipt': '<live-local-worktree>',
                'pointer': rows['worktree'], 'kind': 'local_lane_or_application_head'})
    for identity, role in REQUIRED_COMMITS.items():
        occurrences.setdefault(identity, []).append({'receipt': '<required-measured-source>',
                                                    'pointer': role, 'kind': 'required_commit'})
    typed = object_types(repo, occurrences)
    headers = commit_headers(repo, sorted(key for key, value in typed.items() if value['type'] == 'commit'))
    commits = []
    noncommits = []
    for identity in sorted(occurrences):
        row = {'object': identity, **typed[identity], 'occurrences': deduplicate_occurrences(occurrences[identity])}
        if typed[identity]['type'] == 'commit':
            row.update(headers[identity])
            # Historical intake references can predate the shallow B boundary.
            # They are external provenance, not additional measured006C heads.
            ancestry = subprocess.run(['git', 'merge-base', '--is-ancestor', BASE, identity], cwd=repo,
                env=clean_environment(), capture_output=True)
            assert ancestry.returncode in (0, 1), ancestry.stderr.decode()
            row['descends_from_baseline'] = ancestry.returncode == 0
            row['bundle_target'] = row['descends_from_baseline'] and identity != BASE
            row['proposed_ref'] = 'refs/006c-recovery/commits/' + identity if row['bundle_target'] else None
            row['role'] = REQUIRED_COMMITS.get(identity, 'referenced/local commit; inspect receipt role before interpreting as an executed application')
            commits.append(row)
        else:
            noncommits.append(row)
    extras = []
    for directory in EXTRA_SOURCE_DIRECTORIES:
        for path in sorted((workspace / directory).rglob('*')):
            if path.is_file() and not SKIP_PARTS.intersection(path.parts):
                extras.append({'path': path.relative_to(workspace).as_posix(), 'bytes': path.stat().st_size,
                               'sha256': digest(path), 'role': 'recovery source/provenance only; never an integrated application commit'})
    return {'schema': 'cybersand.006c.recovery-source-inventory.v1',
            'mode': 'read-only inventory; no refs, Git objects, archives or parent files changed',
            'workspace': str(workspace), 'repo': str(repo), 'baseline': BASE, 'baseline_tree': BASE_TREE,
            'shallow_repository': git(repo, 'rev-parse', '--is-shallow-repository').decode().strip() == 'true',
            'worktrees': worktrees, 'receipts': receipts, 'skipped_receipts': skipped,
            'commits': commits, 'noncommit_or_missing_references': noncommits,
            'required_commit_failures': [key for key in REQUIRED_COMMITS if typed[key]['type'] != 'commit'],
            'source_sha256': [{'sha256': key, 'occurrences': deduplicate_occurrences(source_hashes[key])}
                              for key in sorted(source_hashes)],
            'authenticated_source_input_payloads': input_payloads,
            'source_input_reference_declarations': [{'sha256': key,
                'classification': 'declaration inside exact authenticated source/configuration payload; not a new mission execution receipt',
                'occurrences': deduplicate_occurrences(input_declarations[key])} for key in sorted(input_declarations)],
            'source_input_role_boundary': {'prefix': AUTHENTICATED_INPUT_PREFIX,
                'index': AUTHENTICATED_INPUT_INDEX, 'index_sha256': AUTHENTICATED_INPUT_INDEX_SHA256,
                'compiled_runtime_provenance_inputs_still_required': sorted(COMPILED_PROVENANCE_INPUTS),
                'actual_original_qualification_and_mission_reader_receipts_unfiltered': True},
            'derived_native_state_sha256': [{'sha256': key,
                'classification': 'original architecture flagship preview native material-input state; not executable source bytes',
                'proof_source': 'godot/tests/test_architecture_flagships_native.gd and godot/scripts/batch_lab/architecture_stage_plan.gd at B',
                'occurrences': deduplicate_occurrences(state_hashes[key])} for key in sorted(state_hashes)],
            'extra_source_payloads': extras,
            'notes': ['Embedded intake references include historical and external identities; they are not all measured006C commits.',
                      'All locally present B-descendant referenced commits are proposed for preservation to avoid relying on squash ancestry.',
                      'Pre-B historical source identities are recorded as provenance; bundling their unrelated shallow histories is outside this B-prerequisite donor closure.',
                      'Final selected application head remains a separate exact builder argument after qualification.',
                      'Live receipt files require a final inventory refresh after all experiments have ended.']}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--workspace', type=Path, required=True)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    report = inventory(args.workspace.resolve(), args.repo.resolve())
    args.output.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'output': str(args.output), 'receipts': len(report['receipts']),
                      'commits': len(report['commits']), 'other_refs': len(report['noncommit_or_missing_references']),
                      'source_sha256': len(report['source_sha256']), 'extra_source_payloads': len(report['extra_source_payloads']),
                      'required_commit_failures': report['required_commit_failures'],
                      'skipped_receipts': report['skipped_receipts']}, indent=2))
