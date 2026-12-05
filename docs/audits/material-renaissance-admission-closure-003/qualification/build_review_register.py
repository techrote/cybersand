#!/usr/bin/env python3
"""Build an audit review around unchanged frozen admission reducers; publish nothing."""
from __future__ import annotations
import argparse
import hashlib
import importlib
import json
import re
from pathlib import Path
import subprocess
import sys

SOURCE = '58186571629d0eba0cd9616b14b04b60921c77a5'
TREE = 'ded21457c3c6dbdee19a1c0c52032825272bafb5'
AUDIT = Path('docs/audits/material-renaissance-admission-closure-003')


def require(value, message):
    if not value:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def load(path):
    return json.loads(path.read_text(encoding='utf-8'))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-checkout', type=Path, required=True)
    parser.add_argument('--evidence-checkout', type=Path, required=True)
    parser.add_argument('--snapshot', type=Path, action='append', required=True)
    parser.add_argument('--findings', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--execution-output', type=Path, required=True)
    parser.add_argument('--review-stage', choices=('interim', 'handover'), required=True)
    args = parser.parse_args()
    source_root, evidence_root = args.source_checkout.resolve(), args.evidence_checkout.resolve()
    audit = evidence_root / AUDIT
    def git(*argv):
        return subprocess.check_output(['git', '-C', str(source_root), *argv])
    require(git('rev-parse', 'HEAD').decode().strip() == SOURCE, 'Reducer checkout is not the exact principal source')
    require(git('rev-parse', 'HEAD^{tree}').decode().strip() == TREE, 'Unexpected principal source tree')
    reducer_identity = {}
    for relative in ('tools/material_convergence/admission.py', 'tools/material_convergence/closure_register.py',
                     'tools/ci/godot_attempt_custody.py'):
        raw = (source_root / relative).read_bytes()
        require(raw == git('show', SOURCE + ':' + relative), 'Changed frozen reducer dependency: ' + relative)
        reducer_identity[relative] = {'sha256': digest(raw), 'bytes': len(raw)}
    sys.path.insert(0, str(source_root / 'tools/material_convergence'))
    admission = importlib.import_module('admission')
    closure = importlib.import_module('closure_register')
    snapshots = [load(path) for path in args.snapshot]
    for snapshot in snapshots:
        require(not admission.snapshot_errors(snapshot), 'Incomplete or invalid exact-attempt snapshot')
        require(snapshot['run']['head_sha'] == SOURCE, 'Snapshot has another execution source')
    findings = load(args.findings)
    execution = admission.build_register(SOURCE, snapshots)
    historical_raw = (audit / 'historical-admission-register.json').read_bytes()
    result = closure.build(historical_raw, execution, findings)
    require(result['requirement_count'] == 45, 'The retained admission population must remain exactly 45')
    require(sum(row['required_for_hosted_admission'] for row in result['requirements']) == 37,
            'The original mandatory population must remain exactly 37')
    config_path = audit / 'qualification/blocker-review-descriptors.json'
    descriptors = load(config_path)
    require(set(descriptors) == set(result['historical_blocking_requirements']), 'All seven original blockers must be described')
    row_by_id = {row['id']: row for row in result['requirements']}
    evidence_identity = {}
    def bind_file(relative):
        path = (evidence_root / relative).resolve()
        require(path.is_relative_to(evidence_root) and path.is_file(), 'Missing or escaping evidence file: ' + relative)
        raw = path.read_bytes()
        identity = {'path': path.relative_to(evidence_root).as_posix(), 'bytes': len(raw), 'sha256': digest(raw)}
        evidence_identity[identity['path']] = identity
        return identity
    for identity, descriptor in descriptors.items():
        row = row_by_id[identity]
        files = set(descriptor['evidence_files'])
        external = []
        for reference in row.get('evidence', []):
            if reference.startswith(('https://', 'http://')):
                external.append(reference)
            else:
                files.add(reference)
        artifacts = {}
        for snapshot in snapshots:
            run = snapshot['run']
            for prefix in descriptor['artifact_prefixes']:
                expected = f"{prefix}-{SOURCE}-{run['id']}-{run['run_attempt']}"
                matches = [a for a in snapshot['artifacts']['artifacts'] if a['name'] == expected]
                require(len(matches) <= 1, 'Ambiguous exact-attempt artifact: ' + expected)
                if not matches:
                    continue
                artifact = matches[0]
                producer = artifact.get('workflow_run', {})
                require(producer.get('id') == run['id'] and producer.get('head_sha') == SOURCE,
                        'Artifact producer identity mismatch')
                require(artifact.get('expired') is False and artifact.get('size_in_bytes', 0) > 0,
                        'Expired or empty retained artifact')
                require(isinstance(artifact.get('digest'), str) and re.fullmatch(r'sha256:[0-9a-f]{64}', artifact['digest']),
                        'Original archive digest is missing or invalid')
                value = {key: artifact.get(key) for key in ('id', 'name', 'digest', 'size_in_bytes', 'created_at', 'updated_at')}
                value['source_commit'] = SOURCE
                value['run_id'], value['run_attempt'] = run['id'], run['run_attempt']
                artifacts[(run['id'], run['run_attempt'], artifact['id'])] = value
        row['closure_review'] = {
            'original_disposition': row['historical_requirement']['status'],
            'current_disposition': row['status'],
            'actual_selected_source': SOURCE,
            'actual_selected_tree': TREE,
            'corrective_implementation': descriptor['corrective_implementation'],
            'owner_adjudication_required': descriptor['owner_adjudication_required'],
            'underlying_execution_observations': {key: row_by_id[key].get('selected_observation')
                                                for key in descriptor['execution_gate_ids']},
            'observed_artifact_identities': list(artifacts.values()),
            'evidence_file_identities': [bind_file(path) for path in sorted(files)],
            'external_evidence_locations': external,
            'scientific_or_engineering_interpretation': descriptor['interpretation'],
            'remaining_limitation': descriptor.get('remaining_limitation_by_status', {}).get(row['status'], descriptor['remaining_limitation']),
            'current_runtime_publication_outcome': load(audit / 'runtime-publication.json') if identity == 'final-runtime-lfs-publication' else None,
        }
    result['review_provenance'] = {
        'review_stage': args.review_stage,
        'implementation_tree': TREE,
        'snapshots': [bind_file(path.resolve().relative_to(evidence_root).as_posix()) for path in args.snapshot],
        'findings': bind_file(args.findings.resolve().relative_to(evidence_root).as_posix()),
        'descriptors': bind_file(config_path.relative_to(evidence_root).as_posix()),
        'review_builder': bind_file(Path(__file__).resolve().relative_to(evidence_root).as_posix()),
        'frozen_reducers': reducer_identity,
        'execution_register_has_no_review_annotations': True,
        'all_45_historical_rows_and_37_mandatory_scopes_unchanged': True,
        'correction_and_custody_annotations_are_not_publisher_input': True,
        'classification': 'HOLD — CORRECTIVE ENGINEERING REQUIRED',
        'secondary_owner_adjudication_required': [key for key, value in descriptors.items()
                                                 if value['owner_adjudication_required'] and row_by_id[key]['status'] != 'passed'],
        'no_publication_or_acceptance_action_performed': True,
        'compact_consumer_scope': 'Separate optional delivery population; no compact producer or pending consumer substitutes for an original full evaluator requirement.',
    }
    for output, data in ((args.execution_output, execution), (args.output, result)):
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'source_commit': SOURCE, 'review_stage': args.review_stage,
                      'requirement_count': result['requirement_count'], 'status_counts': result['status_counts'],
                      'blocking_requirements': result['blocking_requirements'],
                      'review_sha256': digest(args.output.read_bytes())}, indent=2))


if __name__ == '__main__':
    main()
