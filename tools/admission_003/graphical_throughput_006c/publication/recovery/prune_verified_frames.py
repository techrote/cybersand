#!/usr/bin/env python3
"""Execute only the parent's sealed forty-file duplicate-frame removal plan."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
from plan_verified_frame_duplicates import run
from verify_runtime_segment import digest


def execute(workspace, plan_path, expected_plan_sha256, output):
    assert digest(plan_path) == expected_plan_sha256
    original = json.loads(plan_path.read_text())
    assert original['state'] == 'VERIFIED_DUPLICATES_NO_DELETION' and original['read_only']
    assert original['selected_files'] == 40 and original['selected_bytes'] == 573855552
    assert not output.exists() and output.parent == workspace / 'publication-evidence'
    recheck_path = output.with_name(output.stem + '-preunlink-recheck.json')
    assert not recheck_path.exists()
    # Freshly rehash both sealed archives, all selected archived members and
    # all loose target bytes; repeat the saved persistence/identity joins.
    fresh = run(workspace, recheck_path)
    assert fresh['targets'] == original['targets']
    assert fresh['protected_non_rgba_files'] == original['protected_non_rgba_files']
    assert fresh['archive_sources'] == original['archive_sources']
    targets = fresh['targets']
    assert len({row['path'] for row in targets}) == 40
    result = {'schema': 'cybersand.006c.verified-frame-prune-completion.v1',
        'state': 'AUTHORIZED_EXACT_SCOPE_READY', 'plan': plan_path.relative_to(workspace).as_posix(),
        'plan_sha256': expected_plan_sha256, 'executed_source_sha256': digest(Path(__file__)),
        'preunlink_recheck': recheck_path.relative_to(workspace).as_posix(),
        'preunlink_recheck_sha256': digest(recheck_path), 'removed': [],
        'restore_map': [{'workspace_path': row['path'], 'nested_archive': row['archive'],
            'archive_member': row['archive_member'], 'bytes': row['bytes'], 'sha256': row['sha256']}
            for row in targets],
        'protected_non_rgba_files': fresh['protected_non_rgba_files'],
        'protected_state_material_source_logs_and_archives_untouched': False,
        'authorization_scope': 'Parent explicitly authorized exactly these40 previously saved+independently verified duplicate .rgba files; no broader deletion.'}
    output.write_text(json.dumps(result, indent=2) + '\n')
    for row in targets:
        path = workspace / row['path']
        assert path.suffix == '.rgba' and not path.is_symlink()
        assert path.resolve().is_relative_to(workspace / 'publication-evidence/source-bccb') or \
            path.resolve().is_relative_to(workspace / 'publication-evidence/body-bccb')
        state = path.stat()
        assert state.st_ino == row['inode'] and state.st_mtime_ns == row['mtime_ns'] and state.st_nlink == row['link_count']
        assert state.st_size == row['bytes'] and digest(path) == row['sha256']
        path.unlink()
        result['removed'].append(row)
        result['state'] = 'IN_PROGRESS'
        output.write_text(json.dumps(result, indent=2) + '\n')
    for row in fresh['protected_non_rgba_files']:
        state = (workspace / row['path']).stat()
        assert (state.st_size, state.st_ino, state.st_mtime_ns) == (row['bytes'], row['inode'], row['mtime_ns'])
    for row in fresh['archive_sources']:
        assert digest(workspace / row['archive']) == row['archive_sha256']
    assert all(not (workspace / row['path']).exists() for row in targets)
    result.update({'state': 'COMPLETED', 'removed_files': len(targets),
        'removed_duplicate_bytes': sum(row['bytes'] for row in targets),
        'all_target_bytes_retained_in_persisted_nested_archives': True,
        'protected_state_material_source_logs_and_archives_untouched': True,
        'restoration': 'For each restore_map row, stream only the named regular member from nested_archive to workspace_path, refuse overwrite, then verify exact bytes/SHA256. Every original file path is preserved in the map.'})
    output.write_text(json.dumps(result, indent=2) + '\n')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--workspace', type=Path, required=True)
    parser.add_argument('--plan', type=Path, required=True)
    parser.add_argument('--expected-plan-sha256', required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--execute-authorized-exact-plan', action='store_true', required=True)
    args = parser.parse_args()
    result = execute(args.workspace.resolve(), args.plan.resolve(), args.expected_plan_sha256, args.output.resolve())
    print(json.dumps({key: value for key, value in result.items() if key not in ['removed', 'restore_map', 'protected_non_rgba_files']}, indent=2))
