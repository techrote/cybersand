#!/usr/bin/env python3
"""Join all 55 explicit observations and independently verify local evidence bytes.

No execution credit, graphical policy selection or runtime publication is created.
Repeated snapshots require new output paths.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

import admission_008

ROOT = Path(__file__).resolve().parents[2]
BASE = Path('docs/operations/megaflora/definitive-completion-008')
SOURCE = '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
PRODUCT_PATHS = ('native', 'native/src', 'native/include', 'native/bench', 'godot',
                 'godot/native_extension', 'godot/scripts', 'godot/shaders',
                 'materials', 'materials/catalogue')
FRAGMENTS = (
    BASE / 'independent-review/final-r2-performance/a-admission-observations.json',
    BASE / 'independent-review/r2-b-observations.json',
    BASE / 'delivery-review/r2-delivery-observations.json',
    BASE / 'independent-review/principal-admission-observations.json',
)


def need(value, message):
    if not value:
        raise ValueError('Megaflora 008 complete evidence join: ' + message)


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def load_local(path):
    relative = Path(path)
    need(not relative.is_absolute() and '..' not in relative.parts, 'evidence must be repository relative')
    resolved = ROOT / relative
    need(resolved.is_file() and not resolved.is_symlink(), 'evidence absent or aliased: ' + str(path))
    return resolved.read_bytes()


def assemble():
    rows, inputs = [], {}
    for path in FRAGMENTS:
        raw = load_local(path)
        fragment = json.loads(raw)
        need(isinstance(fragment, list), 'observation fragment must be an explicit list')
        rows.extend(fragment)
        inputs[str(path)] = digest(raw)
    historical = json.loads(admission_008.read_tracked(ROOT,
        'docs/audits/material-renaissance-admission-closure-003/historical-admission-register.json'))
    expected = {r['id'] for r in historical['requirements']} | set(admission_008.EXTRA_REQUIREMENTS)
    need(len(rows) == len({r['id'] for r in rows}) == 55 and {r['id'] for r in rows} == expected,
         'every original and additional identity must appear exactly once')
    for row in rows:
        for evidence in row.get('evidence', []):
            if 'path' in evidence:
                raw = load_local(evidence['path'])
                need(digest(raw) == evidence['sha256'], 'independent review bytes changed: ' + evidence['path'])
                inputs[evidence['path']] = digest(raw)
    manifest_path = BASE / 'cumulative-adoption-manifest.json'
    raw_manifest = load_local(manifest_path)
    manifest = json.loads(raw_manifest)
    need(manifest['selected_product']['source_commit'] == SOURCE, 'different product source selected')
    need(manifest['selected_product']['source_tree'] == subprocess.check_output(
        ['git', 'rev-parse', SOURCE + '^{tree}'], cwd=ROOT, text=True).strip(),
        'selected source tree differs from the actual immutable commit')
    need(set(manifest['selected_product']['product_git_trees']) == set(PRODUCT_PATHS),
         'complete registered product tree population required')
    for path, expected_tree in manifest['selected_product']['product_git_trees'].items():
        for commit in (SOURCE, 'HEAD'):
            actual = subprocess.check_output(['git', 'rev-parse', commit + ':' + path], cwd=ROOT, text=True).strip()
            need(actual == expected_tree, 'native/application/material product input changed: ' + path)
    inputs[str(manifest_path)] = digest(raw_manifest)
    selected = manifest['portable_payloads']['compact_owner_evaluator']
    producer = next(r for r in rows if r['id'] == 'portable-windows-producer')
    portable = next(r for r in rows if r['id'] == 'portable-windows-independent-consumer')
    portable_reviewed = review_portable_selection(selected, producer, portable, inputs)
    result = admission_008.build(ROOT, SOURCE, rows,
                                qualified_portable_context=portable_reviewed or None)
    verify_adoption_state(manifest, rows, result)
    result['aggregate_review_apparatus_commit'] = subprocess.check_output(
        ['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    result['independent_local_evidence_files_sha256'] = inputs
    result['all_55_current_observations_explicit'] = True
    result['current_head_product_trees_equal_frozen_qualified_source'] = True
    result['selected_portable_policy_reviewed'] = bool(portable_reviewed)
    return result


def verify_adoption_state(manifest, rows, result):
    publication = next(row for row in rows if row['id'] == 'final-runtime-lfs-publication')
    adoption = next(row for row in rows if row['id'] == 'cumulative-adoption-manifest')
    need(publication['status'] != 'passed', 'current Draft/HOLD cannot claim production publication')
    need(all(manifest['publication_and_acceptance'].get(key) is False for key in
             ('ready_promotion_authorized', 'merge_authorized', 'production_runtime_pointer_update_authorized',
              'production_runtime_pointer_update_performed', 'physical_owner_acceptance',
              'hosted_results_are_physical_owner_acceptance')),
         'adoption manifest changed the explicit publication and owner-acceptance hold')
    declared = manifest['technical_readiness']['current_requested_draft_stage_requirements_satisfied']
    need(type(declared) is bool and declared == result['current_requested_draft_stage_requirements_satisfied'],
         'manifest technical readiness differs from actual mandatory requirement dispositions')
    if adoption['status'] == 'passed':
        need(declared and adoption.get('executed_source_commit') == SOURCE
             and adoption.get('independent_complete_input_review') is True,
             'complete cumulative adoption cannot precede actual nonpublication mandatory admission')


def review_portable_selection(selected, producer_row, consumer_row, inputs):
    complete = consumer_row['status'] == 'passed'
    need((selected.get('status') == 'qualified-selected') == complete,
         'portable selection and the actual passed consumer must become qualified together')
    if complete:
        return verify_selected_portable(selected, producer_row, consumer_row, inputs)
    return complete


def artifact_reference(value, row, label):
    """Pin the advertised download to the exact separately reviewed artifact."""
    need(isinstance(value, dict), label + ' artifact identity required')
    for key in ('artifact_id', 'run_id'):
        need(type(value.get(key)) is int and value[key] > 0, label + ' typed ' + key + ' required')
    for key in ('job_id', 'run_attempt'):
        need(key not in value or type(value[key]) is int and value[key] > 0,
             label + ' typed ' + key + ' required')
    need(isinstance(value.get('sha256'), str) and re.fullmatch(r'[0-9a-f]{64}', value['sha256']),
         label + ' actual outer artifact digest required')
    expected_url = (f'https://github.com/techrote/cybersand/actions/runs/{value["run_id"]}'
                    f'/artifacts/{value["artifact_id"]}')
    need(value.get('url') == expected_url, label + ' artifact download locator differs')
    need(any(all(item.get(key) == expected for key, expected in value.items())
             for item in row.get('evidence', [])),
         label + ' artifact does not belong to its passed observation evidence')
    return value


def reviewed_json(selected, field, row, inputs):
    path, expected = selected[field], selected[field + '_sha256']
    need(isinstance(expected, str) and re.fullmatch(r'[0-9a-f]{64}', expected),
         field + ' immutable independent review hash required')
    need(any(item.get('path') == path and item.get('sha256') == expected
             for item in row.get('evidence', [])),
         field + ' must be pinned by the corresponding passed observation')
    raw = load_local(path)
    need(digest(raw) == expected, field + ' independent review bytes changed')
    need(path not in inputs or inputs[path] == expected, field + ' changed during the evidence join')
    inputs[path] = expected
    return json.loads(raw)


def report_identity(actual, expected, label):
    # Existing independently reduced reports preserve API IDs as decimal strings.
    need(type(actual) is int and actual > 0 or isinstance(actual, str)
         and re.fullmatch(r'[1-9][0-9]*', actual), label + ' actual identity missing')
    need(int(actual) == expected, label + ' belongs to another artifact or workflow run')


def verify_selected_portable(selected, producer_row, consumer_row, inputs):
    """Select only the one archive joined to actual complete execution evidence.

    Artifact references are the complete evidence objects copied into the final
    manifest. Presentation artifact references are additionally pinned in the
    consumer row; the focused proof is not a substitute for that full consumer.
    """
    for row, identity in ((producer_row, 'portable-windows-producer'),
                          (consumer_row, 'portable-windows-independent-consumer')):
        need(row.get('id') == identity and row.get('status') == 'passed'
             and row.get('executed_source_commit') == SOURCE
             and row.get('independent_complete_input_review') is True,
             'selected portable evidence requires both independently reviewed exact-source passes')
    need(selected.get('status') == 'qualified-selected', 'passed portable row lacks an explicitly selected archive')
    producer_artifact = artifact_reference(selected['producer_artifact'], producer_row, 'producer')
    consumer_artifact = artifact_reference(selected['consumer_artifact'], consumer_row, 'consumer')
    need(selected['owner_download_url'] == producer_artifact['url'],
         'owner download must identify the actual selected producer artifact')
    byte_review = reviewed_json(selected, 'independent_byte_review', producer_row, inputs)
    consumer = reviewed_json(selected, 'independent_consumer_review', consumer_row, inputs)
    for report, reference, id_field, hash_field in (
        (byte_review, producer_artifact, 'artifact_id', 'artifact_sha256'),
        (consumer, consumer_artifact, 'consumer_artifact_id', 'consumer_artifact_sha256')):
        report_identity(report[id_field], reference['artifact_id'], id_field)
        report_identity(report['workflow_run'], reference['run_id'], id_field + ' workflow')
        need(report[hash_field] == reference['sha256'], id_field + ' outer bytes differ')
    need(byte_review['status'] == 'PASS-BYTE-CUSTODY-ONLY'
         and consumer['status'] == 'PASS-EXTRACTED-GRAPHICAL-SCOPE'
         and byte_review['source_commit'] == consumer['source_commit'] == SOURCE,
         'complete selected payload and graphical scope did not pass')
    need(byte_review['archive']['archive_sha256'] == consumer['package_identity']['archive_sha256'] ==
         selected['archive_sha256'], 'portable pass belongs to another sealed archive')
    need(byte_review['archive'] == consumer['package_identity']
         and byte_review['archive']['source_commit'] == SOURCE
         and byte_review['archive']['manifest_sha256'] == byte_review['manifest_sha256'] ==
         selected['manifest_sha256'], 'portable manifest or complete inner archive identity differs')
    need(byte_review['native_sha256'] == consumer['native_sha256'] == selected['native_sha256'],
         'portable native payload changed between independent reviews')
    need(byte_review['packaging_apparatus'] == consumer['packaging_apparatus'],
         'portable consumer used another packaging apparatus')
    need(consumer['source_identity']['source_sha'] == SOURCE
         and consumer['source_identity']['native_sha256'] ==
         consumer['source_identity']['expected_native_sha256'] == selected['native_sha256'],
         'actual displayed consumer source or native runtime differs')
    policy = byte_review.get('presentation_policy', {}).get('id', 'default')
    proof = None
    need(selected['presentation_policy'] == policy, 'selected launcher policy differs from actual payload')
    need(consumer['execution'].get('presentation_policy', 'default') == policy,
         'selected payload and actual consumer presentation policies differ')
    observer_inputs = (
        ('living_landscapes_008_app_sha256', 'godot/tests/test_living_landscapes_008_app.gd'),
        ('living_landscapes_008_witnesses_sha256', 'godot/tests/megaflora_008_witnesses.gd'))
    for field, payload in observer_inputs:
        need(consumer['source_identity'][field] == byte_review['apparatus_inputs'][payload]['payload_sha256'],
             'selected package and actual consumer used different graphical observers')
    if policy != 'default':
        need(policy == 'existing-absence-bounds-v1', 'unregistered presentation policy selected')
        effective = consumer['effective_presentation_environment']
        need(effective['policy'] == byte_review['presentation_policy']
             and effective['mode'] == 'Qualification' and effective['source_commit'] == SOURCE
             and effective['native_sha256'] == selected['native_sha256']
             and effective['effective_environment'] == consumer['execution']['effective_environment']
             and effective['effective_environment']['CYBERSAND_WORKBENCH_EMPTY_EFFECTS'] == '1',
             'actual complete consumer did not execute the sealed presentation policy')
        proof = reviewed_json(selected, 'independent_presentation_review', consumer_row, inputs)
        need(set(selected['presentation_artifacts']) == {'pixels', 'abba'},
             'both registered focused proof artifact identities required')
        for mode in ('pixels', 'abba'):
            reference = artifact_reference(selected['presentation_artifacts'][mode], consumer_row, mode)
            need(proof[mode + '_archive_sha256'] == reference['sha256'],
                 mode + ' proof came from another raw artifact')
        need(proof['status'] == 'passed-focused-presentation-proof'
             and proof['source_commit'] == SOURCE and proof['native_sha256'] == selected['native_sha256']
             and proof['engine_sha256'] == byte_review['engine_sha256']['Godot_v4.7-stable_win64_console.exe'],
             'selected policy lacks its exact original pixel/HDR/ABBA proof')
        need(proof['pixels']['status'] == proof['abba']['status'] == 'passed'
             and proof['abba']['candidate_deadline_outcomes'] == [True, True]
             and all(type(v) is bool for v in proof['abba']['candidate_deadline_outcomes']),
             'presentation proof changed or candidate original deadline failed')
        runs = proof['abba']['runs']
        need(isinstance(runs, list) and len(runs) == 4
             and all(isinstance(run, dict) and type(run.get('order')) is int for run in runs)
             and [(run['role'], run['order']) for run in runs] ==
             [('control', 0), ('candidate', 1), ('candidate', 2), ('control', 3)],
             'exact complete ordered four-process ABBA proof required')
        need(all(run['details']['source_identity']['source_sha'] == SOURCE
                 and run['details']['source_identity']['native_sha256'] ==
                 run['details']['source_identity']['expected_native_sha256'] == selected['native_sha256']
                 for run in runs), 'focused ABBA observed another source or native runtime')
        # Controller and packaging apparatus may advance independently. Reuse
        # requires the actual relevant observer bytes, not coincident commit labels.
        for field, payload in observer_inputs:
            expected = byte_review['apparatus_inputs'][payload]['payload_sha256']
            need(all(run['details']['source_identity'][field] == expected for run in runs),
                 'selected package and focused proof used different actual graphical observers')
    review_fields = ['independent_byte_review', 'independent_consumer_review']
    if proof is not None:
        review_fields.append('independent_presentation_review')
    return {'selected': selected, 'byte_review': byte_review, 'consumer_review': consumer,
            'presentation_review': proof,
            'verified_review_sha256': {selected[field]: inputs[selected[field]] for field in review_fields}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--require-draft-complete', action='store_true')
    args = parser.parse_args()
    need(not args.output.exists(), 'preserve prior independent snapshots')
    result = assemble()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({key: result[key] for key in ('source_commit', 'status_counts',
        'blocking_requirements', 'current_requested_draft_stage_requirements_satisfied')}, indent=2))
    return 1 if args.require_draft_complete and not result['current_requested_draft_stage_requirements_satisfied'] else 0


if __name__ == '__main__':
    raise SystemExit(main())
