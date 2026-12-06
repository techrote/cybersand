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
import subprocess

import admission_008

ROOT = Path(__file__).resolve().parents[2]
BASE = Path('docs/operations/megaflora/definitive-completion-008')
SOURCE = '7ce9fe403f50d1a7eab653d3e6c59ce74cf6cb11'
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
    for path, expected_tree in manifest['selected_product']['product_git_trees'].items():
        for commit in (SOURCE, 'HEAD'):
            actual = subprocess.check_output(['git', 'rev-parse', commit + ':' + path], cwd=ROOT, text=True).strip()
            need(actual == expected_tree, 'native/application/material product input changed: ' + path)
    inputs[str(manifest_path)] = digest(raw_manifest)
    selected = manifest['portable_payloads']['compact_owner_evaluator']
    portable = next(r for r in rows if r['id'] == 'portable-windows-independent-consumer')
    if portable['status'] == 'passed':
        verify_selected_portable(selected, inputs)
    result = admission_008.build(ROOT, SOURCE, rows)
    result['aggregate_review_apparatus_commit'] = subprocess.check_output(
        ['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    result['independent_local_evidence_files_sha256'] = inputs
    result['all_55_current_observations_explicit'] = True
    result['current_head_product_trees_equal_frozen_qualified_source'] = True
    result['selected_portable_policy_reviewed'] = portable['status'] == 'passed'
    return result


def verify_selected_portable(selected, inputs):
    need(selected.get('status') == 'qualified-selected', 'passed portable row lacks an explicitly selected archive')
    byte_review = json.loads(load_local(selected['independent_byte_review']))
    consumer = json.loads(load_local(selected['independent_consumer_review']))
    need(byte_review['status'] == 'PASS-BYTE-CUSTODY-ONLY'
         and consumer['status'] == 'PASS-EXTRACTED-GRAPHICAL-SCOPE'
         and byte_review['source_commit'] == consumer['source_commit'] == SOURCE,
         'complete selected payload and graphical scope did not pass')
    need(byte_review['archive']['archive_sha256'] == consumer['package_identity']['archive_sha256'] ==
         selected['archive_sha256'], 'portable pass belongs to another sealed archive')
    need(byte_review['native_sha256'] == consumer['native_sha256'] == selected['native_sha256'],
         'portable native payload changed between independent reviews')
    policy = byte_review.get('presentation_policy', {}).get('id', 'default')
    need(selected['presentation_policy'] == policy, 'selected launcher policy differs from actual payload')
    if policy != 'default':
        need(policy == 'existing-absence-bounds-v1', 'unregistered presentation policy selected')
        proof_path = selected['independent_presentation_review']
        proof_raw = load_local(proof_path)
        proof = json.loads(proof_raw)
        need(proof['status'] == 'passed-focused-presentation-proof'
             and proof['source_commit'] == SOURCE and proof['native_sha256'] == selected['native_sha256']
             and proof['engine_sha256'] == byte_review['engine_sha256']['Godot_v4.7-stable_win64_console.exe'],
             'selected policy lacks its exact original pixel/HDR/ABBA proof')
        need(proof['pixels']['status'] == proof['abba']['status'] == 'passed'
             and proof['abba']['candidate_deadline_outcomes'] == [True, True],
             'presentation proof changed or candidate original deadline failed')
        # Controller and packaging apparatus may advance independently. Reuse
        # requires the actual relevant observer bytes, not coincident commit labels.
        for field, payload in (
            ('living_landscapes_008_app_sha256', 'godot/tests/test_living_landscapes_008_app.gd'),
            ('living_landscapes_008_witnesses_sha256', 'godot/tests/megaflora_008_witnesses.gd')):
            expected = byte_review['apparatus_inputs'][payload]['payload_sha256']
            need(all(run['details']['source_identity'][field] == expected for run in proof['abba']['runs']),
                 'selected package and focused proof used different actual graphical observers')
        inputs[proof_path] = digest(proof_raw)
    for path in (selected['independent_byte_review'], selected['independent_consumer_review']):
        inputs[path] = digest(load_local(path))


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
