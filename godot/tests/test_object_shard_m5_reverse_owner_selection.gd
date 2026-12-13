extends "res://tests/test_object_shard_m5_native_reciprocal.gd"

# Real rigid motion places disjoint unit squares in different parts of one
# native carrier. Its minimum raster ID need not identify the first contact.
func selection_unit(value: Dictionary, point: Vector2i) -> int:
	var before: Array = value.owner._material_bodies.keys()
	if not check(value.world.object_shard_edit_cell(point,43,0,0,200).get("ok",false)
			and value.owner.synchronize_population().get("accepted",false),"selection target authored and physically installed"):
		return 0
	for id: Variant in value.owner._material_bodies:
		if not before.has(id):
			return int(id)
	return 0


func selection_physical(value: Dictionary, id: int) -> Dictionary:
	var result: Dictionary = reciprocal_target(value,false,id)
	var node: RigidBody2D = value.owner._material_bodies[id].node
	var rid: RID = node.get_rid()
	var body: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var local: Transform2D = PhysicsServer2D.body_get_shape_transform(rid,0)
	var half: Vector2 = PhysicsServer2D.shape_get_data(PhysicsServer2D.body_get_shape(rid,0))
	result["rectangle"] = [body.origin.x+local.origin.x-half.x,body.origin.y+local.origin.y-half.y,half.x*2,half.y*2]
	var physical: Transform2D = body*local
	result["shape_center"] = [physical.origin.x,physical.origin.y]
	var corners: Array = []
	for corner: Vector2 in [Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y),Vector2(-half.x,half.y)]:
		var point: Vector2 = physical*corner
		corners.append([point.x,point.y])
	result["physical_corners"] = corners
	return result


func selection_interval(value: Dictionary, upper_id: int, lower_id: int, segments: int, commands: Array[Dictionary]) -> Dictionary:
	var owner: RefCounted = value.owner
	var synchronized: Dictionary = owner.synchronize_population()
	if not synchronized.get("accepted",false):
		return {"receipt":synchronized}
	if not commands.is_empty():
		var submitted: Dictionary = owner.submit_commands({"generation":owner._generation,"roster_revision":owner._roster_revision,
			"sequence":owner._accepted_sequence+1,"target_step":owner._manual_step_count+1,"commands":commands})
		if not submitted.get("accepted",false):
			return {"receipt":submitted}
	var opened: Dictionary = owner.begin_interval(segments)
	if not opened.get("accepted",false):
		return {"receipt":opened}
	for index: int in range(segments):
		var prepared: Dictionary = owner.prepare_segment()
		if not prepared.get("accepted",false):
			return {"receipt":prepared}
		var advanced: Dictionary = owner.advance_segment(false)
		if not advanced.get("accepted",false):
			return {"receipt":advanced}
	var upper_before: Dictionary = selection_physical(value,upper_id)
	var lower_before: Dictionary = selection_physical(value,lower_id)
	var completed: Dictionary = owner.complete_interval()
	var boundary: Dictionary = {"receipt":completed,"upper_before":upper_before,"lower_before":lower_before,
		"upper_after":selection_physical(value,upper_id),"lower_after":selection_physical(value,lower_id)}
	if completed.get("accepted",false):
		var continued: Dictionary = owner.synchronize_population()
		if not continued.get("accepted",false):
			boundary.receipt = continued
	return boundary


func reverse_selection_case(mask_miss: bool, earlier_id_first: bool, segments: int, workers: int) -> void:
	var value: Dictionary = fixture(0,workers,0.0)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	for y: int in range(39,42):
		for x: int in range(20,23):
			check(value.world.object_shard_edit_cell(Vector2i(x,y),43,0,0,200).get("ok",false),"selection source authored")
	for x: int in [23,24]:
		check(value.world.object_shard_edit_cell(Vector2i(x,40),43,0,0,200).get("ok",false),"selection source bridge and one-cell tip")
	if not check(owner.synchronize_population().get("accepted",false) and owner._material_bodies.size() == 1,
			"selection one actual connected source"):
		close(value)
		return
	var source_id: int = int(owner._material_bodies.keys()[0])
	var upper_id: int
	var lower_id: int
	var positioning: Dictionary = {}
	if mask_miss:
		var first_id: int = selection_unit(value,Vector2i(52,41) if earlier_id_first else Vector2i(50,39))
		var first_node: RigidBody2D = owner._material_bodies[first_id].node
		first_node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		first_node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		first_node.linear_damp = 0.0
		first_node.angular_damp = 0.0
		var first_motion: Array[Dictionary] = [{"kind":"velocity","body_id":first_id,
			"linear":Vector2(-82.5,-67.5) if earlier_id_first else Vector2(-22.5,0.0),
			"angular":0.0 if earlier_id_first else 15.0}]
		positioning = owner.run_material_interval(segments,first_motion)
		if not check(positioning.get("accepted",false),"selection first target follows an unimpeded physical approach"):
			close(value)
			return
		if earlier_id_first:
			lower_id = first_id
			# Approach from the left; a downward approach hits the lower target.
			upper_id = selection_unit(value,Vector2i(49,39))
		else:
			upper_id = first_id
			lower_id = selection_unit(value,Vector2i(52,41))
	elif earlier_id_first:
		lower_id = selection_unit(value,Vector2i(48,41))
		upper_id = selection_unit(value,Vector2i(48,39))
	else:
		upper_id = selection_unit(value,Vector2i(48,39))
		lower_id = selection_unit(value,Vector2i(48,41))
	if not check(upper_id > 0 and lower_id > 0,"selection two independent target identities"):
		close(value)
		return
	for id: int in [source_id,upper_id,lower_id]:
		var node: RigidBody2D = owner._material_bodies[id].node
		node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.linear_damp = 0.0
		node.angular_damp = 0.0
	var speed: float = 180.0 if mask_miss else 240.0
	var commands: Array[Dictionary] = [
		{"kind":"velocity","body_id":source_id,"linear":Vector2(speed,0.0),"angular":0.0},
		{"kind":"velocity","body_id":upper_id,
			"linear":(Vector2(37.5,0.0) if earlier_id_first else Vector2.ZERO) if mask_miss else Vector2(45.0,15.0),
			"angular":15.0 if mask_miss and earlier_id_first else 0.0},
		{"kind":"velocity","body_id":lower_id,
			"linear":(Vector2.ZERO if earlier_id_first else Vector2(-82.5,-67.5)) if mask_miss else Vector2(15.0,-15.0),"angular":0.0}]
	var launched: Dictionary = owner.run_material_interval(segments,commands)
	if not check(launched.get("accepted",false),"selection fractional target positioning uses actual rigid motion"):
		records.append({"failure":"launch","receipt":launched})
		close(value)
		return
	var upper: Dictionary = selection_physical(value,upper_id)
	var lower: Dictionary = selection_physical(value,lower_id)
	if mask_miss:
		check(float(upper.pose[2]) > 0.2 and float(upper.pose[2]) < 0.3
			and lower.shape_center == [51.125,40.375],"selection actual rotated upper and displaced lower target")
	else:
		check(upper.rectangle == [48.75,39.25,1.0,1.0] and lower.rectangle == [48.25,40.75,1.0,1.0],
			"selection exact disjoint physical rectangles share carrier48,40")
	var shared_point := Vector2i(50,40) if mask_miss else Vector2i(48,40)
	var upper_point := Vector2i(49,39)
	var lower_point := Vector2i(51,40) if mask_miss else Vector2i(48,41)
	var shared_mask: int = value.world.rigid_body_id_at(shared_point.x,shared_point.y)
	var upper_mask: int = value.world.rigid_body_id_at(upper_point.x,upper_point.y)
	var lower_mask: int = value.world.rigid_body_id_at(lower_point.x,lower_point.y)
	check(shared_mask == (lower_mask if earlier_id_first else upper_mask) and upper_mask != lower_mask,
		"selection shared carrier really publishes minimum owner ID")
	var source: Dictionary = owner._find_material(source_id)
	check(owner.request_material_action(source_id,2*int(source.width)+4,"erase").get("ok",false),"selection actual moving-source bridge cut")
	if not check(owner.synchronize_population(false).get("accepted",false),"selection retained source geometry installed"):
		close(value)
		return
	var release: Dictionary = owner.request_m5_transfer(source_id,true)
	if not check(release.get("accepted",false) and int(release.get("motion_admitted",0)) == 1,
			"selection one translated native carrier admitted"):
		records.append({"failure":"release","receipt":release})
		close(value)
		return
	var expected: Array[int] = complete_material_counts(owner)
	var serial: String = str(owner.m5_status().motion[0].serial)
	var samples: Array[Dictionary] = []
	var first_contact: Dictionary = {}
	var contact_interval: int = -1
	var completed: int = 0
	for interval: int in range(12):
		var stop: Array[Dictionary] = []
		if interval == 0:
			for id: int in [source_id,upper_id,lower_id]:
				stop.append({"kind":"velocity","body_id":id,"linear":Vector2.ZERO,"angular":0.0})
		var tick: int = value.world.get_tick_index()
		var step: int = owner._manual_step_count
		var boundary: Dictionary = selection_interval(value,upper_id,lower_id,segments,stop)
		var advanced: Dictionary = boundary.receipt
		var status: Dictionary = owner.m5_status()
		var native_contact: Dictionary = status.get("native_contact",{})
		var now_upper: Dictionary = selection_physical(value,upper_id)
		var now_lower: Dictionary = selection_physical(value,lower_id)
		samples.append({"interval":interval+1,"accepted":advanced.get("accepted",false),"status":status,
			"upper":now_upper,"lower":now_lower,"native_boundary":boundary,
			"failure":{} if advanced.get("accepted",false) else advanced})
		if not check(advanced.get("accepted",false),"selection mixed interval completes without skipped-owner overlap"):
			break
		completed += 1
		check(value.world.get_tick_index() == tick+1 and owner._manual_step_count == step+segments,
			"selection reciprocal response preserves consumed native and mechanical time")
		check(complete_material_counts(owner) == expected and int(status.debris.revoked) == 0,
			"selection material census and claim custody remain complete")
		check(status.motion.size() == 1 and str(status.motion[0].serial) == serial,"selection original claim identity remains live")
		if status.motion.size() == 1:
			var claim: Dictionary = status.motion[0]
			var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
			var payload: Dictionary = value.world.object_shard_inspect_cell(point)
			check(value.world.rigid_body_id_at(point.x,point.y) == 0 and payload.material == 43
				and payload.state_a == 0 and payload.state_b == 0 and payload.temperature == 200,
				"selection actual carrier is unprotected and retains its original payload")
		if first_contact.is_empty() and not native_contact.get("receipts",[]).is_empty():
			first_contact = native_contact.receipts[0].duplicate(true)
			contact_interval = interval
			check(int(first_contact.mask_id) == lower_mask,"selection earliest actual lower target receives first impulse")
			if mask_miss:
				check(first_contact.destination == [49.0,40.0],"selection SAT miss cannot skip another owner's first physical frontier")
			check(boundary.upper_before.pose.slice(3,6) == boundary.upper_after.pose.slice(3,6)
				and boundary.lower_before.pose.slice(3,6) != boundary.lower_after.pose.slice(3,6),
				"selection native boundary changes only the actual target velocity")
			check(boundary.upper_before.pose.slice(0,3) == boundary.upper_after.pose.slice(0,3)
				and boundary.lower_before.pose.slice(0,3) == boundary.lower_after.pose.slice(0,3),
				"selection native reciprocal impulse changes no coherent transform")
			check(boundary.lower_before.pose.slice(3,6) == first_contact.body_before
				and boundary.lower_after.pose.slice(3,6) == first_contact.body_after,
				"selection physical target velocity directly acknowledges the native receipt")
			check(float(first_contact.unrounded_energy_after) <= float(first_contact.energy_before)+float(first_contact.energy_numerical_bound),
				"selection actual quantized exchange preserves nonincreasing physical energy")
			check(float(first_contact.energy_after) <= float(first_contact.energy_before)+float(first_contact.backend_rounding_bound)+float(first_contact.energy_numerical_bound),
				"selection backend rounding has an explicit bounded energy contribution")
		if contact_interval >= 0 and interval >= contact_interval+2:
			break
	check(not first_contact.is_empty() and completed >= contact_interval+3,"selection first contact and two follow-on intervals executed")
	records.append({"case_id":"M5-reverse-owner-selection-v1-%s-order%d-s%d-w%d" % ["mask-miss" if mask_miss else "later-mask",int(earlier_id_first),segments,workers],
		"mask_miss":mask_miss,"earlier_id_first":earlier_id_first,"segments":segments,"workers":workers,
		"initial_upper":upper,"initial_lower":lower,"shared_mask":shared_mask,"upper_mask":upper_mask,"lower_mask":lower_mask,
		"positioning":positioning,"launch":launched,"release":release,"first_contact":first_contact,"completed_intervals":completed,"samples":samples,
		"original_405_identity":"NOT_AN_ORIGINAL_CASE"})
	close(value)


func run() -> void:
	if "--reverse-owner-selection-smoke" in OS.get_cmdline_user_args():
		reverse_selection_case(true,false,4,1)
		reverse_selection_case(false,false,4,1)
	else:
		for mask_miss: bool in [true,false]:
			for earlier_id_first: bool in [false,true]:
				for segments: int in [1,4,16]:
					for workers: int in [1,2]:
						reverse_selection_case(mask_miss,earlier_id_first,segments,workers)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"selection owners retire exact resources")
	print("M5_REVERSE_OWNER_SELECTION_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"},"",true,true))
	quit(0 if failures.is_empty() else 1)
