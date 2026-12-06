#!/usr/bin/env python3
"""Compare sealed Linux/MSVC successor science after independent source review.

Reads ZIP members in place. Only declared timer, worker scheduling telemetry and
process storage estimates are excluded from cross-platform semantic equality;
every authoritative cells/CYPS snapshot is rehashed byte for byte.
"""
from __future__ import annotations
import argparse
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import zipfile

import admission_007_review as science

RAW_NAMES = {'removed-sites.csv', 'erased-sites.csv', 'ticks.csv', 'quiet-checks.csv',
             'site-events.csv', 'snapshots.jsonl', 'events.jsonl'}
STORAGE_FIELDS = {'owned_storage_estimate_bytes', 'reservation_estimate_bytes'}
TICK_TELEMETRY = {'native_ns', 'observed_workers'}


def require(condition, reason):
    if not condition:
        raise ValueError('cross-platform science: ' + reason)


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def sealed(archive, directory, name, entry):
    require(entry['retained_as'] == name + '.gz', 'retained member name changed')
    packed = archive.read(directory + '/' + entry['retained_as'])
    require(digest(packed) == entry['retained_sha256'], 'compressed member changed')
    raw = gzip.decompress(packed)
    require(len(raw) == entry['bytes'] and digest(raw) == entry['sha256'], 'raw member changed')
    return raw


def csv_rows(raw):
    reader = csv.DictReader(io.StringIO(raw.decode('utf-8'), newline=''))
    require(reader.fieldnames and len(reader.fieldnames) == len(set(reader.fieldnames)),
            'missing or duplicate CSV columns')
    rows = list(reader)
    require(all(None not in row and None not in row.values() for row in rows), 'malformed CSV row')
    return reader.fieldnames, rows


def compare(linux_archive, windows_archive, linux_review, windows_review):
    reviews = [json.loads(path.read_text()) for path in (linux_review, windows_review)]
    for review in reviews:
        require(review['status'] == 'PASS-SUCCESSORS-HISTORICAL-FAILURE-RETAINED'
                and review['required_worker_population_complete'] is True
                and review['historical_refusals'] == 4 and review['observer_processes'] == 8,
                'complete independent source/science review required')
    require(reviews[0]['candidate_source'] == reviews[1]['candidate_source'], 'candidate source differs')
    expected = {(mode, role, workers) for mode in ('fixed-time-disturbance', 'matched-post-damage')
                for role in ('control', 'candidate') for workers in (1, 4)}
    counts = {'semantic_tick_rows': 0, 'authoritative_snapshot_pairs': 0,
              'seed_recipe_pairs': 0, 'biological_snapshot_pairs': 0,
              'maturity_observation_pairs': 0, 'sealed_members_per_platform': 0}
    pairs = []
    with zipfile.ZipFile(linux_archive) as left, zipfile.ZipFile(windows_archive) as right:
        for archive in (left, right):
            require(len(archive.namelist()) == len(set(archive.namelist())), 'duplicate ZIP member')
        reports = [json.loads(archive.read('science/report.json')) for archive in (left, right)]
        for archive, report, review in zip((left, right), reports, reviews):
            require(digest(archive.read('science/report.json')) == review['report_sha256']
                    and report['candidate'] == review['candidate_source']
                    and report['apparatus_ref'] == review['apparatus_ref'], 'review/producer source join changed')
        runs = [{(r['protocol'], r['role'], r['workers']): r for r in report['runs']} for report in reports]
        require(all(set(value) == expected and len(report['runs']) == 8
                    for value, report in zip(runs, reports)), 'source/worker/protocol population differs')
        for key in sorted(expected):
            dirs = ['science/' + run[key]['directory'] for run in runs]
            require(dirs[0] == dirs[1], 'run layout differs')
            rawsets = [json.loads(archive.read(directory + '/raw-inventory.json'))
                       for archive, directory in zip((left, right), dirs)]
            require(all(len(entries) == 7 and {e['path'] for e in entries} == RAW_NAMES for entries in rawsets),
                    'raw population differs')
            raw = [{e['path']: sealed(archive, directory, e['path'], e) for e in entries}
                   for archive, directory, entries in zip((left, right), dirs, rawsets)]
            fields_rows = [csv_rows(value['ticks.csv']) for value in raw]
            require(fields_rows[0][0] == fields_rows[1][0], 'work columns differ')
            semantic = [[{k: v for k, v in row.items() if k not in TICK_TELEMETRY} for row in rows]
                        for _, rows in fields_rows]
            require(semantic[0] == semantic[1], 'semantic tick ledger differs')
            reviewed_runs = [next(r for r in review['results']
                                 if (r['protocol'], r['role'], r['workers']) == key)
                             for review in reviews]
            expected_ticks = reviewed_runs[0]['completed_ticks']
            require(expected_ticks == reviewed_runs[1]['completed_ticks']
                    and len(semantic[0]) == expected_ticks, 'incomplete archived tick ledger')
            counts['semantic_tick_rows'] += len(semantic[0])
            for name in ('removed-sites.csv', 'erased-sites.csv', 'site-events.csv', 'quiet-checks.csv'):
                a, b = csv_rows(raw[0][name]), csv_rows(raw[1][name])
                require(a == b, name + ' differs')
                if name == 'quiet-checks.csv': counts['maturity_observation_pairs'] += len(a[1])
            for name in ('snapshots.jsonl', 'events.jsonl'):
                decoded = [[json.loads(line) for line in value[name].decode().splitlines()] for value in raw]
                if name == 'snapshots.jsonl':
                    decoded = [[{k: v for k, v in row.items() if k not in STORAGE_FIELDS} for row in rows]
                               for rows in decoded]
                    counts['biological_snapshot_pairs'] += len(decoded[0])
                require(decoded[0] == decoded[1], name + ' semantics differ')
            recipes = [archive.read(directory + '/seed-recipe.rects').replace(b'\r\n', b'\n')
                       for archive, directory in zip((left, right), dirs)]
            require(recipes[0] == recipes[1] and digest(recipes[0]) == science.protocol.RECIPE_SHA256,
                    'seed recipe differs beyond registered newline serialization')
            counts['seed_recipe_pairs'] += 1
            snapshots = [json.loads(archive.read(directory + '/snapshot-inventory.json'))
                         for archive, directory in zip((left, right), dirs)]
            reviewed_names = []
            for review in reviews:
                matching = [row for row in review['comparisons']
                            if tuple(row['left']) == key or tuple(row['right']) == key]
                require(matching, 'run absent from independent literal comparison')
                reviewed_names.append({item['name'] for row in matching for item in row['literal_pairs']})
            require(set(snapshots[0]) == set(snapshots[1]) == reviewed_names[0] == reviewed_names[1],
                    'authoritative snapshot population differs')
            for name in sorted(snapshots[0]):
                require(name.endswith(('.cells', '.cyps')), 'unexpected authoritative snapshot')
                a = sealed(left, dirs[0], name, snapshots[0][name])
                b = sealed(right, dirs[1], name, snapshots[1][name])
                require(a == b, 'authoritative snapshot bytes differ: ' + name)
                pairs.append({'protocol': key[0], 'role': key[1], 'workers': key[2],
                              'name': name, 'bytes': len(a), 'sha256': digest(a)})
                counts['authoritative_snapshot_pairs'] += 1
            counts['sealed_members_per_platform'] += 7 + len(snapshots[0])
    return {'schema': 'cybersand.megaflora-008.cross-platform-science.v1', 'status': 'PASS',
            'candidate_source': reviews[0]['candidate_source'], 'counts': counts,
            'archives': [{ 'platform': label, 'sha256': digest(path.read_bytes()), 'bytes': path.stat().st_size}
                         for label, path in (('linux', linux_archive), ('windows', windows_archive))],
            'independent_reviews': [{'apparatus_ref': r['apparatus_ref'], 'review_sha256': digest(p.read_bytes()),
                                    'reviewer_source_sha256': r['reviewer_source_sha256']}
                                   for r, p in zip(reviews, (linux_review, windows_review))],
            'authoritative_snapshot_pairs': pairs, 'excluded_tick_telemetry': sorted(TICK_TELEMETRY),
            'excluded_process_storage_estimates': sorted(STORAGE_FIELDS),
            'historical_refusals_per_platform': 4, 'historical_failure_relabelled': False,
            'maturity_discovery_replayed_by_independent_readers': True,
            'native_execution_repeated': False, 'performance_claim': False,
            'physical_owner_acceptance': False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('linux-archive', 'windows-archive', 'linux-review', 'windows-review', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    args = parser.parse_args()
    require(not args.output.exists(), 'retain previous reviews; choose a fresh output')
    result = compare(args.linux_archive, args.windows_archive, args.linux_review, args.windows_review)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({'status': result['status'], **result['counts']}))


if __name__ == '__main__': main()
