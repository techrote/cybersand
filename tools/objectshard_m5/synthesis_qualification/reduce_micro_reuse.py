#!/usr/bin/env python3
"""Independent actual four-slot retirement, partial custody and reuse reducer."""
from __future__ import annotations
import argparse
import copy
import json
import math
from pathlib import Path
from canonical import digest_value, require
from reduce_engine import atoms, quantiles, reduce_source_partition, vector
from reduce_micro_material import raw_physical, reduce_micro_transfer
from reduce_micro_roster import roster_inventory
from reduce_micro_retirement import reduce_retirement

MARKER = 'M5_RENAISSANCE_REUSE_RESULT '


def selected_transfer(receipt):
    value = copy.deepcopy(receipt)
    matches = [s for s in value['microfragments'] if s['slot'] == value['micro_slot']]
    require(len(matches) == 1 and matches[0]['active'] is True, 'Exact reserved compact slot missing')
    value['microfragment'] = matches[0]
    return value


def reduce_report(report):
    require(report.get('ok') is True and report.get('failures') == [], 'Actual reuse specimen failed')
    require(len(report['records']) == 1 and report['records'][0]['case_id'] ==
            'M5-R4-resting-compact-native-retirement-reuse-001', 'Registered reusable lifecycle specimen required')
    row = report['records'][0]
    names = ('initial', 'before_retirement', 'prefix_inventory', 'credited_inventory',
             'after_retirement', 'reused_inventory', 'final')
    inventory = {k: roster_inventory(row[k]) for k in names}
    initial = inventory['initial']; expected_full = dict(initial['full'])
    require(not initial['compact'] and not initial['held'] and len({key[0] for key in initial['full']}) == 16,
            'Initial complete sixteen-body authoritative inventory missing')
    require(all(v['complete'] == initial['complete'] and not v['held'] for v in inventory.values()),
            'Material is lost/duplicated or hidden in unreported committed custody')
    require(len(row['transfers']) == len(row['initial_actual']) == 4, 'Four actual compact admissions required')
    actual = {digest_value(p['resource_id']): p for p in row['initial_actual']}
    require(len(actual) == 4, 'Duplicate actual compact resource')
    admitted, generations = {}, set()
    for original in row['transfers']:
        transfer = selected_transfer(original); observed = transfer['microfragment']['observation']
        resource = digest_value(observed['resource_id']); require(resource in actual, 'Actual installed resource missing')
        source, credit = reduce_micro_transfer(transfer, actual[resource])
        tx = digest_value(transfer['transaction']); generation = digest_value(transfer['destination_generation'])
        require(tx not in admitted and generation not in generations, 'Compact transaction/generation collision')
        admitted[tx] = (source, observed, resource, transfer['micro_slot']); generations.add(generation)
        for atom in source['capture']['atoms']:
            key = (digest_value(source['capture']['source_id']), atom['source_index'])
            require(expected_full.pop(key, None) == tuple(atom[k] for k in
                ('material', 'state_a', 'state_b', 'temperature', 'role', 'incarnation')), 'Exact global source debit mismatch')
        require(inventory['before_retirement']['compact'][tx][1] == source['capture']['atoms'],
                'Compact payload changed during natural fall/contact')
    require({v[3] for v in admitted.values()} == set(range(4)) and
            len({v[0]['space'] for v in admitted.values()}) == 1, 'Wrong slot roster or mechanical space')
    require(inventory['before_retirement']['full'] == expected_full and
            inventory['before_retirement']['native'] == initial['native'], 'Retained/native material changed during settling')
    prepared = row['prepared']['retirement']; original_tx = digest_value(prepared['original_transaction'])
    require(original_tx in admitted and prepared['slot'] == 0, 'Retirement does not name original compact slot')
    source, original_observation, old_resource, slot = admitted[original_tx]
    count = len(source['capture']['atoms']); require(count == 9, 'Registered nine-atom lifecycle changed')
    tick = digest_value(prepared['completed_tick'])
    phase_names = {'prepared': 'Prepared', 'frozen': 'Frozen', 'prefix': 'WorldPartiallyCommitted',
                   'credited': 'WorldCommitted', 'terrain': 'TerrainInstalled', 'retired': 'Complete'}
    for key, phase in phase_names.items():
        status = row[key]; retirement = status['retirement']
        require(status.get('ok') is True and status.get('accepted') is True and retirement['phase'] == phase and
                digest_value(status['tick']) == tick and digest_value(retirement['completed_tick']) == tick and
                digest_value(retirement['transaction']) == digest_value(prepared['transaction']) and
                digest_value(retirement['destination_generation']) == digest_value(original_observation['destination_generation']),
                'Retirement phase/frontier/identity mismatch: '+key)
    prefix = row['prefix']['retirement']
    require(prefix['world_credited_atoms'] == 4 and len(prefix['native_credit']) == 4 and
            inventory['prefix_inventory']['compact'][original_tx][1] == source['capture']['atoms'][4:],
            'Known native prefix and retained compact suffix do not partition original material')
    for index, credit in enumerate(prefix['native_credit']):
        expected = source['capture']['atoms'][index]
        require(all(credit[k] == expected[k] for k in ('material', 'state_a', 'state_b', 'temperature', 'source_index', 'local_index')),
                'Known prefix credited wrong material tuple')
    expected_native = list(initial['native']); expected_native[43] += 4
    require(inventory['prefix_inventory']['native'] == expected_native, 'Prefix native material count mismatch')
    expected_native[43] += count-4
    require(inventory['credited_inventory']['native'] == inventory['after_retirement']['native'] == expected_native and
            inventory['credited_inventory']['compact'][original_tx][1] == [] and
            len(inventory['credited_inventory']['compact']) == 4 and len(inventory['after_retirement']['compact']) == 3 and
            original_tx not in inventory['after_retirement']['compact'], 'Slot released before exact credit/resource acknowledgement')
    for tx, item in admitted.items():
        if tx == original_tx: continue
        for name in names[1:]:
            require(inventory[name]['compact'][tx][1] == item[0]['capture']['atoms'], 'Unrelated compact custody changed')
    for name in ('prefix_inventory', 'credited_inventory', 'after_retirement'):
        require(inventory[name]['full'] == expected_full, 'Compact retirement debited unrelated full material')
    retirement_result = reduce_retirement(row['retired']['retirement'], source['capture'], original_observation)
    for key in ('refused_interval', 'wrong_transaction', 'early_helper', 'stale_cursor', 'capacity_while_pending',
                'premature_resource', 'unretired_helper', 'late_ack'):
        require(row[key].get('accepted') is False, 'Consequential boundary was not refused: '+key)
    reused = selected_transfer(row['reused']); selected = reused['microfragment']
    reused_source = reduce_source_partition(reused, 'coherent_micro')
    reused_tx = digest_value(reused['transaction']); new_resource = digest_value(selected['observation']['resource_id'])
    require(reused['micro_slot'] == slot and digest_value(reused['destination_generation']) >
            digest_value(original_observation['destination_generation']) and new_resource not in actual and
            digest_value(reused['tick']) == tick and reused_tx not in admitted,
            'Reused capacity lacks fresh slot generation/resource or changes semantic time')
    require(atoms(selected['inventory']) == reused_source['capture']['atoms'], 'Reused compact receives wrong material')
    from reduce_micro_retirement import physical
    actual_pose = physical(selected['physical'], reused_source['capture']['atoms'], reused_source['capture']['bounds'][2],
                           new_resource, source['space'], True)
    from reduce_engine import close
    for got, expected in zip(actual_pose, reused_source['capture']['proposed_pose']): close(got, expected, 'reused inherited pose')
    for atom in reused_source['capture']['atoms']:
        key = (digest_value(reused_source['capture']['source_id']), atom['source_index'])
        require(expected_full.pop(key, None) == tuple(atom[k] for k in
            ('material', 'state_a', 'state_b', 'temperature', 'role', 'incarnation')), 'Reused source debit differs from global inventory')
    require(inventory['reused_inventory']['full'] == inventory['final']['full'] == expected_full and
            inventory['reused_inventory']['native'] == inventory['final']['native'] == expected_native and
            inventory['reused_inventory']['compact'][reused_tx][1] == inventory['final']['compact'][reused_tx][1] ==
            reused_source['capture']['atoms'], 'Reused full/native/compact partition changes')
    require(len(inventory['final']['compact']) == 4 and original_tx not in inventory['final']['compact'],
            'Old compact authority survives acknowledged replacement')
    active_sources = {tx: item for tx, item in admitted.items() if tx != original_tx}
    active_sources[reused_tx] = (reused_source, selected['observation'], new_resource, slot)
    require(len(row['continued']) == 12, 'Reused generation lacks continued actual intervals')
    previous_step = digest_value(selected['observation']['physics_step'])
    for offset, sample in enumerate(row['continued'], 1):
        require(sample['native_tick'] == tick+offset and sample['physics_step'] == previous_step+4*offset,
                'Reused World duplicates/skips native or mechanical time')
        actual = {digest_value(p['resource_id']): p for p in sample['actual_physical']}
        observed = [s for s in sample['status']['microfragments'] if s['active']]
        require(len(actual) == len(observed) == 4, 'Missing actual continuing compact cohort')
        seen = set()
        for compact in observed:
            observation = compact['observation']; tx = digest_value(observation['transaction'])
            require(tx in active_sources and tx not in seen, 'Unknown/repeated compact cohort member'); seen.add(tx)
            capture_source, admitted_observation, resource, _ = active_sources[tx]
            require(digest_value(observation['resource_id']) == resource and resource in actual and
                    digest_value(observation['destination_generation']) == digest_value(admitted_observation['destination_generation']) and
                    digest_value(observation['completed_tick']) == sample['native_tick']-1 and
                    digest_value(observation['physics_step']) == sample['physics_step'], 'Stale compact continuing frontier')
            raw_physical(actual[resource], capture_source['capture'], resource, capture_source['space'],
                         vector(observation['pose'], 6, 'completed continuing pose'))
    settling = row['settling_rows']; require(settling and 1 <= row['settling_intervals'] <= 600, 'Missing real natural settling')
    require(len(row['settling_interval_usec']) == row['settling_intervals'], 'Incomplete settling measurement population')
    movements, rotations, contacts = [], [], 0
    initial_pose = source['capture']['proposed_pose']
    for sample in settling:
        require(sample['material_counts'] == initial['complete'], 'Settling material census changed')
        observation = sample['observation']; pose = vector(observation['pose'], 6, 'settling pose')
        require(digest_value(observation['transaction']) == original_tx and
                digest_value(observation['completed_tick']) == sample['native_tick']-1, 'Wrong settling incarnation/frontier')
        actual = {digest_value(p['resource_id']): p for p in sample['actual_physical']}
        require(old_resource in actual, 'Actual settling resource absent')
        raw_physical(actual[old_resource], source['capture'], old_resource, source['space'], pose)
        movements.append(math.hypot(pose[0]-initial_pose[0], pose[1]-initial_pose[1]))
        rotations.append(abs(math.remainder(pose[2]-initial_pose[2], 2*math.pi)))
        contacts += len(actual[old_resource]['contacts'])
    require(max(movements) > .1 and contacts > 0, 'Retired fragment did not execute actual motion/contact')
    require(row['normal_final_disposal'] is True, 'Final owner/helper lifecycle did not close')
    return {'schema': 'cybersand.m5.renaissance.compact-reuse-reduction.v1', 'ok': True,
        'case_id': row['case_id'], 'complete_per_material_census': 'PASS',
        'four_authoritative_slots': 'PASS', 'known_prefix_partition': {'world': 4, 'compact': 5},
        'retirement': retirement_result, 'live_slot_reuse': {'slot': slot,
            'old_generation': str(digest_value(original_observation['destination_generation'])),
            'new_generation': str(digest_value(reused['destination_generation'])), 'resource': str(new_resource)},
        'continued_native_intervals': 12, 'settling_intervals': row['settling_intervals'],
        'maximum_observed_translation': max(movements), 'maximum_observed_rotation': max(rotations),
        'sampled_contacts': contacts, 'settling_owner_usec': quantiles(row['settling_interval_usec']),
        'source_runtime_custody': 'EXTERNAL_MANIFEST_REQUIRED',
        'scope': 'One supported resting ambient RedBrick retirement/reuse; exact future solver continuation not claimed'}


def adverse(report):
    mutations = {
        'missing_source_atom': lambda r: r['retired']['retirement']['captured_atoms'].pop(),
        'changed_material': lambda r: r['retired']['retirement']['native_credit'][0].update(material=7),
        'changed_temperature': lambda r: r['retired']['retirement']['native_credit'][0].update(temperature=201),
        'missing_credit': lambda r: r['retired']['retirement']['native_credit'].pop(),
        'protected_credit': lambda r: r['retired']['retirement']['native_credit'][0].update(native_occupancy=True),
        'missing_support': lambda r: r['retired']['retirement']['native_support'].pop(),
        'prepared_full_overlap': lambda r: r['retired']['retirement']['native_support_prepared'][0].update(full=True),
        'prepared_immutable_overlap': lambda r: r['retired']['retirement']['native_support_prepared'][0].update(immutable=True),
        'prepared_other_compact_overlap': lambda r: r['retired']['retirement']['native_support_prepared'][0].update(other_compact=True),
        'prepared_foreign_mask': lambda r: r['retired']['retirement']['native_support_prepared'][0].update(occupancy_id=1, native_occupancy=True),
        'prepared_wrong_own_mask': lambda r: r['retired']['retirement']['native_support_prepared'][0].update(retiring_occupancy_id=1),
        'prepared_missing_support': lambda r: r['retired']['retirement']['native_support_prepared'].pop(),
        'final_support_still_masked': lambda r: r['retired']['retirement']['native_support'][0].update(occupancy_id=4080, native_occupancy=True),
        'prepared_support_not_hard': lambda r: r['retired']['retirement']['native_support_prepared'][0].update(hard=False),
        'prepared_stale_composition': lambda r: r['retired']['retirement']['native_support_prepared'][0].update(composition_current=False),
        'changed_mass': lambda r: r['retired']['retirement']['physical_before'].update(mass=10.),
        'moving_retirement': lambda r: r['retired']['retirement']['physical_before']['pose'].__setitem__(3, 1.),
        'unbounded_projection': lambda r: r['retired']['retirement'].update(maximum_projection_residual=.5),
        'missing_terrain': lambda r: r['retired']['retirement']['installed_terrain'].clear(),
        'not_freed': lambda r: r['retired']['retirement']['receipt'].update(body_freed=False),
        'unacknowledged_slot': lambda r: r['retired']['retirement']['receipt'].update(slot_released=False),
        'wrong_retired_generation': lambda r: r['retired']['retirement']['receipt'].update(destination_generation='999999'),
        'early_reuse': lambda r: r['capacity_while_pending'].update(accepted=True),
        'stale_reused_generation': lambda r: r['reused'].update(destination_generation=r['transfers'][0]['destination_generation']),
        'repeated_native_tick': lambda r: r['continued'][1].update(native_tick=r['continued'][0]['native_tick']),
    }
    rejected = []
    for name, mutate in mutations.items():
        changed = copy.deepcopy(report); mutate(changed['records'][0])
        try: reduce_report(changed)
        except (AssertionError, ValueError, KeyError, TypeError): rejected.append(name)
        else: raise AssertionError('Adverse evidence accepted: '+name)
    return rejected


def main():
    parser = argparse.ArgumentParser(); parser.add_argument('log', type=Path)
    parser.add_argument('--output', type=Path); parser.add_argument('--adverse', action='store_true'); args = parser.parse_args()
    records = [json.loads(line.split(MARKER, 1)[1]) for line in args.log.read_text().splitlines() if MARKER in line]
    require(len(records) == 1, 'Exactly one actual reuse report required')
    result = reduce_report(records[0])
    if args.adverse: result['adverse_evidence_refused'] = adverse(records[0])
    rendered = json.dumps(result, indent=2)+'\n'
    if args.output: args.output.write_text(rendered)
    else: print(rendered, end='')

if __name__ == '__main__': main()
