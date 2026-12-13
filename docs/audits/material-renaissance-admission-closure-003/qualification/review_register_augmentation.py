#!/usr/bin/env python3
"""Independently validate seven audit annotations around unchanged 45-row closure."""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

SOURCE = '58186571629d0eba0cd9616b14b04b60921c77a5'
TREE = 'ded21457c3c6dbdee19a1c0c52032825272bafb5'
AUDIT = Path('docs/audits/material-renaissance-admission-closure-003')


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def validate(source_root, evidence_root, snapshot_paths, findings_path, execution_path, expanded_path):
    inputs = {}

    def identity(path):
        path = path.resolve(strict=True)
        require(path.is_relative_to(evidence_root) and path.is_file(), 'Evidence escapes its checkout')
        raw = path.read_bytes()
        row = {'path': path.relative_to(evidence_root).as_posix(), 'bytes': len(raw), 'sha256': sha(raw)}
        inputs[row['path']] = row
        return row

    def read(path):
        identity(path)
        return json.loads(path.read_bytes())

    require(subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=source_root, text=True).strip() == SOURCE,
            'Source verification checkout moved')
    require(subprocess.check_output(['git', 'rev-parse', 'HEAD^{tree}'], cwd=source_root, text=True).strip() == TREE,
            'Source verification tree differs')
    helpers = {}
    for path in ('tools/material_convergence/admission.py', 'tools/material_convergence/closure_register.py',
                 'tools/ci/godot_attempt_custody.py'):
        raw = (source_root / path).read_bytes()
        require(raw == subprocess.check_output(['git', 'show', SOURCE + ':' + path], cwd=source_root),
                'Frozen reducer or dependency changed: ' + path)
        helpers[path] = {'bytes': len(raw), 'sha256': sha(raw)}
    sys.path.insert(0, str(source_root / 'tools/material_convergence'))
    import admission
    import closure_register
    snapshots = [read(path) for path in snapshot_paths]
    require(bool(snapshots), 'An actual original snapshot is required')
    for snapshot in snapshots:
        require(not admission.snapshot_errors(snapshot) and
                (snapshot['run']['id'], snapshot['run']['run_attempt'], snapshot['run']['head_sha']) ==
                (47066389080, 1, SOURCE), 'Snapshot source/run/attempt differs')
    findings = read(findings_path)
    execution, expanded = read(execution_path), read(expanded_path)
    actual_execution = admission.build_register(SOURCE, snapshots)
    require(execution == actual_execution and len(execution['requirements']) == 22,
            'Publisher-style execution input is not the pristine frozen reduction')
    historical_path = evidence_root / AUDIT / 'historical-admission-register.json'
    identity(historical_path)
    bare = closure_register.build(historical_path.read_bytes(), execution, findings)
    require(len(bare['requirements']) == 45 and sum(row['required_for_hosted_admission'] for row in bare['requirements']) == 37,
            'Original 45/37 population changed')
    require(set(expanded) == set(bare) | {'review_provenance'}, 'Unexpected changes outside audit annotations')
    for key in bare:
        if key != 'requirements':
            require(expanded[key] == bare[key], 'Frozen closure field changed: ' + key)
    require(len(expanded['requirements']) == 45, 'Expanded row population changed')
    bare_by_id = {row['id']: row for row in bare['requirements']}
    blockers = set(bare['historical_blocking_requirements'])
    require(len(blockers) == 7, 'Seven historical blockers must remain intact')
    descriptor_path = evidence_root / AUDIT / 'qualification/blocker-review-descriptors.json'
    descriptors = read(descriptor_path)
    require(set(descriptors) == blockers, 'Descriptor population differs')
    expected_adjudication = {'botanical-original-costs', 'matched-botanical-forest-8192x1024',
                            'original-early-cut-rest-precondition'}
    require({key for key, row in descriptors.items() if row['owner_adjudication_required']} == expected_adjudication,
            'Engineering correction and scientific owner adjudication were conflated')
    annotation_summaries = {}
    for row, original in zip(expanded['requirements'], bare['requirements'], strict=True):
        key = original['id']
        expected_keys = set(original) | ({'closure_review'} if key in blockers else set())
        require(set(row) == expected_keys and {k: row[k] for k in original} == original,
                'Original current/historical status, scope, identity or evidence changed: ' + key)
        if key not in blockers:
            continue
        descriptor, annotation = descriptors[key], row['closure_review']
        references = set(descriptor['evidence_files'])
        external = []
        for reference in original.get('evidence', []):
            if reference.startswith(('https://', 'http://')):
                external.append(reference)
            else:
                references.add(reference)
        file_identities = [identity(evidence_root / reference) for reference in sorted(references)]
        observed = {}
        for snapshot in snapshots:
            run = snapshot['run']
            for prefix in descriptor['artifact_prefixes']:
                name = f"{prefix}-{SOURCE}-{run['id']}-{run['run_attempt']}"
                matches = [item for item in snapshot['artifacts']['artifacts'] if item['name'] == name]
                require(len(matches) <= 1, 'Duplicate exact-attempt artifact')
                if not matches:
                    continue
                artifact = matches[0]
                producer = artifact['workflow_run']
                require(producer['id'] == run['id'] and producer['head_sha'] == SOURCE and
                        producer['repository_id'] == producer['head_repository_id'] == 1350077435,
                        'Wrong artifact source or repository')
                require(artifact['expired'] is False and artifact['size_in_bytes'] > 0 and
                        re.fullmatch('sha256:[0-9a-f]{64}', artifact['digest']), 'Incomplete raw artifact identity')
                copied = {field: artifact.get(field) for field in ('id', 'name', 'digest', 'size_in_bytes', 'created_at', 'updated_at')}
                copied.update(source_commit=SOURCE, run_id=run['id'], run_attempt=run['run_attempt'])
                observed[(run['id'], run['run_attempt'], artifact['id'])] = copied
        expected = {
            'original_disposition': original['historical_requirement']['status'],
            'current_disposition': original['status'], 'actual_selected_source': SOURCE, 'actual_selected_tree': TREE,
            'corrective_implementation': descriptor['corrective_implementation'],
            'owner_adjudication_required': descriptor['owner_adjudication_required'],
            'underlying_execution_observations': {gate: bare_by_id[gate].get('selected_observation')
                                                for gate in descriptor['execution_gate_ids']},
            'observed_artifact_identities': list(observed.values()),
            'evidence_file_identities': file_identities, 'external_evidence_locations': external,
            'scientific_or_engineering_interpretation': descriptor['interpretation'],
            'remaining_limitation': descriptor.get('remaining_limitation_by_status', {}).get(original['status'], descriptor['remaining_limitation']),
            'current_runtime_publication_outcome': read(evidence_root / AUDIT / 'runtime-publication.json')
                                                   if key == 'final-runtime-lfs-publication' else None,
        }
        require(annotation == expected, 'Annotation differs from actual frozen reduction or evidence bytes: ' + key)
        annotation_summaries[key] = {'status': original['status'], 'bound_files': len(file_identities),
                                     'original_artifact_ids': [item['id'] for item in observed.values()],
                                     'owner_adjudication_required': descriptor['owner_adjudication_required']}
    provenance = expanded['review_provenance']
    require(provenance['review_stage'] in ('interim', 'handover') and provenance['implementation_tree'] == TREE,
            'Review stage or implementation tree differs')
    require(provenance['snapshots'] == [identity(path) for path in snapshot_paths] and
            provenance['findings'] == identity(findings_path) and provenance['descriptors'] == identity(descriptor_path) and
            provenance['review_builder'] == identity(evidence_root / AUDIT / 'qualification/build_review_register.py') and
            provenance['frozen_reducers'] == helpers, 'Review provenance input bytes differ')
    for flag in ('execution_register_has_no_review_annotations', 'all_45_historical_rows_and_37_mandatory_scopes_unchanged',
                 'correction_and_custody_annotations_are_not_publisher_input', 'no_publication_or_acceptance_action_performed'):
        require(provenance[flag] is True, 'Audit annotation scope changed')
    require(provenance['classification'] == 'HOLD — CORRECTIVE ENGINEERING REQUIRED' and
            provenance['secondary_owner_adjudication_required'] == [key for key, descriptor in descriptors.items()
               if descriptor['owner_adjudication_required'] and bare_by_id[key]['status'] != 'passed'],
            'Current failures or scientific adjudications were waived')
    for key in ('botanical-original-costs', 'matched-botanical-forest-8192x1024', 'ordinary-material-tail',
                'original-early-cut-rest-precondition'):
        require(bare_by_id[key]['status'] == 'failed', 'Actual failed requirement changed')
    return bare, {'schema': 'cybersand.material-closure-003.independent-augmentation-review.v1',
        'status': 'passed', 'source_commit': SOURCE, 'source_tree': TREE,
        'review_stage': provenance['review_stage'], 'input_files': inputs, 'frozen_reducers': helpers,
        'requirement_count': 45, 'mandatory_requirement_count': 37,
        'status_counts': dict(sorted(Counter(row['status'] for row in bare['requirements']).items())),
        'blocking_requirements': bare['blocking_requirements'], 'annotations': annotation_summaries,
        'unchanged_bare_execution_reproduced': True, 'unchanged_closure_core_reproduced': True,
        'only_seven_historical_rows_annotated': True, 'every_annotation_file_rehashed': True,
        'publisher_input_contains_no_audit_annotations': True,
        'observed_artifacts_preserve_failed_job_receipts': True,
        'main_run_terminal_not_required_for_original_population_review': True,
        'new_native_executions': 0, 'publication_performed': False, 'physical_owner_acceptance': False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repository', type=Path, required=True)
    parser.add_argument('--evidence-root', type=Path, required=True)
    parser.add_argument('--snapshot', type=Path, action='append', required=True)
    parser.add_argument('--findings', type=Path, required=True)
    parser.add_argument('--execution-register', type=Path, required=True)
    parser.add_argument('--expanded-register', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--bare-output', type=Path)
    args = parser.parse_args()
    require(not args.output.exists() and (args.bare_output is None or not args.bare_output.exists()), 'Use fresh review outputs')
    bare, result = validate(args.repository.resolve(strict=True), args.evidence_root.resolve(strict=True), args.snapshot,
                            args.findings, args.execution_register, args.expanded_register)
    result['reviewer_sha256'] = sha(Path(__file__).read_bytes())
    args.output.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n')
    if args.bare_output is not None:
        args.bare_output.write_text(json.dumps(bare, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'status': 'passed', 'requirements': 45, 'annotations': 7,
                      'blockers': len(result['blocking_requirements']), 'output': str(args.output)}))


if __name__ == '__main__':
    main()
