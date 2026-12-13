#!/usr/bin/env python3
"""Compare historical log groups with newly executed, source-bound campaigns.

Never promotes a physical failure or rewrites original outcomes. Group matching
is not exact original configuration matching: the historical index is log-only.
"""
from __future__ import annotations
import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path

from package_rapier_adversarial import inspect_campaign
from run_rapier_adversarial import strict_json_loads
from input_delivery_evidence import audit as audit_input_delivery, PREFIXES as INPUT_PREFIXES

ROOT = Path(__file__).resolve().parents[2]
LEDGER = ROOT / 'godot/qualification/rapier_adversarial/closure_historical_log_index.json'
POLICY = ROOT / 'tools/ci/rapier_adversarial_policy.json'
HISTORICAL = {'PASS': 383, 'DEGRADED': 7, 'FAIL': 26, 'CONTROL_DETECTED': 162, 'CONTROL_INVALID': 42}
NONPASS = {k: HISTORICAL[k] for k in ('DEGRADED', 'FAIL', 'CONTROL_INVALID')}
DISPOSITIONS = set(HISTORICAL) | {'CONTROL_MISSED'}
SOURCE = '2527391887398b44346f02ca399ce6850a69c232'
TARGET = '98e8bd06eca11b4ef47d6bad99cc9492c37f1d15'
JOBS = {142395205046: ('linux', 'direct'), 142395205372: ('windows', 'owned'),
        142395205458: ('windows', 'direct'), 142395205480: ('linux', 'owned')}
FULL = ('smoke', 'corpus', 'matrix', 'soak', 'service-64', 'service-128', 'service-256')
NEW_PREFIXES = ('wrench_', 'owned_sleep_false_', 'input_cold_', 'input_queue_')


def load(path):
    return strict_json_loads(Path(path).read_text(encoding='utf-8'))


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def historical_rows(data):
    if (data.get('schema') != 'cybersand.rapier-adversarial-closure.historical-log-index.v1'
            or data.get('source_run') != 46575011283 or data.get('lab_commit') != SOURCE
            or data.get('target_commit') != TARGET or data.get('totals') != HISTORICAL):
        raise ValueError('historical_identity')
    rows = data['rows']
    if not isinstance(rows, list) or Counter(x['original'] for x in rows) != NONPASS:
        raise ValueError('historical_nonpass_counts')
    keys = set()
    for row in rows:
        key = (row['job_id'], row['suite'], row['ordinal'])
        if key in keys or JOBS.get(row['job_id']) != (row['os'], row['adapter']):
            raise ValueError('historical_execution_identity')
        keys.add(key)
        if row.get('new_result') != 'NOT_RUN' or not row.get('classification'):
            raise ValueError('historical_verdict_modified')
    return rows


def group_key(suite, case, bodies):
    return (str(suite), str(case), int(bodies))


def compare_groups(old, fresh):
    before = defaultdict(list)
    after = defaultdict(list)
    for row in old:
        before[group_key(row['suite'], row['case_id'], row['bodies'])].append(row)
    for row in fresh:
        after[group_key(row['suite'], row['case'], row['bodies'])].append(row)
    matrix = []
    for key, rows in sorted(before.items()):
        current = after[key]
        matrix.append({'suite': key[0], 'case': key[1], 'bodies': key[2],
            'historical_counts': dict(Counter(r['original'] for r in rows)),
            'historical_ordinals': [r['ordinal'] for r in rows],
            'historical_classifications': sorted({r['classification'] for r in rows}),
            'fresh_counts': dict(Counter(r['disposition'] for r in current)),
            'fresh_labels': [r['label'] for r in current],
            'comparison_scope': ('GROUP_COUNTS_ONLY' if len(rows) == len(current)
                else 'CARDINALITY_DIFFERS_OR_NOT_RUN')})
    return matrix


def read_campaign(root, platform, adapter, lab_source, target_source):
    info = inspect_campaign(root)
    if info['errors']:
        raise ValueError('campaign_custody:' + ','.join(info['errors']))
    identity = load(root / 'identity.json')
    campaign = load(root / 'campaign.json')
    plan = load(root / 'plan.json')
    if (identity.get('lab_source') != lab_source or identity.get('target_source') != target_source
            or not str(identity.get('platform', '')).lower().startswith(platform)
            or identity.get('owner_physical_acceptance') is not False
            or identity.get('policy_sha256') != sha(POLICY)
            or campaign.get('policy_sha256') != sha(POLICY)):
        raise ValueError('campaign_source_identity')
    results = campaign['results']
    if len(plan) != len(results) or len({r['label'] for r in results}) != len(results):
        raise ValueError('plan_result_cardinality')
    if Counter(r['disposition'] for r in results) != campaign.get('counts'):
        raise ValueError('campaign_count_mismatch')
    fresh = []
    for index, (cfg, row) in enumerate(zip(plan, results)):
        label = f"{index:04d}-{cfg['label']}-r{cfg['repetition']}"
        if (cfg.get('adapter') != adapter or row.get('configuration') != cfg
                or row.get('case') != cfg.get('id') or row.get('label') != label
                or row.get('disposition') not in DISPOSITIONS):
            raise ValueError('result_plan_binding:' + label)
        directory = root / 'cases' / label
        if load(directory / 'evaluation.json') != row:
            raise ValueError('result_evaluation_binding:' + label)
        hashes = row.get('artifact_hashes', {})
        receipt_path = directory / 'receipt.json'
        steps = None
        input_audit = None
        if 'receipt.json' in hashes:
            receipt = load(receipt_path)
            steps = receipt.get('semantic_steps')
            if row['case'].startswith(INPUT_PREFIXES):
                samples = [strict_json_loads(line) for line in (directory / 'samples.jsonl').read_text(encoding='utf-8').splitlines()]
                events = [strict_json_loads(line) for line in (directory / 'events.jsonl').read_text(encoding='utf-8').splitlines()]
                input_audit = audit_input_delivery(receipt, cfg, samples, events)
                if input_audit['errors']:
                    raise ValueError('input_delivery_audit:' + label + ':' + ','.join(input_audit['errors']))
        elif not row.get('errors'):
            raise ValueError('missing_receipt_binding:' + label)
        fresh.append({'suite': root.name, 'case': row['case'], 'bodies': cfg['bodies'],
            'label': label, 'repetition': cfg['repetition'], 'disposition': row['disposition'],
            'errors': row.get('errors', []), 'failed_check_codes': row.get('failed_check_codes', []),
            'semantic_steps': steps, 'performance_envelope': row.get('performance_envelope'),
            'latency_usec': row.get('latency_usec'), 'throughput': row.get('throughput'),
            'cost_usec': row.get('cost_usec'), 'resource_accounting': row.get('resource_accounting'),
            'peak_reported_contact_points': row.get('peak_reported_contact_points'),
            'peak_sleeping_bodies': row.get('peak_sleeping_bodies'),
            'peak_godot_static_memory_bytes': row.get('peak_godot_static_memory_bytes'),
            'trace_digest': row.get('trace_digest'), 'artifact_hashes': hashes,
            'input_delivery_audit': input_audit})
    return {'suite': root.name, 'input_delivery_audits': sum(r['input_delivery_audit'] is not None for r in fresh),
            'recomputed_motion_checks': sum((r['input_delivery_audit'] or {}).get('recomputed_motion_checks', 0) for r in fresh),
            'identity_sha256': sha(root / 'identity.json'),
            'campaign_sha256': sha(root / 'campaign.json'), 'counts': campaign['counts'],
            'same_build_repeat_digests': campaign.get('same_build_repeat_digests', [])}, fresh


def build_report(root, platform, adapter, lab_source, target_source, coverage):
    old = [r for r in historical_rows(load(LEDGER)) if (r['os'], r['adapter']) == (platform, adapter)]
    records, fresh, errors = [], [], []
    for suite in FULL if coverage == 'full' else ('smoke',):
        try:
            campaign, rows = read_campaign(root / suite, platform, adapter, lab_source, target_source)
            records.append(campaign)
            fresh.extend(rows)
        except (OSError, ValueError, KeyError, TypeError) as exc:
            errors.append(f'{suite}:{exc}')
    return {'schema': 'cybersand.rapier-adversarial-closure.comparison.v1',
        'lab_source': lab_source, 'target_source': target_source, 'platform': platform,
        'adapter': adapter, 'coverage': coverage, 'historical_run': 46575011283,
        'historical_ledger_sha256': sha(LEDGER), 'historical_nonpassing': len(old),
        'historical_verdicts_changed': False, 'owner_physical_acceptance': False,
        'comparison_scope': 'grouped by suite/case/requested population; historical log-only index, not exact config or trace equality',
        'custody_valid': not errors, 'custody_errors': errors, 'campaigns': records,
        'fresh_counts': dict(Counter(r['disposition'] for r in fresh)),
        'fresh_semantic_steps': sum(r['semantic_steps'] for r in fresh if type(r['semantic_steps']) is int),
        'rows_with_reader_errors': sum(bool(r['errors']) for r in fresh),
        'before_after': compare_groups(old, fresh),
        'new_specimens': [r for r in fresh if r['case'].startswith(NEW_PREFIXES)],
        'service_specimens': [r for r in fresh if r['suite'].startswith('service-')]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, required=True)
    parser.add_argument('--platform', choices=('linux', 'windows'), required=True)
    parser.add_argument('--adapter', choices=('direct', 'owned', 'bridge'), required=True)
    parser.add_argument('--lab-source', required=True)
    parser.add_argument('--target-source', required=True)
    parser.add_argument('--coverage', choices=('focused', 'smoke', 'full'), required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error('comparison output exists; preserve previous report')
    report = build_report(args.root, args.platform, args.adapter, args.lab_source, args.target_source, args.coverage)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open('x', encoding='utf-8') as stream:
        json.dump(report, stream, indent=2, sort_keys=True, allow_nan=False)
        stream.write('\n')
    summary = {k: report[k] for k in ('lab_source', 'target_source', 'platform', 'adapter', 'coverage',
        'historical_nonpassing', 'custody_valid', 'custody_errors', 'fresh_counts', 'fresh_semantic_steps',
        'rows_with_reader_errors')}
    summary['new_specimen_counts'] = dict(Counter(r['disposition'] for r in report['new_specimens']))
    summary['service_specimen_counts'] = dict(Counter(r['disposition'] for r in report['service_specimens']))
    summary['input_delivery_audits'] = sum(r.get('input_delivery_audits',0) for r in report['campaigns'])
    summary['recomputed_motion_checks'] = sum(r.get('recomputed_motion_checks',0) for r in report['campaigns'])
    print(json.dumps(summary, sort_keys=True, allow_nan=False), flush=True)
    return 0 if report['custody_valid'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
