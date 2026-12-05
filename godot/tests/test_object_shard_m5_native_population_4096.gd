extends "res://tests/test_object_shard_m5_renaissance_native.gd"

# Existing 4,096-claim and 256-atom transfer ceilings. Observation hashes below
# are independent payload summaries, never canonical Registry identities.
const PAYLOAD_OBSERVATION: String = "cybersand.m5.observed-payload-le-i64-sha256.v1"
const MOTION_OBSERVATION: String = "cybersand.m5.observed-motion-le-i64-sha256.v1"
const COMPACT_OBSERVER_INTERVALS: int = 12


func population_payload_summary(shard: Dictionary) -> Dictionary:
	var words := PackedInt64Array([int(shard.width),int(shard.height)])
	var census: Dictionary = {}
	for index: int in range(shard.materials.size()):
		var material: int = int(shard.materials[index])
		if material == 0:
			continue
		census[material] = int(census.get(material,0))+1
		words.append_array(PackedInt64Array([index,material,int(shard.states_a[index]),int(shard.states_b[index]),
			int(shard.temperature[index]),int(shard.roles[index]),int(shard.incarnations[index])]))
	var context := HashingContext.new()
	check(context.start(HashingContext.HASH_SHA256) == OK and context.update(words.to_byte_array()) == OK,
		"independent bounded raw-payload observation hash")
	var sparse: Array = []
	var materials: Array = census.keys()
	materials.sort()
	for material: int in materials:
		sparse.append([material,int(census[material])])
	return {"id":str(shard.id),"generation":str(shard.generation),"width":int(shard.width),"height":int(shard.height),
		"material_revision":str(shard.material_revision),"geometry_revision":str(shard.geometry_revision),
		"topology_revision":str(shard.topology_revision),"structural":int(shard.structural),"owns_inventory":bool(shard.owns_inventory),
		"observation_payload_sha256":context.finish().hex_encode(),"material_census":sparse}


func population_inventory(owner: RefCounted) -> Dictionary:
	var snapshot: Dictionary = owner.material_snapshot()
	var cohort: Array[Dictionary] = []
	for shard: Dictionary in snapshot.shards:
		if shard.owns_inventory:
			cohort.append(population_payload_summary(shard))
	return {"native_material_counts":snapshot.world_material_counts,"coherent":cohort,
		"held_inventory":owner.m5_status().get("held_inventory",[]),"payload_observation_contract":PAYLOAD_OBSERVATION}


func population_raw_sources(owner: RefCounted) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for shard: Dictionary in owner.material_snapshot().shards:
		if shard.owns_inventory:
			rows.append(shard.duplicate(true))
	return rows


func population_status(owner: RefCounted, with_motion: bool = false) -> Dictionary:
	var actual: Dictionary = owner.m5_status()
	var result: Dictionary = {}
	for key: String in ["world_identity","world_incarnation","owner_generation","native_instance_id",
			"motion_lane_generation","tick","motion_frontier","motion_held","pending","motion_active","debris",
			"motion_storage_lower_bound","motion_capacity","transfer_atom_limit"]:
		if actual.has(key):
			result[key] = actual[key]
	if with_motion and actual.has("motion"):
		result["motion"] = actual.motion
	return result.duplicate(true)


func population_observer_witness(value: Dictionary, status: Dictionary) -> Dictionary:
	var by_serial: Dictionary = {}
	for claim: Dictionary in status.get("motion",[]):
		by_serial[int(claim.serial)] = claim
	var ids: Array = by_serial.keys()
	ids.sort()
	var words := PackedInt64Array([ids.size()])
	for serial: int in ids:
		var claim: Dictionary = by_serial[serial]
		words.append_array(PackedInt64Array([serial,int(claim.position[0]),int(claim.position[1]),
			int(claim.velocity_q[0]),int(claim.velocity_q[1]),int(claim.material)]))
	var context := HashingContext.new()
	check(context.start(HashingContext.HASH_SHA256)==OK and context.update(words.to_byte_array())==OK,
		"bounded observer witness hashes actual complete claim tuples")
	var census: Array[int] = complete_material_counts(value.owner)
	var inventory: Dictionary = population_inventory(value.owner)
	return {"tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count,
		"world_hash":value.world.get_physical_state_hash(),"status":population_status(value.owner),
		"material_counts":census,"inventory":inventory,"motion_count":ids.size(),
		"motion_observation_contract":MOTION_OBSERVATION,"motion_sha256":context.finish().hex_encode()}


func population_compact_observer(value: Dictionary, actual: Dictionary) -> Dictionary:
	var before: Dictionary = population_observer_witness(value,actual)
	var started: int = Time.get_ticks_usec()
	var response: Dictionary = value.owner._m5_operation("compact_frontier",null)
	var elapsed: int = Time.get_ticks_usec()-started
	var encoded: String = JSON.stringify(response,"",true,true)
	var after: Dictionary = population_observer_witness(value,value.owner.m5_status())
	check(response.get("ok",false) and response.get("accepted",false),"bounded compact observer accepts actual completed frontier")
	check(before==after,"read-only bounded observer preserves complete material census, payload summaries, claims and clocks")
	return {"before":before,"after":after,"response":response,"serialized_response":encoded,
		"serialized_bytes":encoded.to_utf8_buffer().size(),"operation_usec":elapsed}


func population_sample(value: Dictionary, expected: Array[int], interval_index: int) -> Dictionary:
	var started: int = Time.get_ticks_usec()
	var advanced: Dictionary = value.owner.run_material_interval(4)
	var elapsed: int = Time.get_ticks_usec()-started
	if not check(advanced.get("accepted",false),"4,096-domain actual shared native and selected-mechanical interval"):
		print("M5_NATIVE_4096_REFUSAL ",JSON.stringify({"receipt":advanced,"tick":value.world.get_tick_index()}))
		return {"ok":false,"receipt":advanced}
	var diagnostic_started: int = Time.get_ticks_usec()
	var actual: Dictionary = value.owner.m5_status()
	var observer: Dictionary = {}
	if interval_index % COMPACT_OBSERVER_INTERVALS == 0:
		observer = population_compact_observer(value,actual)
		actual = value.owner.m5_status()
	var claims: Array = []
	for claim: Dictionary in actual.get("motion",[]):
		var x: int = int(claim.position[0])
		var y: int = int(claim.position[1])
		var observed: Dictionary = value.world.object_shard_inspect_cell(Vector2i(x,y))
		var stored: int = value.world.stored_material_at(x,y)
		var mask: int = value.world.rigid_body_id_at(x,y)
		check(observed.get("ok",false) and observed.get("owner","") == "World"
			and stored == 43 and int(observed.get("material",-1)) == 43
			and int(observed.get("state_a",-1)) == 0 and int(observed.get("state_b",-1)) == 0
			and int(observed.get("temperature",-1)) == 200 and mask == 0,
			"large actual moving cell retains exact unprotected native material payload")
		claims.append([int(claim.serial),x,y,int(claim.velocity_q[0]),int(claim.velocity_q[1]),int(claim.material),
			stored,int(observed.get("material",-1)),int(observed.get("state_a",-1)),int(observed.get("state_b",-1)),
			int(observed.get("temperature",-1)),mask,observed.get("owner","") == "World"])
	var counts_now: Array[int] = complete_material_counts(value.owner)
	check(counts_now == expected,"4,096-domain complete material custody after actual interval")
	var snapshot: Dictionary = population_inventory(value.owner)
	var result: Dictionary = {"ok":true,"tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count,
		"status":population_status(value.owner),"claims":claims,"inventory":snapshot,"material_counts":counts_now,
		"mechanical":value.world.mechanical_interval_status(),"full_body_count":value.owner.roster_status().body_ids.size(),
		"workers_observed":int(value.world.get_wave_flow_status().get("workers_observed",-1)),
		"owner_interval_usec":elapsed,"engine_static_memory_bytes":OS.get_static_memory_usage()}
	if not observer.is_empty():
		result["compact_observer"] = observer
	result["diagnostic_usec"] = Time.get_ticks_usec()-diagnostic_started
	return result


func population_native_payloads(value: Dictionary) -> Array:
	var result: Array = []
	for y: int in range(256):
		for x: int in range(512):
			if value.world.stored_material_at(x,y) != 43:
				continue
			var actual: Dictionary = value.world.object_shard_inspect_cell(Vector2i(x,y))
			result.append([x,y,int(actual.get("material",-1)),int(actual.get("state_a",-1)),int(actual.get("state_b",-1)),
				int(actual.get("temperature",-1)),value.world.rigid_body_id_at(x,y),actual.get("owner","") == "World"])
	return result


func integrated_4096() -> void:
	var value: Dictionary = fixture(0,4,0.0)
	if not value.valid:
		close(value)
		return
	for row: int in range(4):
		for column: int in range(4):
			var origin := Vector2i(20+column*100,24+row*42)
			for island: int in range(2):
				for y: int in range(16):
					for x: int in range(16):
						check(value.world.object_shard_edit_cell(origin+Vector2i(island*17+x,y),43,0,0,200).get("ok",false),
							"4,096-domain actual ambient RedBrick parent authored")
			check(value.world.object_shard_edit_cell(origin+Vector2i(16,8),43,0,0,200).get("ok",false),
				"4,096-domain actual structural bridge authored")
	if not check(value.owner.synchronize_population().get("accepted",false),"sixteen actual large coherent parents admitted"):
		close(value)
		return
	var authored_sources: Array[Dictionary] = population_raw_sources(value.owner)
	var authored_counts: Array[int] = complete_material_counts(value.owner)
	var sources: Array[int] = []
	var cut_records: Array[Dictionary] = []
	for row: int in range(4):
		for column: int in range(4):
			var position := Vector2i(36+column*100,32+row*42)
			var found: int = 0
			for shard: Dictionary in value.owner.material_snapshot().shards:
				var local := position-Vector2i(int(shard.position_x),int(shard.position_y))
				if local.x < 0 or local.y < 0 or local.x >= int(shard.width) or local.y >= int(shard.height):
					continue
				var index: int = local.y*int(shard.width)+local.x
				if int(shard.materials[index]) != 43:
					continue
				found = int(shard.id)
				var erased: Dictionary = value.owner.request_material_action(found,index,"erase")
				if not check(erased.get("ok",false),"4,096-domain actual managed source bridge erase"):
					close(value)
					return
				var installed: Dictionary = value.owner.synchronize_population(false)
				if not check(installed.get("accepted",false),"4,096-domain changed actual parent geometry acknowledged"):
					close(value)
					return
				cut_records.append({"id":str(found),"generation":str(shard.generation),"index":index,
					"x":position.x,"y":position.y,"receipt":erased,"installed":installed.get("accepted",false)})
				break
			if not check(found > 0,"4,096-domain exact source parent found"):
				close(value)
				return
			sources.append(found)
	value.physical = []
	for id: Variant in value.owner._material_bodies:
		var node: RigidBody2D = value.owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		var installed: bool = (PhysicsServer2D.body_get_mode(rid) == PhysicsServer2D.BODY_MODE_RIGID
			and PhysicsServer2D.body_get_space(rid) == value.view.world_2d.space and PhysicsServer2D.body_get_shape_count(rid) > 0)
		check(installed,"4,096-domain actual selected-backend source resource")
		value.physical.append({"id":int(id),"rid":str(rid.get_id()),"space":str(value.view.world_2d.space.get_id()),
			"shapes":PhysicsServer2D.body_get_shape_count(rid),"installed":installed})
	var initial_sources: Array[Dictionary] = population_raw_sources(value.owner)
	var expected: Array[int] = authored_counts.duplicate()
	expected[43] -= 16
	check(complete_material_counts(value.owner) == expected,"sixteen registered source bridge erases close complete inventory")
	var initial_inventory: Dictionary = population_inventory(value.owner)
	var transitions: Array[Dictionary] = []
	for index: int in range(16):
		var prior: Dictionary = population_status(value.owner,true)
		value.owner._m5_stage_timings.clear()
		value.owner._m5_record_timings = true
		var started: int = Time.get_ticks_usec()
		var transfer: Dictionary = value.owner.request_m5_transfer(sources[index],true)
		var elapsed: int = Time.get_ticks_usec()-started
		value.owner._m5_record_timings = false
		var operation_timings: Array = value.owner._m5_stage_timings.duplicate(true)
		remember_transfer("renaissance-native-population-4096-part-%d" % index,transfer)
		if not transfer.get("accepted",false):
			print("M5_NATIVE_4096_ADMISSION_REFUSAL ",JSON.stringify({"part":index,"receipt":transfer}))
			close(value)
			return
		preserved(prior,transfer,"4,096-domain simultaneous release")
		check(int(transfer.motion_active) == (index+1)*256 and int(transfer.motion_admitted) == 256,
			"actual 256-cell source transactions accumulate to 4,096 live claims")
		check(complete_material_counts(value.owner) == expected,"actual large admission preserves complete material inventory")
		transitions.append({"transaction":str(transfer.transaction),"world_identity":str(transfer.world_identity),
			"source_id":str(sources[index]),"prior_motion":prior,"admission_usec":elapsed,
			"operation_timings":operation_timings,"inventory":population_inventory(value.owner)})
	var admitted: Dictionary = {"tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count,
		"status":population_status(value.owner,true),"inventory":population_inventory(value.owner),
		"material_counts":complete_material_counts(value.owner)}
	check(int(admitted.status.motion_active) == 4096 and int(admitted.status.motion_capacity) == 4096,
		"actual active population exactly reaches existing bounded sparse-claim capacity")
	var loaded: Array[Dictionary] = []
	for interval: int in range(400):
		if int(value.owner.m5_status().motion_active) == 0:
			break
		var sample: Dictionary = population_sample(value,expected,interval)
		if not sample.get("ok",false):
			close(value)
			return
		loaded.append(sample)
	var final_status: Dictionary = population_status(value.owner,true)
	check(int(final_status.motion_active)+int(final_status.debris.deposited) == 4096
		and int(final_status.debris.revoked) == 0,"bounded large activity retains complete active or naturally deposited custody")
	var native_cells: Array = population_native_payloads(value)
	check(native_cells.size() == 4096,"complete final actual native material readback")
	records.append({"case_id":"renaissance-native-simultaneous-population-4096-v1",
		"experimental_claim_limit":4096,"atoms_per_transfer":256,"ordinary_full_body_limit":16,
		"workers_requested":4,"mechanical_segments":4,"authored_sources":authored_sources,"authored_material_counts":authored_counts,
		"bridge_cuts":cut_records,"initial_sources":initial_sources,"initial_inventory":initial_inventory,
		"initial_material_counts":expected,"physical_full_roster":value.physical,"transitions":transitions,
		"admitted":admitted,"samples":loaded,"final_status":final_status,"final_sources":population_raw_sources(value.owner),
		"final_inventory":population_inventory(value.owner),"final_material_counts":complete_material_counts(value.owner),
		"native_cells":native_cells,"completion":"all_deposited" if int(final_status.motion_active) == 0 else "active_custody_retained",
		"maximum_loaded_intervals":400,"payload_observation_contract":PAYLOAD_OBSERVATION,
		"admission_stage_contract":"cybersand.m5.native-owner-admission-stages.v1",
		"compact_observer_contract":"cybersand.m5.native-population-compact-observer.v1",
		"compact_observer_intervals":COMPACT_OBSERVER_INTERVALS,
		"claim_row_contract":["serial","x","y","vx_q256","vy_q256","claim_material","stored_material",
			"inspected_material","state_a","state_b","temperature","mask","owner_is_world"],
		"memory_scope":"Godot OS static allocator observation; not process RSS",
		"performance_scope":"owner calls exclude separate raw evidence diagnostics; scopes must not be added"})
	close(value)


func run() -> void:
	integrated_4096()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"4,096-domain actual selected owner lease closed")
	print("M5_RENAISSANCE_NATIVE_4096 ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"completed_transfers":lifecycle_transfers,"canonical_405_matched_cases":"NOT_RUN",
		"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
