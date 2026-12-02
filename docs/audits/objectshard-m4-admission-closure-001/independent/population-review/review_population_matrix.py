#!/usr/bin/env python3
"""Replay original development population evidence and independent alterations.

This is an audit helper. It does not grant hosted/source/package qualification.
Use the exact recorded source checkout and original retained inventory folder.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
from pathlib import Path
import sys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--folder', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(args.source.resolve() / 'tools/objectshard_resilience'))
    import run_population as population

    raw = (args.folder / 'matrix.log').read_text(encoding='utf-8')
    original = population.matrix_receipt(raw)
    source = original['source_commit']
    rendered = original['display'] != 'headless'
    population.validate_matrix(raw, original, source, rendered)
    rows = []
    for entry in original['cases']:
        name, receipt = entry['name'], entry['receipt']
        rows.append({'name': name,
                     'summary': population.summarize(receipt, population.CASES[name], source, rendered),
                     'inventory_files': population.focus.inventory_files(
                         receipt, args.folder, name, selection=population.SELECTION)})
    population.validate_matching_cases(rows)

    # Alter both printed and aggregate semantic receipts together. This tests
    # semantic validation in addition to the normal original-log hash custody.
    retained_lines = []
    for line in raw.splitlines():
        if line.startswith(population.CASE_PREFIX):
            continue
        try:
            value = json.loads(line)
        except ValueError:
            value = None
        if isinstance(value, dict) and value.get('schema') == population.MATRIX_SCHEMA:
            continue
        retained_lines.append(line)

    def rebuild(value):
        return '\n'.join([*retained_lines,
            *[population.CASE_PREFIX + json.dumps(entry) for entry in value['cases']], json.dumps(value)])

    def admit(value, changed_raw):
        population.validate_matrix(changed_raw, value, source, rendered)
        summaries = [{'name': entry['name'], 'summary': population.summarize(
            entry['receipt'], population.CASES[entry['name']], source, rendered)} for entry in value['cases']]
        population.validate_matching_cases(summaries)

    controls = []

    def reject(name, mutate, raw_mutation=lambda value: value):
        value = copy.deepcopy(original)
        mutate(value)
        try:
            admit(value, raw_mutation(rebuild(value)))
        except Exception as error:
            controls.append({'name': name, 'rejected': True,
                             'exception': type(error).__name__, 'reason': str(error)})
        else:
            controls.append({'name': name, 'rejected': False})

    def selected(value):
        return value['cases'][1]['receipt']

    reject('missing_last_case', lambda value: value['cases'].pop())
    reject('case_order_changed', lambda value: value['cases'].reverse())
    reject('duplicate_original_print', lambda value: None,
           lambda changed: changed + '\n' + population.CASE_PREFIX + json.dumps(original['cases'][0]))
    reject('aggregate_check_count_changed', lambda value: value.update(checks=value['checks'] + 1))
    reject('source_identity_changed', lambda value: value.update(source_commit='0' * 40))
    reject('display_claim_changed', lambda value: value.update(display='headless' if rendered else 'Windows'))
    reject('shared_deadline_exceeded', lambda value: value.update(elapsed_msec=value['deadline_msec'] + 1))
    reject('shared_allowance_changed', lambda value: value.update(deadline_msec=value['deadline_msec'] + 1000))
    reject('watchdog_identity_changed', lambda value: value['watchdog_policy'].update(sha256='0' * 64))
    reject('failed_case_concealed', lambda value: selected(value).update(failures=['independent negative']))
    reject('resource_retirement_missing', lambda value: selected(value).pop('retirement'))
    reject('space_still_live', lambda value: selected(value)['retirement'].update(space_valid=True))
    reject('backend_census_missing', lambda value: selected(value)['retirement'].pop('backend_after'))
    reject('orphan_backend_shape', lambda value: selected(value)['retirement']['backend_after'].update(
        shapes=selected(value)['retirement']['backend_after']['shapes'] + 1))
    reject('backend_counter_missing', lambda value: selected(value)['retirement']['backend_before'].pop('ids'))
    reject('backend_counter_boolean', lambda value: (
        selected(value)['retirement']['backend_before'].update(ids=True),
        selected(value)['retirement']['backend_after'].update(ids=True)))
    reject('unbounded_sleep_opportunity', lambda value: selected(value).update(warmup_ticks=482))
    reject('population_identity_changed', lambda value: selected(value).update(requested_bodies=3))
    reject('window_truncated', lambda value: selected(value)['cold_post_admission'].update(elapsed_usec=3999999))
    reject('raw_tail_disagrees', lambda value: selected(value)['cold_post_admission'][
        'cost_distributions']['native_tick_ms'].update(p99=-1))
    reject('raw_sample_nan', lambda value: selected(value)['cold_post_admission'][
        'raw_cost_samples']['native_tick_ms'].append(float('nan')))
    reject('worker_policy_changed', lambda value: selected(value)['cold_post_admission'][
        'execution_after'].update(native_worker_request=999))
    reject('unmatched_authored_recipe', lambda value: selected(value).update(recipe_sha256='0' * 64))
    reject('missing_mutation', lambda value: selected(value).update(mutations=[]))
    reject('material_quantity_changed', lambda value: selected(value).update(final_structural_material_count=0))
    report = {
        'schema': 'objectshard-independent-population-matrix-review-v1',
        'scope': 'Original development semantic/inventory replay; hosted final source and package qualification remain separate.',
        'source_commit_recorded': source, 'rendered': rendered,
        'original_log_sha256': hashlib.sha256(raw.encode()).hexdigest(),
        'original_log_bytes': len(raw.encode()), 'original_cases': len(rows),
        'checks': original['checks'], 'elapsed_msec': original['elapsed_msec'],
        'validator_inputs_sha256': {name: hashlib.sha256((args.source / name).read_bytes()).hexdigest()
                                    for name in population.INPUTS},
        'positive_semantic_replay': True,
        'raw_inventory_files': sum(len(row['inventory_files']) for row in rows),
        'negative_controls': controls,
        'all_negative_controls_rejected': all(row['rejected'] for row in controls),
        'physical_owner_accepted': False, 'full_integrated_qualification': False}
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({key: report[key] for key in ('original_cases', 'checks', 'raw_inventory_files',
        'elapsed_msec', 'all_negative_controls_rejected')}))
    return int(not report['all_negative_controls_rejected'])


if __name__ == '__main__':
    raise SystemExit(main())
