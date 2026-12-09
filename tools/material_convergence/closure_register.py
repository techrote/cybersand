#!/usr/bin/env python3
"""Retain all 45 historical records beside fresh, source-bound admission evidence.

This final review includes runtime publication itself. It is deliberately
separate from the publisher's execution-only register and grants no waiver.
"""
from __future__ import annotations
import argparse
from collections import Counter
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import admission

HISTORICAL_SHA256 = '17d0a3b0e697f7f0fce492d096761ed236e2ccb04b2153a97fc3bc7bd1aec5fd'
HISTORICAL_SOURCE = '6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b'
HISTORICAL_PATH = Path(__file__).resolve().parents[2] / 'docs/audits/material-renaissance-admission-closure-003/historical-admission-register.json'
SCHEMA = 'cybersand.material-convergence.closure.v1'


def current_row(row: dict, source: str) -> dict:
    if not isinstance(row, dict) or not isinstance(row.get('id'), str) or not row['id']:
        raise ValueError('Requirement needs a nonempty identity')
    if row.get('status') not in admission.STATES or type(row.get('required_for_hosted_admission')) is not bool:
        raise ValueError('Requirement needs a typed scope and an established admission state')
    if not isinstance(row.get('reason'), str) or not row['reason']:
        raise ValueError('Requirement needs its actual reason')
    selected = row.get('selected_observation')
    if selected is not None:
        if selected.get('source_commit') != source or selected.get('status') != row['status']:
            raise ValueError('Selected observation differs from current source or disposition')
    elif row.get('source_commit') != source:
        if row['status'] != 'incomplete' or row['id'] not in {gate.key for gate in admission.GATES}:
            raise ValueError('Finding does not bind the selected source')
    elif not row.get('evidence'):
        raise ValueError('Reviewed findings require explicit evidence')
    return deepcopy(row)


def build(historical_bytes: bytes, current: dict, findings: list[dict] | None = None) -> dict:
    if hashlib.sha256(historical_bytes).hexdigest() != HISTORICAL_SHA256:
        raise ValueError('Original 45-requirement snapshot bytes changed')
    historical = json.loads(historical_bytes)
    if historical.get('source_commit') != HISTORICAL_SOURCE or len(historical['requirements']) != 45:
        raise ValueError('Historical population or source changed')
    source = current.get('source_commit')
    if not isinstance(source, str) or not admission.SHA.fullmatch(source):
        raise ValueError('A full current implementation source is required')
    if current.get('schema') != admission.SCHEMA:
        raise ValueError('Use the established hosted execution register')
    fresh = {}
    for value in current.get('requirements', []) + (findings or []):
        row = current_row(value, source)
        if row['id'] in fresh:
            raise ValueError('Duplicate current requirement: ' + row['id'])
        fresh[row['id']] = row
    if not {gate.key for gate in admission.GATES}.issubset(fresh):
        raise ValueError('Current execution register omitted registered gates')
    rows = []
    for original in historical['requirements']:
        row = fresh.pop(original['id'], None)
        if row is None:
            row = {'id': original['id'], 'required_for_hosted_admission': original['required_for_hosted_admission'],
                   'source_commit': source, 'status': 'incomplete', 'selected_observation': None,
                   'reason': 'No fresh source-bound review for this retained requirement; original verdict is preserved below.'}
        if original['required_for_hosted_admission'] and not row['required_for_hosted_admission']:
            raise ValueError('An original mandatory requirement cannot become optional: ' + row['id'])
        row['historical_requirement'] = deepcopy(original)
        row['historical_source_commit'] = HISTORICAL_SOURCE
        rows.append(row)
    rows.extend(fresh.values())
    blocked = [r['id'] for r in rows if r['required_for_hosted_admission'] and r['status'] != 'passed']
    return {'schema': SCHEMA, 'mission': 'MATERIAL-RENAISSANCE-ADMISSION-CLOSURE-003',
            'source_commit': source, 'disposition': 'Draft/HOLD', 'requirements': rows,
            'historical_register_sha256': HISTORICAL_SHA256, 'historical_requirement_count': 45,
            'requirement_count': len(rows), 'status_counts': dict(sorted(Counter(r['status'] for r in rows).items())),
            'blocking_requirements': blocked, 'mandatory_requirements_passed': not blocked,
            'historical_blocking_requirements': historical['blocking_requirements'],
            'current_execution_register_sha256': hashlib.sha256(json.dumps(current, sort_keys=True, separators=(',', ':')).encode()).hexdigest(),
            'physical_owner_acceptance': 'incomplete', 'automatic_promotion_authorized': False,
            'scope': 'Final review, including publication. No publisher action or acceptance-contract revision is authorized. No old-source pass is transferred.'}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--historical', type=Path, default=HISTORICAL_PATH)
    parser.add_argument('--current', type=Path, required=True)
    parser.add_argument('--findings', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--enforce', action='store_true')
    args = parser.parse_args()
    result = build(args.historical.read_bytes(), json.loads(args.current.read_text()),
                   json.loads(args.findings.read_text()) if args.findings else [])
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({key: result[key] for key in ('source_commit', 'requirement_count', 'status_counts', 'blocking_requirements')}))
    if args.enforce and not result['mandatory_requirements_passed']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
