extends "res://tests/test_object_shard_m5_partial_native_credit.gd"

# Existing material_lifecycle v1 opportunities, independently rechecked by the
# reducer. Stream 40 must point down and stream 41 must pass RedBrick (<=127).
# The ordinary owner advances every intervening native interval.
const SECOND_ACID_TICKS: Array[int] = [37,73,97,103,163,185,235,253,263,317,345,389,397,451,463,473,511]
const CHEMISTRY_SCHEMA: String = "cybersand.m5.native-acid-structural-severance.v1"


func cell_readback(value: Dictionary, point: Vector2i) -> Dictionary:
	return {"position":[point.x,point.y],"inspection":value.world.object_shard_inspect_cell(point),
		"stored_material":value.world.stored_material_at(point.x,point.y),
		"rigid_body_id":value.world.rigid_body_id_at(point.x,point.y)}


func motion_readback(value: Dictionary) -> Dictionary:
	var status: Dictionary = value.owner.m5_status()
	var compact: Dictionary = {}
	for key: String in ["debris","motion","motion_active","motion_frontier","tick","motion_held",
		"world_identity","world_incarnation","owner_generation","motion_lane_generation"]:
		compact[key] = status.get(key)
	var observed: Array[Dictionary] = []
	for claim: Dictionary in status.get("motion",[]):
		var cell: Dictionary = cell_readback(value,Vector2i(int(claim.position[0]),int(claim.position[1])))
		cell["serial"] = str(claim.serial)
		observed.append(cell)
	return {"status":compact,"actual_motion":observed}


func deposited_cells(value: Dictionary, left: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for y: int in range(220):
		for x: int in range(left,left+3):
			if value.world.stored_material_at(x,y) == 43:
				result.append(cell_readback(value,Vector2i(x,y)))
	return result


func retire_acid_release(value: Dictionary, expected_counts: Array) -> Dictionary:
	var owner: RefCounted = value.owner
	var start_tick: int = value.world.get_tick_index()
	var start_step: int = owner._manual_step_count
	var samples: Array[Dictionary] = []
	for index: int in range(256):
		var before: Dictionary = owner.m5_status()
		if int(before.motion_active) == 0:
			break
		var interval: Dictionary = owner.run_material_interval(4)
		check(interval.get("accepted",false),"post-severance actual owner interval completes")
		if not interval.get("accepted",false):
			break
		var observation: Dictionary = motion_readback(value)
		var inventory: Dictionary = complete_inventory(owner)
		check(inventory.complete_material_counts == expected_counts,"closed post-chemistry per-material census")
		check(owner.roster_status().body_ids.size() == 16,"sixteen actual full resources continue")
		for cell: Dictionary in observation.actual_motion:
			check(cell.inspection.get("ok",false) and cell.inspection.owner == "World"
				and cell.inspection.material == 43 and cell.inspection.state_a == 0
				and cell.inspection.state_b == 0 and cell.inspection.temperature == 200
				and cell.stored_material == 43 and cell.rigid_body_id == 0,
				"live debris claim is exact actual native material")
		observation["material_counts"] = inventory.complete_material_counts
		observation["tick"] = value.world.get_tick_index()
		observation["physics_step"] = owner._manual_step_count
		observation["active_before"] = int(before.motion_active)
		observation["full_body_count"] = owner.roster_status().body_ids.size()
		observation["interval"] = {"accepted":interval.get("accepted",false),
			"completed_segments":interval.get("completed_segments",0),
			"consumed_delta":interval.get("consumed_delta",0.0),
			"native_consumed_delta":interval.get("native_consumed_delta",0.0),
			"native_tick_before":interval.get("native_receipt",{}).get("native_tick_before",-1),
			"native_tick":interval.get("native_tick",-1)}
		samples.append(observation)
	var final_status: Dictionary = owner.m5_status().duplicate(true)
	check(int(final_status.motion_active) == 0 and int(final_status.debris.revoked) == 0,
		"all released claims retire naturally without revocation")
	return {"start_tick":start_tick,"start_physics_step":start_step,"samples":samples,
		"final_status":final_status,"final_inventory":complete_inventory(owner),
		"final_tick":value.world.get_tick_index(),"final_physics_step":owner._manual_step_count}


func acid_case(value: Dictionary, source_x: int, opportunity: int, case_id: String,
		previous_deposits: Array[Dictionary]) -> Dictionary:
	var owner: RefCounted = value.owner
	var id: int = 0
	for shard: Dictionary in owner.material_snapshot().shards:
		if int(shard.position_x) == source_x and int(shard.position_y) == 39:
			id = int(shard.id)
	if not check(id > 0,"untouched coherent parent found for actual Acid severance"):
		return {"case_id":case_id,"failure":"parent_missing"}
	var source: RigidBody2D = owner._material_bodies[id].node
	var entry: Dictionary = complete_inventory(owner)
	var entry_tick: int = value.world.get_tick_index()
	var entry_step: int = owner._manual_step_count
	var idle: Array[Dictionary] = []
	while value.world.get_tick_index()+1 < opportunity:
		var interval: Dictionary = owner.run_material_interval(4)
		check(interval.get("accepted",false),"real owner progression reaches existing Acid opportunity")
		if not interval.get("accepted",false):
			break
		idle.append({"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
			"accepted":interval.get("accepted",false),"segments":interval.get("completed_segments",0),
			"material_counts":complete_inventory(owner).complete_material_counts})
	var barrier: Dictionary = owner._m5_operation("edit_barrier",null)
	check(barrier.get("ok",false),"explicit managed edit barrier before fresh Acid source")
	var acid_position := Vector2i(source_x+4,40)
	var bridge_position := acid_position+Vector2i(0,1)
	# Brick takes a bite in two stages. A first drop marks the face, spends itself or runs on, and leaves the bridge whole.
	var marking := {"tick":value.world.get_tick_index(),"first_drop":value.world.object_shard_edit_cell(acid_position,12,24,0,200)}
	check(marking.tick == opportunity-1 and marking.first_drop.get("ok",false),"one native Acid24 cell admitted to mark the bridge at the real frontier")
	check(owner.run_material_interval(4).get("accepted",false) and owner._find_material(id).structural == 19 and owner._find_material(id).islands == 1,
		"the first contact leaves the bridge whole")
	# Then fresh drops, one at a time on the same empty cell, until a contact tick takes the marked cell.
	var before_source: Dictionary
	var before_physical: Dictionary
	var before_inventory: Dictionary
	var before_accounting: Dictionary
	var acid_empty: Dictionary
	var bridge_before: Dictionary
	var authored: Dictionary
	var before_chemistry: Dictionary
	var authored_accounting: Dictionary
	var acid_before: Dictionary
	var chemical_interval: Dictionary
	for attempt: int in 40:
		marking["ticks"] = attempt+1
		acid_empty = cell_readback(value,acid_position)
		if acid_empty.stored_material != 0:
			# The last drop still rests there. The captures above it stand until a contact changes the parent.
			chemical_interval = owner.run_material_interval(4)
			check(chemical_interval.get("accepted",false),"actual native Acid severance interval completes")
			if owner._find_material(id).structural != 19: break
			continue
		check(owner._m5_operation("edit_barrier",null).get("ok",false),"explicit managed edit barrier before a fresh Acid source")
		before_source = owner._find_material(id).duplicate(true)
		before_physical = source_resource(source)
		before_inventory = complete_inventory(owner)
		before_accounting = owner.material_snapshot().accounting.duplicate(true)
		bridge_before = cell_readback(value,bridge_position)
		check(before_source.structural == 19 and before_source.islands == 1,"source remains actually intact before native chemistry")
		check(acid_empty.rigid_body_id == 0,"fresh Acid enters an empty unprotected cell")
		authored = value.world.object_shard_edit_cell(acid_position,12,24,0,200)
		check(authored.get("ok",false),"one native Acid24 cell admitted through existing managed edit")
		before_chemistry = complete_inventory(owner)
		authored_accounting = owner.material_snapshot().accounting.duplicate(true)
		acid_before = cell_readback(value,acid_position)
		chemical_interval = owner.run_material_interval(4)
		check(chemical_interval.get("accepted",false),"actual native Acid severance interval completes")
		if owner._find_material(id).structural != 19: break
	var after_source: Dictionary = owner._find_material(id).duplicate(true)
	var after_physical: Dictionary = source_resource(source)
	var after_chemistry: Dictionary = complete_inventory(owner)
	var after_accounting: Dictionary = owner.material_snapshot().accounting.duplicate(true)
	var acid_after: Dictionary = cell_readback(value,acid_position)
	var bridge_after: Dictionary = cell_readback(value,bridge_position)
	if not check(after_source.structural == 18 and after_source.islands == 2,"existing Acid law actually severs the coherent bridge"):
		return {} # No detached geometry exists to transfer or retire.
	check(after_physical.mass == 18.0 and before_physical.mass == 19.0
		and after_physical.resource_id == before_physical.resource_id,"actual parent geometry and mass rebuilt after chemistry")
	check(after_accounting.authored_destroyed[43] == before_accounting.authored_destroyed[43],"no authored structural erasure")
	var ordinary_before: Dictionary = owner.material_snapshot()
	var ordinary: Dictionary = value.world.object_shard_prepare_next()
	var ordinary_after: Dictionary = owner.material_snapshot()
	ordinary["fragment_refusal_delta"] = int(ordinary_after.metrics.fragment_refusals)-int(ordinary_before.metrics.fragment_refusals)
	ordinary["full_body_count"] = owner.roster_status().body_ids.size()
	ordinary["parent_fragment_deferred"] = bool(owner._find_material(id).fragment_deferred)
	ordinary["source_payload_before"] = str(after_source.payload_digest)
	ordinary["source_payload_after"] = str(owner._find_material(id).payload_digest)
	check(ordinary.full_body_count == 16 and ordinary.fragment_refusal_delta == 1,
		"ordinary preparation records actual capacity refusal with sixteen full bodies")
	if case_id == "M5-supp-acid-severance-native-capacity-relief-001":
		check(ordinary.parent_fragment_deferred,"first actual chemically detached parent is deferred")
	var held: Dictionary = owner.request_m5_transfer(id,true,"SourceGeometryInstalled").duplicate(true)
	var held_inventory: Dictionary = complete_inventory(owner)
	check(held.get("phase","") == "SourceGeometryInstalled" and held.get("held_atoms",0) == 9
		and held.get("world_credited_atoms",-1) == 0,"actual source debit retains nine explicit held atoms before native credit")
	var transfer: Dictionary = owner.continue_m5_transfer().duplicate(true)
	check(transfer.get("accepted",false),"actual chemically detached material completes native transfer")
	var credited_inventory: Dictionary = complete_inventory(owner)
	if not transfer.get("accepted",false): return {}
	exact_source_partition(transfer,"chemical severance source")
	check(credited_inventory.complete_material_counts == after_chemistry.complete_material_counts
		and held_inventory.complete_material_counts == after_chemistry.complete_material_counts,
		"exact complete custody through held and native ownership")
	var retirement: Dictionary = retire_acid_release(value,after_chemistry.complete_material_counts)
	var deposited: Array[Dictionary] = deposited_cells(value,source_x+5)
	check(deposited.size() == 9,"all nine released structural cells are actual deposited native material")
	var preserved: Array[Dictionary] = []
	for previous: Dictionary in previous_deposits:
		var observed: Dictionary = cell_readback(value,Vector2i(int(previous.position[0]),int(previous.position[1])))
		check(observed == previous,"earlier native deposits persist through fresh chemical destruction")
		preserved.append(observed)
	return {"case_id":case_id,"chemistry_schema":CHEMISTRY_SCHEMA,"source_id":str(id),
		"entry_inventory":entry,"entry_tick":entry_tick,"entry_physics_step":entry_step,
		"idle_intervals":idle,"edit_barrier":barrier,"opportunity_tick":opportunity,
		"before_source":before_source,"after_source":after_source,
		"physical_before_chemistry":before_physical,"physical_after_chemistry":after_physical,
		"before_inventory":before_inventory,"before_chemistry":before_chemistry,"after_chemistry":after_chemistry,
		"before_accounting":before_accounting,"authored_accounting":authored_accounting,"after_accounting":after_accounting,
		"acid_empty":acid_empty,"bridge_before":bridge_before,"acid_before":acid_before,
		"marking":marking,"acid_after":acid_after,"bridge_after":bridge_after,"authored_acid":authored,
		"chemical_interval":chemical_interval,"ordinary_rigid_refusal":ordinary,
		"held":held,"held_inventory":held_inventory,"transfer":transfer,"credited_inventory":credited_inventory,
		"retirement":retirement,"deposited_cells":deposited,"previous_deposits":previous_deposits,
		"preserved_previous_deposits":preserved,"source_cut":"EXISTING_NATIVE_ACID_ONLY"}


func run() -> void:
	var value: Dictionary = fixture(16,2,0.0)
	var initial: Dictionary = {}
	var final_inventory: Dictionary = {}
	if value.valid:
		initial = complete_inventory(value.owner)
		var first: Dictionary = acid_case(value,19,36,"M5-supp-acid-severance-native-capacity-relief-001",[])
		records.append(first)
		var opportunity: int = 0
		for candidate: int in SECOND_ACID_TICKS:
			if candidate > value.world.get_tick_index():
				opportunity = candidate
				break
		if not first.is_empty() and check(opportunity > 0 and int(value.owner.m5_status().motion_active) == 0,"fresh destruction follows actual deposition"):
			records.append(acid_case(value,47,opportunity,"M5-supp-acid-severance-after-deposition-001",first.get("deposited_cells",[])))
		final_inventory = complete_inventory(value.owner)
	close(value)
	print("M5_ACID_SEVERANCE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"physical_full_roster":value.get("physical",[]),
		"initial_inventory":initial,"final_inventory":final_inventory,"chemistry_schema":CHEMISTRY_SCHEMA,
		"canonical_405_matched_cases":"NOT_RUN","source_cut":"EXISTING_NATIVE_ACID_ONLY",
		"lineage_scope":"Canonical source birth/due/incarnation is audit custody; native destination scheduling establishes native lifecycle, without persistent cross-representation cell lineage."}))
	quit(0 if failures.is_empty() else 1)
