extends "res://tests/test_object_shard_m5_micro_roster.gd"

## Controlled actual-owner boundary probes. No physical acknowledgement is
## fabricated: every accepted installation reads the real same-space resource.

func geometry_receipt(shard: Dictionary) -> Dictionary:
	var result: Dictionary = {"kind":"GeometryInstalled"}
	for key: String in ["session","id","generation","transaction","body_generation",
			"payload_digest","geometry_revision","mask_digest","shape_digest"]:
		result[key] = shard[key]
	return result


func source_snapshot(owner: RefCounted, id: int) -> Dictionary:
	for shard: Dictionary in owner.material_snapshot().shards:
		if int(shard.id) == id:
			return shard.duplicate(true)
	return {}


func full_physical(owner: RefCounted, id: int) -> Dictionary:
	var node: RigidBody2D = owner._material_bodies[id].node
	var rid: RID = node.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	var shapes: Array[Dictionary] = []
	for index: int in range(PhysicsServer2D.body_get_shape_count(rid)):
		var shape: RID = PhysicsServer2D.body_get_shape(rid,index)
		var local: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,index)
		var half: Vector2 = PhysicsServer2D.shape_get_data(shape)
		shapes.append({"shape_rid":str(shape.get_id()),
			"rectangle":[local.origin.x-half.x,local.origin.y-half.y,2.0*half.x,2.0*half.y]})
	return {"id":id,"resource_id":str(rid.get_id()),"instance_id":str(node.get_instance_id()),
		"space_id":str(PhysicsServer2D.body_get_space(rid).get_id()),
		"pose":[pose.origin.x,pose.origin.y,pose.get_rotation(),velocity.x,velocity.y,
			float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))],
		"mass":float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS)),
		"inertia":float(PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)),
		"com":[com.x,com.y],"shapes":shapes}


func native_claim_readback(value: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for claim: Dictionary in value.owner.m5_status().get("motion",[]):
		var at := Vector2i(int(claim.position[0]),int(claim.position[1]))
		rows.append({"serial":str(claim.serial),"x":at.x,"y":at.y,
			"actual":value.world.object_shard_inspect_cell(at),
			"stored_material":value.world.stored_material_at(at.x,at.y),
			"mask":value.world.rigid_body_id_at(at.x,at.y)})
	return rows


func refusal_probe(value: Dictionary, record: Dictionary, name: String, receipt: Dictionary, id: int) -> void:
	check(not receipt.get("accepted",receipt.get("ok",false)),"actual continuing geometry "+name+" refuses")
	record.probes.append(probe_record(value,name,receipt,id))


func probe_record(value: Dictionary, name: String, receipt: Dictionary, id: int) -> Dictionary:
	var status: Dictionary = value.owner.m5_status()
	return {"name":name,"receipt":receipt.duplicate(true),"inventory":complete_inventory(value.owner),
		"native_tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count,
		"pending":status.get("continuing_geometry_pending",false),
		"pending_source_id":str(status.get("continuing_geometry_source_id",0)),
		"source":source_snapshot(value.owner,id),"source_physical":full_physical(value.owner,id),
		"actual_compact":actual_roster(value.owner),"motion":status.get("motion",[]).duplicate(true),
		"status":status.duplicate(true),"native_readback":native_claim_readback(value)}


func first_structural(shard: Dictionary) -> int:
	for index: int in range(shard.roles.size()):
		if int(shard.roles[index]) == 1:
			return index
	return -1


func cut_geometry_specimen() -> void:
	var label := "M5-R8-actual-continuing-geometry-boundaries-001"
	var value: Dictionary = fixture(16,1,156.0)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	for body: Dictionary in owner._material_bodies.values():
		body.node.gravity_scale = 0.0
	var ids: Array = owner._material_bodies.keys()
	ids.sort()
	var native_id: int = cut(value,0)
	var compact_id: int = cut(value,1)
	var native: Dictionary = owner.request_m5_transfer(native_id,true)
	var compact: Dictionary = owner.request_m5_microfragment(compact_id)
	var record: Dictionary = {"case_id":label,"native_transfer":native.duplicate(true),
		"compact_transfer":compact.duplicate(true),"probes":[],"serial_cuts":[],"continuation":[]}
	if not check(native.get("accepted",false) and compact.get("accepted",false),label+":prior real mixed material"):
		record["failure"] = {"native":native,"compact":compact}
		records.append(record)
		close(value)
		return
	record["initial_actual_compact"] = actual_roster(owner)
	for interval: int in range(2):
		if not check(owner.run_material_interval(4).get("accepted",false),label+":earlier mixed activity"):
			record["failure"] = owner.m5_status()
			records.append(record)
			close(value)
			return
	var target: int = int(ids[2])
	var node: RigidBody2D = owner._material_bodies[target].node
	var before: Dictionary = source_snapshot(owner,target)
	record["initial"] = complete_inventory(owner)
	record["before_source"] = before
	record["before_physical"] = full_physical(owner,target)
	record["before_actual_compact"] = actual_roster(owner)
	record["before_motion"] = owner.m5_status().motion.duplicate(true)
	record["before_status"] = owner.m5_status().duplicate(true)
	record["before_native_readback"] = native_claim_readback(value)
	record["native_tick"] = value.world.get_tick_index()
	record["physics_step"] = owner._manual_step_count
	var bridge_cell: int = (int(before.height)/2)*int(before.width)+int(before.width)/2
	var cut_receipt: Dictionary = owner.request_material_action(target,bridge_cell,"erase")
	record["cut"] = cut_receipt.duplicate(true)
	if not check(cut_receipt.get("ok",false),label+":actual continuing cut"):
		records.append(record)
		close(value)
		return
	var pending: Dictionary = source_snapshot(owner,target)
	record["pending_source"] = pending.duplicate(true)
	record["pending_inventory"] = complete_inventory(owner)
	var receipt: Dictionary = geometry_receipt(pending)
	refusal_probe(value,record,"legacy_value_ack",value.world.object_shard_acknowledge(receipt),target)
	refusal_probe(value,record,"missing_source",owner._m5_operation("cut_geometry",null,{"receipt":receipt}),target)
	refusal_probe(value,record,"foreign_source",owner._m5_operation("cut_geometry",
		owner._material_bodies[int(ids[3])].node,{"receipt":receipt}),target)
	refusal_probe(value,record,"uninstalled_geometry",owner._m5_operation("cut_geometry",node,{"receipt":receipt}),target)
	refusal_probe(value,record,"pending_interval",owner.begin_interval(4),target)
	refusal_probe(value,record,"pending_second_edit",owner.request_material_action(target,first_structural(pending),"erase"),target)
	for key: String in ["generation","geometry_revision","body_generation"]:
		var stale: Dictionary = receipt.duplicate(true)
		stale[key] = int(stale[key])+1
		refusal_probe(value,record,"stale_"+key,owner._m5_operation("cut_geometry",node,{"receipt":stale}),target)
	var wrong_payload: Dictionary = receipt.duplicate(true)
	wrong_payload.payload_digest = "0"
	refusal_probe(value,record,"stale_payload",owner._m5_operation("cut_geometry",node,{"receipt":wrong_payload}),target)
	var retired: Dictionary = receipt.duplicate(true)
	retired.kind = "BodyRetired"
	refusal_probe(value,record,"wrong_retirement_kind",owner._m5_operation("cut_geometry",node,{"receipt":retired}),target)
	refusal_probe(value,record,"stale_owner_generation",owner._m5_operation("cut_geometry",node,
		{"owner_generation":owner._generation+1,"receipt":receipt}),target)
	var reset: bool = value.world.diagnostic_reset({"extent":Vector2i(128,128),"workbench":true})
	refusal_probe(value,record,"pending_world_reset",{"accepted":reset,"ok":reset},target)
	check(value.world.get_tick_index() == int(record.native_tick)
		and owner._manual_step_count == int(record.physics_step),label+":refusals consume no time")
	var installed: Dictionary = owner._install_material_geometry(pending)
	record["installed"] = installed.duplicate(true)
	if not check(installed.get("accepted",false),label+":actual owner reconstructs changed geometry"):
		records.append(record)
		close(value)
		return
	record["installed_physical"] = full_physical(owner,target)
	# Qualification-only actual partial installation: detach one existing scene
	# shape, retain its resource, observe refusal, then restore that exact child.
	var collision: CollisionShape2D
	for child: Node in node.get_children():
		if child is CollisionShape2D:
			collision = child
	if not check(collision != null,label+":actual shape available for partial-installation probe"):
		records.append(record)
		close(value)
		return
	var expected_shapes: int = PhysicsServer2D.body_get_shape_count(node.get_rid())
	node.remove_child(collision)
	var partial: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":receipt})
	check(PhysicsServer2D.body_get_shape_count(node.get_rid()) == expected_shapes-1
		and not partial.get("accepted",false),label+":actual missing shape cannot acknowledge geometry")
	record.probes.append(probe_record(value,"actual_partial_shape",partial,target))
	node.add_child(collision)
	record["restored_physical"] = full_physical(owner,target)
	var accepted: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":receipt})
	record["acknowledged"] = accepted.duplicate(true)
	if not check(accepted.get("accepted",false),label+":exact same-resource geometry acknowledgement"):
		records.append(record)
		close(value)
		return
	var duplicate: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":receipt})
	record.probes.append(probe_record(value,"duplicate_acknowledgement",duplicate,target))
	check(not duplicate.get("accepted",false) and owner.synchronize_population(false).get("accepted",false),
		label+":duplicate receipt grants no further owner operation")
	record["after_inventory"] = complete_inventory(owner)
	record["after_source"] = source_snapshot(owner,target)
	record["after_physical"] = full_physical(owner,target)
	var later_id: int = int(ids[3])
	var later_before: Dictionary = source_snapshot(owner,later_id)
	var later_cut: Dictionary = owner.request_material_action(later_id,first_structural(later_before),"erase")
	var late: Dictionary = owner._m5_operation("cut_geometry",node,{"receipt":receipt})
	record["late_source_before"] = later_before
	record["late_cut"] = later_cut.duplicate(true)
	record.probes.append(probe_record(value,"late_old_source_acknowledgement",late,later_id))
	check(later_cut.get("ok",false) and not late.get("accepted",false),label+":new pending source rejects old source receipt")
	if not check(owner.synchronize_population(false).get("accepted",false),label+":new exact source forward acknowledgement"):
		records.append(record)
		close(value)
		return
	record["late_source_after"] = source_snapshot(owner,later_id)
	var single_id: int = int(ids[4])
	for cut_index: int in range(18):
		var source: Dictionary = source_snapshot(owner,single_id)
		var chosen: int = first_structural(source)
		var removed: Dictionary = owner.request_material_action(single_id,chosen,"erase")
		if not check(removed.get("ok",false),label+":repeated remote structural cut"):
			record["failure"] = removed
			records.append(record)
			close(value)
			return
		var synchronized: Dictionary = owner.synchronize_population(false)
		var after: Dictionary = source_snapshot(owner,single_id)
		record.serial_cuts.append({"before":source,"cell":chosen,"cut":removed.duplicate(true),
			"installed":synchronized.duplicate(true),"after":after,"actual_physical":full_physical(owner,single_id),
			"inventory":complete_inventory(owner),"native_tick":value.world.get_tick_index(),
			"physics_step":owner._manual_step_count,"motion":owner.m5_status().motion.duplicate(true),
			"actual_compact":actual_roster(owner),"status":owner.m5_status().duplicate(true),
			"native_readback":native_claim_readback(value)})
		if not check(synchronized.get("accepted",false),label+":each repeated cut has actual geometry acknowledgement"):
			records.append(record)
			close(value)
			return
	var last: Dictionary = source_snapshot(owner,single_id)
	record["last_cell_before"] = last.duplicate(true)
	var last_refusal: Dictionary = owner.request_material_action(single_id,first_structural(last),"erase")
	record.probes.append(probe_record(value,"last_structural_cell",last_refusal,single_id))
	check(int(last.structural) == 1 and not last_refusal.get("accepted",last_refusal.get("ok",false)),
		label+":unsupported final-body retirement refuses before debit")
	check(source_snapshot(owner,single_id).materials == last.materials
		and value.world.get_tick_index() == int(record.native_tick)
		and owner._manual_step_count == int(record.physics_step),
		label+":repeated edits and final refusal preserve exact paused frontier")
	record["before_fresh_release"] = complete_inventory(owner)
	record["before_fresh_motion"] = owner.m5_status().motion.duplicate(true)
	var released: Dictionary = owner.request_m5_transfer(target,true)
	record["fresh_native_transfer"] = released.duplicate(true)
	if not check(released.get("accepted",false),label+":new native release after acknowledged continuing cuts"):
		records.append(record)
		close(value)
		return
	for interval: int in range(12):
		var advanced: Dictionary = owner.run_material_interval(4)
		if not check(advanced.get("accepted",false),label+":same World resumes all representations"):
			record["failure"] = advanced
			break
		var status: Dictionary = owner.m5_status()
		record.continuation.append({"native_tick":value.world.get_tick_index(),"physics_step":owner._manual_step_count,
			"inventory":complete_inventory(owner),"motion":status.motion.duplicate(true),
			"compact_observation":status.microfragments[0].observation.duplicate(true),
			"actual_compact":actual_roster(owner),"mechanical":value.world.mechanical_interval_status(),
			"full_body_count":owner.roster_status().body_ids.size(),"status":status.duplicate(true),
			"native_readback":native_claim_readback(value)})
	record["final"] = complete_inventory(owner)
	record["final_status"] = owner.m5_status()
	var helper: RefCounted = owner._m5_micro_destination
	close(value)
	record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
	record["helper_resources_retired"] = helper._slots.is_empty() and helper._shapes.is_empty()
	record["scope"] = "Controlled actual partial geometry installation; exact source receipts; no exceptional crash durability or BodyRetired admission"
	records.append(record)


func run() -> void:
	cut_geometry_specimen()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"actual continuing-cut owner lease closed")
	print("M5_RENAISSANCE_CUT_GEOMETRY_RESULT ",JSON.stringify({"ok":failures.is_empty(),
		"checks":checks,"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"},"",true,true))
	quit(0 if failures.is_empty() else 1)
