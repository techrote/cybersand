#!/usr/bin/env python3
"""Admit one explicit ObjectShard convergence campaign on its dedicated branch."""
from __future__ import annotations

import json
import os
from pathlib import Path
import re
import common

BRANCH = 'integration/objectshard-m4-convergence-20261129'
REQUEST = '.github/objectshard-mainline-run.json'
SCHEMA = 'objectshard-mainline-campaign-v1'


def validate(value: dict) -> dict:
    common.require(isinstance(value, dict) and set(value) == {
        'schema', 'request_sequence', 'phase', 'runtime_run', 'runtime_attempt', 'runtime_source'},
        'Unexpected campaign request fields')
    common.require(value['schema'] == SCHEMA and type(value['request_sequence']) is int
                   and value['request_sequence'] > 0, 'Invalid campaign identity or sequence')
    common.require(value['phase'] in ('hold', 'build', 'qualify', 'delivery'), 'Unknown campaign phase')
    if value['phase'] == 'qualify':
        common.require(type(value['runtime_run']) is int and value['runtime_run'] > 0
                       and type(value['runtime_attempt']) is int and value['runtime_attempt'] > 0
                       and isinstance(value['runtime_source'], str)
                       and re.fullmatch(r'[0-9a-f]{40}', value['runtime_source']),
                       'Qualification requires an exact original runtime run/attempt/source')
    else:
        common.require(all(value[name] is None for name in ('runtime_run', 'runtime_attempt', 'runtime_source')),
                       'Fresh build/delivery/hold may not name a reused runtime')
    return value


def main() -> None:
    root = common.ROOT
    source = common.admit_source(root)
    raw = (root / REQUEST).read_bytes()
    common.require(raw == common.git(root, 'show', 'HEAD:' + REQUEST), 'Request is not committed source')
    value = validate(json.loads(raw))
    common.require(os.environ.get('GITHUB_REPOSITORY') == 'techrote/cybersand'
                   and os.environ.get('GITHUB_REF') == 'refs/heads/' + BRANCH
                   and os.environ.get('GITHUB_EVENT_NAME') == 'push'
                   and os.environ.get('GITHUB_SHA') == source['source_commit'],
                   'Campaign is limited to the explicit integration-branch push')
    result = dict(value)
    if value['phase'] != 'qualify':
        result.update(runtime_run=os.environ['GITHUB_RUN_ID'], runtime_attempt=os.environ['GITHUB_RUN_ATTEMPT'],
                      runtime_source=source['source_commit'])
    if os.environ.get('GITHUB_OUTPUT'):
        with open(os.environ['GITHUB_OUTPUT'], 'a', encoding='utf-8') as stream:
            for key in ('phase', 'runtime_run', 'runtime_attempt', 'runtime_source'):
                stream.write(f'{key}={result[key]}\n')
    print(json.dumps({'request': result, 'source': source, 'physical_acceptance': 'HOLD'}, indent=2))


if __name__ == '__main__':
    main()
