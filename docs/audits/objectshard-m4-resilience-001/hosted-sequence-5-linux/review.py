from pathlib import Path, PurePosixPath
from collections import Counter
import ast
import argparse
import hashlib
import json
import math
import re
import struct
import subprocess
import zipfile

parser = argparse.ArgumentParser(description='Independently replay the original sequence-5 focused Linux artifact. No application execution.')
parser.add_argument('--repo', type=Path, required=True)
parser.add_argument('--archive', type=Path, required=True)
parser.add_argument('--provider', type=Path, required=True)
parser.add_argument('--runtime', type=Path, required=True)
parser.add_argument('--frozen-inputs', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
REPO = args.repo.resolve()
COMMIT = '604fb0df48da7bd8923b9d7fef8beeeff34d586b'
TREE = '995fd9802bfcf01f783b2b1edd5f160f1e42174a'
BUILD_COMMIT = 'ecc9ed6f2aef8e171b1d36ddcad678080f9470db'
BUILD_TREE = '2f21941900c9d7b2af7020949005ebf201fb4c45'
ARCHIVE = args.archive.resolve()
PROVIDER = json.loads(args.provider.read_bytes())
RT = args.runtime.resolve()
checks = Counter()

def need(ok, kind, message):
    if not ok:
        raise AssertionError(kind + ': ' + message)
    checks[kind] += 1

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def git(*args):
    return subprocess.check_output(['git', *args], cwd=REPO)

def blob(name):
    return git('show', COMMIT + ':' + name)

def dictionaries(value):
    if isinstance(value, dict):
        yield value
        for child in value.values():
            yield from dictionaries(child)
    elif isinstance(value, list):
        for child in value:
            yield from dictionaries(child)

def canonical(value):
    return (json.dumps(value, indent=2, sort_keys=True, ensure_ascii=False) + '\n').encode()

raw_archive = ARCHIVE.read_bytes()
need(sha(raw_archive) == PROVIDER['digest'].split(':')[1] and len(raw_archive) == PROVIDER['size_in_bytes'], 'provider', 'original ZIP bytes')
need(PROVIDER['name'] == 'objectshard-resilience-linux-46391722977-1' and PROVIDER['expired'] is False and PROVIDER['workflow_run']['id'] == 46391722977 and PROVIDER['workflow_run']['head_sha'] == COMMIT, 'provider', 'exact workflow artifact')
need(git('rev-parse', COMMIT + '^{tree}').decode().strip() == TREE, 'source', 'immutable tree')
inventory = {}
for entry in git('ls-tree', '-rz', COMMIT).split(b'\0'):
    if not entry:
        continue
    meta, name = entry.split(b'\t', 1)
    mode, kind, oid = meta.decode().split()
    need(kind == 'blob' and mode in ('100644', '100755'), 'source_inventory', name.decode())
    inventory[name.decode()] = oid
need(len(inventory) == len({x.casefold() for x in inventory}), 'source', 'no case aliases')
support = ast.parse(blob('tools/objectshard_resilience/support.py'))
selected = next(ast.literal_eval(n.value) for n in support.body if isinstance(n, ast.Assign) and any(isinstance(t, ast.Name) and t.id == 'CASES' for t in n.targets))
runtime = json.loads((RT / 'PUBPRES-RUNTIME.json').read_bytes())
need(runtime['source_commit'] == BUILD_COMMIT and runtime['source_tree'] == BUILD_TREE and runtime['returncode'] == 0 and runtime['compiler_command'] == '/usr/bin/g++-13', 'runtime', 'retained original pinned build')
need(sha((RT / runtime['runtime_file']).read_bytes()) == runtime['runtime_sha256'] == '6e97fc072ef17ede87ee1db4974887c20e6742336e11b5927187cfec57cb0d11', 'runtime', 'unchanged original SO')
for name, expected in runtime['source_inputs_sha256'].items():
    need(sha(blob(name).replace(b'\r\n', b'\n')) == expected, 'native_inputs', name)

retained_raw = (RT / 'RETAINED-ARTIFACT.json').read_bytes()
retained = json.loads(retained_raw)
binding = retained['application_binding']
need(retained['status'] == 'passed' and retained['application'] == {'source_commit': COMMIT, 'source_tree': TREE}, 'retained', 'successor receipt identity')
need(retained['original_build'] == {'source_commit': BUILD_COMMIT, 'source_tree': BUILD_TREE}, 'retained', 'original build identity')
need(binding['application'] == retained['application'] and binding['original_build'] == retained['original_build'] and binding['binary_sha256'] == runtime['runtime_sha256'], 'retained', 'full reader binding identity')
for name, expected in binding['build_inputs_sha256'].items():
    current = blob(name).replace(b'\r\n', b'\n')
    original = git('show', BUILD_COMMIT + ':' + name).replace(b'\r\n', b'\n')
    need(sha(current) == sha(original) == expected, 'retained_build_inputs', name)
for subtree in ('godot', 'native'):
    need(git('rev-parse', COMMIT + ':' + subtree) == git('rev-parse', BUILD_COMMIT + ':' + subtree), 'retained', subtree + ' tree unchanged')

with zipfile.ZipFile(ARCHIVE) as z:
    names = z.namelist()
    need(len(names) == len(set(names)) and len(names) == len({n.casefold() for n in names}), 'archive', 'unique entries')
    for info in z.infolist():
        p = PurePosixPath(info.filename)
        need(not p.is_absolute() and '..' not in p.parts and '\\' not in info.filename and ((info.external_attr >> 16) & 0o170000) != 0o120000, 'archive_paths', info.filename)
    prefix = 'resilience-focused/'
    record_bytes = z.read(prefix + 'FOCUSED-QUALIFICATION.json')
    r = json.loads(record_bytes)
    need(r['status'] == 'passed' and r['failures'] == [] and r['source'] == {'source_commit': COMMIT, 'source_tree': TREE}, 'record', 'passed exact source')
    need(r['physical_owner_accepted'] is False and r['full_integrated_qualification'] == 'deferred until owner physical retest' and r['platform'] == 'linux' and r['rendered'] is True, 'scope', 'focused Linux only')
    need(r['cases_selected'] == selected and [c['name'] for c in r['cases']] == ['import', *selected], 'selection', 'all ten plus import')
    need(r['engine_sha256'] == 'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75', 'runtime', 'pinned Godot')
    need(r['runtime']['runtime_build_commit'] == BUILD_COMMIT and r['runtime']['runtime_source_commit'] == COMMIT, 'runtime', 'current application and retained build identities remain distinct')
    need(r['runtime']['cybersand_runtime']['sha256'] == runtime['runtime_sha256'] and r['runtime']['cybersand_runtime']['size'] == runtime['runtime_bytes'], 'runtime', 'focused runtime byte binding')
    need(r['runtime']['native_source_inputs'] == runtime['source_inputs_sha256'], 'runtime', 'complete native input agreement')
    need(r['runtime']['rapier_runtime']['sha256'] == '566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a', 'runtime', 'pinned Rapier')
    executed = r['executed_source']
    need(executed['tracked_file_count'] == len(inventory) and executed['committed_inventory_sha256'] == sha(canonical(inventory)), 'source', 'complete committed input digest')
    for name, wanted in {**r['script_inputs_sha256'], **executed['extension_descriptors_sha256']}.items():
        need(sha(blob(name)) == wanted, 'script_inputs', name)
    frozen = json.loads(args.frozen_inputs.read_bytes())
    for name, wanted in frozen['files_sha256'].items():
        need(name in inventory and sha(blob(name)) == wanted, 'frozen_inputs', name)
    need(executed['native_overlays_sha256'] == {r['runtime'][key]['path']: r['runtime'][key]['sha256'] for key in ('cybersand_runtime', 'runtime_provenance')}, 'runtime', 'only explicit native overlays')
    cases = {}
    raw_maps = {}
    inventories = []
    summary = []
    for case in r['cases']:
        text = z.read(prefix + case['log']).decode('utf-8')
        need(sha(text.encode()) == case['log_sha256'] and case['returncode'] == 0 and case['natural_completion'] is True and case['timed_out'] is False and not re.search(r'(?mi)^\s*(?:SCRIPT ERROR:|ERROR:|SKIP\b)|\bskipped\b', text), 'original_logs', case['name'])
        if case['name'] == 'import':
            continue
        completions = []
        for line in text.splitlines():
            if not line.startswith('{'):
                continue
            try:
                value = json.loads(line)
            except json.JSONDecodeError:
                continue
            if isinstance(value, dict) and value.get('schema') == selected[case['name']]:
                completions.append(value)
        need(len(completions) == 1 and completions[0] == case['receipt'] and completions[0]['checks'] > 0 and completions[0]['failures'] in ([], 0), 'semantic_receipts', case['name'])
        cases[case['name']] = case['receipt']
        mapped = case['inventory_files']
        for path, identity in mapped.items():
            need(path.startswith('inventory/' + case['name'] + '/') and len(PurePosixPath(path).parts) == 3 and path not in raw_maps, 'raw_namespace', path)
            raw = z.read(prefix + path)
            need(len(raw) == identity['bytes'] and sha(raw) == identity['sha256'], 'raw_bytes', path)
            raw_maps[path] = identity
        for value in dictionaries(case['receipt']):
            if value.get('retained') is True and 'path' in value:
                normalized = value['path'].replace('\\', '/')
                path = 'inventory/' + case['name'] + '/' + normalized.rsplit('/', 1)[1]
                need(normalized.endswith('/' + path) and mapped.get(path) == {'bytes': value['bytes'], 'sha256': value['sha256']}, 'raw_receipt_bindings', path)
            if value.get('schema') == 'objectshard-m4-independent-inventory-v1':
                inventories.append((case['name'], value))
        summary.append({'name': case['name'], 'checks': case['receipt']['checks'], 'wall_seconds': case['wall_seconds'], 'log_sha256': case['log_sha256'], 'raw_file_count': len(mapped)})
    archived_raw = {n[len(prefix):] for n in names if n.startswith(prefix + 'inventory/') and not n.endswith('/')}
    need(archived_raw == set(raw_maps), 'raw_namespace', 'all archive raw files accounted for')

    def raw_of(case, value):
        path = 'inventory/' + case + '/' + value['path'].replace('\\', '/').rsplit('/', 1)[1]
        return z.read(prefix + path)

    inventory_totals = []
    seen = set()
    for case, value in inventories:
        key = case, value['raw_grid']['path'], value['raw_grid']['sha256']
        if key in seen:
            continue
        seen.add(key)
        raw = raw_of(case, value['raw_grid'])
        counter = Counter(raw)
        counts = [counter.get(i, 0) for i in range(256)]
        need(len(raw) == 512 * 512 and counts == value['raw_world_material_counts'], 'raw_material_census', key[1])
        resident = value['raw_resident_material_census']
        need(resident['ok'] and resident['scanned_cells'] <= resident['maximum_cells'] and all(counts[i] + resident['outside_viewport_counts'][i] == resident['material_counts'][i] for i in range(1, 256)), 'resident_census', key[1])
        total = resident['material_counts'][:]
        total[0] = 0
        owners = set()
        for owner in value['owned_inventory']:
            need(owner['id'] not in owners, 'owner_inventory', key[1]); owners.add(owner['id'])
            material_counts = Counter(raw_of(case, owner['materials']))
            need(material_counts.get(3, 0) == 0, 'owner_inventory', 'Water is not structural inventory')
            for material, amount in material_counts.items():
                if material:
                    total[material] += amount
        need(total == value['total_material_counts'], 'owner_inventory', 'combined grid/carrier counts')
        water = value['water']; parcel_raw = raw_of(case, water['raw_parcels_float64'])
        need(len(parcel_raw) % 40 == 0 and len(parcel_raw) // 40 == water['parcel_count'], 'parcel_census', key[1])
        quantity = 0; pixels = set()
        for x, y, vx, vy, q in struct.iter_unpack('<5d', parcel_raw):
            need(all(math.isfinite(n) for n in (x, y, vx, vy, q)) and q > 0 and q == int(q), 'parcel_values', key[1])
            quantity += int(q)
            xx, yy = math.floor(x), math.floor(y)
            if 0 <= xx < 512 and 0 <= yy < 512 and raw[yy * 512 + xx] == 0:
                pixels.add(yy * 512 + xx)
        scan = water['raw_state_scan']; ledger = water['native_ledger']
        need(quantity == water['independent_parcel_quantity'] == ledger['ballistic'] and counts[3] == scan['water_cells'], 'water_owners', key[1])
        need(scan['water_visible'] + scan['water_overfill'] + quantity == water['independent_total_quantity'] == ledger['total'] == ledger['expected'], 'water_owners', 'separate native grid scan plus replayed raw parcels')
        rendered = raw_of(case, value['rendered_grid'])
        need(len(rendered) == len(raw) * 2 and len(pixels) == water['parcel_material_pixels'], 'presentation', key[1])
        need(all(rendered[i * 2] == (3 if i in pixels else m) for i, m in enumerate(raw)), 'presentation', 'raw grid plus actual ballistic projection')
        inventory_totals.append({'case': case, 'tick': value['source']['tick'], 'wood_cells': total[7], 'water_quantity': water['independent_total_quantity'], 'parcel_quantity': quantity, 'raw_grid_sha256': value['raw_grid']['sha256']})

    rows = cases['test_object_shard_m4_coupled_recovery']['evidence']['fixed_pair_contacts']
    need(len(rows) == 3, 'coupled', 'three fresh Worlds')
    coupled = []
    all_event_ids = set()
    for row in rows:
        before, at_pause, after = row['clocks_before'], row['clocks_at_pause'], row['clocks_after']
        need(at_pause['actor_tick'] - before['actor_tick'] == at_pause['intervals'] - before['intervals'] and after['actor_tick'] == at_pause['actor_tick'], 'clocks', 'running actor intervals and pause fence')
        need(after['native_tick'] - before['native_tick'] == after['intervals'] - before['intervals'] >= 200 and after['rapier_steps'] - before['rapier_steps'] == after['material_steps'] - before['material_steps'], 'clocks', 'native intervals and no extra Rapier step')
        need(row['after']['motion_recovery_failures'] == row['before']['motion_recovery_failures'] and row['after']['held_reason'] == '', 'coupled', 'no unresolved correction')
        need(row['before_inventory']['total_material_counts'][7] == row['after_inventory']['total_material_counts'][7] == 1586 and row['before_inventory']['water']['independent_total_quantity'] == row['after_inventory']['water']['independent_total_quantity'] == 10444800, 'coupled', 'conserved fixed recipe material')
        departure_events = 0; departed_pairs = 0; details = []
        for event in row['coupled_events']:
            key = event['world_generation'], event['shard_session'], event['sequence']
            need(key not in all_event_ids, 'coupled_events', 'unique retained actual event'); all_event_ids.add(key)
            owners = event['constraint_owner_ids']; result = event['physical_constraint']; constraint = result['constraint']; history = event['native_contact_history']; refusal = event['refusal']['motion_diagnostic']
            need(owners == sorted(set(owners)) and 2 <= len(owners) <= 16 and row['unrelated_owner'] not in owners and event['native_acknowledged'] is True and event['outcome'] == 'ActualConstraintNativeAcknowledged' and result['ok'], 'coupled_events', 'actual native-acknowledged group')
            need(constraint['target_policy'] == 'previous_native_pose_group' and constraint['owner_ids'] == owners and constraint['physical_steps_advanced'] == 0 and constraint['actor_effects_replayed'] is False and event['main_steps_before_constraint'] == event['main_steps_after_constraint'], 'coupled_events', 'no replay or hidden step')
            need(history['committed'] and not history['pending'] and not history['blocked'] and history['constrained_owners'] == sorted(set(history['constrained_owners'])) and set(owners) <= set(history['constrained_owners']) and len(history['constrained_owners']) <= 16 and 2 <= history['segments'] <= 17 and history['origin_pose_serial'] == refusal['contact_history_origin_pose_serial'], 'contact_history', 'native contact continuation')
            need(all(refusal[k] is True for k in ('valid','recoverable','precommit_refusal','contact_rolled_back','poses_restored','occupancy_unchanged','contact_history_pending')) and all(refusal[k] is False for k in ('material_committed','occupancy_committed','composition_attempted','contact_history_blocked')) and refusal['material_revision_before'] == refusal['material_revision_after'] and refusal['semantic_tick_before'] == refusal['semantic_tick_after'], 'contact_history', 'original refusal was precommit')
            original = {p['id']: p for p in event['attempted_physical_poses']}; targets = {p['id']: p for p in constraint['targets']}; corrected = result['poses']; serials = set()
            need(set(original) == {p['id'] for p in corrected} and set(targets) == set(owners) and len(original) > len(owners), 'physical_readback', 'complete real roster')
            for pose in corrected:
                prior = original[pose['id']]; serials.add(pose['pose_serial'])
                need(pose['pose_serial'] > prior['pose_serial'] and all(pose[k] == prior[k] for k in ('session','id','generation','body_generation','geometry_revision','geometry_digest')), 'physical_readback', 'identity and fresh serial')
                if pose['id'] in owners:
                    target = targets[pose['id']]
                    need(pose['x'] == target['x'] and pose['y'] == target['y'] and abs(pose['rotation'] - target['rotation']) <= .00001 and all(pose[k] == 0 for k in ('vx','vy','angular_velocity')) and pose['sleeping'] is False, 'physical_readback', 'selected actual target')
                else:
                    need(all(pose[k] == prior[k] for k in ('x','y','rotation','vx','vy','angular_velocity','sleeping')), 'physical_readback', 'unrelated actual body unchanged')
            need(len(serials) == 1 and next(iter(serials)) <= event['acknowledged_pose_serial'] and event['acknowledged_control_serial'] > event['rejected_control_serial'] and event['native_tick_before'] == event['native_tick_after'], 'physical_readback', 'final ACK timing')
            guard = constraint['guard']; internal = guard['internal']
            need(guard['charged_pair_queries'] <= guard['pair_query_limit'] == 65536 and internal['ok'] and internal['clock_steps'] == 0 and internal['basis_source'] == 'actual_current_and_previously_observed_RID_transforms', 'guard', 'bounded current-state proof')
            count = internal['departing_pairs']
            if count:
                departure_events += 1; departed_pairs += count
                need(len(internal['departure_examples']) == min(count, 16), 'departure', 'bounded original contact evidence')
                for example in internal['departure_examples']:
                    proof = example['certificate']
                    need(set(example['owners']) <= set(owners) and proof['ok'] and proof['outcome'] == 'ExistingActualPairSeparates' and proof['initial_depth'] > 0 and proof['initial_directed_gap'] == -proof['initial_depth'] and proof['endpoint_separation_margin'] > 0 and proof['minimum_separating_derivative'] >= 0 and proof['minimum_depth_axis'] is True and proof['new_contact'] is False and proof['subdivisions_added'] == 0 and all(math.isfinite(proof[k]) for k in ('initial_depth','endpoint_separation_margin','minimum_separating_derivative','derivative_allowance','rounding_allowance')), 'departure', 'non-deepening actual minimum contact direction')
            details.append({'sequence':event['sequence'],'owners':owners,'main_step_serial':event['main_step_serial'],'native_tick':event['native_tick_after'],'departing_pairs':count,'guard_wall_usec':guard['wall_usec'],'pair_queries':guard['charged_pair_queries']})
        need(departure_events == row['contact_departure_events'] and departure_events >= 1, 'coupled', 'each World exercises actual contact departure')
        coupled.append({'attempt':row['attempt'],'native_ticks_through_pause':after['native_tick']-before['native_tick'],'running_actor_ticks':at_pause['actor_tick']-before['actor_tick'],'running_window_ACKs':row['at_end']['motion_recoveries']-row['before']['motion_recoveries'],'ACKs_through_pause':row['after']['motion_recoveries']-row['before']['motion_recoveries'],'retained_group_events':len(details),'departure_events':departure_events,'departing_pairs':departed_pairs,'events':details})

    wb = cases['test_object_shard_m4_resilience']['evidence']
    ordinary = []
    for row in wb['cases']:
        need(row['after']['held_reason'] == '' and row['after']['motion_recovery_failures'] == row['before']['motion_recovery_failures'], 'ordinary_resilience', row['kind'])
        ordinary.append({'kind':row['kind'],'ticks':row['after_tick']-row['before_tick'],'ACKs':row['after']['motion_recoveries']-row['before']['motion_recoveries']})
    live = wb['live_erosion']
    editing = wb['editing']
    result = {'schema':'objectshard-resilience-linux-independent-artifact-review-v2','provider_run':46391722977,'provider_job':141755848396,'provider_artifact':PROVIDER['id'],'archive_sha256':sha(raw_archive),'archive_bytes':len(raw_archive),'source':r['source'],'status':'passed','source_inventory_count':len(inventory),'source_inventory_sha256':executed['committed_inventory_sha256'],'runtime':{k:v for k,v in r['runtime'].items() if k!='native_source_inputs'},'native_inputs_independently_rechecked':len(runtime['source_inputs_sha256']),'engine_sha256':r['engine_sha256'],'rendered':r['rendered'],'record_sha256':sha(record_bytes),'cases':summary,'assertions_total':sum(x['checks'] for x in summary),'wall_seconds':r['wall_seconds'],'all_raw_files_hash_verified':len(raw_maps),'unique_raw_inventory_reports_replayed':len(seen),'raw_inventory_replay':inventory_totals,'coupled':coupled,'ordinary_resilience':ordinary,'live_edit_timing':{k:live[k] for k in ('input_timing_scope','input_to_publication_usec','paused_verification_usec','resume_to_first_pointer_usec','waiting_callbacks','actual_pointer_events','structural_transactions','terrain_transactions','structural_removed','terrain_removed','removed_wood')},'ordinary_paint_editing':editing,'independent_replay_checks':dict(checks),'scope':'Independent original provider ZIP, complete immutable source inventory, actual runtime bytes, original logs/semantic receipts, all 135 unchanged original/current build-input hashes, all raw file hashes, raw grid/carrier/parcel/presentation replay, and actual native group/departure ACK/clock evidence. Native grid quantum and off-canvas state scan are the original bounded native observations, not a reconstructed checkpoint. The 97-check protocol case is value-only; the 710-check bridge case has genuine Rapier motion with fixture-native refusal values; the coupled and other native cases are distinct actual joins. No extra physics run, Windows claim, full admission or owner acceptance.'}
    result['frozen_files_sha256'] = frozen['files_sha256']
    result['retained_runtime_receipt_sha256'] = sha(retained_raw)
    result['original_build_source'] = retained['original_build']
    result['retained_build_inputs_independently_rechecked'] = len(binding['build_inputs_sha256'])
    result['reader_sha256'] = sha(Path(__file__).read_bytes())
    result['independent_replay_checks_total'] = sum(checks.values())
    output = args.output
    output.write_bytes(canonical(result))
    print(json.dumps({'status':result['status'],'checks':result['assertions_total'],'raw_files':len(raw_maps),'inventory_reports':len(seen),'coupled':coupled,'ordinary_resilience':ordinary,'live_edit_timing':result['live_edit_timing'],'ordinary_paint_editing':editing,'review_sha256':sha(output.read_bytes())},indent=2))
