extends "res://tests/test_object_shard_m5_micro_material.gd"

# Supplementary actual-engine evidence. This intentionally pauses a known
# completed write prefix; it does not simulate an allocation failure or crash.
const PARTIAL_CASE: String = "M5-supp-native-partial-credit-forward-completion-001"


func source_resource(node: RigidBody2D) -> Dictionary:
	var rid: RID = node.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var shapes: Array[Dictionary] = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		var transform: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		shapes.append({"shape_rid":str(shape.get_id()),"rectangle":[transform.origin.x-half.x,
			transform.origin.y-half.y,half.x*2.0,half.y*2.0]})
	return {"resource_id":str(rid.get_id()),"instance_id":str(node.get_instance_id()),
		"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
		"mode":PhysicsServer2D.body_get_mode(rid),"layer":PhysicsServer2D.body_get_collision_layer(rid),
		"mask":PhysicsServer2D.body_get_collision_mask(rid),
		"pose":[pose.origin.x,pose.origin.y,pose.get_rotation(),velocity.x,velocity.y,
			PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)],
		"mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
		"inertia":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA),
		"com":[com.x,com.y],"shapes":shapes}


func actual_terrain(owner: RefCounted) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: Variant in owner._material_terrain:
		var record: Dictionary = owner._material_terrain[id]
		var rid: RID = record.node.get_rid()
		var shapes: Array[Dictionary] = []
		for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
			var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
			var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
			var transform: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
			shapes.append({"shape_rid":str(shape.get_id()),"rectangle":[transform.origin.x-half.x,
				transform.origin.y-half.y,half.x*2.0,half.y*2.0]})
		rows.append({"id":int(id),"revision":int(record.revision),"digest":str(record.digest),
			"resource_id":str(rid.get_id()),"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
			"shapes":shapes})
	return rows


func native_targets(value: Dictionary, capture: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var width: int = int(capture.source_bounds[2])
	for atom: Dictionary in capture.atoms:
		var index: int = int(atom.source_index)
		var point := Vector2i(int(capture.parent_pose[0])+index%width,
			int(capture.parent_pose[1])+index/width)
		var inspected: Dictionary = value.world.object_shard_inspect_cell(point)
		rows.append({"source_index":index,"position":[point.x,point.y],
			"inspection":inspected.duplicate(true),
			"stored_material":value.world.stored_material_at(point.x,point.y),
			"rigid_body_id":value.world.rigid_body_id_at(point.x,point.y)})
	return rows


func observe_prefix(value: Dictionary, source: RigidBody2D) -> Dictionary:
	var status: Dictionary = value.owner.m5_status().duplicate(true)
	return {"status":status,"inventory":complete_inventory(value.owner),
		"targets":native_targets(value,status.capture),"source_resource":source_resource(source),
		"terrain_resources":actual_terrain(value.owner),"tick":value.world.get_tick_index(),
		"physics_step":value.owner._manual_step_count,"world_hash":value.world.get_physical_state_hash(),
		"full_body_count":value.owner._material_bodies.size(),
		"active_full_body_count":value.owner.roster_status().body_ids.size()}


func unchanged_prefix(before: Dictionary, after: Dictionary, label: String) -> void:
	for key: String in ["inventory","targets","source_resource","terrain_resources","tick",
		"physics_step","world_hash","full_body_count","active_full_body_count"]:
		check(before[key] == after[key],label+":unchanged "+key)
	for key: String in ["phase","pending","transaction","world_identity","world_incarnation",
		"owner_generation","destination_generation","source_resource_id","source_object_id",
		"capture","source_before","source_after","held_inventory","held_atoms","committed_atoms",
		"world_credited_atoms","native_credit","installed_terrain","motion_admitted"]:
		check(before.status.get(key) == after.status.get(key),label+":unchanged native "+key)


func operation_refusal(value: Dictionary, source: RigidBody2D, rows: Array[Dictionary],
		label: String, operation: String, arguments: Dictionary) -> void:
	var before: Dictionary = observe_prefix(value,source)
	var result: Dictionary = value.owner._m5_operation(operation,source,arguments)
	var after: Dictionary = observe_prefix(value,source)
	check(not result.get("ok",false),label+":refused")
	unchanged_prefix(before,after,label)
	rows.append({"id":label,"operation":operation,"arguments":arguments,"result":result,
		"before":before,"after":after})


func partial_credit_specimen() -> void:
	var value: Dictionary = fixture(16,2,156.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	var id: int = cut(value)
	if id == 0:
		close(value)
		return
	var initial: Dictionary = complete_inventory(owner)
	check(initial.complete_material_counts[43] == 303,"one actual authored bridge cut accounted")
	var before_probe: Dictionary = owner.material_snapshot()
	var ordinary: Dictionary = value.world.object_shard_prepare_next()
	var after_probe: Dictionary = owner.material_snapshot()
	ordinary["fragment_refusal_delta"] = int(after_probe.metrics.fragment_refusals)-int(before_probe.metrics.fragment_refusals)
	ordinary["full_body_count"] = owner.roster_status().body_ids.size()
	for shard: Dictionary in after_probe.shards:
		if int(shard.id) == id:
			ordinary["source"] = {"fragment_deferred":bool(shard.fragment_deferred),
				"split_pending":bool(shard.split_pending),"payload_digest":str(shard.payload_digest)}
	check(ordinary.fragment_refusal_delta == 1 and ordinary.full_body_count == 16
		and ordinary.get("source",{}).get("fragment_deferred",false),"actual ordinary sixteen-body deferral")
	var reserved: Dictionary = owner.request_m5_transfer(id,true,"DestinationReserved")
	if not check(reserved.get("ok",false) and reserved.get("phase","") == "DestinationReserved",
		"actual debit and source geometry precede native reservation"):
		records.append({"case_id":PARTIAL_CASE,"failure":reserved})
		close(value)
		return
	var source: RigidBody2D = owner._material_bodies[id].node
	var reservation: Dictionary = observe_prefix(value,source)
	check(reservation.status.held_inventory.size() == 9 and reservation.status.native_credit.is_empty(),
		"reservation retains all nine actual debited atoms")
	var prefix_started: int = Time.get_ticks_usec()
	var prefix_result: Dictionary = owner._m5_operation("commit_placement",source,
		{"expected_credited":0,"max_additional":4})
	var prefix_usec: int = Time.get_ticks_usec()-prefix_started
	var partial: Dictionary = observe_prefix(value,source)
	if not check(prefix_result.get("ok",false) and partial.status.phase == "WorldPartiallyCommitted",
		"four-atom bounded native credit actually committed"):
		records.append({"case_id":PARTIAL_CASE,"failure":prefix_result,"reservation":reservation,"partial":partial})
		close(value)
		return
	check(partial.status.world_credited_atoms == 4 and partial.status.held_inventory.size() == 5
		and partial.status.native_credit.size() == 4,"known native prefix4 and held suffix5")
	check(partial.inventory.complete_material_counts == initial.complete_material_counts,
		"partial credit preserves every material count")
	check(partial.tick == reservation.tick and partial.physics_step == reservation.physics_step,
		"partial credit advances no native or physical time")
	check(partial.terrain_resources == reservation.terrain_resources
		and partial.status.installed_terrain.is_empty() and partial.status.motion_admitted == 0,
		"partial credit installs no new terrain and admits no motion")
	var refusals: Array[Dictionary] = []
	operation_refusal(value,source,refusals,"duplicate_cursor","commit_placement",{"expected_credited":0,"max_additional":4})
	operation_refusal(value,source,refusals,"future_cursor","commit_placement",{"expected_credited":5,"max_additional":1})
	operation_refusal(value,source,refusals,"stale_transaction","commit_placement",
		{"transaction":owner._m5_transaction+1,"expected_credited":4,"max_additional":1})
	operation_refusal(value,source,refusals,"zero_budget","commit_placement",{"expected_credited":4,"max_additional":0})
	operation_refusal(value,source,refusals,"over_budget","commit_placement",{"expected_credited":4,"max_additional":257})
	operation_refusal(value,source,refusals,"missing_cursor","commit_placement",{"max_additional":1})
	operation_refusal(value,source,refusals,"early_terrain_acknowledgement","terrain",{})
	var failed_mass: float = float(PhysicsServer2D.body_get_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS))+1.0
	PhysicsServer2D.body_set_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS,failed_mass)
	operation_refusal(value,source,refusals,"actual_frozen_mass_changed","commit_placement",{"expected_credited":4,"max_additional":5})
	check(refusals.back().result.get("reason","") == "actual_frozen_credit_source_readback",
		"actual changed physical source blocks resumed material credit")
	PhysicsServer2D.body_set_param(source.get_rid(),PhysicsServer2D.BODY_PARAM_MASS,failed_mass-1.0)
	var pending_before: Dictionary = observe_prefix(value,source)
	var interval_refusal: Dictionary = owner.run_material_interval(4)
	var diagnostic_replacement: bool = value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true})
	var demo_replacement: bool = value.world.reset_demo_world(false)
	var retire_refusal: Dictionary = value.world.mechanical_owner_retire({"generation":owner._generation})
	owner.shutdown()
	var pending_after: Dictionary = observe_prefix(value,source)
	var retained_owner: bool = (owner._initialized and owner._native_world == value.world
		and owner._material_retirement_pending and is_instance_valid(source) and source.is_inside_tree())
	check(not interval_refusal.get("accepted",false),"partial custody blocks actual interval")
	check(not diagnostic_replacement and not demo_replacement,"both native replacement entry points refuse partial custody")
	check(not retire_refusal.get("accepted",false) and retained_owner,"shutdown retains pending owner and actual source resource")
	unchanged_prefix(pending_before,pending_after,"pending lifecycle refusals")
	var suffix_started: int = Time.get_ticks_usec()
	var all_credit_result: Dictionary = owner.continue_m5_transfer("WorldCommitted")
	var suffix_usec: int = Time.get_ticks_usec()-suffix_started
	var credited: Dictionary = observe_prefix(value,source)
	if not check(all_credit_result.get("ok",false) and credited.status.phase == "WorldCommitted",
		"actual known suffix forward-completes after resource restoration"):
		records.append({"case_id":PARTIAL_CASE,"failure":all_credit_result,"partial":partial,
			"refusals":refusals,"credited":credited})
		close(value)
		return
	check(credited.status.world_credited_atoms == 9 and credited.status.held_inventory.is_empty()
		and credited.status.native_credit.size() == 9,"complete credit has no duplicate held authority")
	check(credited.status.last_credit_progress.credited_before == 4
		and credited.status.last_credit_progress.credited_after == 9,"owner resumes exactly at actual credited cursor")
	check(credited.terrain_resources == reservation.terrain_resources and credited.status.motion_admitted == 0,
		"physical terrain and motion still await actual acknowledgement")
	var completion_started: int = Time.get_ticks_usec()
	var transfer: Dictionary = owner.continue_m5_transfer()
	var completion_usec: int = Time.get_ticks_usec()-completion_started
	if not check(transfer.get("accepted",false) and transfer.get("phase","") == "Complete",
		"actual installed terrain acknowledgement retires committed custody"):
		records.append({"case_id":PARTIAL_CASE,"failure":transfer,"partial":partial,"credited":credited})
		close(value)
		return
	transfer = transfer.duplicate(true)
	var completed: Dictionary = observe_prefix(value,source)
	exact_source_partition(transfer,PARTIAL_CASE)
	check(transfer.motion_admitted == 9 and owner.roster_status().body_ids.size() == 16,
		"actual destination motion admitted with unchanged full-body roster")
	check(completed.tick == reservation.tick and completed.physics_step == reservation.physics_step,
		"full partial-credit recovery consumes no semantic or physical interval")
	var progression: Array[Dictionary] = []
	for index: int in range(12):
		var result: Dictionary = owner.run_material_interval(4)
		if not check(result.get("accepted",false),"actual shared progression after prefix recovery"):
			progression.append({"interval":index,"failure":result})
			break
		var state: Dictionary = owner.m5_status().duplicate(true)
		var actual: Array[Dictionary] = []
		for claim: Dictionary in state.get("motion",[]):
			var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
			actual.append({"claim":claim,"inspection":value.world.object_shard_inspect_cell(point),
				"stored_material":value.world.stored_material_at(point.x,point.y),
				"rigid_body_id":value.world.rigid_body_id_at(point.x,point.y)})
		progression.append({"interval":index+1,"tick":value.world.get_tick_index(),
			"physics_step":owner._manual_step_count,"status":state,"inventory":complete_inventory(owner),
			"actual_motion":actual})
	check(progression.size() == 12 and int(owner.m5_status().get("debris",{}).get("relocations",0)) > 0,
		"continued actual material-preserving relocation after recovery")
	records.append({"case_id":PARTIAL_CASE,"initial_inventory":initial,"physical_roster":value.physical,
		"ordinary_rigid_refusal":ordinary,"reservation":reservation,"prefix_result":prefix_result,
		"partial":partial,"refusals":refusals,"pending_before":pending_before,"pending_after":pending_after,
		"pending_results":{"interval":interval_refusal,"diagnostic_reset":diagnostic_replacement,
			"reset_demo_world":demo_replacement,"mechanical_retire":retire_refusal,"owner_retained":retained_owner},
		"credited":credited,"transfer":transfer,"completed":completed,"progression":progression,
		"requested_native_workers":2,"segments":4,"bounded_prefix":4,"total_atoms":9,
		"timing_usec":{"bounded_prefix_owner_call":prefix_usec,"known_suffix_owner_call":suffix_usec,
			"terrain_acknowledgement_and_reactivation":completion_usec},
		"timing_scope":"whole Main owner/bridge calls including actual readback and final reconstruction; single observations, no throughput or 8-ms guarantee",
		"scope":"deterministic known-prefix interruption and forward completion; no crash, exception rollback or automatic retry claim"})
	close(value)


func run() -> void:
	partial_credit_specimen()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"all completed partial-credit owner leases retired")
	print("M5_PARTIAL_NATIVE_CREDIT_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,
		"scope":"actual source-matched native prefix custody and frozen-resource resumed credit; experimental Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
