#!/usr/bin/env python3
"""Retain original and closure-003 obligations beside source-bound closure-004.

This is the final accounting surface, not a publisher or an acceptance waiver.
Original scientific failures remain failures when a supplementary protocol passes.
"""
from __future__ import annotations

import argparse
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import re

import closure_register

ROOT = Path(__file__).resolve().parents[2]
PREVIOUS = ROOT / 'docs/audits/material-renaissance-admission-closure-003/final-qualification-register.json'
PREVIOUS_SHA256 = '720a591afdfc25639c4c19fd870eac8f3458b78454b8d4ead7993633e2badd4c'
PREVIOUS_SOURCE = '58186571629d0eba0cd9616b14b04b60921c77a5'
SCIENTIFIC = frozenset(('botanical-original-costs', 'original-early-cut-rest-precondition'))
BLOCKERS = SCIENTIFIC | {'matched-botanical-forest-8192x1024',
                        'ordinary-material-tail', 'final-runtime-lfs-publication'}


def require(condition, reason):
    if not condition:
        raise ValueError('closure-004 register: ' + reason)


def runtime_identities(value, source):
    require(isinstance(value, dict) and set(value).issubset({'linux', 'windows'}),
            'runtime identities must use actual supported platforms')
    for target, row in value.items():
        require(isinstance(row, dict) and row.get('source_commit') == source and row.get('platform') == target and
                isinstance(row.get('sha256'), str) and re.fullmatch(r'[0-9a-f]{64}', row['sha256']) and
                type(row.get('bytes')) is int and row['bytes'] > 0 and
                isinstance(row.get('manifest_sha256'), str) and re.fullmatch(r'[0-9a-f]{64}', row['manifest_sha256']) and
                row.get('status') in ('built-candidate', 'validated-development-runtime') and row.get('evidence'),
                'runtime must name exact source, actual bytes and its authenticated build/provenance evidence')
    return deepcopy(value)


def build(historical_bytes, previous_bytes, current, findings=None, runtimes=None):
    require(hashlib.sha256(previous_bytes).hexdigest() == PREVIOUS_SHA256,
            'the original closure-003 register bytes changed')
    previous = json.loads(previous_bytes)
    require(previous.get('source_commit') == PREVIOUS_SOURCE and previous.get('requirement_count') == 45 and
            set(previous.get('blocking_requirements', [])) == BLOCKERS,
            'the complete five-blocker predecessor population is required')
    result = closure_register.build(historical_bytes, current, findings)
    source = result['source_commit']
    identities = runtime_identities(runtimes or {}, source)
    prior = {row['id']: row for row in previous['requirements']}
    require(len(prior) == 45, 'duplicate predecessor requirement')
    rows = result['requirements']
    require(set(prior).issubset({row['id'] for row in rows}), 'a retained requirement was removed')
    for row in rows:
        if row['id'] in prior:
            old = prior[row['id']]
            require(not old['required_for_hosted_admission'] or row['required_for_hosted_admission'],
                    'a closure-003 mandatory requirement became optional: ' + row['id'])
            row['previous_closure_requirement'] = deepcopy(old)
            row['previous_closure_source'] = PREVIOUS_SOURCE
        row['current_implementation_source'] = source
        observation = row.get('selected_observation')
        row['current_executed_source'] = (observation.get('source_commit') if observation else
                                         row.get('executed_source_commit'))
        require(row['current_executed_source'] in (None, source),
                'an earlier execution was relabelled as the current implementation')
        row['current_runtime_identities'] = identities
        row['runtime_evidence_limit'] = (None if identities else
            'No final-source binary identity supplied to this accounting snapshot; no inherited runtime is relabelled.')
        row['owner_scientific_adjudication_required'] = row['id'] in SCIENTIFIC and row['status'] != 'passed'
        row['remaining_limitations'] = [] if row['status'] == 'passed' else [row['reason']]
        row['final_admission_outcome'] = row['status']
    result.update(schema='cybersand.material-closure-004.admission.v1',
        mission='MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004',
        previous_closure_register_sha256=PREVIOUS_SHA256,
        previous_closure_source=PREVIOUS_SOURCE,
        original_mandatory_blockers_retained=sorted(BLOCKERS),
        runtime_identities=identities,
        owner_scientific_decisions=[],
        authorized_extended_predecessor_observation={
            'requirement': 'matched-botanical-forest-8192x1024',
            'authority': 'MATERIAL-RENAISSANCE-PERFORMANCE-CLOSURE-004 sections 4 and 8',
            'scope': 'Separately registered unchanged predecessor completion only. Original timeouts remain censored; every candidate retains its 600-native-second budget. Complete same-host balanced comparisons and all current-source custody checks are still required.',
            'original_outcomes_rewritten': False},
        acceptance_contract_replacement_authorized=False,
        predecessor_outcomes_transferred=False,
        scope='Original 45 requirements and complete closure-003 outcomes retained verbatim. Fresh source-bound observations determine current status. Scientific supplements do not replace historical failures; all physical-owner acceptance remains pending.')
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--current', type=Path, required=True)
    parser.add_argument('--findings', type=Path)
    parser.add_argument('--runtime-identities', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--enforce', action='store_true')
    args = parser.parse_args()
    require(not args.output.exists(), 'retain earlier snapshots; choose a fresh output')
    result = build(closure_register.HISTORICAL_PATH.read_bytes(), PREVIOUS.read_bytes(),
        json.loads(args.current.read_text()), json.loads(args.findings.read_text()) if args.findings else None,
        json.loads(args.runtime_identities.read_text()) if args.runtime_identities else None)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({key: result[key] for key in
                     ('source_commit', 'requirement_count', 'status_counts', 'blocking_requirements')}))
    if args.enforce and not result['mandatory_requirements_passed']:
        raise SystemExit(1)


if __name__ == '__main__': main()
