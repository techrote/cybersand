extends "res://tests/test_object_shard_m5_partial_native_credit.gd"

# A completed prior cohort must remain observable at every later material-credit
# boundary. Explicit prefix calls make this independent of hosted CPU/pump timing.
func pending_motion_cells(value: Dictionary, status: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for claim: Dictionary in status.get("motion",[]):
		var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
		rows.append({"serial":str(claim.serial),"x":point.x,"y":point.y,
			"actual":value.world.object_shard_inspect_cell(point),
			"mask":value.world.rigid_body_id_at(point.x,point.y),
			"stored_material":value.world.stored_material_at(point.x,point.y)})
	return rows


func pending_motion_snapshot(value: Dictionary, source: RigidBody2D) -> Dictionary:
	var row: Dictionary = observe_prefix(value,source)
	row["actual_motion"] = pending_motion_cells(value,row.status)
	return row


func pending_motion_specimen(dynamic: bool) -> void:
	var value: Dictionary = fixture(16,2,156.0)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var first: int = cut(value,0)
	var second: int = cut(value,1)
	if first == 0 or second == 0:
		close(value)
		return
	var seed: Dictionary = owner.request_m5_transfer(first,true).duplicate(true)
	if not check(seed.get("accepted",false) and int(seed.get("motion_active",0)) == 9,
		"pending motion: earlier actual nine-claim native cohort"):
		close(value)
		return
	var initial: Dictionary = complete_inventory(owner)
	var seed_motion: Array[Dictionary] = pending_motion_cells(value,seed)
	var reserved: Dictionary = owner.request_m5_transfer(second,dynamic,"DestinationReserved")
	if not check(reserved.get("ok",false) and reserved.get("phase","") == "DestinationReserved",
		"pending motion: actual later source frozen and native placement reserved"):
		close(value)
		return
	var source: RigidBody2D = owner._material_bodies[second].node
	var reservation: Dictionary = pending_motion_snapshot(value,source)
	var prefix: Dictionary = owner._m5_operation("commit_placement",source,
		{"expected_credited":0,"max_additional":4})
	var partial: Dictionary = pending_motion_snapshot(value,source)
	var refusal: Dictionary = owner._m5_operation("commit_placement",source,
		{"expected_credited":0,"max_additional":4})
	var after_refusal: Dictionary = pending_motion_snapshot(value,source)
	var suffix: Dictionary = owner._m5_operation("commit_placement",source,
		{"expected_credited":4,"max_additional":5})
	var credited: Dictionary = pending_motion_snapshot(value,source)
	for row: Dictionary in [reservation,partial,after_refusal,credited]:
		check(row.status.has("motion") and row.status.motion == seed.motion,
			"pending motion: exact existing claims remain detached and current before acknowledgement")
		check(row.status.motion_admitted == 0 and int(row.status.debris.admitted) == 9,
			"pending motion: current material prefix creates no premature claims")
		check(row.inventory.complete_material_counts == initial.complete_material_counts
			and row.tick == reservation.tick and row.physics_step == reservation.physics_step,
			"pending motion: complete material custody and unchanged simulation frontier")
	check(prefix.get("ok",false) and suffix.get("ok",false) and not refusal.get("ok",false),
		"pending motion: bounded writes accepted and duplicate cursor refused")
	check(partial.status.phase == "WorldPartiallyCommitted" and credited.status.phase == "WorldCommitted",
		"pending motion: both actual partial and complete pending credit boundaries observed")
	unchanged_prefix(partial,after_refusal,"pending motion duplicate cursor")
	var transfer: Dictionary = owner.continue_m5_transfer().duplicate(true)
	var completed: Dictionary = pending_motion_snapshot(value,source)
	check(transfer.get("accepted",false) and int(transfer.motion_active) == (18 if dynamic else 9),
		"pending motion: explicit terrain acknowledgement retains or extends the original cohort")
	exact_source_partition(transfer,"pending motion final exact source partition")
	var progression: Array[Dictionary] = []
	for index: int in range(4):
		var advanced: Dictionary = owner.run_material_interval(4)
		check(advanced.get("accepted",false),"pending motion: completed shared continuation")
		var status: Dictionary = owner.m5_status().duplicate(true)
		progression.append({"native_tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
			"m5_status":status,"live_native_readback":pending_motion_cells(value,status),
			"inventory":complete_inventory(owner)})
	close(value)
	check(not owner._initialized,"pending motion: actual owner retirement acknowledged")
	records.append({"case_id":"M5-native-pending-motion-"+("dynamic" if dynamic else "stationary")+"-001",
		"dynamic":dynamic,"initial_inventory":initial,"seed":seed,"seed_actual_motion":seed_motion,
		"reservation":reservation,"prefix_receipt":prefix,"partial":partial,"refusal":refusal,
		"after_refusal":after_refusal,"suffix_receipt":suffix,"credited":credited,"transfer":transfer,
		"completed":completed,"progression":progression,"owner_retired":not owner._initialized})


func run() -> void:
	pending_motion_specimen(true)
	pending_motion_specimen(false)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"pending motion: all actual owner leases retired")
	print("M5_PENDING_NATIVE_MOTION_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual later partial/full native credit with unchanged earlier motion claims"}))
	quit(0 if failures.is_empty() else 1)
