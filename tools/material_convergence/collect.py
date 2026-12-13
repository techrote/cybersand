"""Collect complete exact-attempt hosted metadata using the accepted CI client."""
from __future__ import annotations
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ci'))
from performance_history import GitHub
import admission


def inventory(client, endpoint: str, kind: str) -> dict:
    rows = []
    for page in range(1, 31):
        payload = client.json(f'{endpoint}?per_page=100&page={page}')
        batch = payload.get(kind)
        if not isinstance(batch, list):
            raise ValueError('Invalid inventory: ' + kind)
        rows.extend(batch)
        if len(batch) < 100:
            if type(payload.get('total_count')) is not int or len(rows) != payload['total_count']:
                raise ValueError('Incomplete or changing pagination: ' + kind)
            if len({row['id'] for row in rows}) != len(rows):
                raise ValueError('Duplicate inventory IDs: ' + kind)
            return {'total_count': len(rows), kind: rows}
    raise ValueError('Inventory exceeds the bounded collection window: ' + kind)


def collect(client, run_id: int, attempt: int, source: str, output: Path) -> list[dict]:
    if not admission.positive_int(run_id) or not admission.positive_int(attempt) or not admission.SHA.fullmatch(source):
        raise ValueError('Full source, run and positive attempt are required')
    if output.exists():
        raise ValueError('Retain earlier snapshots; select a fresh output directory')
    output.mkdir(parents=True)
    root = f'/repos/techrote/cybersand/actions/runs/{run_id}'
    artifacts = inventory(client, root + '/artifacts', 'artifacts')
    snapshots = []
    for number in range(1, attempt + 1):
        run = client.json(root + f'/attempts/{number}')
        if run.get('id') != run_id or run.get('run_attempt') != number or run.get('head_sha') != source:
            raise ValueError('Collected run differs from the executing source/attempt')
        endpoint = root + f'/attempts/{number}/jobs'
        snapshot = {'observed_at': datetime.now(timezone.utc).isoformat(), 'run': run,
                    'jobs_endpoint': endpoint, 'jobs': inventory(client, endpoint, 'jobs'),
                    'artifacts': artifacts}
        errors = admission.snapshot_errors(snapshot)
        if errors:
            raise ValueError('; '.join(errors))
        (output / f'attempt-{number}.json').write_text(json.dumps(snapshot, indent=2) + '\n', encoding='utf-8')
        snapshots.append(snapshot)
    return snapshots


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--enforce', action='store_true')
    parser.add_argument('--extended-forest', type=Path)
    args = parser.parse_args()
    if os.environ['GITHUB_REPOSITORY'] != 'techrote/cybersand':
        raise ValueError('This collector is scoped to the material integration repository')
    source = os.environ['GITHUB_SHA']
    snapshots = collect(GitHub(os.environ['GITHUB_TOKEN']), int(os.environ['GITHUB_RUN_ID']),
                        int(os.environ['GITHUB_RUN_ATTEMPT']), source, args.output)
    forest = None
    if args.extended_forest is not None:
        try:
            import extended_admission
            import publication
            forest = extended_admission.replay(args.extended_forest, source, publication)
        except Exception as error:
            forest = {'source_commit': source, 'status': 'invalid',
                      'reason': 'Extended forest archive replay refused: ' + str(error)}
        (args.output / 'forest-composite.json').write_text(json.dumps(forest, indent=2) + '\n', encoding='utf-8')
    register = admission.build_register(source, snapshots, extended_forest=forest)
    (args.output / 'admission-register.json').write_text(json.dumps(register, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'source': source, 'blocking_requirements': register['blocking_requirements']}))
    if args.enforce and not register['hosted_execution_gates_passed']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
