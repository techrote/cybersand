#!/usr/bin/env python3
"""Compare the retained SIGKILL prefix with the completed same-source reactive run."""
from __future__ import annotations
import argparse
import gzip
import hashlib
import json
from pathlib import Path


def original(path: Path) -> bytes:
    return gzip.decompress(path.read_bytes()) if path.suffix == '.gz' else path.read_bytes()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--failed', type=Path, required=True)
    parser.add_argument('--completed', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    failed_meta = json.loads((args.failed / 'metadata.json').read_text())
    completed_meta = json.loads((args.completed / 'metadata.json').read_text())
    prefix_raw = original(args.failed / 'step-journal.jsonl.gz')
    prefix = [record['row'] for line in prefix_raw.splitlines()
              if (record := json.loads(line)).get('event') == 'sample']
    result_raw = original(args.completed / 'result.json.gz')
    result = json.loads(result_raw)
    complete = {row['step']: row for row in result['steps']}
    fields = ('step', 'manual_steps', 'native_tick', 'body_states', 'native_contacts',
              'native_displaced', 'native_unresolved', 'scanned_cells',
              'active_blocks', 'scheduler_jobs', 'wave_flow')
    def physical(row: dict) -> dict:
        selected = {key: row.get(key) for key in fields}
        selected['coupling_body_actions'] = row['native_response']['bodies']
        selected['response_associated'] = row['native_response']['associated_with_observed_snapshot']
        return selected
    differences = []
    for row in prefix:
        if row['step'] not in complete:
            differences.append({'step': row['step'], 'reason': 'No matching completed-run row'})
            continue
        left, right = physical(row), physical(complete[row['step']])
        different = [key for key in left if left[key] != right[key]]
        if different:
            differences.append({'step': row['step'], 'fields': different})
    identity_fields = ('application_source', 'apparatus_sha256', 'runner_sha256',
                       'config_sha256', 'godot_sha256', 'native_sha256', 'rapier_sha256')
    checks = {
        'same_recorded_source_runtime_apparatus_config': all(failed_meta[k] == completed_meta[k] for k in identity_fields),
        'failed_attempt_sigkill_and_not_runner_timeout': failed_meta.get('exit_code') == -9 and failed_meta.get('timed_out') is False,
        'failed_attempt_has_no_final_result': not any((args.failed / f).exists() for f in ('result.json', 'result.json.gz')),
        'completed_attempt_passed': completed_meta.get('process_and_assertions_passed') is True,
        'nonempty_retained_prefix': bool(prefix),
        'exact_selected_prefix_equality': not differences,
    }
    report = {
        'schema': 'rr002-reactive-prefix-review-v1',
        'evidence_class': 'post-hoc independent reduction of original measured records',
        'failed_original_journal_sha256': hashlib.sha256(prefix_raw).hexdigest(),
        'completed_original_result_sha256': hashlib.sha256(result_raw).hexdigest(),
        'compared_rows': len(prefix), 'completed_rows': len(result['steps']),
        'first_step': prefix[0]['step'] if prefix else None,
        'last_step': prefix[-1]['step'] if prefix else None,
        'projection_fields': list(fields) + ['coupling_body_actions', 'response_associated'],
        'checks': checks, 'all_reduction_checks_passed': all(checks.values()),
        'differences': differences,
        'interpretation': 'A matching prefix narrows observed divergence before termination; it does not establish why SIGKILL occurred or complete the interrupted experiment.',
        'limits': ['No kernel/OOM diagnosis is available.', 'The repeat is not a same-resource-state control.',
                   'No full cell-state hash or owner-hardware inference.',
                   'Timing, wall timestamps and publication serials are intentionally outside this mechanical/work projection.']}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'passed': report['all_reduction_checks_passed'], 'compared_rows': len(prefix), 'differences': len(differences)}))
    return 0 if report['all_reduction_checks_passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
