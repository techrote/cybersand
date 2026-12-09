#!/usr/bin/env python3
"""Authenticate the bounded owner decision at one exact successor source.

This is an input/result equivalence join, not a claim that historical failed
comparisons passed or that new native processes ran at the successor source.
Every original artifact, result and production identity remains unchanged.
"""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
from pathlib import Path
import subprocess

import join_q_scientific_evidence as original

TARGET = '927cc44c46c9cfacd5017806d0f2bb51ea079a15'
TREE = 'd0a089b2f2d914bfb599963705f94f2f4524bb14'
AUTH_SOURCE = 'd5d9ce6ffd53957f71bff2ee89a31c9913740039'
Q_JOIN_SHA = '04cbdb6faeafd44582d68e4f0c169d71435e84acb88d55ad7ce0ab6145599365'
AUTH_SHA = '56ef08b2cbf5f0ed952dec108b139e06d3bd6eca847596e2d8611b6f64d3d1d2'
REPLAY_SHA = '5492835d8db88ff70c8b7cf686f655ad95fa07b34292c7a4baa5286fdc29a859'
DIRECTORY = 'tools/admission_003/completion_005/correctness/'
SCIENTIFIC_SCOPES = (
    'native', 'materials/catalogue', 'tools/material_catalogue', 'tools/wave_mt',
    'docs/reference/liquid-solver-capability-matrix.json', '.github/workflows/wave-flow.yml',
)
READERS = (
    'tools/material_catalogue/botanical_optimizations.py',
    'tools/material_catalogue/test_botanical_optimizations.py',
)
RUNTIME_FRONTIER = (
    'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll',
    'godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so',
    'godot/addons/cybersand_native/runtime-provenance.json',
    'godot/addons/cybersand_native/runtime-provenance.linux.json',
    'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll',
    'godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so',
    'godot/addons/godot-rapier2d/runtime-provenance.windows.json',
    'godot/addons/godot-rapier2d/runtime-provenance.linux.json',
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def encoded(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), allow_nan=False).encode()


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args], timeout=300)


def sealed_record(root, name, digest):
    data = git(root, 'show', AUTH_SOURCE + ':' + DIRECTORY + name)
    require(sha(data) == digest, 'Published scientific record differs: ' + name)
    return json.loads(data)


def exact_inputs(expected, observed, label):
    require(observed == expected, 'Scientific input population or bytes differ: ' + label)


def tree_inventory(root, source, scopes):
    values = {}
    for row in git(root, 'ls-tree', '-r', '-z', source, '--', *scopes).split(b'\0'):
        if not row:
            continue
        meta, path = row.split(b'\t', 1)
        mode, kind, blob = meta.decode().split()
        path = path.decode()
        require(kind == 'blob' and mode in ('100644', '100755') and path not in values,
                'Unsupported or duplicate scientific tree input')
        values[path] = {'mode': mode, 'git_blob': blob}
    require(values, 'Empty scientific tree inventory')
    return values


def verify_results(rows, expected, metadata):
    require(len(rows) == len(expected) == 48, 'Original process population differs')
    result = []
    for index, (row, bound) in enumerate(zip(rows, expected, strict=True)):
        require(row['status'] == 'PASS' and row['returncode'] == 0 and row['error'] == ''
                and row['result'] == json.loads(row['stdout']), 'Original process outcome changed')
        require(row['arm'] == bound['arm'] and row['configuration'] == bound['configuration']
                and bound['process_index'] == index, 'Original work configuration or order differs')
        digest = sha(encoded(original.protected(row['result'])))
        require(digest == bound['protected_result_sha256'], 'Original protected physical result differs')
        require(row['executable_sha256'] == metadata['executables'][row['arm']]['sha256'],
                'Original result executable differs')
        result.append({'process_index': index, 'arm': row['arm'], 'configuration': row['configuration'],
                       'protected_result_sha256': digest})
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    root = args.repo.resolve()
    require(git(root, 'rev-parse', TARGET + '^{tree}').decode().strip() == TREE,
            'Exact successor source/tree differs')
    git(root, 'merge-base', '--is-ancestor', original.Q, TARGET)
    joined = sealed_record(root, 'Q-scientific-source-join.json', Q_JOIN_SHA)
    authorization = sealed_record(root, 'SCIENTIFIC-OWNER-AUTHORIZATION.json', AUTH_SHA)
    replay = sealed_record(root, 'scientific-independent-replay.json', REPLAY_SHA)
    require(authorization['source'] == joined['Q']
            and authorization['Q_source_join_sha256'] == Q_JOIN_SHA
            and authorization['independent_replay_sha256'] == REPLAY_SHA
            and authorization['owner_reply_literal'] == "If that's a good and sensible thing to approve then then sure."
            and authorization['scope'] == {'disabled_spill_terminal_pins': 12, 'stream_draw_zero_terminal_pins': 4,
                'dated_default_off_policy_equalities': 24, 'dated_checkpoint_physical_hash_equalities': 72}
            and not any(authorization[key] for key in ('rendering_approval', 'physical_windows_approval',
                                                       'merge_approval', 'production_or_goldens_changed')),
            'Owner decision identity or literal scope differs')
    custody_reader = git(root, 'show', TARGET + ':tools/cumulative_runtime_preflight/custody.py')
    require(sha(custody_reader) == joined['native_custody_reader_sha256'], 'Original custody reader changed')
    parsed = ast.parse(custody_reader)
    scopes = next(ast.literal_eval(node.value) for node in parsed.body if isinstance(node, ast.Assign)
                  and any(isinstance(target, ast.Name) and target.id == 'SCOPES' for target in node.targets))
    require(list(scopes) == joined['complete_native_custody_scopes'], 'Original compiled-input scope changed')
    native = original.inventory(root, TARGET, scopes)
    exact_inputs(joined['complete_native_custody_inputs'], native, 'all original 163 compiled/build inputs')
    require(len(native) == 163, 'Native compiled/build input count differs')
    scientific = original.inventory(root, TARGET, list(joined['identical_scientific_source_files']))
    exact_inputs(joined['identical_scientific_source_files'], scientific, 'all original 85 scientific source inputs')
    expanded = {label: tree_inventory(root, source, SCIENTIFIC_SCOPES)
                for label, source in [('Q', original.Q), ('successor', TARGET)]}
    changed = {path for path in set(expanded['Q']) | set(expanded['successor'])
               if expanded['Q'].get(path) != expanded['successor'].get(path)}
    require(changed == set(READERS), 'Unreviewed additional native, catalogue, fixture or science apparatus changed')
    readers = {path: {'Q': expanded['Q'][path], 'successor': expanded['successor'][path],
                     'scope': 'Exact reviewed native-GL shader hash admission and its tests; not a native/scientific input'}
               for path in READERS}
    for path in READERS:
        del expanded['Q'][path]
        del expanded['successor'][path]
    exact_inputs(expanded['Q'], expanded['successor'], 'complete expanded native/catalogue/scientific tree')
    runtime = {label: original.inventory(root, source, RUNTIME_FRONTIER)
               for label, source in [('Q', original.Q), ('successor', TARGET)]}
    require(len(runtime['Q']) == 8, 'Original publication frontier differs')
    exact_inputs(runtime['Q'], runtime['successor'], 'original eight-path published runtime frontier')
    build = original.inventory(root, TARGET, list(joined['native_build_inputs']))
    exact_inputs(joined['native_build_inputs'], build, 'original native build inputs')

    results = {}; artifacts = {}
    for label, source in [('P', original.P), ('Q', original.Q)]:
        campaign, artifacts[label] = original.authenticate_archive(args.evidence, label)
        exact_inputs(joined['original_artifact_custody'][label], artifacts[label], 'original ' + label + ' archive/members')
        metadata = json.loads((campaign / 'metadata.json').read_bytes())
        require(metadata['inputs_before'] == metadata['inputs_after']
                and metadata['inputs_before']['candidate']['commit'] == source,
                'Original before/after process source seal differs')
        require(metadata['executables'] == joined['same_GCC13_binaries'], 'Original binary identity differs')
        for arm in ('baseline', 'candidate'):
            require(sha((campaign / arm).read_bytes()) == metadata['executables'][arm]['sha256']
                    == metadata['executables_after'][arm], 'Original executable bytes differ')
        summary = json.loads((campaign / 'summary.json').read_bytes())
        require(metadata['status'] == summary['status'] == 'failed' and len(summary['errors']) == 24
                and all('policy_hash' in item for item in summary['errors']), 'Original failures lost')
        rows = [json.loads(line) for line in (campaign / 'runs.jsonl').read_bytes().splitlines()]
        results[label] = verify_results(rows, joined['same_arm_protected_results'], metadata)
    require(results['P'] == results['Q'], 'Historical exact P/Q protected result join changed')

    report = {'schema': 'cybersand.completion005.successor-scientific-source-result-join.v1',
        'status': 'PASS exact successor applicability join under recorded bounded owner authorization',
        'successor': {'commit': TARGET, 'tree': TREE}, 'tested_original_sources': {'P': joined['P'], 'Q': joined['Q']},
        'source_transfer_is_automatic': False, 'new_successor_process_execution_claimed': False,
        'method': 'Exact unchanged original compiled/build/scientific inputs and published binary pointers; independently replayed all retained original P/Q protected process results. No historical trajectory rerun or result relabeling.',
        'authorization': {'published_commit': AUTH_SOURCE, 'sha256': AUTH_SHA,
                          'literal_reply': authorization['owner_reply_literal'], 'scope': authorization['scope'],
                          'applied_to_exact_successor_only': True},
        'authenticated_Q_join_sha256': Q_JOIN_SHA, 'authenticated_independent_replay_sha256': REPLAY_SHA,
        'complete_native_custody_inputs': native, 'native_build_inputs': build,
        'identical_scientific_inputs': scientific, 'expanded_identical_scientific_tree': expanded['successor'],
        'separately_reviewed_shader_admission_reader_changes': readers,
        'identical_original_runtime_frontier': runtime['successor'],
        'original_artifact_custody': artifacts, 'same_GCC13_binaries': joined['same_GCC13_binaries'],
        'same_arm_protected_results': results['Q'], 'excluded_host_measurements': ['timing', 'peak_rss_bytes'],
        'affected_spill_pins': joined['affected_spill_pins'], 'affected_dated_equalities': joined['affected_dated_equalities'],
        'original_spill_result': authorization['original_spill_result'],
        'original_dated_result': authorization['original_dated_result'],
        'historical_evidence_limitations': 'Historical generator binary/compiler digest remains unrecovered; first historical base capture lacked a prelaunch seal. Independently reproduced 16 pins and raw-byte causal replay remain the bounded documented evidence, without retroactive source sealing.',
        'production_policy_or_goldens_changed': False, 'rendering_approval': False,
        'physical_windows_approval': False, 'merge_approval': False,
        'scope': 'Only the enumerated 12+4 spill pins, 24 policy equalities and 72 checkpoint physical-hash equalities at this exact source. Every original failure and all other admission gates remain intact.'}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + '\n')
    print(json.dumps({'status': report['status'], 'source': TARGET, 'tree': TREE,
                      'compiled_inputs': len(native), 'scientific_inputs': len(scientific),
                      'expanded_inputs': len(expanded['successor']), 'runtime_paths': len(runtime['successor']),
                      'original_protected_results_joined': len(results['Q']),
                      'receipt_sha256': sha(args.output.read_bytes())}, indent=2))


if __name__ == '__main__':
    main()
