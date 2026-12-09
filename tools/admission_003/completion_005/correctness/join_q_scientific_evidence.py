#!/usr/bin/env python3
"""Join authenticated original P/Q executions; never rewrite scientific results."""
from __future__ import annotations

import argparse
import ast
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

P = '4ef3b80abec9ffb29186467ba11258abb538ef3b'
Q = '3be9720fdae430086f5cc2b96c4241f6fa57e5d5'
COMPILED = '5feaf97c9bde0525b360bbb3f25a978d75aaddc6'
BASE = '018bd09503d7f079ddac52e225c2f7daf8d678bf'
ARCHIVES = {
    'P': (48196970945, 147939192408, 16234827446, 1216850,
          '7089a4592d4d4b926f1612a60a541a289773cc022cd12b065364aa499149cbeb'),
    'Q': (48309897539, 148323978248, 16289225688, 1217401,
          '2392e04033ec67160d2d9d0c01a8c7f88df03b2fc595515d27eb4363c853c4b9'),
}
OLD_POLICY = '4b7922ad7badb443556d82ea0c624c259da7b75e85f92f87cdab216f95cab53a'
NEW_POLICY = 'a278664c10302a61f6b564344ef36e085a8ccdc77e4907e40629d9af4e9cccb8'
NATIVE_SUFFIXES = {'.c', '.cc', '.cpp', '.cxx', '.h', '.hh', '.hpp', '.hxx', '.inc', '.inl', '.tpp'}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def document(path):
    return json.loads(path.read_bytes())


def git(repo, *args):
    return subprocess.check_output(['git', '-C', str(repo), *args])


def inventory(repo, commit, scopes):
    paths = git(repo, 'ls-tree', '-r', '--name-only', commit, '--', *scopes).decode().splitlines()
    requests = ''.join(commit + ':' + path + '\n' for path in paths).encode()
    result = subprocess.run(['git', '-C', str(repo), 'cat-file', '--batch'], input=requests,
                            stdout=subprocess.PIPE, check=True).stdout
    offset = 0
    files = {}
    for path in paths:
        end = result.index(b'\n', offset)
        header = result[offset:end].split()
        require(len(header) == 3 and header[1] == b'blob', 'Missing exact source blob: ' + path)
        size = int(header[2]); offset = end + 1
        data = result[offset:offset + size]; offset += size + 1
        files[path] = {'git_blob': header[0].decode(), 'bytes': size, 'sha256': sha(data)}
    require(offset == len(result), 'Unexpected source batch bytes')
    return files


def authenticate_archive(root, label):
    run, job, artifact, size, digest = ARCHIVES[label]
    archive = root / (label + '-wave-default-off-pair.zip')
    folder = root / (label + '-wave-default-off-pair')
    require(archive.stat().st_size == size and sha(archive.read_bytes()) == digest,
            'Original provider archive identity differs: ' + label)
    members = {}
    with zipfile.ZipFile(archive) as source:
        for entry in source.infolist():
            if entry.is_dir():
                continue
            path = Path(entry.filename)
            require(not path.is_absolute() and '..' not in path.parts and entry.filename not in members,
                    'Unsafe or duplicate original archive member')
            data = source.read(entry)
            require((folder / path).read_bytes() == data, 'Extracted original member differs')
            members[entry.filename] = {'bytes': len(data), 'sha256': sha(data)}
    require(len(members) == 161, 'Original archive member population differs')
    return folder / 'campaign', {'run': run, 'attempt': 1, 'job': job, 'artifact': artifact,
                                'archive_bytes': size, 'archive_sha256': digest, 'members': members}


def protected(result):
    # Only measurements of host speed/memory are excluded from source equivalence.
    return {key: value for key, value in result.items() if key not in ('timing', 'peak_rss_bytes')}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    inventories = {label: inventory(args.repo, source, ['native/include', 'native/src', 'godot/native_extension'])
                   for label, source in [('P', P), ('Q', Q), ('compiled', COMPILED)]}
    native = {label: {path: fact for path, fact in values.items() if Path(path).suffix in NATIVE_SUFFIXES}
              for label, values in inventories.items()}
    require(native['P'] == native['Q'] == native['compiled'] and len(native['Q']) == 153,
            'Complete native compiled-source frontier is not byte-identical')
    scope_reader = git(args.repo, 'show', Q + ':tools/cumulative_runtime_preflight/custody.py')
    scope_ast = ast.parse(scope_reader)
    scopes = next(ast.literal_eval(node.value) for node in scope_ast.body
                  if isinstance(node, ast.Assign) and any(isinstance(target, ast.Name) and target.id == 'SCOPES' for target in node.targets))
    complete = {label: inventory(args.repo, source, scopes) for label, source in [('P', P), ('Q', Q), ('compiled', COMPILED)]}
    require(complete['P'] == complete['Q'] == complete['compiled'] and len(complete['Q']) == 163, 'Complete original 163-input native custody differs')
    build_paths = sorted(document(args.repo / 'godot/addons/cybersand_native/runtime-provenance.json')['build_record']['build_inputs'])
    build_inputs = {label: inventory(args.repo, source, build_paths) for label, source in [('P', P), ('Q', Q), ('compiled', COMPILED)]}
    require(build_inputs['P'] == build_inputs['Q'] == build_inputs['compiled'], 'Native build tools changed')
    scientific = {label: inventory(args.repo, source, ['materials/catalogue', 'tools/material_catalogue',
                  'docs/reference/liquid-solver-capability-matrix.json', 'native/tests/test_wave_spill.cpp',
                  'native/bench/wave_default_off_pair.cpp', 'tools/wave_mt/run_default_off_pair.py',
                  '.github/workflows/wave-flow.yml']) for label, source in [('P', P), ('Q', Q)]}
    reader_paths = {'tools/material_catalogue/botanical_optimizations.py', 'tools/material_catalogue/test_botanical_optimizations.py'}
    differences = {path for path in set(scientific['P']) | set(scientific['Q']) if scientific['P'].get(path) != scientific['Q'].get(path)}
    require(differences == reader_paths, 'Unreviewed catalogue, policy, fixture or workflow source changed')
    reader_differences = {path: {'P': scientific['P'].pop(path), 'Q': scientific['Q'].pop(path)} for path in sorted(reader_paths)}
    require(scientific['P'] == scientific['Q'], 'Relevant scientific source changed outside shader-admission readers')
    campaigns = {}; custody = {}; metadata = {}; rows = {}
    configurations = [{'repeat': repeat, 'size': size, 'scene': scene, 'workers': workers,
                       'warm': 240 if scene == 'idle' else 30, 'ticks': 180}
                      for repeat in range(3)
                      for size, scene in [(256, 'dam'), (1024, 'dam'), (2048, 'sparse'), (2048, 'idle')]
                      for workers in [1, 4]]
    for label, source in [('P', P), ('Q', Q)]:
        campaigns[label], custody[label] = authenticate_archive(args.evidence, label)
        folder = campaigns[label]; meta = document(folder / 'metadata.json'); metadata[label] = meta
        require(meta['inputs_before'] == meta['inputs_after'], 'Original execution source changed')
        require({arm: value['sha256'] for arm, value in meta['executables'].items()} == meta['executables_after'], 'Original executable changed during execution')
        require(meta['inputs_before']['candidate']['commit'] == source and
                meta['inputs_before']['candidate']['tree'] == git(args.repo, 'rev-parse', source + '^{tree}').decode().strip(),
                'Original tested application source/tree differs')
        for arm, commit in [('baseline', BASE), ('candidate', source)]:
            expected = inventory(args.repo, commit, ['native/include', 'native/src'])
            require({path: fact['sha256'] for path, fact in expected.items()} == meta['inputs_before'][arm]['files'],
                    'Original complete native input set differs from Git')
            require(sha((folder / arm).read_bytes()) == meta['executables'][arm]['sha256'],
                    'Original executable identity differs')
        original = [json.loads(line) for line in (folder / 'runs.jsonl').read_bytes().splitlines()]
        require(len(original) == 48, 'Original process population differs')
        for index, row in enumerate(original):
            config = configurations[index // 2]
            arms = ('baseline', 'candidate') if config['repeat'] % 2 == 0 else ('candidate', 'baseline')
            require(row['configuration'] == config and row['arm'] == arms[index % 2],
                    'Original registered configuration or alternating order differs')
            require(row['returncode'] == 0 and row['status'] == 'PASS' and row['error'] == '',
                    'Original process did not naturally succeed')
            require(row['result'] == json.loads(row['stdout']) and
                    row['executable_sha256'] == meta['executables'][row['arm']]['sha256'],
                    'Original result or process executable identity differs')
            require(len(row['result']['timing']['tick_ns']) == config['ticks'], 'Measured tick population differs')
        summary = document(folder / 'summary.json')
        require(meta['status'] == summary['status'] == 'failed' and len(summary['errors']) == 24 and
                all('policy_hash' in error for error in summary['errors']), 'Original adverse evidence is absent')
        rows[label] = original
    require(metadata['P']['compiler'] == metadata['Q']['compiler'] and
            metadata['P']['inputs_before']['compiler_sha256'] == metadata['Q']['inputs_before']['compiler_sha256'],
            'Original compiler identity differs')
    require(metadata['P']['inputs_before']['apparatus'] == metadata['Q']['inputs_before']['apparatus'],
            'Original process apparatus differs')
    require(metadata['P']['executables'] == metadata['Q']['executables'], 'P/Q original binary identities differ')
    joins = []
    for index, (left, right) in enumerate(zip(rows['P'], rows['Q'], strict=True)):
        require(left['arm'] == right['arm'] and left['configuration'] == right['configuration'] and
                protected(left['result']) == protected(right['result']), 'P/Q protected process result differs')
        joins.append({'process_index': index, 'arm': right['arm'], 'configuration': right['configuration'],
                      'protected_result_sha256': sha(json.dumps(protected(right['result']), sort_keys=True,
                                                               separators=(',', ':')).encode())})
    affected = []
    for index, config in enumerate(configurations):
        pair = {row['arm']: row['result'] for row in rows['Q'][2 * index:2 * index + 2]}
        left, right = pair['baseline'], pair['candidate']
        require(left['policy_hash'] == OLD_POLICY and right['policy_hash'] == NEW_POLICY, 'Policy domain differs')
        for key in protected(left):
            if key not in ('policy_hash', 'checkpoints'):
                require(left[key] == right[key], 'Different physical work: ' + key)
        checkpoints = {}
        for stage in ('start', 'warm', 'final'):
            a, b = left['checkpoints'][stage], right['checkpoints'][stage]
            require(a['physical_hash'] != b['physical_hash'], 'Expected original adverse physical identity absent')
            require({k: v for k, v in a.items() if k != 'physical_hash'} ==
                    {k: v for k, v in b.items() if k != 'physical_hash'}, 'Protected checkpoint field differs')
            checkpoints[stage] = {'historical_physical_hash': a['physical_hash'], 'Q_physical_hash': b['physical_hash']}
        affected.append({'configuration': config, 'historical_policy_hash': OLD_POLICY,
                         'Q_policy_hash': NEW_POLICY, 'checkpoints': checkpoints})
    decision = document(args.evidence / 'science-recovery/authenticated-original/evidence/native-science/scientific-spill-decision.json')
    require(len(decision['expected_identities']) == 16 and decision['source'] == P and
            decision['acceptance_changes_implemented'] is False, 'Historical causal decision identity differs')
    result = {'schema': 'cybersand.completion005.q-scientific-source-join.v1',
              'status': 'PASS exact-source and original-result join only; scientific acceptance HOLD',
              'P': {'commit': P, 'tree': git(args.repo, 'rev-parse', P + '^{tree}').decode().strip()},
              'Q': {'commit': Q, 'tree': git(args.repo, 'rev-parse', Q + '^{tree}').decode().strip()},
              'compiled_native_source': COMPILED, 'complete_native_custody_scopes': scopes,
              'complete_native_custody_inputs': complete['Q'], 'native_custody_reader_sha256': sha(scope_reader),
              'complete_native_inputs': native['Q'], 'native_build_inputs': build_inputs['Q'],
              'identical_scientific_source_files': scientific['Q'],
              'separately_reviewed_shader_admission_reader_changes': reader_differences, 'original_artifact_custody': custody,
              'same_GCC13_binaries': metadata['Q']['executables'], 'compiler': metadata['Q']['compiler'],
              'same_arm_protected_results': joins, 'excluded_host_measurements': ['timing', 'peak_rss_bytes'],
              'affected_dated_equalities': affected, 'affected_spill_pins': decision['expected_identities'],
              'causal_proof_reused_from_P': {'paired_spill_states': 5296, 'spill_pins': 16,
                                          'dated_checkpoint_pairs': 72, 'raw_files': 112},
              'source_transfer_basis': 'All 163 original native-custody inputs, including 153 native source/header inputs, and relevant catalogue/fixture inputs exact; original P/Q executables and all 48 protected original results byte/value-identical.',
              'original_spill_status': '45 checks passed and 2 failed out of 47; overall FAIL; sixteen actual current terminal physical pins differ',
              'original_Q_dated_status': 'FAIL 24/24; all 24 policy equalities and 72 physical-hash equalities differ',
              'owner_authorization_applied': False, 'production_policy_or_goldens_changed': False,
              'scope': 'Only the enumerated historical-domain equalities at Q. No automatic future-source transfer, no numerical tolerance change, no unrelated scientific or physical acceptance.'}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'status': result['status'], 'native_inputs': len(native['Q']), 'complete_original_native_custody_inputs': len(complete['Q']),
                      'scientific_files': len(scientific['Q']), 'original_processes_joined': len(joins),
                      'dated_pairs': len(affected), 'output_sha256': sha(args.output.read_bytes())}, indent=2))


if __name__ == '__main__':
    main()
