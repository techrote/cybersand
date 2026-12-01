"""Independent recount of original sequence-4 hosted Windows material evidence."""
from collections import Counter
import argparse
import gzip
import ast
import hashlib
import json
import math
from pathlib import Path
import re
import struct

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--evidence', type=Path, required=True, help='Authenticated original ZIP extracted resilience-focused directory')
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
FOLDER = args.evidence.resolve()
AUDIT = Path(__file__).resolve().parents[1]
SOURCE = 'ecc9ed6f2aef8e171b1d36ddcad678080f9470db'
TREE = '2f21941900c9d7b2af7020949005ebf201fb4c45'
DLL = 'b35a6104c413db8afea625600f93692c684cadca81fbec6e0157ff34282760d7'

# Reuse the independent B receipt predicates already retained in the mission
# audit, without executing its CLI or accepting any code from evidence files.
reader = Path(__file__).resolve().with_name('replay_coupled_three_worlds.py')
definitions = ast.parse(reader.read_text())
namespace = {'checks': 0, 'math': math, 'hashlib': hashlib}
exec(compile(ast.Module(body=[n for n in definitions.body if isinstance(n, ast.FunctionDef)
                              and n.name in {'require','sha','group'}], type_ignores=[]), str(reader), 'exec'), namespace)
require, sha, group = (namespace[n] for n in ('require','sha','group'))
manifest_bytes = (FOLDER / 'FOCUSED-QUALIFICATION.json').read_bytes()
manifest = json.loads(manifest_bytes)
require(manifest['source'] == {'source_commit': SOURCE, 'source_tree': TREE}
        and manifest['platform'] == 'windows' and manifest['rendered'] is True
        and manifest['status'] == 'passed' and manifest['failures'] == [], 'exact successful hosted Windows source')
require(manifest['physical_owner_accepted'] is False, 'hosted run does not confer owner acceptance')
runtime = json.loads(gzip.decompress((AUDIT / 'logs/hosted4-windows-PUBPRES-RUNTIME.json.gz').read_bytes()))
require(runtime['runtime_sha256'] == DLL and runtime['source_commit'] == SOURCE,
        'independently authenticated fresh Windows native source/runtime')
require(manifest['runtime']['runtime_source_commit'] == manifest['runtime']['runtime_build_commit'] == SOURCE,
        'physical campaign used the fresh build identity')
require(manifest['runtime']['cybersand_runtime']['sha256'] == DLL
        and manifest['runtime']['cybersand_runtime']['size'] == runtime['runtime_bytes'],
        'physical campaign on-disk runtime observation matches original fresh DLL bytes')

case_map = {}
file_map = {}
inventory_results = []
recounted_files = set()


def find_inventories(value):
    if isinstance(value, dict):
        if value.get('schema') == 'objectshard-m4-independent-inventory-v1':
            yield value
        else:
            for item in value.values():
                yield from find_inventories(item)
    elif isinstance(value, list):
        for item in value:
            yield from find_inventories(item)


def raw(case, descriptor):
    normal = descriptor['path'].replace('\\', '/')
    suffix = re.search(r'(?:^|/)inventory/' + re.escape(case) + r'/([^/]+)$', normal)
    require(suffix is not None, 'host-independent strict case namespace')
    key = 'inventory/' + case + '/' + suffix[1]
    require(key in file_map and file_map[key] == {'bytes': descriptor['bytes'], 'sha256': descriptor['sha256']}
            and descriptor['retained'] is True, 'exact originally recorded inventory blob')
    data = (FOLDER / key).read_bytes()
    require(len(data) == descriptor['bytes'] and sha(data) == descriptor['sha256'], 'independent original raw byte hash')
    require(key not in recounted_files, 'every copied inventory buffer counted exactly once')
    recounted_files.add(key)
    return data


def inventory(case, record):
    data, rendered = raw(case, record['raw_grid']), raw(case, record['rendered_grid'])
    require(len(data) == 512 * 512 and len(rendered) == 2 * len(data), 'complete stored and rendered material canvases')
    counts = Counter(data)
    require([counts[i] for i in range(256)] == record['raw_world_material_counts'], 'independent raw per-material census')
    census = record['raw_resident_material_census']
    require(census['ok'] is True and census['tick'] == record['source']['tick']
            and len(data) <= census['scanned_cells'] <= census['maximum_cells'], 'bounded same-tick resident census')
    require(all(counts[i] + census['outside_viewport_counts'][i] == census['material_counts'][i]
                for i in range(1, 256)), 'raw viewport plus recorded all-resident outside census')
    total = list(census['material_counts']); total[0] = 0
    owners = {}
    for owner in record['owned_inventory']:
        values = Counter(raw(case, owner['materials']))
        require(owner['id'] not in owners and owner['id'] > 0 and owner['generation'] > 0
                and owner['body_generation'] > 0 and values[3] == 0, 'unique native material owner, no owned Water')
        owners[owner['id']] = {m: n for m, n in values.items() if m}
        for material in range(1, 256): total[material] += values[material]
    require(total == record['total_material_counts'], 'all stored plus structural carrier totals')
    water = record['water']
    parcel_bytes = raw(case, water['raw_parcels_float64'])
    require(len(parcel_bytes) % 40 == 0 and len(parcel_bytes) // 40 == water['parcel_count'], 'all five-double ballistic parcels')
    quantum_sum = 0
    pixels = set()
    for x, y, vx, vy, quantity in struct.iter_unpack('<5d', parcel_bytes):
        require(all(math.isfinite(v) for v in (x,y,vx,vy,quantity)) and quantity > 0 and int(quantity) == quantity,
                'finite ballistic owner with exact positive quantum count')
        quantum_sum += int(quantity)
        x, y = math.floor(x), math.floor(y)
        if 0 <= x < 512 and 0 <= y < 512 and data[y * 512 + x] == 0: pixels.add(y * 512 + x)
    scan, ledger = water['raw_state_scan'], water['native_ledger']
    require(scan['tick'] == record['source']['tick'] and scan['water_cells'] == counts[3]
            and scan['water_integer'] == scan['water_visible'] + scan['water_overfill'], 'recorded independent state/pressure scan joins raw IDs')
    require(quantum_sum == water['independent_parcel_quantity'] == ledger['ballistic']
            and scan['water_visible'] == ledger['visible'] and scan['water_overfill'] == ledger['overfill'],
            'separate Water custody subtotals agree')
    quantity = scan['water_visible'] + scan['water_overfill'] + quantum_sum
    require(quantity == water['independent_total_quantity'] == ledger['expected'] == ledger['total'],
            'all Water quanta close with the native source/sink ledger')
    require(len(pixels) == water['parcel_material_pixels'] and record['presentation_projection_mismatches'] == []
            and all(rendered[2*i] == (3 if i in pixels else material) for i, material in enumerate(data)),
            'every RG8 material pixel matches stored cells plus ballistic projection')
    return {'case': case, 'source': record['source'], 'owned_carriers': owners,
            'total_nonempty_carriers': {i:v for i,v in enumerate(total) if v},
            'water_quanta': quantity, 'ballistic_quanta': quantum_sum, 'parcel_count': water['parcel_count'],
            'recorded_outside_viewport_carriers': {i:v for i,v in enumerate(census['outside_viewport_counts']) if i and v}}


for case in manifest['cases']:
    if 'receipt' not in case: continue
    name = case['name']
    require(name not in case_map and case['returncode'] == 0 and case['timed_out'] is False
            and case['natural_completion'] is True and case['error_or_skip'] is False, 'one naturally completed physical fixture')
    log = (FOLDER / case['log']).read_bytes()
    require(sha(log) == case['log_sha256'], 'exact original Windows physical log')
    semantics = [json.loads(line) for line in log.decode().splitlines()
                 if line.startswith('{') and '"schema"' in line and '"checks"' in line]
    semantics = [x for x in semantics if x.get('schema') == case['receipt']['schema']]
    require(len(semantics) == 1 and semantics[0] == case['receipt']
            and case['receipt']['failures'] == [] and case['receipt']['checks'] > 0,
            'one complete original receipt, with all actual assertions passing')
    case_map[name] = case
    for key, expected in case['inventory_files'].items():
        require(key not in file_map and key.startswith('inventory/' + name + '/'), 'separate per-case raw owners')
        data = (FOLDER / key).read_bytes()
        require(len(data) == expected['bytes'] and sha(data) == expected['sha256'], 'all case payload hashes independently authenticated')
        file_map[key] = expected
require(len(case_map) == 10 and sum(c['receipt']['checks'] for c in case_map.values()) == 33534,
        'all ten hosted Windows semantic fixtures and exact aggregate count')
require(len(file_map) == 182 and set(file_map) == {p.relative_to(FOLDER).as_posix() for p in (FOLDER/'inventory').rglob('*') if p.is_file()},
        'closed complete raw evidence inventory')
for name, case in case_map.items():
    for report in find_inventories(case['receipt']): inventory_results.append(inventory(name, report))
require(len(inventory_results) == 25, 'all 25 retained complete inventory reports recounted')
# The fixture performs one additional post-paint census and asserts its ledger
# in the original execution, but does not serialize that report. Its six raw
# buffers are bound separately by the wrapper. Recount those buffers without
# manufacturing the absent native state/pressure subtotals or source identity.
extra_prefix = 'inventory/test_object_shard_m4_resilience/inventory-018-'
expected_extra = {extra_prefix + n for n in ('stored-materials.bin','rendered-rg8.bin','parcels-float64.bin',
                  'owner-1-materials.bin','owner-2-materials.bin','owner-3-materials.bin')}
require(set(file_map)-recounted_files == expected_extra, 'only the explicit unreported post-paint raw census remains')
extra_raw = (FOLDER/(extra_prefix+'stored-materials.bin')).read_bytes()
extra_rendered = (FOLDER/(extra_prefix+'rendered-rg8.bin')).read_bytes()
extra_parcels = (FOLDER/(extra_prefix+'parcels-float64.bin')).read_bytes()
require(len(extra_raw) == 512*512 and len(extra_rendered) == len(extra_raw)*2 and len(extra_parcels)%40 == 0,
        'post-paint complete raw buffer layouts')
extra_counts = Counter(extra_raw); extra_wood = extra_counts[7]
for owner in (1,2,3):
    values = Counter((FOLDER/(extra_prefix+f'owner-{owner}-materials.bin')).read_bytes())
    require(values[3] == 0, 'post-paint Water still has no structural owner')
    extra_wood += values[7]
extra_quantity = 0; extra_pixels = set()
for x,y,vx,vy,quantity in struct.iter_unpack('<5d',extra_parcels):
    require(all(math.isfinite(v) for v in (x,y,vx,vy,quantity)) and quantity>0 and int(quantity)==quantity,
            'post-paint actual parcel quantities remain finite positive integers')
    extra_quantity += int(quantity); x,y = math.floor(x),math.floor(y)
    if 0<=x<512 and 0<=y<512 and extra_raw[y*512+x]==0: extra_pixels.add(y*512+x)
require(all(extra_rendered[i*2] == (3 if i in extra_pixels else material) for i,material in enumerate(extra_raw)),
        'post-paint every rendered material pixel matches raw cells and parcels')
recounted_files.update(expected_extra)
require(recounted_files == set(file_map), 'all and only 182 original raw payloads independently recounted')
post_paint_raw = {'raw_world_water_carriers':extra_counts[3], 'stored_plus_owned_wood_cells':extra_wood,
    'ballistic_parcel_quanta':extra_quantity, 'parcel_count':len(extra_parcels)//40,
    'scope':'Six additional source-bound raw buffers from the final painting census. Its complete ledger assertions executed, '
            'but the semantic report omitted native state/pressure scalars; no separate replay of those missing scalar values is claimed.'}


def clocks(row):
    first, pause, last = row['clocks_before'], row['clocks_at_pause'], row['clocks_after']
    require(pause['actor_tick']-first['actor_tick'] == pause['intervals']-first['intervals']
            and last['actor_tick'] == pause['actor_tick'], 'running actor intervals and pause drain remain distinct')
    require(last['native_tick']-first['native_tick'] == last['intervals']-first['intervals']
            and last['rapier_steps']-first['rapier_steps'] == last['material_steps']-first['material_steps'],
            'native and actual physical clocks join without replay')


coupled = case_map['test_object_shard_m4_coupled_recovery']['receipt']['evidence']['fixed_pair_contacts']
require(len(coupled) == 3, 'three fresh actual coupled Worlds')
seen_sessions, seen_generations = set(), set()
coupled_results = []
for row in coupled:
    first, last = row['before'], row['after']
    session = row['before_inventory']['source']['session']; generation = first['world_generation']
    require(session not in seen_sessions and generation not in seen_generations, 'restored World and owner session are new')
    seen_sessions.add(session); seen_generations.add(generation)
    require(first['native_instance_id'] == last['native_instance_id'] and generation == last['world_generation']
            and session == row['after_inventory']['source']['session'] and last['held_reason'] == ''
            and last['motion_recovery_failures'] == first['motion_recovery_failures'] == 0,
            'same native authority progresses without held or unresolved coupled recovery')
    require(last['native_tick'] - first['native_tick'] >= 200, 'required continuing native ticks')
    clocks(row)
    require(row['before_inventory']['total_material_counts'][7] == row['after_inventory']['total_material_counts'][7] == 1586
            and row['before_inventory']['water']['independent_total_quantity'] == row['after_inventory']['water']['independent_total_quantity'] == 10444800,
            'exact conserved group Wood and full Water quantum inventory')
    events = [group(e, row['unrelated_owner'], generation, session) for e in row['coupled_events']]
    require(events and sum(e['departure_pairs'] > 0 for e in events) == row['contact_departure_events'] > 0,
            'actual group ACK and original contact departure in every fresh World')
    require(row['unique_recoveries_observed'] <= last['motion_recoveries']-first['motion_recoveries'],
            'observed window is not extrapolated beyond completed recovery counters')
    coupled_results.append({'ticks': last['native_tick']-first['native_tick'], 'session': session, 'generation': generation,
        'observed_ack_recoveries': row['unique_recoveries_observed'], 'completed_ack_counter_delta': last['motion_recoveries']-first['motion_recoveries'],
        'groups': events})

resilience = case_map['test_object_shard_m4_resilience']['receipt']['evidence']
require([r['kind'] for r in resilience['cases']] == ['water','mixed','exhausted','exhausted_multiple','water','lava','combined','combined'],
        'complete required repeated adverse material population')
material_cases = []
for row in resilience['cases']:
    kind = row['kind']; before, after = row['before'], row['after']
    minimum = 620 if kind in ('lava','combined') else 24 if kind.startswith('exhausted') else 180
    require(row['after_tick']-row['before_tick'] >= minimum and after['held_reason'] == ''
            and after['motion_recovery_failures'] == before['motion_recovery_failures']
            and after['native_instance_id'] == before['native_instance_id'], 'continued actual material case and same native authority')
    require(after['physical_steps'] > before['physical_steps'] and after['native_pose_acknowledgements'] > before['native_pose_acknowledgements'],
            'genuine completed solver steps and native physical acknowledgements')
    clocks(row)
    for a, b in zip(row['samples'], row['samples'][1:]):
        require(all(b[k] >= a[k] for k in ('native_tick','physical_steps','physical_intervals','actor_tick')), 'no observed clock rewinds')
    initial, final = row['before_inventory'], row['after_inventory']
    if kind not in ('lava','combined'):
        require(all(initial['total_material_counts'][m] == final['total_material_counts'][m] for m in (2,7))
                and initial['water']['independent_total_quantity'] == final['water']['independent_total_quantity'],
                'nonchemical Wood, Sand and complete Water quanta conserved')
    else:
        require(final['total_material_counts'][7] < initial['total_material_counts'][7] and row['thermal_fragments']
                and all(0 < v['mass'] <= 2 for v in row['thermal_fragments'].values()), 'actual thermally released low-mass fragments')
        if kind == 'combined':
            require(row['floor_open_tick'] >= 0 and row['after_tick'] >= row['floor_open_tick'] + 120
                    and row['small_fragment_travel'] > 8 and final['total_material_counts'][3] > 0,
                    'real released-fragment travel into retained Water after live support erosion')
    if kind.startswith('exhausted'):
        require(after['motion_recoveries'] > before['motion_recoveries']
                and after['body_count'] == before['body_count']
                and after['native_pose_acknowledgements']-before['native_pose_acknowledgements']
                == (after['physical_steps']-before['physical_steps'])*after['body_count'],
                'finite exhaustion preserves one accepted receipt per actual body/segment')
    else: require(row['maximum_body_travel'] > 8, 'nonstationary actual adverse motion')
    material_cases.append({'kind':kind,'native_ticks':row['after_tick']-row['before_tick'],
        'completed_recovery_counter_delta':after['motion_recoveries']-before['motion_recoveries'],
        'wood_before':initial['total_material_counts'][7], 'wood_after':final['total_material_counts'][7],
        'water_quanta_before':initial['water']['independent_total_quantity'],'water_quanta_after':final['water']['independent_total_quantity'],
        'thermal_fragments':len(row['thermal_fragments']), 'small_fragment_travel':row['small_fragment_travel']})

live = resilience['live_erosion']
transactions = set(); structural_removed = terrain_removed = 0; structural_positive = terrain_positive = 0
for receipt in live['receipts']:
    native = receipt['native_receipt']; transaction = native['transaction_id']; removed = native['removed_cells']
    require(receipt['outcome'] == 'Applied' and native['atomicity'] == 'one_owner' and native['accepted'] is True
            and native['ok'] is True and native['operation'] == 'erase' and native['replayed'] is False
            and native['partial'] is False and transaction > 0 and transaction not in transactions
            and native['changed_cells'] == removed >= 0, 'one exact distinct atomic ordinary edit receipt')
    transactions.add(transaction)
    if native.get('domain') == 'terrain':
        original, changed = native['source_terrain_cells'], native['terrain_changed_cells']
        require(original and len(original) == native['requested_cells'] and len(set(original)) == native['unique_cells']
                and len(set(changed)) == len(changed) == removed and set(changed) <= set(original), 'terrain receipt covers exactly removed coordinate subset')
        terrain_removed += removed; terrain_positive += removed > 0
    else:
        targets = native['source_targets']; unique = {(t['owner'],t['cell']) for t in targets}
        require(targets and all(t['expected']['material'] == 7 and t['owner'] == native['owner'] > 0 and t['cell'] >= 0 for t in targets)
                and len(targets) == native['requested_cells'] and len(unique) == native['unique_cells']
                and removed <= len(unique) and native['geometry_revision'] > 0, 'structural edits retain exact original Wood ownership')
        structural_removed += removed; structural_positive += removed > 0
require(structural_positive >= 4 and terrain_positive > 0 and structural_removed == live['structural_removed']
        and terrain_removed == live['terrain_removed'], 'live held stroke positively exercised both editing domains')
terms = {'setup_created':1,'authored_created':1,'authored_destroyed':-1,'world_tick_delta':1,'created':1,'destroyed':-1,'expired':-1,'reset_disposed':-1}
old, new = live['before_accounting'], live['after_accounting']
authored = [new['authored_destroyed'][m]-old['authored_destroyed'][m] for m in range(256)]
require(authored == live['authored_destroyed_delta'] and all(v >= 0 for v in authored)
        and sum(authored[1:]) == structural_removed + terrain_removed, 'all acknowledged carrier removals close exact authored debits')
for material in range(1,256):
    observed = live['after_inventory']['total_material_counts'][material] - live['before_inventory']['total_material_counts'][material]
    expected = sum(sign*(new[key][material]-old[key][material]) for key,sign in terms.items())
    if material != 3: require(observed == expected, 'all non-Water material carriers close complete coordinator accounting')
    else: require(live['water_carrier_delta']['observed'] == observed and live['water_carrier_delta']['coordinator_accounted'] == expected,
                  'coarse Water carrier comparison kept separate from full quantum custody')
require(authored[7] == live['removed_wood'] and live['after_inventory']['total_material_counts'][7]
        == live['before_inventory']['total_material_counts'][7]-authored[7] and live['native_tick_after'] > live['native_tick_before'],
        'exact Wood debit and continued native progress while editing')
require(extra_wood == live['after_inventory']['total_material_counts'][7], 'post-paint raw buffers preserve all acknowledged remaining Wood')
editing = resilience['editing']
require(editing['physical_receipt_wait_observed'] is True and editing['pending'] == 0
        and editing['after_generation'] > editing['before_generation']
        and editing['actual_interval_at_input']['physics_ready'] is False and editing['actual_interval_at_input']['admitted'] is True,
        'ordinary Water admission drains actual incomplete interval and restore changes ownership generation')

report = {'schema':'objectshard-sequence4-windows-material-independent-replay-v1','status':'passed',
    'source_commit':SOURCE,'source_tree':TREE,'runtime_sha256':DLL,'focused_record_sha256':sha(manifest_bytes),
    'independent_checks':namespace['checks'],'original_semantic_checks':33534,'original_cases':10,
    'raw_files_authenticated_and_recounted':len(recounted_files),'raw_inventory_snapshots':len(inventory_results),
    'coupled_worlds':coupled_results,'adverse_material_cases':material_cases,'inventory_summaries':inventory_results,
    'additional_post_paint_raw_census':post_paint_raw,
    'live_editing':{'structural_positive_transactions':structural_positive,'terrain_positive_transactions':terrain_positive,
        'structural_removed_carriers':structural_removed,'terrain_removed_carriers':terrain_removed,
        'removed_wood_cells':authored[7],'removed_water_carriers':authored[3],
        'gesture_to_publication_usec':live['input_to_publication_usec'],
        'paint_to_paused_receipt_usec':editing['paint_to_paused_receipt_usec']},
    'log_sha256':{name:case['log_sha256'] for name,case in case_map.items()},
    'raw_files':file_map,'reader_sha256':sha(Path(__file__).read_bytes()),'group_predicate_reader_sha256':sha(reader.read_bytes()),
    'scope':'Read-only independent original Windows log/receipt/material recount, not a new engine campaign. '
        'All stored-material buffers, structural buffers, ballistic quantities and RG8 pixels were recounted. '
        'Off-canvas and Water state/pressure values remain explicit source-bound native scan records, not separately retained raw state bytes. '
        'Combined thermal cases may legitimately change material and Water totals; each snapshot closes full native source/sink quantum accounting. '
        'Water authored removal fields count carriers only, not erased quanta. '
        'All physical cases passed before the later packaging cleanup failure; no complete evaluator delivery or owner acceptance is claimed.'}
args.output.write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'status':report['status'],'checks':report['independent_checks'],'snapshots':len(inventory_results),'raw_files':len(recounted_files),
    'coupled_ticks':[r['ticks'] for r in coupled_results],'coupled_group_events':sum(len(r['groups']) for r in coupled_results),
    'departing_actual_pairs':sum(g['departure_pairs'] for r in coupled_results for g in r['groups']),
    'live_editing':report['live_editing']}))
