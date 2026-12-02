#!/usr/bin/env python3
"""Reduce an original failed two-tab recovery receipt; never claim a root cause."""
import argparse
import hashlib
import json
from pathlib import Path
from zipfile import ZipFile


def reduce(report):
    c = report.get('contender_launch', {})
    obs = c.get('observations', [])
    last = obs[-1] if obs else {}
    progress = last.get('loader', {}).get('status-progress', {})
    runtime = last.get('runtime', {})
    workers = last.get('workers', {})
    transport = c.get('transport', {})
    requests = transport.get('requests', [])
    checks = report.get('checks', [])
    acknowledged = any(x.get('name') == 'exclusive-owner-initial-save-durable-generation'
                       and x.get('ok') is True and x.get('after_generation', 0) > x.get('before_generation', 0)
                       for x in checks)
    conditions = {
        'original_failure': report.get('status') == 'failed',
        'owner_save_acknowledged': acknowledged,
        'launcher_timeout': 'Timeout 120000ms' in report.get('failure', '') and 'at launcher (' in report.get('failure', ''),
        'contender_activated': c.get('activated') is True,
        'failed_observation': last.get('label') == 'launcher-failed',
        'visible_focused': last.get('visibility') == 'visible' and last.get('focused') is True,
        'isolated': last.get('cross_origin_isolated') is True and last.get('shared_array_buffer') is True,
        'full_progress': isinstance(progress.get('max'), (int, float)) and progress['max'] > 0 and progress.get('value') == progress['max'],
        'no_observed_runtime': runtime.get('present') is False and last.get('scene') is None and last.get('native_available') is None,
        'no_observed_worker_creation': workers.get('created') == 0,
        'observed_requests_completed': bool(requests) and transport.get('omitted_requests') == 0 and transport.get('observed_requests') == len(requests) and all(x.get('status') == 200 and isinstance(x.get('completed_ms'), (int, float)) for x in requests),
    }
    return {'source': report.get('build_info', {}).get('source_commit'),
            'tree': report.get('build_info', {}).get('source_tree'),
            'profile': report.get('build_info', {}).get('profile'),
            'classification': 'prelaunch-stall-after-observed-downloads' if all(conditions.values()) else 'inconclusive',
            'conditions': conditions, 'original_status': report.get('status'),
            'checks': [{'name': x.get('name'), 'ok': x.get('ok')} for x in checks],
            'progress_bytes': [progress.get('value'), progress.get('max')],
            'last_elapsed_ms': last.get('elapsed_ms'), 'observed_requests': len(requests),
            'root_cause': None, 'persistence_failure_proven': False,
            'scope': 'Receipt observations only; no new browser execution or root-cause determination.'}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('archive', type=Path)
    p.add_argument('--sha256', required=True)
    p.add_argument('--source', required=True)
    args = p.parse_args()
    digest = hashlib.sha256(args.archive.read_bytes()).hexdigest()
    if digest != args.sha256:
        p.error('archive SHA-256 mismatch')
    with ZipFile(args.archive) as z:
        if z.testzip() is not None:
            p.error('archive CRC mismatch')
        names = [n for n in z.namelist() if n.endswith('/report.json') or n == 'report.json']
        if len(names) != 1:
            p.error('expected exactly one report.json')
        result = reduce(json.loads(z.read(names[0])))
    if result['source'] != args.source:
        p.error('source mismatch')
    result['archive_sha256'] = digest
    result['archive_crc_verified'] = True
    print(json.dumps(result, indent=2, sort_keys=True))


if __name__ == '__main__':
    main()
