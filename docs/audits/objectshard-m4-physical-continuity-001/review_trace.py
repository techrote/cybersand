#!/usr/bin/env python3
"""Offline identity-specific review of an original repeated-corrosion receipt.
No backend execution, no source/receipt relabelling, no unsupported capability credit.
"""
import argparse
import copy
import hashlib
import json
import math
from pathlib import Path
import zipfile

SCHEMA = 'objectshard-m4-repeated-corrosion-v1'
MEMBER = 'resilience-focused/test_object_shard_m4_repeated_corrosion.log'


def require(value, why):
    if not value:
        raise ValueError(why)


def decode(raw):
    rows = [json.loads(line) for line in raw.decode().splitlines()
            if line.startswith('{') and SCHEMA in line]
    require(len(rows) == 1, 'expected one original receipt')
    return rows[0]


def identity(body):
    parts = tuple(map(int, body['identity'].split(':')))
    require(len(parts) == 5 and min(parts) > 0, 'invalid body identity')
    return parts[:4], parts[4]


def review(receipt, source):
    require(receipt['schema'] == SCHEMA and receipt['source_commit'] == source,
            'receipt source/schema mismatch')
    require(not receipt['failures'] and receipt['checks'] > 0, 'producer did not pass')
    e = receipt['evidence']
    frames = {}
    prior_tick = None
    for sample in e['trace']:
        tick = sample['tick']
        require(prior_tick is None or tick == prior_tick + 1, 'missing or repeated completed tick')
        prior_tick = tick
        require(not sample['held_reason'], 'held frame')
        rows = {}
        rids = set()
        for body in sample['bodies']:
            key, revision = identity(body)
            require(key[0] == sample['world_generation'] and key not in rows
                    and body['rid'] not in rids and body['rid'] > 0,
                    'world, owner or RID conflict')
            require(body['exact_identity'] is True and body['shape_count'] > 0
                    and body['structural'] > 0 and len(body['pose']) == 3
                    and all(math.isfinite(x) for x in body['pose']), 'invalid installed witness')
            rows[key] = (revision, body)
            rids.add(body['rid'])
        frames[tick] = rows
    results = []
    require([r['round'] for r in e['rounds']] == [1, 2, 3], 'round inventory differs')
    for r in e['rounds']:
        t, end = r['first_damage_tick'], r['final_tick']
        require(end - t == 48 and t - 1 in frames and end in frames, 'missing damage window')
        require(r['wood_before'] - r['wood_after'] == r['destroyed_after'] - r['destroyed_before'] > 0
                and r['authored_after'] == r['authored_before'], 'unbound aggregate chemistry')
        before, after = frames[t-1], frames[t]
        candidates = []
        for key, (revision, body) in after.items():
            if key not in before:
                continue
            old_rev, old = before[key]
            if body['structural'] >= old['structural']:
                continue
            require(revision > old_rev and body['rid'] == old['rid'], 'damage identity mismatch')
            previous_rev = revision
            contacts = same_revision_contacts = asleep = observations = 0
            travel = angle = 0.0
            first_contact = None
            gap = None
            for tick in range(t+1, end+1):
                row = frames[tick].get(key)
                if row is None or row[1]['rid'] != body['rid']:
                    gap = tick
                    break
                rev, b = row
                require(rev >= previous_rev, 'geometry revision regressed')
                previous_rev = rev
                observations += 1
                asleep += int(b['sleeping'])
                if any(c['kind'] in ('terrain', 'shard') for c in b['contacts']):
                    contacts += 1
                    same_revision_contacts += int(rev == revision)
                    if first_contact is None:
                        first_contact = tick
                travel = max(travel, math.dist(b['pose'][:2], body['pose'][:2]))
                angle = max(angle, abs(math.remainder(b['pose'][2]-body['pose'][2], math.tau)))
            candidates.append(dict(owner=list(key), rid=body['rid'], revision_before=old_rev,
                revision_after=revision, structural_before=old['structural'], structural_after=body['structural'],
                observations=observations, contacts=contacts, same_revision_contacts=same_revision_contacts,
                first_contact_tick=first_contact, sleeping_observations=asleep, maximum_translation=travel,
                maximum_wrapped_angle_delta=angle, first_identity_gap=gap,
                status='OBSERVED_SAME_BODY_CONTACT' if gap is None and contacts else 'NOT_ESTABLISHED'))
        results.append(dict(round=r['round'], damage_tick=t, final_tick=end, candidates=candidates,
            status='OBSERVED_SAME_BODY_CONTACT' if candidates and all(
                c['status']=='OBSERVED_SAME_BODY_CONTACT' for c in candidates) else 'NOT_ESTABLISHED'))
    return dict(schema='objectshard-identity-review-v1', source_commit=source, producer_checks=receipt['checks'],
                observations=len(frames), rounds=results, scope='historical receipt replay; no new physics or per-cell lineage claim')


def controls(receipt, source):
    base = review(receipt, source)
    require(all(r['status']=='OBSERVED_SAME_BODY_CONTACT' for r in base['rounds']), 'positive control not established')
    key = tuple(base['rounds'][0]['candidates'][0]['owner'])
    start, end = base['rounds'][0]['damage_tick'], base['rounds'][0]['final_tick']
    result = ['original_positive']
    # The aggregate producer flag stays true; strip only the damaged body's contacts.
    altered = copy.deepcopy(receipt)
    for s in altered['evidence']['trace']:
        if start < s['tick'] <= end:
            for b in s['bodies']:
                if identity(b)[0] == key:
                    b['contacts'] = []
    require(altered['evidence']['rounds'][0]['continued_contact'] is True, 'aggregate control changed')
    require(review(altered, source)['rounds'][0]['status']=='NOT_ESTABLISHED', 'unrelated contact credited')
    result.append('unrelated_contact_not_credited')
    altered = copy.deepcopy(receipt)
    for s in altered['evidence']['trace']:
        if s['tick'] == start+1:
            for b in s['bodies']:
                if identity(b)[0] == key:
                    b['rid'] += 1000000
    require(review(altered, source)['rounds'][0]['status']=='NOT_ESTABLISHED', 'RID substitution credited')
    result.append('rid_substitution_not_credited')
    for name, mutation in [('missing_tick', lambda d: d['evidence']['trace'].pop(10)),
                           ('wrong_source', lambda d: d.update(source_commit='other')),
                           ('held_frame', lambda d: d['evidence']['trace'][10].update(held_reason='synthetic'))]:
        altered = copy.deepcopy(receipt)
        mutation(altered)
        try:
            review(altered, source)
        except ValueError:
            result.append(name+'_rejected')
        else:
            raise AssertionError(name+' unexpectedly accepted')
    return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('archive', type=Path)
    p.add_argument('--source', required=True)
    p.add_argument('--sha256', required=True)
    p.add_argument('--controls', action='store_true')
    args = p.parse_args()
    digest = hashlib.sha256(args.archive.read_bytes()).hexdigest()
    require(digest == args.sha256, 'archive hash mismatch')
    with zipfile.ZipFile(args.archive) as z:
        require(z.testzip() is None and z.namelist().count(MEMBER)==1, 'invalid archive/member inventory')
        raw = z.read(MEMBER)
        entries = len(z.namelist())
    receipt = decode(raw)
    result = review(receipt, args.source)
    result.update(archive_sha256=digest, archive_entries=entries, log_sha256=hashlib.sha256(raw).hexdigest())
    if args.controls:
        result['controls'] = controls(receipt, args.source)
    print(json.dumps(result, indent=2, allow_nan=False))


if __name__ == '__main__':
    main()
