#!/usr/bin/env python3
"""Independent continuing mixed-World event, custody and resource oracle.

The closed historical oracle is unchanged. This version admits only explicit
authored RedBrick erase sinks, actual representation transfers and acknowledged
resting compact retirement. No chemistry or unobserved source/sink is inferred.
"""
from __future__ import annotations
import argparse
import copy
import json
from pathlib import Path
import sys

from canonical import digest_value, integer, require
from reduce_engine import quantiles, reduce_source_partition, reduce_transfer, vector
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_retirement import physical, reduce_retirement
from reduce_micro_roster import roster_inventory
from reduce_micro_reuse import selected_transfer
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'native_debris'))
from reduce_renaissance_native import direct_claims, motion, owner_identity, preserve as preserve_claims, snapshot_payload

MARKER = 'M5_RENAISSANCE_MIXED_RESULT '
PAYLOAD = ('material', 'state_a', 'state_b', 'temperature', 'role', 'incarnation')


def motion_status(status):
    if status.get('pending') is not True:
        return status
    retirement = status.get('retirement', {})
    require(retirement.get('phase') == 'Prepared' and retirement.get('world_credited_atoms') == 0 and
            retirement.get('pending') is True, 'Only a zero-credit resting reservation may retain a paused motion observation')
    # A reservation owns no additional matter and advances no time. Validate
    # its explicit pending state here; the reusable native motion oracle then
    # reads the unchanged detached cohort without relabelling material custody.
    return {**status, 'pending': False}


def claims(status):
    if 'debris' not in status:
        require(not status.get('motion', []), 'Native claims exist without their owner lane')
        return {}
    return motion(motion_status(status))


def preserve(before, after):
    return preserve_claims(motion_status(before), motion_status(after))


def native_readback(checkpoint):
    normalized = []
    for row in checkpoint['native_readback']:
        cell = row['actual']
        require(cell.get('ok') is True and cell.get('owner') == 'World' and
                row['stored_material'] == cell['material'], 'Native inspection does not read actual World material')
        normalized.append({**{k: row[k] for k in ('serial', 'x', 'y', 'mask')},
                           **{k: cell[k] for k in ('material', 'state_a', 'state_b', 'temperature')}})
    direct_claims({'status': motion_status(checkpoint['m5_status']), 'native_readback': normalized})


def retirement_readback(checkpoint):
    credits = checkpoint['m5_status'].get('retirement', {}).get('native_credit', [])
    expected = {(c['x'], c['y']): tuple(c[k] for k in PAYLOAD[:4]) for c in credits}
    rows = checkpoint['retirement_native_readback']; actual = {}
    require(len(expected) == len(credits) == len(rows), 'Independent retirement native readback is incomplete')
    for row in rows:
        cell = row['actual']; point = (row['x'], row['y'])
        require(point not in actual and cell.get('ok') is True and cell.get('owner') == 'World' and row['mask'] == 0 and
                row['stored_material'] == cell['material'], 'Retired material missing, protected or duplicated')
        actual[point] = tuple(cell[k] for k in PAYLOAD[:4])
    require(actual == expected, 'Independent native inspection disagrees with exact compact retirement credit')


def source_debit(expected_full, source):
    captured = source['capture']; parent = digest_value(captured['source_id'])
    for atom in captured['atoms']:
        require(expected_full.pop((parent, atom['source_index']), None) ==
                tuple(atom[k] for k in PAYLOAD), 'Actual transfer debits absent or changed source material')


def check_cut(event, expected_full):
    require(event['material'] == 43 and event['count'] == 1, 'Unregistered authored destruction sink')
    before, after = event['source_before'], event['source_after']
    for key in ('id', 'generation', 'session'):
        if key in before or key in after:
            require(digest_value(before[key]) == digest_value(after[key]), 'Cut changes source identity: '+key)
    left, right = snapshot_payload(before), snapshot_payload(after)
    removed = set(left)-set(right)
    require(len(removed) == 1 and right == {i: value for i, value in left.items() if i not in removed},
            'Managed cut changed unrelated source material')
    index = next(iter(removed)); payload = left[index]; parent = digest_value(before['id'])
    require(payload[:5] == (43, 0, 0, 200, 1) and expected_full.pop((parent, index), None) == payload,
            'Authored sink differs from complete authoritative source inventory')
    receipt = event['receipt']
    require(receipt.get('ok') is True and receipt.get('accepted', True) is True,
            'Managed structural cut was refused or unacknowledged')
    for key in ('geometry_revision', 'material_revision', 'topology_revision'):
        require(digest_value(after[key]) > digest_value(before[key]), 'Cut source revision did not advance: '+key)
    if 'authored_sinks' in receipt:
        sinks = receipt['authored_sinks']
        require(receipt['removed_cells'] == 1 and len(sinks) == 1 and
                digest_value(sinks[0]['source_id']) == parent and sinks[0]['source_index'] == index and
                tuple(sinks[0][k] for k in PAYLOAD) == payload and receipt.get('motion_witnesses_reconciled') is True,
                'Actual continuing-cut sink or native witness acknowledgement differs')
    return parent, index


def cohort(checkpoint, admitted, full_resources, space):
    status = checkpoint['m5_status']; observed = roster_inventory(checkpoint['inventory'])
    actual = {digest_value(p['resource_id']): p for p in checkpoint['actual_physical']}
    require(len(actual) == len(checkpoint['actual_physical']) == len(admitted) and
            not full_resources.intersection(actual), 'Missing, duplicate or disguised compact resources')
    require(len(observed['compact']) == len(admitted) and not observed['held'],
            'Completed mixed checkpoint has unexpected compact or held custody')
    complete_full = {}
    bodies = [s for s in checkpoint['full_snapshot']['shards'] if s.get('owns_inventory') is True]
    require(len(bodies) == 16, 'Full snapshot has missing or added material owners')
    for body in bodies:
        identity = digest_value(body['id'])
        require(body.get('has_body') is True and body.get('geometry_pending') is False and
                digest_value(body['geometry_revision']) == digest_value(body['applied_physics_revision']),
                'Continuing parent geometry is uninstalled or unacknowledged')
        for index, payload in snapshot_payload(body).items():
            require((identity, index) not in complete_full, 'Repeated full snapshot material identity')
            complete_full[(identity, index)] = payload
    require(complete_full == observed['full'], 'Independent complete full snapshot and inventory differ')
    for tx, item in admitted.items():
        require(tx in observed['compact'], 'Live authoritative compact transaction disappeared')
        row, payload = observed['compact'][tx]; o = row['observation']; rid = item['resource']
        require(payload == item['source']['capture']['atoms'] and row['slot'] == item['slot'] and
                digest_value(o['resource_id']) == rid and digest_value(o['destination_generation']) == item['generation'] and
                digest_value(o['space_id']) == space and rid in actual,
                'Compact custody, generation, material or space changed')
        for key in ('transaction', 'reservation_generation', 'owner_generation', 'component_digest', 'geometry_revision'):
            require(digest_value(o[key]) == digest_value(item['observation'][key]), 'Live compact identity changed: '+key)
        require(digest_value(row['completed_native_tick']) == checkpoint['native_tick'],
                'Compact completed native frontier differs from World')
        raw_physical(actual[rid], item['source']['capture'], rid, space, vector(o['pose'], 6, 'compact pose'))
    if status.get('enabled') is True:
        retirement = status.get('retirement', {}); reserved = retirement.get('phase') == 'Prepared'
        require(status.get('pending') is reserved and len({key[0] for key in observed['full']}) == 16 and
                status.get('microfragment_count', 0) == len(admitted), 'Mixed World changed ordinary roster/custody')
        for row, _ in observed['compact'].values():
            require(row['retirement_pending'] is (reserved and row['slot'] == retirement['slot']),
                    'Unexpected per-slot retirement reservation')
    return observed, actual


def reduce_report(report):
    require(report.get('ok') is True and report.get('failures') == [], 'Actual continuing mixed specimen failed')
    require(len(report['records']) == 1, 'Exactly one continuing mixed World required')
    case = report['records'][0]
    require(case['case_id'] == 'M5-R6-continuing-mixed-lifecycle-001', 'Unregistered continuing mixed specimen')
    checkpoints = case['checkpoints']; events = case['events']; intervals = case['intervals']
    require(isinstance(checkpoints, list) and len(checkpoints) >= 12 and isinstance(events, list) and events,
            'Missing continuing World checkpoints or attributable events')
    labels = [c['label'] for c in checkpoints]
    require(len(set(labels)) == len(labels), 'Duplicate continuing checkpoint label')
    event_at = {}
    for event in events:
        require(event['after_label'] in labels and event['after_label'] != labels[0], 'Event has no subsequent checkpoint')
        event_at.setdefault(event['after_label'], []).append(event)
    initial = roster_inventory(checkpoints[0]['inventory'])
    require(not initial['held'] and not initial['compact'] and len({key[0] for key in initial['full']}) == 16,
            'Initial complete sixteen-body inventory required')
    expected_full, expected_native = dict(initial['full']), list(initial['native'])
    expected_total = list(initial['complete']); admitted, historical = {}, {}
    full_rows = case['physical_full_roster']
    full_resources = {digest_value(r['rid']) for r in full_rows}
    spaces = {digest_value(r['space']) for r in full_rows}
    require(len(full_rows) == len(full_resources) == 16 and min(full_resources) > 0 and len(spaces) == 1 and
            all(r.get('installed') is True for r in full_rows), 'Missing actual sixteen full-body resource cohort')
    space = next(iter(spaces)); require(space > 0, 'Missing selected mechanical space')
    world_identity = digest_value(checkpoints[0]['m5_status']['world_identity'])
    require(world_identity > 0, 'Missing actual authoritative World identity')
    previous = None; cuts, transfers, retirements, reuses = [], [], [], []
    simultaneous = []; continuing_cuts = []; retired_slots = {}; native_transactions = set()
    native_identity = None; declared_native = set(); retired_native = set(); previous_native = set()
    for checkpoint in checkpoints:
        tick = integer(checkpoint['native_tick'], 'completed native tick', 1, (1 << 53)-1)
        status = checkpoint['m5_status']
        require(digest_value(status['world_identity']) == world_identity and digest_value(status['tick']) == tick,
                'Checkpoint changes native World or mixes completed frontiers')
        if previous is not None:
            require(tick >= previous['native_tick'], 'Completed native frontier moved backward')
        for event in event_at.get(checkpoint['label'], []):
            kind = event['kind']; before = event.get('status_before', previous['m5_status'])
            after = event.get('status_after', status); old_claims = claims(before)
            require(set(old_claims) <= declared_native-retired_native, 'Material event contains an unknown or resurrected native serial')
            require(digest_value(before['tick']) == tick == digest_value(after['tick']),
                    'Actual material operation advances semantic time')
            if kind == 'cut':
                parent, index = check_cut(event, expected_full); expected_total[43] -= 1
                if old_claims: preserve(before, after)
                if admitted:
                    receipt = event['receipt']; physical_cohort = receipt.get('compact_physical_cohort', [])
                    require(len(physical_cohort) == len(admitted) and 'authored_sinks' in receipt,
                            'Active-compact cut lacks complete actual resource/sink observations')
                    actual_by_id = {digest_value(p['resource_id']): p for p in physical_cohort}
                    require(len(actual_by_id) == len(admitted), 'Duplicate compact cut observations')
                    for item in admitted.values():
                        rid = item['resource']; require(rid in actual_by_id, 'Cut lost an earlier compact resource')
                        physical(actual_by_id[rid], item['source']['capture']['atoms'],
                                 item['source']['capture']['bounds'][2], rid, space, True)
                    if old_claims:
                        continuing_cuts.append({'parent': str(parent), 'cell': index, 'tick': tick,
                                                'compact': len(admitted), 'moving_native': len(old_claims)})
                cuts.append({'parent': str(parent), 'cell': index, 'tick': tick})
            elif kind == 'transfer':
                receipt = event['receipt']; tx = digest_value(receipt['transaction'])
                require(tx not in historical and tx not in native_transactions, 'Duplicate committed transfer identity')
                require(digest_value(receipt['world_identity']) == world_identity and digest_value(receipt['tick']) == tick,
                        'Transfer belongs to another World/frontier')
                if receipt['destination'] == 'microfragment':
                    selected = selected_transfer(receipt); o = selected['microfragment']['observation']
                    rid = digest_value(o['resource_id'])
                    actual = [p for p in checkpoint['actual_physical'] if digest_value(p['resource_id']) == rid]
                    require(len(actual) == 1, 'Actual newly installed compact resource missing')
                    source, reduced = reduce_micro_transfer(selected, actual[0]); source_debit(expected_full, source)
                    slot, generation = selected['micro_slot'], digest_value(o['destination_generation'])
                    require(slot not in {v['slot'] for v in admitted.values()} and
                            generation not in {v['generation'] for v in historical.values()},
                            'Authoritative compact slot or generation reused without retirement')
                    item = {'source': source, 'observation': o, 'resource': rid, 'slot': slot, 'generation': generation}
                    admitted[tx] = item; historical[tx] = item
                    if slot in retired_slots:
                        old = retired_slots[slot]
                        require(generation > old['generation'] and rid != old['resource'],
                                'Retired capacity reused stale generation/resource')
                        reuses.append({'slot': slot, 'old_generation': str(old['generation']), 'generation': str(generation),
                                       'resource': str(rid), 'tick': tick})
                    if old_claims: preserve(before, after)
                else:
                    require(receipt['destination'] == 'native_lattice' and receipt['dynamic'] is True,
                            'Unexpected native destination or static animation substitute')
                    source = reduce_source_partition(receipt); reduced = reduce_transfer(receipt)
                    source_debit(expected_full, source); native_transactions.add(tx)
                    for atom in source['capture']['atoms']: expected_native[atom['material']] += 1
                    added = preserve(before, after)
                    require(len(added) == source['count'] and not added & declared_native,
                            'Native admission lacks exact fresh claim cohort')
                    actual_claims = claims(after)
                    require(actual_claims == claims(receipt), 'Native receipt and completed status disagree on motion')
                    credits = {(c['x'], c['y']): c['material'] for c in receipt['native_credit']}
                    require({actual_claims[key][0]: actual_claims[key][2] for key in added} == credits,
                            'Fresh native claim identities differ from exact actual credit')
                    declared_native.update(added)
                    if old_claims: simultaneous.append({'tick': tick, 'earlier': len(old_claims), 'added': len(added)})
                transfers.append(reduced)
            elif kind == 'retirement':
                retirement = event['receipt']; tx = digest_value(retirement['original_transaction'])
                require(tx in admitted, 'Retired compact transaction is not live')
                item = admitted[tx]
                reduced = reduce_retirement(retirement, item['source']['capture'], item['observation'])
                require(reduced['native_tick'] == str(tick), 'Retirement crosses semantic frontier')
                for atom in item['source']['capture']['atoms']: expected_native[atom['material']] += 1
                retired_slots[item['slot']] = item; del admitted[tx]; retirements.append(reduced)
                if old_claims: preserve(before, after)
            else:
                raise ValueError('Unregistered material event: '+str(kind))
        observed, actual = cohort(checkpoint, admitted, full_resources, space)
        require(observed['full'] == expected_full and observed['native'] == expected_native and
                observed['complete'] == expected_total, 'Complete World event ledger or exact retained partition does not close')
        if 'debris' in status:
            native_readback(checkpoint)
            identity = owner_identity(status); current_native = set(claims(status))
            if native_identity is None: native_identity = identity
            require(identity == native_identity and current_native <= declared_native-retired_native,
                    'Native owner/lane identity changed or a claim appeared without actual admission')
            retired_native.update(previous_native-current_native)
            require(len(declared_native) == digest_value(status['debris']['admitted']) and
                    len(retired_native) == digest_value(status['debris']['deposited']),
                    'Independently tracked admission/deposition serial populations do not close')
            previous_native = current_native
        else:
            require(not checkpoint['native_readback'], 'Native readback has no authoritative motion owner')
        retirement_readback(checkpoint)
        previous = checkpoint
    require(len(continuing_cuts) >= 2 and len(simultaneous) >= 1 and len(retirements) >= 1 and len(reuses) >= 1,
            'Continuing simultaneous mixed destruction, retirement and reuse were not all exercised')
    require(len(transfers) >= 6 and len(historical) >= 3 and len(native_transactions) >= 3,
            'Continuing specimen has insufficient real repeated representation transfers')
    require(isinstance(intervals, list) and len(intervals) >= 30, 'Sustained shared semantic intervals missing')
    tick = checkpoints[0]['native_tick']; last_step = None; loaded = []; all_times = []; max_native = 0
    for interval in intervals:
        require(interval['native_tick'] == tick+1 and interval['segments'] in (1, 2, 4, 8, 16),
                'Shared native semantic interval repeated/skipped or unbounded mechanical segmentation')
        step = digest_value(interval['physics_step'])
        if last_step is not None:
            require(step == last_step+interval['segments'], 'Full/compact mechanical clock differs from native interval')
        active_native = integer(interval['active_native'], 'moving native population', 0, 4096)
        active_compact = integer(interval['active_compact'], 'compact population', 0, 4)
        require(active_compact > 0, 'Continuing interval dropped all compact resources')
        duration = integer(interval['owner_usec'], 'actual owner interval microseconds', 0, (1 << 53)-1)
        all_times.append(duration); max_native = max(max_native, active_native)
        if active_native and active_compact: loaded.append(duration)
        applicable = [c for c in checkpoints if c['native_tick'] < interval['native_tick']]
        require(applicable and interval['material_counts'] == applicable[-1]['inventory']['complete_material_counts'],
                'Interval complete material census differs from preceding committed event ledger')
        tick, last_step = interval['native_tick'], step
    require(tick == checkpoints[-1]['native_tick'] and len(loaded) >= 12 and max_native >= 18,
            'Loaded simultaneous mixed activity or exact final completed frontier missing')
    lane = checkpoints[-1]['m5_status']['debris']
    require(digest_value(lane['relocations']) > 0 and digest_value(lane['deposited']) > 0 and
            digest_value(lane['revoked']) == 0, 'Native motion/deposition absent or unrelated claims revoked')
    require(case.get('resources_retired_on_shutdown') is True and case.get('shutdown_pending_custody') is False,
            'Actual normal owner shutdown did not complete')
    return {'schema': 'cybersand.m5.renaissance-continuing-mixed-reduction.v1', 'ok': True,
            'case_id': case['case_id'], 'complete_event_custody': 'PASS', 'authored_erased_cells': len(cuts),
            'full_body_count': 16,
            'maximum_authoritative_compact': max(sum(s['active'] for s in c['inventory']['micro_slots']) for c in checkpoints),
            'continuing_active_mixed_cuts': continuing_cuts, 'simultaneous_native_releases': simultaneous,
            'transfers': transfers, 'retirements': retirements, 'acknowledged_slot_reuses': reuses,
            'completed_intervals': len(intervals), 'loaded_mixed_intervals': len(loaded), 'maximum_active_native': max_native,
            'all_owner_intervals': quantiles(all_times), 'loaded_owner_intervals': quantiles(loaded),
            'native_deposited': str(digest_value(lane['deposited'])),
            'scope': 'Actual one-World stationary-parent RedBrick cuts, selected same-space compact motion, native motion and conservative resting retirement',
            'exact_future_continuation': 'UNSUPPORTED', 'disposition': 'EXPERIMENTAL_DRAFT_HOLD'}


def adverse(report):
    def event(value, kind, destination=None):
        return next(e for e in value['records'][0]['events'] if e['kind'] == kind and
                    (destination is None or e.get('destination') == destination))
    def compact(value):
        return next(c for c in value['records'][0]['checkpoints'] if c['actual_physical'])
    def native(value):
        return next(c for c in value['records'][0]['checkpoints'] if c['native_readback'])
    def invented_native(value):
        checkpoint = native(value)
        old = str(checkpoint['m5_status']['motion'][0]['serial'])
        checkpoint['m5_status']['motion'][0]['serial'] = '999999999'
        for row in checkpoint['native_readback']:
            if str(row['serial']) == old: row['serial'] = '999999999'
    mutations = {
        'invented_native_serial': invented_native,
        'changed_native_owner': lambda v: native(v)['m5_status'].update(owner_generation='99999'),
        'changed_native_lane': lambda v: native(v)['m5_status'].update(motion_lane_generation='99999'),
        'authored_sink_count': lambda v: event(v, 'cut').update(count=2),
        'native_credit_payload': lambda v: event(v, 'transfer', 'native')['receipt']['native_credit'][0].update(material=7),
        'native_motion_not_admitted': lambda v: event(v, 'transfer', 'native')['receipt'].update(motion_admitted=0),
        'compact_generation': lambda v: event(v, 'transfer', 'compact')['receipt'].update(destination_generation='0'),
        'duplicate_compact_resource': lambda v: compact(v)['actual_physical'].append(copy.deepcopy(compact(v)['actual_physical'][0])),
        'compact_wrong_mass': lambda v: compact(v)['actual_physical'][0].update(mass=1),
        'native_actual_state': lambda v: native(v)['native_readback'][0]['actual'].update(state_b=1),
        'native_protected_cell': lambda v: native(v)['native_readback'][0].update(mask=1),
        'retirement_without_free': lambda v: event(v, 'retirement')['receipt']['receipt'].update(body_freed=False),
        'retirement_prepared_full_overlap': lambda v: event(v, 'retirement')['receipt']['native_support_prepared'][0].update(full=True),
        'retirement_prepared_immutable_overlap': lambda v: event(v, 'retirement')['receipt']['native_support_prepared'][0].update(immutable=True),
        'retirement_prepared_other_compact_overlap': lambda v: event(v, 'retirement')['receipt']['native_support_prepared'][0].update(other_compact=True),
        'retirement_prepared_foreign_mask': lambda v: event(v, 'retirement')['receipt']['native_support_prepared'][0].update(occupancy_id=1, native_occupancy=True),
        'retirement_prepared_wrong_own_mask': lambda v: event(v, 'retirement')['receipt']['native_support_prepared'][0].update(retiring_occupancy_id=1),
        'retirement_prepared_missing_support': lambda v: event(v, 'retirement')['receipt']['native_support_prepared'].pop(),
        'retirement_final_support_still_masked': lambda v: event(v, 'retirement')['receipt']['native_support'][0].update(occupancy_id=4080, native_occupancy=True),
        'retirement_prepared_support_not_hard': lambda v: event(v, 'retirement')['receipt']['native_support_prepared'][0].update(hard=False),
        'retirement_prepared_stale_composition': lambda v: event(v, 'retirement')['receipt']['native_support_prepared'][0].update(composition_current=False),
        'retirement_wrong_credit': lambda v: event(v, 'retirement')['receipt']['native_credit'][0].update(temperature=201),
        'retirement_projection_residual': lambda v: event(v, 'retirement')['receipt'].update(maximum_projection_residual=.2),
        'retirement_wrong_slot': lambda v: event(v, 'retirement')['receipt']['receipt'].update(slot=3),
        'duplicate_semantic_tick': lambda v: v['records'][0]['intervals'][1].update(native_tick=v['records'][0]['intervals'][0]['native_tick']),
        'duplicated_mechanical_step': lambda v: v['records'][0]['intervals'][1].update(physics_step=v['records'][0]['intervals'][0]['physics_step']),
        'full_roster_increase': lambda v: v['records'][0]['physical_full_roster'].append(copy.deepcopy(v['records'][0]['physical_full_roster'][0])),
        'unretired_shutdown': lambda v: v['records'][0].update(resources_retired_on_shutdown=False),
    }
    rejected = []
    for name, mutate in mutations.items():
        value = copy.deepcopy(report); mutate(value)
        try: reduce_report(value)
        except (ValueError, KeyError, TypeError, IndexError): rejected.append(name)
        else: raise ValueError('Adverse continuing-mixed control accepted: '+name)
    return rejected


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('log', type=Path); parser.add_argument('--output', type=Path)
    parser.add_argument('--adverse', action='store_true'); args = parser.parse_args()
    records = [json.loads(line.split(MARKER, 1)[1]) for line in args.log.read_text(encoding='utf-8', errors='replace').splitlines()
               if line.startswith(MARKER)]
    require(len(records) == 1, 'Exactly one actual mixed-engine result marker required')
    result = reduce_report(records[0])
    if args.adverse: result['adverse_rejections'] = adverse(records[0])
    encoded = json.dumps(result, indent=2, sort_keys=True)+'\n'
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True); args.output.write_text(encoded, encoding='utf-8')
    else: print(encoded, end='')


if __name__ == '__main__':
    main()
