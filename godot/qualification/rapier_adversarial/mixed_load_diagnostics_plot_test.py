#!/usr/bin/env python3
"""Exercise figure evidence rejection against copies of retained real receipts.

No engine or matplotlib is required. All mutations affect temporary copies;
the originals remain unchanged. The optional JSON report distinguishes these
synthetic corruption checks from additional physical experiments.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import tempfile

import mixed_load_diagnostics_plot as plot


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + '\n', encoding='utf-8')


def case_directory(root, control=False):
    summary = json.loads((root / 'summary.json').read_bytes())
    identity = plot.CASE_IDS['compound'][int(control)]
    result = next(row for row in summary['results'] if row['case'] == identity)
    return root / 'cases' / result['label']


def update_ledger(root, directory, filename):
    """Update the ordinary byte ledger so semantic checks must reject a fault."""
    evaluation_path = directory / 'evaluation.json'
    evaluation = json.loads(evaluation_path.read_bytes())
    evaluation['artifact_hashes'][filename] = plot.sha_file(directory / filename)
    write_json(evaluation_path, evaluation)
    summary = json.loads((root / 'summary.json').read_bytes())
    summary['results'] = [evaluation if row['label'] == evaluation['label'] else row
                          for row in summary['results']]
    write_json(root / 'summary.json', summary)


def update_checks(receipt):
    counts = {}
    for row in receipt['checks']:
        entry = counts.setdefault(row['code'], {'passed': 0, 'failed': 0})
        entry['passed' if row['passed'] else 'failed'] += 1
    receipt['check_counts'] = counts
    receipt['failures'] = sum(not row['passed'] for row in receipt['checks'])


def mutate(root, fault):
    control = fault in {'invented_semantic_step', 'unrelated_control_failure'}
    directory = case_directory(root, control)
    receipt_path = directory / 'receipt.json'
    if fault == 'stale_raw_hash':
        with receipt_path.open('ab') as stream:
            stream.write(b' ')
        return
    if fault == 'missing_identity_binding':
        summary = json.loads((root / 'summary.json').read_bytes())
        del summary['identity_sha256']
        write_json(root / 'summary.json', summary)
        return
    if fault == 'invented_semantic_step':
        path = directory / 'samples.jsonl'
        rows = [json.loads(line) for line in path.read_bytes().splitlines()]
        rows[30]['semantic_step_executed'] = True
        path.write_text(''.join(json.dumps(row, sort_keys=True) + '\n' for row in rows), encoding='utf-8')
        update_ledger(root, directory, path.name)
        return
    receipt = json.loads(receipt_path.read_bytes())
    if fault == 'missing_physical_oracle':
        index = next(index for index, row in enumerate(receipt['checks'])
                     if row['code'] == 'mixed_load_witness_position')
        del receipt['checks'][index]
        update_checks(receipt)
    elif fault == 'unbound_final_geometry':
        receipt['final_state'][0][2] += 0.5
    elif fault == 'relaxed_velocity_threshold':
        receipt['metrics']['mixed_load_registration']['velocity_error_max'] = 500.0
    elif fault == 'unrelated_control_failure':
        receipt['checks'].append({'code': 'injected_unrelated_failure', 'passed': False,
                                  'step': 31, 'details': {'synthetic': True}})
        update_checks(receipt)
    else:
        raise ValueError(f'Unknown synthetic corruption: {fault}')
    write_json(receipt_path, receipt)
    update_ledger(root, directory, receipt_path.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--compound-dir', type=Path, required=True)
    parser.add_argument('--single-dir', type=Path, required=True)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    if args.report and args.report.exists():
        parser.error('Report exists; preserve the prior result and choose a fresh path')
    inputs, _, _ = plot.assemble(args.compound_dir, args.single_dir)
    rows = [{'case': 'retained_inputs_accepted', 'passed': True,
             'bound_input_files': len(inputs.files)}]
    faults = {
        'stale_raw_hash': 'Input hash mismatch',
        'missing_identity_binding': 'Missing source/runtime identity binding',
        'missing_physical_oracle': 'Missing physical oracle',
        'unbound_final_geometry': 'Final geometry projection is not bound',
        'invented_semantic_step': 'Semantic flag sequence mismatch',
        'relaxed_velocity_threshold': 'Physical registration changed',
        'unrelated_control_failure': 'unrelated failure or lost its strict control signature',
    }
    for fault, expected in faults.items():
        with tempfile.TemporaryDirectory(prefix='mixed-load-figure-corruption-') as temporary:
            compound = Path(temporary) / 'compound'
            shutil.copytree(args.compound_dir, compound)
            mutate(compound, fault)
            try:
                plot.assemble(compound, args.single_dir)
            except plot.EvidenceError as exc:
                rejection = str(exc)
                rows.append({'case': fault, 'passed': expected in rejection,
                             'expected_rejection': expected, 'observed_rejection': rejection})
            else:
                rows.append({'case': fault, 'passed': False,
                             'expected_rejection': expected, 'observed_rejection': None})
    # Check that even the source/receipt originals used by all mutations survived.
    originals_unchanged = all(plot.sha_file(path) == record['sha256'] for path, record in inputs.files.items())
    rows.append({'case': 'original_inputs_unchanged', 'passed': originals_unchanged})
    report = {'schema': 'cybersand.rapier-adversarial.mixed-load-figure-integrity-tests.v1',
              'scope': 'synthetic integrity-corruption checks on temporary copies; no additional physics execution',
              'renderer_sha256': plot.sha_file(plot.__file__), 'test_source_sha256': plot.sha_file(__file__),
              'inputs': inputs.files, 'results': rows, 'passed': all(row['passed'] for row in rows)}
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        write_json(args.report, report)
    print(json.dumps({'passed': report['passed'], 'checks': len(rows),
                      'failed': [row['case'] for row in rows if not row['passed']]}))
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
