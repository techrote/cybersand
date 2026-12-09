#!/usr/bin/env python3
"""Join one published provenance-only successor to authenticated 927 evidence.

This reader grants no new process execution, backend, physical or merge credit.
The bounded scientific owner decision is applied only after a fresh exact-source
and protected-result join. Original failed scientific comparisons are retained.
"""
from __future__ import annotations
import argparse
import copy
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tempfile
import zipfile

import join_927_scientific_evidence as prior

SOURCE = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
PARENT = '927cc44c46c9cfacd5017806d0f2bb51ea079a15'
PARENT_TREE = 'd0a089b2f2d914bfb599963705f94f2f4524bb14'
SCIENCE_PUBLICATION = '0a722ff913df89eb0c691b7625b4e95c950aac1f'
SCIENCE_SHA = 'a594f07fabeb21ec4634679c52ce241d407c1ba1cff85f7f02b3769937c97c6f'
PALETTE_PUBLICATION = '70e08db5065af8c1d967b5aecbcb3ea517249b57'
PALETTE_SHA = 'e33fac0d5b9fb1fbf6361381de0c7d1fc9a1b19cba079fd0b789e41a5c13ba25'
DIRECTORY = 'tools/admission_003/completion_005/correctness/'
STAGE_RUN = 48430300069
STAGE_ARTIFACT = 16347166665
STAGE_BYTES = 1071784
STAGE_SHA = 'ffcf5c68fb5abf89e106190395c7ec51d8da199e7dbe046aabca0717fe9d9476'
PROVENANCE = {
 ('native', 'windows'): 'godot/addons/cybersand_native/runtime-provenance.json',
 ('native', 'linux'): 'godot/addons/cybersand_native/runtime-provenance.linux.json',
 ('backend', 'windows'): 'godot/addons/godot-rapier2d/runtime-provenance.windows.json',
 ('backend', 'linux'): 'godot/addons/godot-rapier2d/runtime-provenance.linux.json',
}
BUILD = {'native': '5feaf97c9bde0525b360bbb3f25a978d75aaddc6',
         'backend': 'ec3755372b78ab6929c86492b8e2a9eeeb3cfe52'}

require, sha, encoded, git = prior.require, prior.sha, prior.encoded, prior.git


def transition(before, after):
    changed = {p for p in set(before) | set(after) if before.get(p) != after.get(p)}
    require(set(before) == set(after) and changed == set(PROVENANCE.values()),
            'Successor changed more or fewer than the four reviewed provenance records')
    require({p: r for p, r in before.items() if p not in changed}
            == {p: r for p, r in after.items() if p not in changed},
            'An application, scientific, runtime or qualification input changed')
    return sorted(changed)


def provenance_delta(before, after, kind, platform):
    changes = {k for k in set(before) | set(after) if before.get(k) != after.get(k)}
    require(set(before) == set(after) and changes == {'application_qualification', 'preparation_frontier'},
            'Compiled identity or another protected provenance field changed')
    require(after['build_commit'] == after['source_commit'] == BUILD[kind]
            and after['platform'] == platform and after['owner_physical_acceptance'] is False
            and after['mainline_promotion'] is False and after['disposition'] == 'Draft/HOLD',
            'Compiled source or disposition changed')
    app = after['application_qualification']
    require(app['source'] == PARENT and app['tree'] == PARENT_TREE
            and app['complete'] is True and app['ok'] is True
            and app['complete_case_registry'] is True and app['immutable_project_unchanged'] is True
            and app['owner_physical_acceptance'] is False and app['actual_web_execution'] is False,
            'Actual prerequisite application identity or scope changed')
    require(after['preparation_frontier']['source'] == PARENT
            and after['preparation_frontier']['tree'] == PARENT_TREE
            and after['preparation_frontier']['qualified_source'] == PARENT,
            'Publication preparation source changed')
    artifact = app['original_artifact']
    require(artifact['workflow_run']['id'] == 48424158549
            and artifact['workflow_run']['head_sha'] == PARENT,
            'Selected application prerequisite source/run differs')
    return sorted(changes)


def adverse_controls(before_tree, after_tree, provenance_records):
    refused = {}
    def reject(label, operation):
        try:
            operation()
        except (ValueError, KeyError) as error:
            refused[label] = str(error)
        else:
            raise ValueError('Accepted adverse control: ' + label)
    native_path = next(p for p in before_tree if p.startswith('native/'))
    runtime_path = next(p for p in before_tree if p.endswith('.dll'))
    shader_path = 'godot/shaders/material_palette.gdshader'
    for label, path in [('changed_native', native_path), ('changed_runtime_pointer', runtime_path),
                        ('changed_shader', shader_path)]:
        require(path in before_tree, 'Adverse control must mutate an existing protected input')
        changed = copy.deepcopy(after_tree)
        changed[path] = {'mode': '100644', 'git_blob': '0' * 40}
        reject(label, lambda c=changed: transition(before_tree, c))
    changed = copy.deepcopy(after_tree); changed['unregistered-evidence'] = next(iter(changed.values()))
    reject('extra_path', lambda: transition(before_tree, changed))
    changed = copy.deepcopy(after_tree); del changed[native_path]
    reject('missing_path', lambda: transition(before_tree, changed))
    changed = copy.deepcopy(after_tree); p = next(iter(PROVENANCE.values())); changed[p] = before_tree[p]
    reject('missing_publication_record_change', lambda: transition(before_tree, changed))
    before, actual = provenance_records[('native', 'windows')]
    mutations = {
        'relabelled_build_source': lambda x: x.update(build_commit=SOURCE),
        'changed_runtime_hash': lambda x: x.update(sha256='0' * 64),
        'new_unregistered_provenance_field': lambda x: x.update(unregistered=True),
        'relabelled_application_source': lambda x: x['application_qualification'].update(source=SOURCE),
        'changed_application_tree': lambda x: x['application_qualification'].update(tree='0' * 40),
        'incomplete_application': lambda x: x['application_qualification'].update(complete=False),
        'physical_approval_inferred': lambda x: x.update(owner_physical_acceptance=True),
    }
    for label, mutation in mutations.items():
        bad = copy.deepcopy(actual); mutation(bad)
        reject(label, lambda b=bad: provenance_delta(before, b, 'native', 'windows'))
    return refused


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--stage-archive', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    root = args.repo.resolve()
    require(git(root, 'rev-parse', SOURCE + '^{tree}').decode().strip() == TREE
            and git(root, 'rev-parse', SOURCE + '^').decode().strip() == PARENT,
            'Exact B source/tree/parent differs')
    for filename in ('join_927_scientific_evidence.py', 'join_q_scientific_evidence.py'):
        require((root / DIRECTORY / filename).read_bytes()
                == git(root, 'show', SCIENCE_PUBLICATION + ':' + DIRECTORY + filename),
                'Prior scientific reproducer bytes differ')
    sealed = git(root, 'show', SCIENCE_PUBLICATION + ':' + DIRECTORY + '927-scientific-source-result-join.json')
    require(sha(sealed) == SCIENCE_SHA, 'Prior sealed scientific result differs')
    with tempfile.TemporaryDirectory(prefix='completion005-b-scientific-') as temporary:
        replay_path = Path(temporary) / '927-replay.json'
        subprocess.run([sys.executable, str(root / DIRECTORY / 'join_927_scientific_evidence.py'),
            '--repo', str(root), '--evidence', str(args.evidence), '--output', str(replay_path)],
            check=True, timeout=300, stdout=subprocess.PIPE)
        require(replay_path.read_bytes() == sealed, 'Fresh P/Q protected-result replay differs from sealed 927 join')
    previous = json.loads(sealed)
    before = prior.tree_inventory(root, PARENT, ())
    after = prior.tree_inventory(root, SOURCE, ())
    changed = transition(before, after)
    native = prior.original.inventory(root, SOURCE, list(previous['complete_native_custody_inputs']))
    science = prior.original.inventory(root, SOURCE, list(previous['identical_scientific_inputs']))
    expanded = prior.tree_inventory(root, SOURCE, prior.SCIENTIFIC_SCOPES)
    prior.exact_inputs(previous['complete_native_custody_inputs'], native, 'B all 163 compiled/build inputs')
    prior.exact_inputs(previous['identical_scientific_inputs'], science, 'B all 85 scientific inputs')
    prior.exact_inputs(prior.tree_inventory(root, PARENT, prior.SCIENTIFIC_SCOPES), expanded,
                       'B complete 481 scientific/custody tree including the two reviewed shader readers')
    require(len(native) == 163 and len(science) == 85 and len(expanded) == 481,
            'Scientific input population differs')

    archive = args.stage_archive.read_bytes()
    require(len(archive) == STAGE_BYTES and sha(archive) == STAGE_SHA, 'Original publication-stage archive differs')
    stage_members = []
    with zipfile.ZipFile(args.stage_archive) as z:
        names = [i.filename for i in z.infolist() if not i.is_dir()]
        require(len(names) == len(set(names)) == 19, 'Original closed stage member population differs')
        for member in z.infolist():
            if member.is_dir():
                continue
            p = PurePosixPath(member.filename)
            require(not p.is_absolute() and '..' not in p.parts and '\\' not in member.filename
                    and re.match(r'^[A-Za-z]:', member.filename) is None
                    and ((member.external_attr >> 16) & 0o170000) != 0o120000,
                    'Unsafe stage member')
            data = z.read(member)
            stage_members.append({'path': member.filename, 'bytes': len(data), 'sha256': sha(data)})
        stage = json.loads(z.read('result/stage.json'))
        request = json.loads(z.read('result/publication-tree.json'))
        require(stage['source'] == PARENT and stage['tree'] == PARENT_TREE
                and stage['disposition'] == 'Experimental / Draft / HOLD'
                and stage['publication_performed'] is False and stage['ref_mutation_performed'] is False,
                'Original stage source/disposition differs')
        require(stage['fresh_preflight']['run_id'] == 48424019297
                and stage['selected_application_scope']['run_id'] == 48424158549
                and all(stage[k]['attempt'] == 1 and stage[k]['source'] == PARENT
                        and stage[k]['literal_run_conclusion'] == 'success'
                        and stage[k]['overall_preflight_success'] is True
                        for k in ('fresh_preflight', 'selected_application_scope')),
                'Fresh or selected original prerequisite differs')
        require(request['expected_parent'] == PARENT and request['base_tree_sha'] == PARENT_TREE
                and request['repository_full_name'] == 'techrote/cybersand'
                and len(request['tree_elements']) == 8
                and {x['path'] for x in request['tree_elements']} == set(prior.RUNTIME_FRONTIER),
                'Original eight-path publication request differs')
        for element in request['tree_elements']:
            require(element['mode'] == '100644' and element['type'] == 'blob'
                    and element['content'].encode() == git(root, 'show', SOURCE + ':' + element['path']),
                    'Published source differs from prepared original frontier')
        sys.path.insert(0, str(root / 'tools/rapier_production'))
        import runtime_publication as publication
        require(Path(publication.__file__).read_bytes()
                == git(root, 'show', SOURCE + ':tools/rapier_production/runtime_publication.py'),
                'Original provenance validator differs')
        provenance = {}; records = {}; pointers = {}
        for (kind, platform), path in PROVENANCE.items():
            raw = git(root, 'show', SOURCE + ':' + path)
            require(raw == z.read(f'prepared-{platform}/{kind}-{platform}.json'),
                    'Published provenance differs from exact prepared bytes')
            old = json.loads(git(root, 'show', PARENT + ':' + path)); manifest = publication.payload(raw)
            provenance_delta(old, manifest, kind, platform); records[(kind, platform)] = (old, manifest)
            checked = publication._verify_provenance(root, manifest, platform, kind, installed=False)
            checkout_match = checked.pop('application_qualification_matches_current')
            require(checked['qualified_application_source'] == PARENT and checked['build_source'] == BUILD[kind],
                    'Original provenance validator returned another qualified identity')
            runtime_path = manifest['artifact']; pointer = git(root, 'show', SOURCE + ':' + runtime_path)
            expected = f'version https://git-lfs.github.com/spec/v1\noid sha256:{manifest["sha256"]}\nsize {manifest["size"]}\n'.encode()
            require(pointer == expected == git(root, 'show', PARENT + ':' + runtime_path),
                    'Original binary pointer bytes changed')
            require(stage['objects'][manifest['sha256']] == manifest['size'], 'Staged runtime object changed')
            pointers[runtime_path] = {'sha256': manifest['sha256'], 'bytes': manifest['size'],
                                      'git_pointer_sha256': sha(pointer), 'compiled_source': BUILD[kind]}
            provenance[path] = {'bytes': len(raw), 'sha256': sha(raw), 'changed_keys':
                ['application_qualification', 'preparation_frontier'], 'original_validator': checked,
                'reader_checkout_current_match_not_used_for_B': checkout_match,
                'qualified_source': PARENT, 'published_successor': SOURCE}
    palette_raw = git(root, 'show', PALETTE_PUBLICATION + ':' + DIRECTORY + '927-palette-independent-replay.json')
    require(sha(palette_raw) == PALETTE_SHA, 'Sealed independently replayed original palette evidence differs')
    palette = json.loads(palette_raw)
    adverses = adverse_controls(before, after, records)
    unchanged = {p: row for p, row in after.items() if p not in changed}
    report = {'schema': 'cybersand.completion005.B-scientific-application-join.v1',
        'status': 'PASS exact published B source/input/result join; bounded scientific applicability only',
        'source': {'commit': SOURCE, 'tree': TREE, 'parent': PARENT},
        'changed_paths': changed, 'unchanged_git_inputs': len(unchanged),
        'unchanged_git_inputs_canonical_sha256': sha(encoded(unchanged)),
        'compiled_input_count': len(native), 'compiled_inputs': native,
        'scientific_input_count': len(science), 'scientific_inputs': science,
        'expanded_scientific_count': len(expanded), 'expanded_scientific_inventory_sha256': sha(encoded(expanded)),
        'authenticated_predecessor_scientific_join': {'publication': SCIENCE_PUBLICATION, 'sha256': SCIENCE_SHA,
            'fresh_original_P_Q_archive_and_48_protected_result_replay': True},
        'owner_authorization': previous['authorization'], 'same_arm_protected_results': previous['same_arm_protected_results'],
        'original_spill_result': previous['original_spill_result'], 'original_dated_result': previous['original_dated_result'],
        'historical_evidence_limitations': previous['historical_evidence_limitations'],
        'runtime_publication': {'stage_run': STAGE_RUN, 'stage_attempt': 1, 'stage_artifact': STAGE_ARTIFACT,
            'archive_bytes': len(archive), 'archive_sha256': sha(archive), 'members': sorted(stage_members, key=lambda x: x['path']),
            'fresh_run': 48424019297, 'selected_run': 48424158549, 'provenance': provenance,
            'unchanged_binary_pointers': pointers, 'original_provenance_readers_replayed': 4},
        'palette_application_join': {'original_tested_source': PARENT, 'original_run': 48416695554, 'original_attempt': 1,
            'sealed_replay_publication': PALETTE_PUBLICATION, 'sealed_replay_sha256': PALETTE_SHA,
            'all_application_shader_fixture_reader_and_runtime_pointer_bytes_unchanged': True,
            'original_927_raw_replay_relabelled_as_B_execution': False,
            'new_B_backend_execution_independently_required': True,
            'scope': 'Exact source/input semantic equivalence only; original 927 provider and raw results retain their source identity.'},
        'adverse_controls': adverses, 'new_B_process_execution_claimed': False,
        'production_policy_or_goldens_changed': False, 'rendering_approval': False,
        'physical_windows_approval': False, 'merge_approval': False,
        'scope': 'Only the documented 12+4 spill pins, 24 dated policy equalities and 72 checkpoint physical-hash equalities under the recorded owner decision. Every original failure, protected physical field and other admission gate remains unchanged.'}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True, allow_nan=False) + '\n')
    print(json.dumps({'status': report['status'], 'source': SOURCE, 'tree': TREE,
        'unchanged_inputs': len(unchanged), 'native_inputs': len(native), 'scientific_inputs': len(science),
        'expanded_inputs': len(expanded), 'original_protected_results': len(previous['same_arm_protected_results']),
        'original_provenance_readers': 4, 'adverse_controls': len(adverses),
        'sha256': sha(args.output.read_bytes())}, indent=2))


if __name__ == '__main__':
    main()
