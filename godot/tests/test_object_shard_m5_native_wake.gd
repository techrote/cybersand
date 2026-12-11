extends "res://tests/test_object_shard_m5_renaissance_native.gd"


func terrain_readback(owner: RefCounted) -> Array[Dictionary]:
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
			"layer":PhysicsServer2D.body_get_collision_layer(rid),"mask":PhysicsServer2D.body_get_collision_mask(rid),
			"shapes":shapes})
	return rows


func wake_observation(value: Dictionary) -> Dictionary:
	return {"status":value.owner.m5_status().duplicate(true),"tick":value.world.get_tick_index(),
		"physics_step":value.owner._manual_step_count,"world_hash":value.world.get_physical_state_hash(),
		"material_counts":complete_material_counts(value.owner),"material_readback":material_readback(value.owner)}


func selected_native(value: Dictionary, positions: Array[Vector2i]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for position: Vector2i in positions:
		var actual: Dictionary = value.world.object_shard_inspect_cell(position)
		result.append({"x":position.x,"y":position.y,"material":value.world.stored_material_at(position.x,position.y),
			"state_a":int(actual.get("state_a",-1)),"state_b":int(actual.get("state_b",-1)),
			"temperature":int(actual.get("temperature",-1)),"mask":value.world.rigid_body_id_at(position.x,position.y)})
	return result


func wake_request(observed: Dictionary) -> Dictionary:
	return {"wake_contract":observed.wake_contract,"native_world_identity":observed.native_world_identity,
		"completed_tick":observed.completed_tick,"cells":observed.cells.duplicate(true)}


func record_refusal(value: Dictionary, label: String, action: String, request: Dictionary, expected_reason: String) -> Dictionary:
	var before: Dictionary = wake_observation(value)
	var targets: Array[Vector2i] = []
	if request.has("positions"):
		for point: Vector2i in request.positions:
			targets.append(point)
	var actual_targets: Array[Dictionary] = selected_native(value,targets)
	var receipt: Dictionary = value.owner._m5_operation(action,null,request)
	var after: Dictionary = wake_observation(value)
	check(not receipt.get("accepted",false) and str(receipt.get("reason","")) == expected_reason,
		label+": exact native wake refusal")
	for key: String in ["tick","physics_step","world_hash","material_counts","material_readback"]:
		check(before[key] == after[key],label+": unchanged "+key)
	check(before.status.get("motion",[]) == after.status.get("motion",[]),label+": existing live motion preserved")
	return {"case_id":label,"action":action,"request":request,"receipt":receipt,"before":before,"after":after,
		"actual_targets":actual_targets}


func wake_material_and_mask_readback(value: Dictionary) -> Dictionary:
	var native: Array = []
	var masks: Array = []
	for y: int in range(256):
		for x: int in range(512):
			var mask: int = value.world.rigid_body_id_at(x,y)
			if mask != 0:
				masks.append([x,y,mask])
			var material: int = value.world.stored_material_at(x,y)
			if material == 0:
				continue
			var actual: Dictionary = value.world.object_shard_inspect_cell(Vector2i(x,y))
			native.append([x,y,material,int(actual.get("material",-1)),int(actual.get("state_a",-1)),
				int(actual.get("state_b",-1)),int(actual.get("temperature",-1)),actual.get("owner","") == "World"])
	var coherent: Array[Dictionary] = []
	for shard: Dictionary in value.owner.material_snapshot().shards:
		if shard.owns_inventory:
			coherent.append(shard.duplicate(true))
	return {"native":native,"coherent":coherent,"masks":masks}


func prepare_wake_composition(value: Dictionary, positions: Array[Vector2i]) -> Dictionary:
	var before: Dictionary = wake_observation(value)
	var before_payloads: Dictionary = wake_material_and_mask_readback(value)
	var prepared: Dictionary = value.owner._m5_operation("inspect_native_wake",null,{"positions":positions})
	var after: Dictionary = wake_observation(value)
	var after_payloads: Dictionary = wake_material_and_mask_readback(value)
	check(prepared.get("accepted",false) and prepared.get("owns_material",true) == false,
		"valid wake inspection prepares completed occupancy without material ownership")
	for key: String in ["tick","physics_step","material_counts","material_readback"]:
		check(before[key] == after[key],"completed wake occupancy preparation changes no material or semantic time")
	check(before_payloads.native == after_payloads.native and before_payloads.coherent == after_payloads.coherent,
		"complete raw native and coherent payloads unchanged by derived occupancy preparation")
	return {"before":before,"after":after,"receipt":prepared,"before_payloads":before_payloads,"after_payloads":after_payloads,
		"scope":"expired composition receipt refresh with unchanged occupied cells; native activity may change; zero material or semantic time"}


func support_removal_wake() -> void:
	var value: Dictionary = fixture(16,4,0.0)
	if not value.valid:
		close(value)
		return
	var supports: Array[Vector2i] = [Vector2i(24,46),Vector2i(25,46),Vector2i(26,46)]
	for point: Vector2i in supports:
		check(value.world.object_shard_edit_cell(point,1,0,0,200).get("ok",false),"actual elevated native support authored")
	check(value.owner.synchronize_population(false).get("accepted",false),"elevated native support installed in actual selected space")
	var initial: Dictionary = wake_observation(value)
	var first_cut: Dictionary = cut_material(value,0,43)
	if not first_cut.get("ok",false):
		close(value)
		return
	var expected: Array[int] = complete_material_counts(value.owner)
	var first: Dictionary = value.owner.request_m5_transfer(int(first_cut.id),true)
	remember_transfer("renaissance-native-wake-original-transfer",first)
	if not first.get("accepted",false):
		close(value)
		return
	var samples: Array[Dictionary] = []
	for interval: int in range(120):
		if int(value.owner.m5_status().motion_active) == 0:
			break
		var sample: Dictionary = lifecycle_step(value,expected)
		if not sample.ok:
			close(value)
			return
		sample["phase"] = "first-deposition"
		samples.append(sample)
	var positions: Array[Vector2i] = native_positions(value)
	check(positions.size() == 9 and int(value.owner.m5_status().motion_active) == 0,"original nine cells naturally rest on elevated support")
	if positions.size() != 9:
		close(value)
		return
	var settled: Dictionary = wake_observation(value)
	var deposited: Array[Dictionary] = selected_native(value,positions)
	var terrain_before: Array[Dictionary] = terrain_readback(value.owner)
	var support_before: Array[Dictionary] = selected_native(value,supports)
	check(value.owner._m5_operation("edit_barrier",null).get("ok",false),"completed owner permits explicit support removal")
	for point: Vector2i in supports:
		check(value.world.object_shard_edit_cell(point,0,0,0,200).get("ok",false),"actual native support cell erased")
	check(value.owner.synchronize_population(false).get("accepted",false),"actual removed support geometry acknowledged")
	check(value.owner._m5_operation("edit_barrier",null).get("ok",false),
		"completed support edit refreshes native motion witnesses without advancing time")
	expected[1] -= 3
	check(complete_material_counts(value.owner) == expected,"three explicit Wall sinks account for complete support removal")
	var removal: Dictionary = {"before":settled,"after":wake_observation(value),"cells_before":support_before,
		"cells_after":selected_native(value,supports),"terrain_before":terrain_before,"terrain_after":terrain_readback(value.owner)}
	for interval: int in range(3):
		var sample: Dictionary = lifecycle_step(value,expected)
		if not sample.ok:
			close(value)
			return
		sample["phase"] = "unsupported-idle"
		samples.append(sample)
	check(native_positions(value) == positions and int(value.owner.m5_status().motion_active) == 0,
		"support removal alone does not fabricate automatic structural motion")
	var refusals: Array[Dictionary] = []
	refusals.append(record_refusal(value,"duplicate-native-wake","inspect_native_wake",{"positions":[positions[0],positions[0]]},"native_wake_duplicate_cell"))
	var composition_preparation: Dictionary = prepare_wake_composition(value,positions)
	if not composition_preparation.receipt.get("accepted",false):
		close(value)
		return
	refusals.append(record_refusal(value,"protected-native-wake","inspect_native_wake",{"positions":[Vector2i(20,40)]},"native_wake_protected_or_already_claimed"))
	refusals.append(record_refusal(value,"empty-native-wake","inspect_native_wake",{"positions":[Vector2i(1,1)]},"native_wake_ambient_structural_payload_required"))
	refusals.append(record_refusal(value,"outside-native-wake","inspect_native_wake",{"positions":[Vector2i(-1,1)]},"native_wake_position_outside_world"))
	var over_capacity: Array[Vector2i] = []
	for index: int in range(257):
		over_capacity.append(positions[0])
	refusals.append(record_refusal(value,"capacity-native-wake","inspect_native_wake",{"positions":over_capacity},"native_wake_cell_capacity"))
	var observed: Dictionary = value.owner._m5_operation("inspect_native_wake",null,{"positions":positions})
	if not check(observed.get("accepted",false),"actual current settled payload witnesses captured"):
		close(value)
		return
	var wrong_world: Dictionary = wake_request(observed)
	wrong_world.native_world_identity = str(int(observed.native_world_identity)+1)
	refusals.append(record_refusal(value,"stale-world-native-wake","wake_native",wrong_world,"native_wake_stale_world_or_tick"))
	var wrong_tick: Dictionary = wake_request(observed)
	wrong_tick.completed_tick = str(int(observed.completed_tick)+1)
	refusals.append(record_refusal(value,"stale-tick-native-wake","wake_native",wrong_tick,"native_wake_stale_world_or_tick"))
	check(value.owner._m5_operation("edit_barrier",null).get("ok",false),"settled payload ABA has managed owner boundary")
	check(value.world.object_shard_edit_cell(positions[0],43,0,0,201).get("ok",false),"actual intermediate native temperature ABA write")
	var aba_intermediate: Array[Dictionary] = selected_native(value,[positions[0]])
	check(value.world.object_shard_edit_cell(positions[0],43,0,0,200).get("ok",false),"actual equal-temperature native ABA return")
	check(value.owner.synchronize_population(false).get("accepted",false),"native ABA geometry boundary acknowledged")
	var aba_fresh: Dictionary = value.owner._m5_operation("inspect_native_wake",null,{"positions":positions})
	refusals.append(record_refusal(value,"payload-aba-native-wake","wake_native",wake_request(observed),"native_wake_stale_payload_witness"))
	var second_cut: Dictionary = cut_material(value,1,43)
	if not second_cut.get("ok",false):
		close(value)
		return
	expected[43] -= 1
	var second: Dictionary = value.owner.request_m5_transfer(int(second_cut.id),true)
	remember_transfer("renaissance-native-wake-earlier-active-transfer",second)
	if not second.get("accepted",false):
		close(value)
		return
	var wake_before: Dictionary = wake_observation(value)
	var started: int = Time.get_ticks_usec()
	var wake: Dictionary = value.owner.request_m5_native_wake(positions)
	var wake_usec: int = Time.get_ticks_usec()-started
	var wake_after: Dictionary = wake_observation(value)
	check(wake.get("accepted",false) and int(wake.get("wake_admitted",0)) == 9
		and int(wake.get("motion_active",0)) == 18,"fresh native wake joins earlier independently released active matter")
	preserved(wake_before.status,wake_after.status,"fresh native wake")
	for key: String in ["tick","physics_step","world_hash","material_counts","material_readback"]:
		check(wake_before[key] == wake_after[key],"fresh native motion admission changes no material or semantic time")
	if not wake.get("accepted",false):
		close(value)
		return
	refusals.append(record_refusal(value,"already-claimed-native-wake","inspect_native_wake",{"positions":positions},"native_wake_protected_or_already_claimed"))
	for interval: int in range(240):
		if int(value.owner.m5_status().motion_active) == 0:
			break
		var sample: Dictionary = lifecycle_step(value,expected)
		if not sample.ok:
			close(value)
			return
		sample["phase"] = "readmitted-deposition"
		samples.append(sample)
	var final_status: Dictionary = value.owner.m5_status()
	check(int(final_status.motion_active) == 0 and int(final_status.debris.admitted) == 27
		and int(final_status.debris.deposited) == 27 and int(final_status.debris.revoked) == 0,
		"two releases plus fresh wake all naturally deposit with complete reusable motion custody")
	records.append({"case_id":"renaissance-native-explicit-support-wake","initial":initial,"first_cut":first_cut,
		"first_transfer":first,"settled":settled,"deposited_before":deposited,"support_removal":removal,
		"first_witness":observed,"composition_preparation":composition_preparation,
		"after_aba_witness":aba_fresh,"aba_intermediate":aba_intermediate,
		"aba_kind":"temperature-200-201-200","refusals":refusals,"second_cut":second_cut,
		"second_transfer":second,"wake_before":wake_before,"wake_receipt":wake,"wake_after":wake_after,
		"wake_usec":wake_usec,"samples":samples,"final":wake_observation(value),"physical_full_roster":value.physical,
		"deposited_after":deposited_payloads(value,24,3),"second_deposited":deposited_payloads(value,52,3),
		"automatic_wake":false,"scope":"explicit fresh native motion only; no welding or material transfer"})
	close(value)


func run() -> void:
	support_removal_wake()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"native wake closes actual selected owner lease")
	print("M5_RENAISSANCE_NATIVE_WAKE ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"completed_transfers":lifecycle_transfers,"canonical_405_matched_cases":"NOT_RUN",
		"disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
