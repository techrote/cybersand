extends "res://tests/test_object_shard_m5_synthesis.gd"


func frontier(value: Dictionary) -> Dictionary:
	var bodies: Array = []
	for id: Variant in value.owner._material_bodies:
		var node: RigidBody2D = value.owner._material_bodies[id].node
		var rid: RID = node.get_rid()
		var transform: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		bodies.append({"id":int(id),"resource":str(rid.get_id()),
			"pose":[transform.origin.x,transform.origin.y,transform.get_rotation()],
			"shapes":PhysicsServer2D.body_get_shape_count(rid),"velocity":[velocity.x,velocity.y],
			"angular_velocity":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)})
	var payloads: Array = []
	for shard: Dictionary in value.owner.material_snapshot().shards:
		payloads.append({"id":shard.id,"generation":shard.generation,"payload_digest":str(shard.payload_digest)})
	return {"payloads":payloads,"tick":value.world.get_tick_index(),"step":value.owner._manual_step_count,
		"world_hash":str(value.world.get_physical_state_hash()),"census":census(value.owner),
		"motion":value.owner.m5_status().get("motion",[]).duplicate(true),"bodies":bodies}


func refuse(value: Dictionary, id: int, label: String, expected: String, continuation: bool = false) -> void:
	var before: Dictionary = frontier(value)
	var receipt: Dictionary = value.owner.begin_interval(4) if continuation else value.owner.request_m5_transfer(id,true)
	var after: Dictionary = frontier(value)
	check(not receipt.get("accepted",false) and str(receipt.get("reason","")) == expected,label+": exact law refusal")
	check(before == after,label+": complete material, motion, resource and clock custody")
	if not continuation:
		var positions: Array[Vector2i] = [Vector2i(100,30)]
		var wake: Dictionary = value.owner.request_m5_native_wake(positions)
		check(not wake.get("accepted",false) and str(wake.get("reason","")) == expected,label+": same native wake gate")
		check(frontier(value) == before,label+": refused wake retains frontier")
	records.append({"case_id":label,"receipt":receipt,"before":before,"after":after,"continuation":continuation})


func unsupported(gravity: float) -> void:
	var value: Dictionary = fixture(1,1,gravity,"shared_uniform60")
	if value.valid:
		var id: int = cut(value)
		refuse(value,id,"shared60-refuse-gravity-%d" % int(gravity),"native_acceleration_mismatch")
	close(value)


func shared_transfer() -> void:
	var value: Dictionary = fixture(1,1,60.0,"shared_uniform60")
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var id: int = cut(value)
	var node: RigidBody2D = owner._material_bodies[id].node
	var rid: RID = node.get_rid()
	var scale: float = node.gravity_scale
	var contract: Dictionary = owner.m5_motion_contract()
	check(contract.get("accepted",false) and contract.contract == "shared_uniform60","shared60 actual RID admission")
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
	refuse(value,id,"shared60-refuse-installed-scale","native_installed_gravity_mismatch")
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,scale)
	node.custom_integrator = true
	refuse(value,id,"shared60-refuse-custom-integrator","native_gravity_resource_unqualified")
	node.custom_integrator = false
	var area := Area2D.new()
	value.host.add_child(area)
	refuse(value,id,"shared60-refuse-area-field","native_area_gravity_unqualified")
	area.free()
	var before: Dictionary = frontier(value)
	var transfer: Dictionary = owner.request_m5_transfer(id,true)
	if not check(transfer.get("accepted",false) and int(transfer.get("motion_admitted",0)) == 9,"shared60 nine actual native claims"):
		records.append({"case_id":"shared60-transfer-failed","contract":contract,"receipt":transfer})
		close(value)
		return
	check(value.world.get_tick_index() == before.tick and census(owner) == before.census,"shared60 transfer adds no time or material")
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,0.0)
	refuse(value,id,"shared60-refuse-live-field-change","native_installed_gravity_mismatch",true)
	PhysicsServer2D.body_set_param(rid,PhysicsServer2D.BODY_PARAM_GRAVITY_SCALE,scale)
	var observations: Array = []
	for interval: int in range(60):
		var receipt: Dictionary = owner.run_material_interval(4)
		if not check(receipt.get("accepted",false),"shared60 continued actual mechanical/native interval"):
			records.append({"case_id":"shared60-interval-failed","interval":interval,"receipt":receipt})
			break
		var observed: Dictionary = owner.m5_motion_contract()
		check(observed.get("accepted",false),"shared60 actual post-step effective acceleration")
		check(census(owner) == before.census,"shared60 complete moving custody")
		observations.append({"interval":interval+1,"contract":observed,"frontier":frontier(value),
			"debris":owner.m5_status().debris.duplicate(true)})
	check(observations.size() == 60,"shared60 complete one-second actual trajectory")
	check(value.world.get_tick_index() == before.tick+60 and owner._manual_step_count == before.step+240,"shared60 exact consumed clocks")
	records.append({"case_id":"shared60-native-transfer-v1","initial_contract":contract,"before":before,
			"transfer":transfer,"observations":observations,"after":frontier(value)})
	close(value)


func shared_wake() -> void:
	var value: Dictionary = fixture(1,1,60.0,"shared_uniform60")
	if not value.valid:
		close(value)
		return
	var id: int = cut(value)
	var transfer: Dictionary = value.owner.request_m5_transfer(id,false)
	if not check(transfer.get("accepted",false),"shared60 actual stationary native placement"):
		records.append({"case_id":"shared60-native-wake-failed","transfer":transfer})
		close(value)
		return
	var positions: Array[Vector2i] = []
	for y: int in range(40,43):
		for x: int in range(24,27):
			positions.append(Vector2i(x,y))
	var before: Dictionary = frontier(value)
	var wake: Dictionary = value.owner.request_m5_native_wake(positions)
	if check(wake.get("accepted",false),"shared60 actual native wake admission"):
		for interval: int in range(30):
			check(value.owner.run_material_interval(4).get("accepted",false),"shared60 actual awakened trajectory")
			check(census(value.owner) == 18,"shared60 awakened atoms and existing body custody")
		records.append({"case_id":"shared60-native-wake-v1","before":before,"wake":wake,
			"placement":transfer,"after":frontier(value),"status":value.owner.m5_status()})
	else:
		records.append({"case_id":"shared60-native-wake-failed","wake":wake,"placement":transfer})
	close(value)


func run() -> void:
	unsupported(24.0)
	unsupported(156.0)
	shared_transfer()
	shared_wake()
	check(records.size() == 8,"all eight separately versioned observations completed")
	print("M5_SHARED_ACCELERATION_RESULT ",JSON.stringify({"schema":"cybersand.objectshard004.shared-acceleration.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,
		"scope":"separately versioned actual owner admission; historical original fixtures unchanged"}))
	quit(0 if failures.is_empty() else 1)
