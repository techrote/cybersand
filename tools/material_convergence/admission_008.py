#!/usr/bin/env python3
"""Reconcile all original Material Renaissance requirements with Megaflora 008.

This is an evidence join, not a publisher. It keeps the original 45 verdicts
and their 37 mandatory flags byte-authenticated, retains the subsequent closure
003 record, and gives the current owner-authorised A/B contract a deliberately
narrow disposition. Missing evidence always remains incomplete.
"""
from __future__ import annotations

import argparse
from collections import Counter
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import re
import subprocess

import admission
import closure_register
import performance_closure_register

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = 'cybersand.megaflora-008.complete-admission.v1'
ADOPTION_007_SOURCE = 'cb5faaec72ac93fe2afe8d0c8cda84f3988b829f'
ADOPTION_007_PATH = 'docs/operations/megaflora/living-landscapes-admission-007/admission-register.json'
ADOPTION_007_SHA256 = 'd23fc6020bc60dada3b057a4cf32ef8bbe564432ee43c34558e4974c410d95a4'
EXTRA_REQUIREMENTS = (
    'scientific-successor-a', 'scientific-successor-b',
    'linux-windows-scientific-parity', 'living-landscapes-linux-graphical',
    'living-landscapes-windows-graphical', 'portable-windows-producer',
    'portable-windows-independent-consumer', 'cumulative-adoption-manifest',
    'source-dependent-reciprocal-consumers',
)
SUCCESSORS = frozenset(EXTRA_REQUIREMENTS[:3])
NATIVE_PATHS = ('native/include', 'native/src')
SCIENCE_PATHS = NATIVE_PATHS + (
    'native/bench/megaflora_scale.cpp',
    'native/bench/megaflora_recovery_admission_007.cpp',
)
NATIVE_REUSE = {
    **{key: SCIENCE_PATHS for key in SUCCESSORS},
    'ordinary-material-tail': NATIVE_PATHS + (
        'native/bench/material_renaissance.cpp',
        'tools/material_renaissance/benchmark.py',
    ),
}
AUTHORITY = {
    'source': 'Owner message: MEGAFLORA-DEFINITIVE-COMPLETION-008, 6 December 2026, section 4',
    'instruction': 'Preserve the qualified prospective scientific protocols: A — original-time disturbance while the ecosystem is still active. B — observation-derived sustained maturity, followed by the equivalent disturbance and matched recovery interval.',
    'scope': 'Prospective scientific admission only. Original fixed-time global-rest failures remain FAIL. No botanical cost, predecessor comparison, ordinary performance, graphical or delivery requirement is waived.',
    'prior_007_authority_record': 'docs/operations/megaflora/living-landscapes-admission-007/admission-register.json',
    'prior_007_record_claim': 'prospective replacement authorised in mission 007',
    'prior_007_direct_owner_statement_independently_recovered': False,
    'current_008_owner_direction_preserves_successor_contract': True,
}


def require(condition, message):
    if not condition:
        raise ValueError('Megaflora 008 admission: ' + message)


def git(repository, *args):
    return subprocess.check_output(['git', *args], cwd=repository)


def read_tracked(repository, path):
    """Sparse checkout does not remove a retained historical obligation."""
    return git(repository, 'show', 'HEAD:' + path)


def source_binding(repository, source, row):
    executed = row.get('executed_source_commit')
    require(isinstance(executed, str) and admission.SHA.fullmatch(executed),
            row['id'] + ' needs the actual executed implementation source')
    if executed == source:
        return {'kind': 'exact-source', 'executed_source_commit': executed,
                'evaluated_source_commit': source}
    paths = NATIVE_REUSE.get(row['id'])
    require(paths is not None, row['id'] + ' cannot inherit a differently sourced pass')
    require(row.get('independent_complete_input_review') is True,
            'native reuse needs an independent review of all actual execution inputs')
    identities = {}
    for path in paths:
        left = git(repository, 'rev-parse', executed + ':' + path).decode().strip()
        right = git(repository, 'rev-parse', source + ':' + path).decode().strip()
        require(left == right, 'affected input changed: ' + path)
        identities[path] = left
    return {'kind': 'identical-relevant-native-inputs', 'executed_source_commit': executed,
            'evaluated_source_commit': source, 'git_input_identities': identities,
            'execution_relabelled': False,
            'apparatus_custody': 'The cited independent review retains the original apparatus, compiler and raw input hashes.'}


def observation(repository, source, value):
    row = deepcopy(value)
    require(isinstance(row, dict) and isinstance(row.get('id'), str), 'typed requirement identity required')
    require(row.get('status') in admission.STATES, 'unknown current observation state')
    require(isinstance(row.get('reason'), str) and row['reason'], 'actual finding reason required')
    evidence = row.get('evidence', [])
    require(isinstance(evidence, list), 'evidence must be a list')
    if row['status'] == 'passed':
        require(evidence, 'a pass requires explicit independently reviewed evidence')
        for item in evidence:
            require(isinstance(item, dict) and isinstance(item.get('sha256'), str)
                    and re.fullmatch(r'[0-9a-f]{64}', item['sha256'])
                    and (item.get('url') or item.get('path')), 'evidence identity or digest missing')
        row['source_binding'] = source_binding(repository, source, row)
    elif row.get('executed_source_commit') is not None:
        # Old failures remain in their own evidence population; they must not be
        # presented as newly executed source results after an implementation fix.
        row['source_binding'] = source_binding(repository, source, row)
    row['evaluated_source_commit'] = source
    return row


def build(repository, source, observed, historical_bytes=None, previous_bytes=None, adoption_bytes=None):
    require(isinstance(source, str) and admission.SHA.fullmatch(source), 'full selected source required')
    require(git(repository, 'cat-file', '-t', source).strip() == b'commit', 'selected source is not a commit')
    if historical_bytes is None:
        historical_bytes = read_tracked(repository,
            'docs/audits/material-renaissance-admission-closure-003/historical-admission-register.json')
    if previous_bytes is None:
        previous_bytes = read_tracked(repository,
            'docs/audits/material-renaissance-admission-closure-003/final-qualification-register.json')
    require(hashlib.sha256(historical_bytes).hexdigest() == closure_register.HISTORICAL_SHA256,
            'original historical register bytes changed')
    require(hashlib.sha256(previous_bytes).hexdigest() == performance_closure_register.PREVIOUS_SHA256,
            'closure 003 final register bytes changed')
    if adoption_bytes is None:
        adoption_bytes = git(repository, 'show', ADOPTION_007_SOURCE + ':' + ADOPTION_007_PATH)
    require(hashlib.sha256(adoption_bytes).hexdigest() == ADOPTION_007_SHA256,
            'retained Megaflora 007 admission register bytes changed')
    adoption = json.loads(adoption_bytes)
    historical, previous = json.loads(historical_bytes), json.loads(previous_bytes)
    originals = historical['requirements']
    require(len(originals) == len({r['id'] for r in originals}) == 45,
            'all 45 unique original identities are required')
    require(sum(r['required_for_hosted_admission'] for r in originals) == 37,
            'all 37 original mandatory requirements are required')
    prior = {r['id']: r for r in previous['requirements']}
    require(set(prior) == {r['id'] for r in originals}, 'closure 003 omitted an original requirement')
    allowed = set(prior) | set(EXTRA_REQUIREMENTS)
    fresh = {}
    for value in observed:
        row = observation(repository, source, value)
        require(row['id'] in allowed and row['id'] not in fresh,
                'unknown or duplicate observation: ' + row['id'])
        if 'required_for_hosted_admission' in row:
            required = prior.get(row['id'], {}).get('required_for_hosted_admission', True)
            require(row['required_for_hosted_admission'] == required, 'mandatory scope changed')
        if row['id'] == 'original-early-cut-rest-precondition':
            require(row['status'] != 'passed',
                    'original fixed-time global-rest failure cannot be relabelled; use the prospective successor disposition')
        fresh[row['id']] = row

    def current(identity):
        return fresh.get(identity, {'id': identity, 'status': 'incomplete',
            'reason': 'No complete current-source observation supplied; previous outcomes are retained without transfer.',
            'evaluated_source_commit': source, 'executed_source_commit': None, 'evidence': []})

    extras = [dict(current(identity), required_for_hosted_admission=True)
              for identity in EXTRA_REQUIREMENTS]
    successors_complete = all(current(identity)['status'] == 'passed' for identity in SUCCESSORS)
    rows = []
    for original in originals:
        require(prior[original['id']]['historical_requirement'] == original,
                'historical verdict differs between preserved registers')
        row = dict(current(original['id']), required_for_hosted_admission=original['required_for_hosted_admission'],
                   historical_requirement=deepcopy(original),
                   previous_closure_requirement=deepcopy(prior[original['id']]))
        row['admission_disposition'] = 'satisfied' if row['status'] == 'passed' else 'unresolved'
        if original['id'] == 'original-early-cut-rest-precondition' and successors_complete:
            row['status'] = 'failed'
            row['admission_disposition'] = 'satisfied-by-authorized-prospective-successors'
            row['reason'] = 'Original fixed-time global-rest requirement remains FAIL; current-source A/B and cross-platform parity separately satisfy the owner-preserved prospective contract.'
            row['prospective_successor_ids'] = sorted(SUCCESSORS)
            row['historical_failure_relabelled'] = False
        rows.append(row)
    blocked = [r['id'] for r in rows if r['required_for_hosted_admission'] and r['admission_disposition'] == 'unresolved']
    blocked += [r['id'] for r in extras if r['status'] != 'passed']
    return {
        'schema': SCHEMA, 'mission': 'MEGAFLORA-DEFINITIVE-COMPLETION-008',
        'source_commit': source, 'source_tree': git(repository, 'rev-parse', source + '^{tree}').decode().strip(),
        'disposition': 'Draft/HOLD', 'requirements': rows, 'additional_requirements': extras,
        'original_requirement_count': 45, 'original_mandatory_requirement_count': 37,
        'additional_mandatory_requirement_count': len(extras),
        'historical_register_sha256': closure_register.HISTORICAL_SHA256,
        'previous_closure_register_sha256': performance_closure_register.PREVIOUS_SHA256,
        'retained_megaflora_007_register': {
            'source_commit': ADOPTION_007_SOURCE, 'path': ADOPTION_007_PATH,
            'sha256': ADOPTION_007_SHA256, 'record': adoption,
            'scope': 'Immutable earlier register, including then-current unfinished outcomes and rejected candidates. Current 008 status is determined separately.',
        },
        'megaflora_007_requirement_mapping': {
            'successors.A': 'scientific-successor-a',
            'successors.B': 'scientific-successor-b',
            'scientific_acceptance': 'linux-windows-scientific-parity',
            'current_ordinary_tail': 'ordinary-material-tail',
            'unrelated_gates.windows_graphical': 'living-landscapes-windows-graphical',
            'unrelated_gates.portable_windows': ['portable-windows-producer', 'portable-windows-independent-consumer'],
        },
        'status_counts': dict(sorted(Counter(r['status'] for r in rows + extras).items())),
        'blocking_requirements': blocked, 'mandatory_requirements_satisfied': not blocked,
        'prospective_scientific_authority': deepcopy(AUTHORITY),
        'historical_outcomes_rewritten': False, 'physical_owner_acceptance': False,
        'production_runtime_publication_authorized': False, 'automatic_merge_authorized': False,
        'ready_promotion_authorized': False,
        'scope': 'All original 45 requirements remain. Only fixed-time global-rest prospective admission can use the authorised A/B successor disposition. Scientific parity cannot close original botanical costs, predecessor comparison, ordinary latency, graphical or portable delivery.',
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repository', type=Path, default=ROOT)
    parser.add_argument('--source', required=True)
    parser.add_argument('--observations', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--enforce', action='store_true')
    args = parser.parse_args()
    require(not args.output.exists(), 'choose a new output; preserve earlier snapshots')
    observed = json.loads(args.observations.read_text()) if args.observations else []
    result = build(args.repository, args.source, observed)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({k: result[k] for k in ('source_commit', 'original_requirement_count',
        'original_mandatory_requirement_count', 'blocking_requirements')}))
    if args.enforce and not result['mandatory_requirements_satisfied']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
