#!/usr/bin/env python3
"""Independent standalone receipt reduction; no physical runtime claim."""
import argparse
import csv
import hashlib
import itertools
import json
from pathlib import Path

SIZES = (1, 2, 4, 8, 16, 17, 32, 64)
SEGMENTS = (1, 2, 4, 8, 16)
MATERIALS = (7, 43, 62)
POPULATIONS = (1, 8, 16, 32, 64, 128, 256, 512, 1024, 4096)


def load(path):
    schemas, rows = {}, {}
    for record in csv.reader(path.read_text().splitlines()):
        if record[0].startswith('# '):
            name = record[0][2:]
            schemas[name] = record[1:]
            rows[name] = []
        else:
            name = record[0]
            if len(record) != len(schemas[name]) + 1:
                raise ValueError(f'column count: {name}')
            rows[name].append(dict(zip(schemas[name], record[1:])))
    return rows


def matrix(rows, fields, expected):
    keys = [tuple(int(r[k]) for k in fields) for r in rows]
    if len(keys) != len(set(keys)) or set(keys) != set(expected):
        raise ValueError('missing, extra or duplicate registered cases')


def reduce(discrete, sweep):
    first = load(discrete)
    walls, pops = first['thin_wall'], first['population']
    swept = load(sweep)['plane_sweep']
    dims = ('proxy', 'segments', 'material', 'cells', 'geometry')
    expected = tuple(itertools.product((0, 1), SEGMENTS, MATERIALS, SIZES, (0, 1, 2)))
    matrix(walls, dims, expected)
    matrix(swept, dims, expected)
    matrix(pops, ('proxy', 'segments', 'roster'), itertools.product((0, 1), (1, 4), POPULATIONS))
    cases = []
    for name, rows in [('discrete', walls), ('swept_plane', swept)]:
        for r in rows:
            if name == 'discrete':
                valid = r['custody'] == '1' and r['crossed'] == '0' and float(r['max_sampled_intrusion']) <= .25
            else:
                valid = (r['custody'] == '1' and r['refused'] == '0' and int(r['completed']) == 30
                         and float(r['max_sampled_intrusion']) <= .25 and float(r['relative_positive_energy_gain']) <= 1e-9
                         and float(r['correction']) <= 1e-5 and int(r['max_events_per_segment']) <= 64)
            disposition = 'PASS' if valid else 'FAIL'
            if disposition != r['disposition']:
                raise ValueError(f'oracle disagreement: {name} {r}')
            cases.append({'case_id': name + '/' + '/'.join(r[k] for k in dims), 'disposition': disposition, 'receipt': r})
    for r in pops:
        n, s, t = (int(r[k]) for k in ('roster', 'segments', 'ticks'))
        counts = r['custody'] == '1' and int(r['updates']) == n*s*t and int(r['min_moving']) == n and int(r['max_escaped']) == 0
        cases.append({'case_id': 'population/' + '/'.join(r[k] for k in ('proxy','segments','roster')),
                      'disposition': 'INCONCLUSIVE' if counts else 'FAIL', 'custody_activity_control': counts, 'receipt':r})
    from collections import Counter
    return {'schema': 'cybersand.m5.microfragment.standalone.v1', 'scope': 'synthetic floor and plane; not actual World or selected backend',
            'input_sha256': {str(p.name):hashlib.sha256(p.read_bytes()).hexdigest() for p in (discrete,sweep)},
            'summary': {name:dict(Counter(r['disposition'] for r in cases if r['case_id'].startswith(name+'/'))) for name in ('discrete','swept_plane','population')},
            'cases':cases, 'not_run':['matched actual full-rigid comparison', 'actual mixed World', 'selected-backend batching', 'chemistry and native debris transfer', 'sleep/wake', 'dense rubble scaling', 'native worker scaling', 'Windows owner evaluator']}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('discrete', type=Path)
    parser.add_argument('sweep', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    result = reduce(args.discrete, args.sweep)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps(result['summary'], sort_keys=True))
