"""Independent read-only replay of retained three-world material/receipt evidence."""
from __future__ import annotations

from collections import Counter
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path
import re
import struct
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
selection = parser.add_mutually_exclusive_group(required=True)
selection.add_argument('--evidence', type=Path, help='Original physical execution directory')
selection.add_argument('--audit', type=Path, help='Committed coupled-joined-qualification.json and its retained logs')
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
EVIDENCE = args.evidence.resolve() if args.evidence else None
EXPECTED_LOG = 'c2047cc2f2a80ab5fe9618a870bb46a889482636645b5540c848a7db2cfa70e0'
checks = 0
blobs: dict[str, dict] = {}
archived_blobs: dict[str, bytes] = {}


def require(ok, label):
    global checks
    checks += 1
    if not ok:
        raise AssertionError(label)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def raw(record):
    path = Path(record['path'])
    if EVIDENCE:
        require(path.resolve().parent == EVIDENCE / 'inventory', 'closed original inventory directory')
        data = path.read_bytes()
    else:
        require(path.name in archived_blobs, 'original basename retained in closed inventory archive')
        data = archived_blobs[path.name]
    require(record['retained'] is True and len(data) == record['bytes'] and sha(data) == record['sha256'],
            'original raw blob identity: ' + path.name)
    require(path.name not in blobs, 'raw inventory blob used once')
    blobs[path.name] = {'bytes': len(data), 'sha256': sha(data)}
    return data


def inventory(record):
    data = raw(record['raw_grid'])
    rendered = raw(record['rendered_grid'])
    require(len(data) == 512 * 512 and len(rendered) == 2 * len(data), 'whole RG8 and stored canvas')
    count = Counter(data)
    require([count[i] for i in range(256)] == record['raw_world_material_counts'], 'independent raw canvas counts')
    census = record['raw_resident_material_census']
    require(census['ok'] is True and census['outcome'] == 'CompleteResidentMaterialCensus'
            and len(data) <= census['scanned_cells'] <= census['maximum_cells']
            and census['tick'] == record['source']['tick'], 'complete bounded current resident census')
    require(all(count[i] + census['outside_viewport_counts'][i] == census['material_counts'][i]
                for i in range(1, 256)), 'raw viewport plus recorded native outside census')
    totals = list(census['material_counts'])
    totals[0] = 0
    owners = {}
    for owner in record['owned_inventory']:
        body_count = Counter(raw(owner['materials']))
        require(owner['id'] not in owners and owner['generation'] == 1 and owner['body_generation'] == 1,
                'distinct exact material owner')
        require(set(body_count) <= {0, 7}, 'exclusive Wood component, no owned Water')
        owners[owner['id']] = body_count[7]
        for material in range(1, 256):
            totals[material] += body_count[material]
    require(owners == {1: 947, 2: 637, 3: 2}, 'all three actual component cell counts')
    require(totals == record['total_material_counts'] and totals[7] == 1586, 'complete material ownership')
    water = record['water']
    parcel_data = raw(water['raw_parcels_float64'])
    require(len(parcel_data) % 40 == 0 and len(parcel_data) // 40 == water['parcel_count'], 'complete five-double parcel layout')
    quantity = 0
    projected = set()
    for x, y, vx, vy, amount in struct.iter_unpack('<5d', parcel_data):
        require(all(math.isfinite(v) for v in (x, y, vx, vy, amount))
                and amount > 0 and int(amount) == amount, 'finite parcel with positive integral quanta')
        quantity += int(amount)
        px, py = math.floor(x), math.floor(y)
        if 0 <= px < 512 and 0 <= py < 512 and data[py * 512 + px] == 0:
            projected.add(py * 512 + px)
    scan, ledger = water['raw_state_scan'], water['native_ledger']
    require(scan['tick'] == record['source']['tick'] and scan['water_cells'] == count[3], 'state scan bound to material census')
    require(quantity == water['independent_parcel_quantity'] == ledger['ballistic'], 'independent complete parcel quanta')
    require(scan['water_visible'] == ledger['visible'] and scan['water_overfill'] == ledger['overfill']
            and scan['water_integer'] == scan['water_visible'] + scan['water_overfill'], 'separate recorded state/pressure scan')
    total_quantity = scan['water_visible'] + scan['water_overfill'] + quantity
    require(total_quantity == water['independent_total_quantity'] == ledger['total'] == ledger['expected'] == 10444800,
            'complete Water quanta including pressure and ballistic owners')
    require(len(projected) == water['parcel_material_pixels'], 'independent parcel presentation pixel count')
    require(all(rendered[2 * i] == (3 if i in projected else value) for i, value in enumerate(data))
            and record['presentation_projection_mismatches'] == [], 'full RG8 projection preserves raw material identity')
    return {'tick': record['source']['tick'], 'owners': owners, 'wood_cells': totals[7],
            'world_water_carriers': count[3], 'water_quanta': total_quantity,
            'parcel_quanta': quantity, 'parcel_count': water['parcel_count'],
            'outside_nonempty_cells': sum(census['outside_viewport_counts'][1:])}


def group(event, unrelated, generation, session):
    owners = event['constraint_owner_ids']
    physical = event['physical_constraint']
    constraint = physical['constraint']
    diagnostic = event['refusal']['motion_diagnostic']
    history = event['native_contact_history']
    require(2 <= len(owners) <= 16 and owners == sorted(set(owners)) and unrelated not in owners,
            'bounded sorted connected owner group')
    require(event['world_generation'] == generation and event['shard_session'] == session
            and event['native_acknowledged'] is True and event['outcome'] == 'ActualConstraintNativeAcknowledged',
            'current World genuine native group acknowledgement')
    require(physical['ok'] is True and physical['outcome'] == 'RealMaterialConstraintReadback'
            and constraint['target_policy'] == 'previous_native_pose_group'
            and constraint['owner_ids'] == owners, 'explicit genuine complete physical readback')
    require(constraint['physical_steps_advanced'] == 0 and constraint['actor_effects_replayed'] is False
            and event['main_steps_before_constraint'] == event['main_steps_after_constraint']
            and event['native_tick_before'] == event['native_tick_after'], 'no replay or clock advancement during physical correction')
    for key in ('valid', 'recoverable', 'precommit_refusal', 'contact_rolled_back', 'poses_restored',
                'occupancy_unchanged', 'contact_history_pending'):
        require(diagnostic[key] is True, 'native precommit proof ' + key)
    for key in ('material_committed', 'occupancy_committed', 'composition_attempted', 'contact_history_blocked', 'contact_history_committed'):
        require(diagnostic[key] is False, 'native noncommit proof ' + key)
    require(diagnostic['stage'] == 'displacement_plan' and diagnostic['predicate'] in
            ('no_destination_within_radius', 'relocation_probe_budget')
            and diagnostic['material_revision_before'] == diagnostic['material_revision_after']
            and diagnostic['semantic_tick_before'] == diagnostic['semantic_tick_after'], 'exact recoverable planner boundary')
    require(history['committed'] is True and history['pending'] is False and history['blocked'] is False
            and 2 <= history['segments'] <= 17
            and history['origin_pose_serial'] == diagnostic['contact_history_origin_pose_serial']
            and diagnostic['before']['pose_serial'] < history['origin_pose_serial'] <= diagnostic['attempted']['pose_serial'],
            'same original excursion history committed exactly once')
    cumulative = history['constrained_owners']
    require(cumulative == sorted(set(cumulative)) and set(owners) <= set(cumulative)
            and len(cumulative) <= 16 and unrelated not in cumulative, 'native cumulative constrained membership')
    previous_members = diagnostic['contact_history_constrained_owners']
    require(not set(owners) & set(previous_members) and sorted(previous_members + owners) == cumulative,
            'no member constrained twice in one physical interval')
    original = {p['id']: p for p in event['attempted_physical_poses']}
    corrected = {p['id']: p for p in physical['poses']}
    targets = {p['id']: p for p in constraint['targets']}
    require(len(original) == len(event['attempted_physical_poses']) == len(corrected) == len(physical['poses'])
            and set(original) == set(corrected) == {1, 2, 3} and set(targets) == set(owners), 'complete unique actual roster')
    serials = {p['pose_serial'] for p in corrected.values()}
    require(len(serials) == 1 and next(iter(serials)) > max(p['pose_serial'] for p in original.values())
            and next(iter(serials)) <= event['acknowledged_pose_serial']
            and event['acknowledged_control_serial'] > event['rejected_control_serial'], 'fresh common observation serial and later ACK')
    for identity, pose in corrected.items():
        prior = original[identity]
        require(all(pose[k] == prior[k] for k in ('session','id','generation','body_generation','geometry_revision','geometry_digest')),
                'unchanged body identity/geometry')
        if identity in owners:
            target = targets[identity]
            require(all(pose[k] == target[k] for k in ('session','id','generation','body_generation','geometry_revision','geometry_digest','x','y'))
                    and abs(pose['rotation'] - target['rotation']) <= 1e-5
                    and all(pose[k] == 0 for k in ('vx','vy','angular_velocity')) and pose['sleeping'] is False,
                    'actual selected body at independently held native target, stopped awake')
        else:
            require(all(pose[k] == prior[k] for k in ('x','y','rotation','vx','vy','angular_velocity','sleeping')),
                    'all unrelated physical kinematics preserved exactly')
    guard = constraint['guard']
    require(guard['ok'] is True and guard['owner_ids'] == owners
            and 0 < guard['charged_pair_queries'] == constraint['charged_pair_queries'] <= 65536
            and guard['pair_query_limit'] == constraint['pair_query_limit'] == 65536, 'aggregate unchanged collision-work limit')
    internal = guard['internal']
    require(internal['ok'] is True and internal['clock_steps'] == 0
            and internal['basis_source'] == 'actual_current_and_previously_observed_RID_transforms',
            'actual-basis continuous path certificate without physical samples')
    for foreign in guard['foreign']:
        require(foreign['id'] in owners and foreign['guard']['ok'] is True, 'full outside-group guard accepted')
        floor = foreign['guard']['monotone_escape']
        if floor:
            require(floor['kind'] == 'observed_static_contact_depth' and floor['new_contacts'] is False
                    and floor['maximum_path_penetration'] <= floor['observed_penetration']
                    and floor['plane']['ok'] is True, 'old actual static-floor depth cannot grow')
            require(floor['body_geometry_installed_after_step'] < floor['prior_actual_step']
                    and all(t['installed_after_step'] < floor['prior_actual_step'] for t in floor['terrain']),
                    'unchanged floor and structural geometry predate prior actual observation')
    examples = internal['departure_examples']
    require(len(examples) == min(16, internal['departing_pairs']), 'bounded retained actual-contact examples')
    for example in examples:
        proof = example['certificate']
        require(example['owners'] == owners and len(example['shapes']) == 2, 'exact actual overlapping shape pair')
        require(proof['ok'] is True and proof['outcome'] == 'ExistingActualPairSeparates'
                and proof['minimum_depth_axis'] is True and proof['new_contact'] is False
                and proof['subdivisions_added'] == 0 and proof['initial_depth'] > 0
                and proof['initial_directed_gap'] == -proof['initial_depth']
                and proof['endpoint_separation_margin'] > 0 and proof['minimum_separating_derivative'] >= 0,
                'recorded strict endpoint and nondecreasing original minimum-depth certificate')
        require(all(math.isfinite(proof[k]) for k in ('initial_depth','endpoint_separation_margin',
                    'minimum_separating_derivative','rounding_allowance','derivative_allowance')), 'finite certificate bounds')
    return {'sequence': event['sequence'], 'motion_lease': event['motion_lease'],
            'native_tick': event['native_tick_before'], 'owners': owners,
            'contact_segments': history['segments'], 'departure_pairs': internal['departing_pairs'],
            'charged_pair_queries': guard['charged_pair_queries']}


if EVIDENCE:
    log = (EVIDENCE / 'probe.log').read_bytes()
    receipt = json.loads((EVIDENCE / 'receipt.json').read_bytes())
    inputs = json.loads((EVIDENCE / 'inputs.json').read_bytes())
    record_hashes = {name: sha((EVIDENCE / name).read_bytes())
                    for name in ('probe.log','inputs.json','receipt.json','semantic-receipt.json')}
else:
    audit_path = args.audit.resolve()
    audit_raw = audit_path.read_bytes()
    audit = json.loads(audit_raw)
    final_audit = audit['final_three_worlds']
    receipt, inputs = final_audit['execution'], final_audit['inputs']
    retained = next(item for item in audit['retained'] if item['raw_sha256'] == EXPECTED_LOG)
    compressed = (audit_path.parent / retained['path']).read_bytes()
    require(sha(compressed) == retained['compressed_sha256'] and len(compressed) == retained['compressed_bytes'],
            'committed compressed original log custody')
    log = gzip.decompress(compressed)
    require(len(log) == retained['raw_bytes'], 'original physical log exact length')
    inventory_record = audit['raw_inventory']
    archive = audit_path.parent / inventory_record['path']
    archive_raw = archive.read_bytes()
    require(sha(archive_raw) == inventory_record['sha256'] and len(archive_raw) == inventory_record['bytes'],
            'committed original raw inventory archive custody')
    with zipfile.ZipFile(archive) as bundle:
        names = bundle.namelist()
        require(len(names) == 36 and len(set(names)) == 36 and all(Path(n).name == n for n in names),
                'closed 36-file raw inventory archive')
        archived_blobs = {name: bundle.read(name) for name in names}
    require(set(archived_blobs) == {entry['path'] for entry in inventory_record['files']},
            'archive census matches committed original raw inventory')
    record_hashes = {'probe.log': sha(log), 'source_audit': sha(audit_raw),
                     retained['path']: sha(compressed), inventory_record['path']: sha(archive_raw)}
require(sha(log) == EXPECTED_LOG, 'original physical log SHA256')
require(receipt['returncode'] == 0 and receipt['timed_out'] is False and receipt['log_sha256'] == EXPECTED_LOG
        and receipt['input_files_unchanged'] is True and receipt['driver_unchanged'] is True, 'original process/input receipt')
semantic = next(json.loads(line) for line in reversed(log.decode().splitlines())
                if line.startswith('{') and 'coupled-recovery-v1' in line)
if EVIDENCE:
    require(semantic == json.loads((EVIDENCE / 'semantic-receipt.json').read_bytes()), 'semantic record byte-content matches original log')
require(semantic['checks'] == receipt['checks'] == 339 and semantic['failures'] == receipt['failures'] == [], 'all original assertions passed')
rows = semantic['evidence']['fixed_pair_contacts']
require(len(rows) == 3, 'three completed fresh Worlds')
sessions = set()
generations = set()
results = []
for index, row in enumerate(rows):
    before, after, running = row['before'], row['after'], row['at_end']
    initial, final = inventory(row['before_inventory']), inventory(row['after_inventory'])
    session = row['before_inventory']['source']['session']
    generation = before['world_generation']
    require(session not in sessions and generation not in generations, 'new World/session after restore')
    sessions.add(session); generations.add(generation)
    require(before['native_instance_id'] == after['native_instance_id']
            and generation == after['world_generation']
            and session == row['after_inventory']['source']['session'], 'same native authority within each execution')
    for state in (before, running, after):
        require(state['held_reason'] == '' and state['motion_recovery_failures'] == 0, 'no held or unresolved recovery state')
    require(after['native_tick'] - before['native_tick'] == final['tick'] - initial['tick'] == 201,
            'continued 201 native semantic ticks')
    require(row['initial_tick'] == initial['tick'] and running['native_tick'] - before['native_tick'] == 200,
            '200 running ticks plus one drained interval')
    observed = row['unique_recoveries_observed']
    completed = after['motion_recoveries'] - before['motion_recoveries']
    require(observed == running['motion_recoveries'] - before['motion_recoveries'] and completed - observed == 8,
            'observed window and final pause-drain counters kept distinct')
    c0, cp, c1 = row['clocks_before'], row['clocks_at_pause'], row['clocks_after']
    require(cp['actor_tick'] - c0['actor_tick'] == cp['intervals'] - c0['intervals'] == 200
            and c1['actor_tick'] == cp['actor_tick'], 'actor clock advances exactly running semantic intervals')
    require(c1['native_tick'] - c0['native_tick'] == c1['intervals'] - c0['intervals'] == 201,
            'native clock joins completed physical intervals including pause drain')
    require(c1['rapier_steps'] - c0['rapier_steps'] == c1['material_steps'] - c0['material_steps'] == 804,
            'all actual Rapier substeps join native material motion once')
    groups = [group(event, row['unrelated_owner'], generation, session) for event in row['coupled_events']]
    require(groups and len({g['sequence'] for g in groups}) == len(groups)
            and sum(g['departure_pairs'] > 0 for g in groups) == row['contact_departure_events'] > 0,
            'distinct positive native group and contact-departure witnesses in every World')
    outsider = next(body for body in after['physics']['bodies'] if body['id'] == row['unrelated_owner'])
    start = [float(value) for value in re.fullmatch(r'\(([^,]+), ([^)]+)\)', row['unrelated_start']).groups()]
    require(outsider['mass'] == 2 and math.hypot(outsider['x'] - start[0], outsider['y'] - start[1]) > 8,
            'unrelated two-cell body has genuine physical travel')
    results.append({'attempt': index, 'world_generation': generation, 'session': session,
                    'native_ticks_advanced': 201, 'observed_window_ack_recoveries': observed,
                    'completed_ack_counter_delta_including_pause_drain': completed,
                    'before_inventory': initial, 'after_inventory': final, 'groups': groups})
require(len(blobs) == 36 and set(blobs) == ({p.name for p in (EVIDENCE / 'inventory').iterdir()} if EVIDENCE else set(archived_blobs)),
        'all and only 36 original raw evidence blobs authenticated')
report = {'schema': 'objectshard-m4-coupled-three-world-independent-replay-v1', 'status': 'passed',
          'independent_checks': checks, 'original_checks': 339, 'original_failures': 0,
          'original_engine_seconds': receipt['seconds'], 'source_inputs': inputs,
          'original_records_sha256': record_hashes,
          'raw_blobs': blobs, 'worlds': results,
          'observed_window_ack_recoveries': sum(r['observed_window_ack_recoveries'] for r in results),
          'completed_ack_counter_delta_including_pause_drain': sum(r['completed_ack_counter_delta_including_pause_drain'] for r in results),
          'scope': 'Independent replay of retained raw bytes and native/physical receipt fields; no new engine execution. '
                   'Water state and pressure subtotals come from the source-bound explicit native full-state scan record; '
                   'its raw state bytes were not retained. Material IDs, owned material buffers, full parcel quanta and '
                   'every RG8 projected pixel are independently recomputed. Continuous collision mathematics reviewed '
                   'from source separately; reported scalar certificates are checked here, not inferred as new solver samples. '
                   'Local GCC14 development native only; final pinned hosted Windows/Linux and owner acceptance remain pending.'}
args.output.parent.mkdir(parents=True, exist_ok=True)
args.output.write_text(json.dumps(report, indent=2) + '\n')
print(json.dumps({'status': 'passed', 'independent_checks': checks, 'authenticated_raw_blobs': len(blobs),
                  'fresh_worlds': len(results), 'native_ticks_each': 201, 'native_group_ack_events': sum(len(r['groups']) for r in results),
                  'existing_actual_contact_pairs': sum(g['departure_pairs'] for r in results for g in r['groups']),
                  'observed_window_ack_recoveries': report['observed_window_ack_recoveries'],
                  'completed_ack_counter_delta_including_pause_drain': report['completed_ack_counter_delta_including_pause_drain']}))
