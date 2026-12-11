extends "res://tests/test_object_shard_m5_lifecycle.gd"

# Actual detached Registry populations; no direct motion-only authoring and
# no increase in ordinary coherent limits.
func population_fixture(side: int, islands: int, full_bodies: int, workers: int) -> Dictionary:
	var value: Dictionary = fixture(full_bodies-1,workers,0.0)
	if not value.valid:
		return value
	for island: int in range(islands):
		var origin := Vector2i(20+island*(side+1),100)
		for y: int in range(side):
			for x: int in range(side):
				check(value.world.object_shard_edit_cell(origin+Vector2i(x,y),43,0,0,200).get("ok",false),
					"large connected source authored in actual World")
		if island+1 < islands:
			check(value.world.object_shard_edit_cell(origin+Vector2i(side,side/2),43,0,0,200).get("ok",false),
				"actual narrow structural bridge authored")
	var admitted: Dictionary = value.owner.synchronize_population()
	if not check(admitted.get("accepted",false),"large connected source admitted by existing owner"):
		value.valid = false
		value["source_admission"] = admitted
		return value
	var source_id: int = 0
	for shard: Dictionary in value.owner.material_snapshot().shards:
		if int(shard.position_y) == 99 and int(shard.structural) == islands*side*side+islands-1:
			source_id = int(shard.id)
	if not check(source_id > 0,"large actual coherent source identified"):
		value.valid = false
		return value
	var node: RigidBody2D = value.owner._material_bodies[source_id].node
	node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.linear_damp = 0.0
	node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.angular_damp = 0.0
	var rid: RID = node.get_rid()
	var installed: bool = (PhysicsServer2D.body_get_mode(rid) == PhysicsServer2D.BODY_MODE_RIGID
		and PhysicsServer2D.body_get_space(rid) == value.view.world_2d.space
		and PhysicsServer2D.body_get_shape_count(rid) > 0)
	check(installed,"large source has independently observed selected-backend resource")
	value.physical.append({"id":source_id,"rid":str(rid.get_id()),"space":str(value.view.world_2d.space.get_id()),
		"shapes":PhysicsServer2D.body_get_shape_count(rid),"installed":installed})
	check(value.owner.roster_status().body_ids.size() == full_bodies,"actual admitted full-body population")
	for bridge: int in range(islands-1):
		var shard: Dictionary = value.owner._find_material(source_id)
		var local := Vector2i((bridge+1)*(side+1),side/2+1)
		var at: int = local.y*int(shard.width)+local.x
		check(int(shard.materials[at]) == 43,"population cut selects actual body-local bridge")
		var cut_receipt: Dictionary = value.owner.request_material_action(source_id,at,"erase")
		if not check(cut_receipt.get("ok",false),"actual large-source structural cut commits"):
			value.valid = false
			return value
		if not check(value.owner.synchronize_population(false).get("accepted",false),"post-cut large-source geometry installed"):
			value.valid = false
			return value
	value["source_id"] = source_id
	value["side"] = side
	value["full_bodies"] = full_bodies
	value["workers_requested"] = workers
	return value


func loaded_retirement(value: Dictionary, expected: Array[int], maximum: int = 800) -> Dictionary:
	var samples: Array[Dictionary] = []
	var started: int = value.world.get_tick_index()
	var status: Dictionary = value.owner.m5_status()
	var peak: int = int(status.get("motion_active",0))
	for interval: int in range(maximum):
		var active_before: int = int(status.get("motion_active",0))
		if active_before == 0:
			break
		var old: Dictionary = status.debris
		var advanced: Dictionary = lifecycle_step(value,expected,4)
		if not advanced.ok:
			return {"ok":false,"samples":samples,"failure":advanced}
		status = advanced.status
		var active_after: int = int(status.motion_active)
		peak = maxi(peak,active_after)
		var actual: Dictionary = value.owner._find_material(int(value.source_id))
		samples.append({"native_tick":value.world.get_tick_index(),"mechanical_segments":4,
			"active_before":active_before,"active_after":active_after,
			"full_body_count":value.owner.roster_status().body_ids.size(),"owner_interval_usec":advanced.interval_usec,
			"motion_ns":int(status.debris.motion_ns),"publication_ns":int(status.debris.publication_ns),
			"native_world_tick_ns":int(status.debris.native_ns),"native_ns_is_instrumented":int(status.debris.native_ns)>0,
			"relocations_delta":int(status.debris.relocations)-int(old.relocations),
			"contacts_delta":int(status.debris.contacts)-int(old.contacts),
			"material_counts":complete_material_counts(value.owner),"source_structural_cells":int(actual.structural)})
	check(int(status.get("motion_active",-1)) == 0,"bounded large native population retires")
	check(not status.get("motion_held",true),"large retirement leaves reusable destination")
	return {"ok":int(status.get("motion_active",-1)) == 0 and not status.get("motion_held",true),
		"initial_tick":started,"final_tick":value.world.get_tick_index(),"peak_active":peak,
		"loaded_intervals":samples.size(),"samples":samples,"status":status}


func deposited_payloads(value: Dictionary, left: int, width: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for y: int in range(220):
		for x: int in range(left,left+width):
			if value.world.stored_material_at(x,y) != 43:
				continue
			var actual: Dictionary = value.world.object_shard_inspect_cell(Vector2i(x,y))
			check(actual.get("ok",false) and int(actual.state_a) == 0 and int(actual.state_b) == 0
				and int(actual.temperature) == 200 and value.world.rigid_body_id_at(x,y) == 0,
				"deposited payload is real ambient native matter outside coherent occupancy")
			result.append({"x":x,"y":y,"material":43,"state_a":int(actual.state_a),
				"state_b":int(actual.state_b),"temperature":int(actual.temperature)})
	return result


func chemical_continuation(value: Dictionary, case_id: String) -> void:
	var owner: RefCounted = value.owner
	var side: int = value.side
	var left: int = 21+side
	var top: int = 220
	for y: int in range(100,220):
		for x: int in range(left,left+side):
			if value.world.stored_material_at(x,y) == 43:
				top = mini(top,y)
	check(top < 220,"large deposited component exists before Acid exposure")
	check(owner._m5_operation("edit_barrier",null).get("ok",false),"retired debris permits controlled environment authoring")
	var authored: Array[Dictionary] = []
	for y: int in range(top-2,220):
		for x: int in [left-1,left+side]:
			check(value.world.object_shard_edit_cell(Vector2i(x,y),1,0,0,200).get("ok",false),"bounded chemical enclosure authored")
			authored.append({"x":x,"y":y,"material":1,"state_a":0,"state_b":0,"temperature":200})
	for x: int in range(left,left+side):
		check(value.world.stored_material_at(x,top-1) == 0,"large-debris Acid entry is empty")
		check(value.world.object_shard_edit_cell(Vector2i(x,top-1),12,255,0,200).get("ok",false),"native Acid authored above real deposited matter")
		authored.append({"x":x,"y":top-1,"material":12,"state_a":255,"state_b":0,"temperature":200})
	check(owner.synchronize_population(false).get("accepted",false),"chemical enclosure uses installed native terrain")
	var initial: Array[int] = complete_material_counts(owner)
	var parent_before: Dictionary = owner._find_material(int(value.source_id)).duplicate(true)
	var tick: int = value.world.get_tick_index()
	var completed: int = 0
	var empty_expected: Array[int] = []
	for interval: int in range(120):
		if not lifecycle_step(value,empty_expected).ok:
			break
		completed += 1
	var final: Array[int] = complete_material_counts(owner)
	var parent_after: Dictionary = owner._find_material(int(value.source_id))
	check(completed == 120,"large deposits continue through actual native chemistry")
	check(final[43] < initial[43],"actual Acid removes previously released RedBrick")
	check(parent_before.payload_digest == parent_after.payload_digest
		and int(parent_before.structural) == int(parent_after.structural),"retained coherent source keeps exact payload during native chemical attack")
	check(int(owner.m5_status().motion_active) == 0,"chemical damage creates no automatic rubble wake")
	records.append({"case_id":case_id,"authored_inputs":authored,"initial_tick":tick,
		"final_tick":value.world.get_tick_index(),"completed_native_intervals":completed,
		"initial_material_counts":initial,"final_material_counts":final,
		"coherent_parent_before":parent_before,"coherent_parent_after":parent_after,
		"motion":owner.m5_status(),"chemical_closed_inventory_oracle":"NOT_REGISTERED",
		"observation_scope":"existing native Acid laws after completed material-preserving release"})


func population_case(side: int, workers: int, chemistry: bool) -> void:
	var value: Dictionary = population_fixture(side,2,1,workers)
	var case_id: String = "synthesis-population-native-%d" % (side*side)
	if not value.valid:
		records.append({"case_id":case_id+"-fixture-failed","detail":value.get("source_admission",{})})
		close(value)
		return
	var expected: Array[int] = complete_material_counts(value.owner)
	check(expected[43] == 2*side*side,"exact large structural partition after cut")
	var tick: int = value.world.get_tick_index()
	var started: int = Time.get_ticks_usec()
	var transfer: Dictionary = value.owner.request_m5_transfer(int(value.source_id),true)
	var transfer_usec: int = Time.get_ticks_usec()-started
	remember_transfer(case_id+"-transfer",transfer)
	if not transfer.get("accepted",false):
		close(value)
		return
	check(int(transfer.motion_admitted) == side*side and int(transfer.motion_active) == side*side,
		"whole component receives actual native material and motion admission")
	check(value.world.get_tick_index() == tick,"large transfer adds no native interval")
	var rest: Dictionary = loaded_retirement(value,expected)
	if rest.ok:
		check(int(rest.status.debris.deposited) == side*side and int(rest.status.debris.revoked) == 0,
			"large released population naturally deposits without revocation")
		var native_payloads: Array[Dictionary] = deposited_payloads(value,21+side,side)
		check(native_payloads.size() == side*side,"complete released population exists in actual deposition columns")
		records.append({"case_id":case_id,"workers_requested":workers,"full_body_count":1,
			"physical_full_roster":value.physical,"atoms":side*side,"transfer_usec":transfer_usec,
			"initial_material_counts":expected,"final_material_counts":complete_material_counts(value.owner),
			"motion_storage_lower_bound":transfer.motion_storage_lower_bound,"retirement":rest,
			"native_deposited_payloads":native_payloads,
			"timing_scope":"direct owner interval includes native/mechanical/geometry coordination; diagnostics afterward"})
		if chemistry:
			chemical_continuation(value,case_id+"-acid-continuation")
	close(value)


func repeated_accumulation() -> void:
	var value: Dictionary = population_fixture(8,3,16,4)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var id: int = value.source_id
	var expected: Array[int] = complete_material_counts(owner)
	var before_probe: Dictionary = owner.material_snapshot()
	var ordinary: Dictionary = value.world.object_shard_prepare_next()
	var after_probe: Dictionary = owner.material_snapshot()
	ordinary["fragment_refusal_delta"] = int(after_probe.metrics.fragment_refusals)-int(before_probe.metrics.fragment_refusals)
	ordinary["parent_fragment_deferred"] = false
	for shard: Dictionary in after_probe.shards:
		if int(shard.id) == id:
			ordinary.parent_fragment_deferred = bool(shard.fragment_deferred)
	check(ordinary.get("outcome","") in ["Busy","Capacity"] and int(ordinary.fragment_refusal_delta) == 1
		and ordinary.parent_fragment_deferred,"sixteen actual bodies defer the additional coherent component")
	var first: Dictionary = owner.request_m5_transfer(id,true)
	remember_transfer("synthesis-population-repeat-first-64",first)
	if not first.get("accepted",false):
		close(value)
		return
	var first_rest: Dictionary = loaded_retirement(value,expected)
	if not first_rest.ok:
		close(value)
		return
	var first_native: Array[Dictionary] = deposited_payloads(value,29,8)
	check(first_native.size() == 64,"first real native rubble occupies accumulation basin")
	var before_move: Dictionary = owner._find_material(id).duplicate(true)
	var moving: Array[Dictionary] = [{"kind":"velocity","body_id":id,"linear":Vector2(-540.0,0.0),"angular":0.0}]
	var transported: Dictionary = owner.run_material_interval(16,moving)
	check(transported.get("accepted",false),"actual parent translates above previously deposited rubble")
	var stop: Array[Dictionary] = [{"kind":"velocity","body_id":id,"linear":Vector2.ZERO,"angular":0.0}]
	var stopped: Dictionary = owner.run_material_interval(4,stop)
	check(stopped.get("accepted",false),"selected owner stops source at new completed grid frontier")
	var after_move: Dictionary = owner._find_material(id).duplicate(true)
	check(float(after_move.position_x) == float(before_move.position_x)-9.0 and float(after_move.vx) == 0.0,
		"second release aligns above deposits by actual mechanics, without teleport")
	check(complete_material_counts(owner) == expected,"parent transport preserves complete inventory")
	var second: Dictionary = owner.request_m5_transfer(id,true)
	remember_transfer("synthesis-population-repeat-second-64",second)
	if not second.get("accepted",false):
		close(value)
		return
	var second_rest: Dictionary = loaded_retirement(value,expected)
	if second_rest.ok:
		check(int(second_rest.status.debris.admitted) == 128 and int(second_rest.status.debris.deposited) == 128
			and int(second_rest.status.debris.revoked) == 0,"both accumulated release populations naturally retire exactly")
		check(owner.roster_status().body_ids.size() == 16,"continued relief preserves sixteen-body cap")
		var final_native: Array[Dictionary] = deposited_payloads(value,29,8)
		check(final_native.size() == 128,"second release physically accumulates in the same native columns")
		for prior: Dictionary in first_native:
			check(prior in final_native,"earlier native payload survives the later falling release")
		if not first_native.is_empty() and not final_native.is_empty():
			check(int(final_native[0].y) == int(first_native[0].y)-8,
				"second real eight-row deposit rests on the earlier deposit")
		records.append({"case_id":"synthesis-population-repeat-64-at16","workers_requested":4,
			"physical_full_roster":value.physical,"ordinary_refusal":ordinary,
			"initial_material_counts":expected,"final_material_counts":complete_material_counts(owner),
			"first_retirement":first_rest,"second_retirement":second_rest,
			"source_before_transport":before_move,"source_after_transport":after_move,
			"first_native_deposited_payloads":first_native,"final_native_deposited_payloads":final_native,
			"actual_transport":transported,"actual_stop":stopped,"automatic_wake":false})
	close(value)


func run() -> void:
	population_case(8,1,true)
	population_case(16,2,false)
	repeated_accumulation()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"population fixtures retire completed selected-owner leases")
	print("M5_SYNTHESIS_NATIVE_POPULATION ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"completed_transfers":lifecycle_transfers,
		"independent_native_motion_readbacks":native_motion_readbacks,
		"chemical_transformations_are_separate_observations":true,"canonical_405_matched_cases":"NOT_RUN",
		"scope":"actual Registry releases through 256 native claims; repeated 64-cell relief and native Acid",
		"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
