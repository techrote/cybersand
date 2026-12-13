extends "res://tests/test_object_shard_m5_partial_native_credit.gd"

# Diagnostic injection models one external blocker after real debit. Original81
# identities remain unchanged; this version makes no historical credit claim.
const OBSTRUCTION_SCHEMA := "cybersand.objectshard.obstructed-deposition.v3"

func obstruction_request(observed: Dictionary, material: int) -> Dictionary:
	return {"source_index":int(observed.source_index),"expected_material":int(observed.material_after),
		"material":material,"watch_generation":int(observed.watch_generation),
		"witness_incarnation":int(observed.witness_incarnation),"witness_revision":int(observed.witness_revision)}

func obstruction_specimen(segments: int, workers: int) -> void:
	var value: Dictionary = fixture(16,workers,0.0)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var id: int = int(owner._material_bodies.keys()[0])
	var source: RigidBody2D = owner._material_bodies[id].node
	source.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	source.linear_damp = 0.0
	source.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	source.angular_damp = 0.0
	var launch_commands: Array[Dictionary] = [{"kind":"velocity","body_id":id,
		"linear":Vector2(60.0,0.0),"angular":0.0}]
	var launch: Dictionary = owner.run_material_interval(segments,launch_commands)
	if not check(launch.get("accepted",false),"obstruction actual integer source translation"):
		records.append({"segments":segments,"workers":workers,"failure":launch})
		close(value)
		return
	var shard: Dictionary = owner._find_material(id)
	var bridge_index: int = 2*int(shard.width)+4
	check(owner.request_material_action(id,bridge_index,"erase").get("ok",false),"obstruction real source bridge cut")
	check(owner.synchronize_population(false).get("accepted",false),"obstruction post-cut geometry installed")
	var inventory: Dictionary = complete_inventory(owner)
	var tick: int = value.world.get_tick_index()
	var step: int = owner._manual_step_count
	var held: Dictionary = owner.request_m5_transfer(id,true,"SourceGeometryInstalled")
	if not check(held.get("ok",false) and held.get("phase","") == "SourceGeometryInstalled",
		"obstruction real debited inventory retained before reservation"):
		records.append({"segments":segments,"workers":workers,"failure":held})
		close(value)
		return
	var first: int = int(held.capture.atoms[0].source_index)
	var initial: Dictionary = observe_prefix(value,source)
	check(initial.status.held_inventory.size() == 9 and initial.status.native_credit.is_empty(),"obstruction nine held atoms")
	var observed: Dictionary = owner._m5_operation("diagnostic_obstruction_observe_v3",source,{"source_index":first})
	if not check(observed.get("ok",false) and int(observed.get("material_after",-1)) == 0,"obstruction authenticated empty destination"):
		records.append({"segments":segments,"workers":workers,"failure":observed})
		close(value)
		return
	var point := Vector2i(int(observed.position[0]),int(observed.position[1]))
	var public_refusal: Dictionary = value.world.object_shard_edit_cell(point,43,0,0,200)
	check(not public_refusal.get("ok",false),"production pending authoring remains fenced")
	unchanged_prefix(initial,observe_prefix(value,source),"production pending authoring")
	var invalid: Array[Dictionary] = []
	var wrong_transaction: Dictionary = obstruction_request(observed,43)
	wrong_transaction["transaction"] = owner._m5_transaction+1
	operation_refusal(value,source,invalid,"obstruction stale transaction","diagnostic_obstruction_edit_v3",wrong_transaction)
	var wrong_witness: Dictionary = obstruction_request(observed,43)
	wrong_witness["witness_revision"] += 1
	operation_refusal(value,source,invalid,"obstruction stale mutation witness","diagnostic_obstruction_edit_v3",wrong_witness)
	var wrong_target: Dictionary = obstruction_request(observed,43)
	wrong_target["source_index"] = int(held.capture.source_bounds[2])*int(held.capture.source_bounds[3])+1
	operation_refusal(value,source,invalid,"obstruction outside held targets","diagnostic_obstruction_edit_v3",wrong_target)
	var inserted: Dictionary = owner._m5_operation("diagnostic_obstruction_edit_v3",source,obstruction_request(observed,43))
	if not check(inserted.get("ok",false) and value.world.stored_material_at(point.x,point.y) == 43,
		"actual post-debit RedBrick blocker inserted"):
		records.append({"segments":segments,"workers":workers,"failure":inserted})
		close(value)
		return
	var blocked_before: Dictionary = observe_prefix(value,source)
	check(blocked_before.status.held_inventory == initial.status.held_inventory,"injection preserves exact held tuples")
	check(int(blocked_before.inventory.complete_material_counts[43]) == int(inventory.complete_material_counts[43])+1,
		"external blocker is one separately accounted material cell")
	var refused: Dictionary = owner.continue_m5_transfer()
	check(not refused.get("ok",false) and refused.get("reason","") == "DestinationUnavailable","actual obstruction refuses placement")
	var blocked_after: Dictionary = observe_prefix(value,source)
	unchanged_prefix(blocked_before,blocked_after,"blocked native placement")
	check(owner._material_fault.is_empty() and blocked_after.status.pending,"blocked transaction retains live owner custody")
	operation_refusal(value,source,invalid,"obstruction duplicate insertion","diagnostic_obstruction_edit_v3",obstruction_request(observed,43))
	var removed: Dictionary = owner._m5_operation("diagnostic_obstruction_edit_v3",source,obstruction_request(inserted,0))
	check(removed.get("ok",false) and value.world.stored_material_at(point.x,point.y) == 0,"exact blocker removed")
	check(complete_inventory(owner).complete_material_counts == inventory.complete_material_counts,"removal restores source census")
	var completed: Dictionary = owner.continue_m5_transfer()
	if not check(completed.get("accepted",false) and completed.get("phase","") == "Complete","same transaction forward-completes"):
		records.append({"segments":segments,"workers":workers,"failure":completed,"blocked":refused})
		close(value)
		return
	check(str(completed.transaction) == str(held.transaction) and completed.held_inventory.is_empty()
		and completed.native_credit.size() == 9 and int(completed.motion_admitted) == 9,"one transaction credits all atoms once")
	exact_source_partition(completed,"obstruction recovered source")
	check(value.world.get_tick_index() == tick and owner._manual_step_count == step,"recovery replays no physical or native time")
	check(complete_inventory(owner).complete_material_counts == inventory.complete_material_counts,"completion preserves census")
	var progression: Array[Dictionary] = []
	for index: int in range(4):
		var result: Dictionary = owner.run_material_interval(segments)
		check(result.get("accepted",false),"obstruction recovered same-World interval")
		progression.append({"interval":index+1,"accepted":result.get("accepted",false),"status":owner.m5_status(),
			"tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count})
		if not result.get("accepted",false):
			break
	records.append({"case_id":"M5-v3-obstruction-s%d-w%d" % [segments,workers],"schema":OBSTRUCTION_SCHEMA,
		"original_81_credit":false,"diagnostic_injection":true,"production_authoring_refusal":public_refusal,
		"segments":segments,"workers":workers,"initial":initial,"probe":observed,"insertion":inserted,
		"blocked_before":blocked_before,"blocked_receipt":refused,"blocked_after":blocked_after,
		"adverse_controls":invalid,"removal":removed,"completion":completed,"progression":progression,
		"final_inventory":complete_inventory(owner),"same_transaction":str(completed.transaction)==str(held.transaction)})
	close(value)

func run() -> void:
	for workers: int in [1,2]:
		for segments: int in [1,4,16]:
			obstruction_specimen(segments,workers)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"obstruction owners retire")
	print("M5_OBSTRUCTED_DEPOSITION_V3 ",JSON.stringify({"schema":OBSTRUCTION_SCHEMA,"ok":failures.is_empty(),
		"checks":checks,"failures":failures,"records":records,"exact_original_credit":false,
		"disposition":"EXPERIMENTAL_DRAFT_HOLD"},"",true,true))
	quit(0 if failures.is_empty() else 1)
