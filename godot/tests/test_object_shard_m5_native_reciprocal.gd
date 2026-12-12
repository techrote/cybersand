extends "res://tests/test_object_shard_m5_renaissance_native.gd"

# Real source impulse, cutting and Registry transfer feed an actual target.
# Its reaction is observed from the selected backend, never scripted.
func reciprocal_target(value: Dictionary, compact: bool, id: int) -> Dictionary:
	if compact:
		for micro: Dictionary in value.owner.m5_status().get("microfragments",[]):
			if micro.get("active",false):
				return {"kind":"compact","observation":micro.observation.duplicate(true),
					"physical":micro.get("physical",{}).duplicate(true)}
		return {}
	if not value.owner._material_bodies.has(id):
		return {}
	var node: RigidBody2D = value.owner._material_bodies[id].node
	var rid: RID = node.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	return {"kind":"full","id":id,"rid":str(rid.get_id()),"space":str(PhysicsServer2D.body_get_space(rid).get_id()),
		"pose":[pose.origin.x,pose.origin.y,pose.get_rotation(),velocity.x,velocity.y,
			PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)],
		"mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
		"inertia":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA)}


func retained_cut_snapshot(value: Dictionary, id: int) -> Dictionary:
	var status: Dictionary = value.owner.m5_status()
	var compact: Array[Dictionary] = []
	for slot: Dictionary in value.owner._m5_micro_destination._slots.values():
		compact.append(value.owner._m5_micro_destination._read_slot(slot).duplicate(true))
	return {"tick":value.world.get_tick_index(),"physics_step":value.owner._manual_step_count,
		"source":value.owner._find_material(id).duplicate(true),
		"physical":reciprocal_target(value,false,id),"inventory":material_readback(value.owner),"counts":complete_material_counts(value.owner),
		"motion":status.get("motion",[]).duplicate(true),"debris":status.get("debris",{}).duplicate(true),
		"compact":compact,"compact_inventory":status.get("microfragments",[]).duplicate(true),"roster":value.owner.roster_status().body_ids.duplicate(),
		"pending":value.owner._m5_pending}


func erase_retained_target(value: Dictionary, id: int) -> bool:
	for operation: int in range(64):
		if not value.owner._material_bodies.has(id):
			return true
		var shard: Dictionary = value.owner._find_material(id)
		var found: int = -1
		for index: int in range(shard.materials.size()):
			if int(shard.materials[index]) != 0:
				found = index
				break
		if found < 0:
			return true
		var structural: int = 0
		for role: int in shard.roles:
			structural += int(role == 1)
		var before: Dictionary = retained_cut_snapshot(value,id) if structural == 1 else {}
		var erased: Dictionary = value.owner.request_material_action(id,found,"erase")
		if structural == 1:
			# The accepted native-claim lane requires the last coherent body to
			# survive a paused cut (object_shard_m5_continuing_edit.inc). Keep
			# this boundary adverse, and continue all original contact intervals.
			var after: Dictionary = retained_cut_snapshot(value,id)
			var refused: bool = check(not erased.get("ok",false) and not erased.get("accepted",false)
				and erased.get("reason","") == "m5_cut_retained_geometry_required",
				"last-cell cut with live native claims refuses before roster retirement")
			refused = check(int(after.debris.managed_edit_boundaries) == int(before.debris.managed_edit_boundaries)+1,
				"refused cut accounts for exactly one managed edit boundary") and refused
			# Attempt accounting advances; physical and ownership state does not.
			var stable_before: Dictionary = before.duplicate(true)
			var stable_after: Dictionary = after.duplicate(true)
			stable_before.debris.erase("managed_edit_boundaries")
			stable_after.debris.erase("managed_edit_boundaries")
			refused = check(stable_before == stable_after,"final-cell refusal preserves exact clocks, payload, physical owners and claims") and refused
			refused = check(not before.motion.is_empty() and not before.compact.is_empty()
				and not before.pending,"final-cell adverse witness has actual mixed owners") and refused
			records.append({"case_id":"M5-native-reciprocal-v4-retained-refusal","operation":operation,
				"receipt":erased,"before":before,"after":after,"original_405_identity":"NOT_AN_ORIGINAL_CASE"})
			return refused
		if not check(erased.get("ok",false),
				"actual retained target material is cut away"):
			records.append({"case_id":"M5-native-reciprocal-v3-retained-recut","failure":"retained_target_cut",
				"operation":operation,"id":id,"cell":found,"receipt":erased,
				"shard":shard,"status":value.owner.m5_status(),
				"original_405_identity":"NOT_AN_ORIGINAL_CASE"})
			return false
		if not check(value.owner.synchronize_population(false).get("accepted",false),
				"target destruction installs remaining geometry"):
			return false
	return false


func reciprocal_case(compact: bool, segments: int, workers: int, retained_recut: bool = false) -> void:
	if compact and not retained_recut:
		reciprocal_vertical_compact(segments,workers)
		return
	var value: Dictionary = fixture(2,workers,0.0)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	var source_id: int = 0
	var target_id: int = 0
	for shard: Dictionary in owner.material_snapshot().shards:
		if not shard.owns_inventory:
			continue
		if int(shard.position_x) == 19:
			source_id = int(shard.id)
		if int(shard.position_x) == 47:
			target_id = int(shard.id)
	if not check(source_id > 0 and target_id > 0,"two independent actual coherent sources"):
		close(value)
		return
	# Carve a single-cell tip while it remains connected through the bridge.
	# This positive control isolates native/coherent impact from peer contacts.
	for x: int in [26,25,24]:
		for y: int in [40,41,42]:
			if x == 24 and y == 41:
				continue
			var current: Dictionary = owner._find_material(source_id)
			var at: int = (y-int(current.position_y))*int(current.width)+x-int(current.position_x)
			if not check(owner.request_material_action(source_id,at,"erase").get("ok",false)
					and owner.synchronize_population(false).get("accepted",false),"actual source carved to one connected tip"):
				close(value)
				return
	for id: int in [source_id,target_id]:
		var node: RigidBody2D = owner._material_bodies[id].node
		node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.linear_damp = 0.0
		node.angular_damp = 0.0
	var launch_commands: Array[Dictionary] = [{"kind":"velocity","body_id":source_id,
		"linear":Vector2(120.0,0.0),"angular":0.0}]
	var launch: Dictionary = owner.run_material_interval(segments,launch_commands)
	if not check(launch.get("accepted",false),"actual source launch consumes one interval"):
		records.append({"failure":"launch","receipt":launch})
		close(value)
		return
	var source: Dictionary = owner._find_material(source_id)
	check(owner.request_material_action(source_id,2*int(source.width)+4,"erase").get("ok",false),"moving source bridge cut")
	check(owner.synchronize_population(false).get("accepted",false),"moving source geometry installed")
	var release: Dictionary = owner.request_m5_transfer(source_id,true)
	if not check(release.get("accepted",false) and int(release.get("motion_admitted",0)) == 1,
			"one native carrier inherits source translation"):
		records.append({"failure":"release","receipt":release})
		close(value)
		return
	if compact:
		var target: Dictionary = owner._find_material(target_id)
		check(owner.request_material_action(target_id,2*int(target.width)+4,"erase").get("ok",false),"target bridge cut with live claims")
		check(owner.synchronize_population(false).get("accepted",false),"target geometry installed")
		var transfer: Dictionary = owner.request_m5_microfragment(target_id)
		if not check(transfer.get("accepted",false),"compact target receives conserved material"):
			records.append({"failure":"compact_target","receipt":transfer})
			close(value)
			return
		if not erase_retained_target(value,target_id):
			close(value)
			return
	observe_reciprocal(value,compact,source_id,target_id,segments,workers,release,
		"v4-retained-refusal" if retained_recut else "v1-full")
	close(value)



func observe_reciprocal(value: Dictionary, compact: bool, source_id: int, target_id: int,
		segments: int, workers: int, release: Dictionary, version: String = "v2-vertical-compact") -> void:
	var owner: RefCounted = value.owner
	var expected: Array[int] = complete_material_counts(owner)
	var initial: Dictionary = reciprocal_target(value,compact,target_id)
	var samples: Array[Dictionary] = []
	var contact_count: int = 0
	var completed: int = 0
	var reaction: float = 0.0
	for interval: int in range(80):
		var command: Array[Dictionary] = []
		if interval == 0:
			command.append({"kind":"velocity","body_id":source_id,"linear":Vector2.ZERO,"angular":0.0})
		var tick: int = value.world.get_tick_index()
		var advanced: Dictionary = owner.run_material_interval(segments,command)
		var status: Dictionary = owner.m5_status()
		var contact: Dictionary = status.get("native_contact",{})
		if not check(advanced.get("accepted",false),"native/coherent reciprocal interval completes"):
			samples.append({"failure":advanced,"status":status})
			break
		completed += 1
		check(value.world.get_tick_index() == tick+1,"reciprocal exchange consumes no extra semantic time")
		check(complete_material_counts(owner) == expected,"reciprocal contact conserves every material")
		check(int(status.debris.revoked) == 0,"contact never substitutes claim revocation")
		for claim: Dictionary in status.get("motion",[]):
			var at := Vector2i(int(claim.position[0]),int(claim.position[1]))
			check(value.world.rigid_body_id_at(at.x,at.y) == 0 and value.world.stored_material_at(at.x,at.y) == 43,
				"live native claim remains actual unprotected material")
		for receipt: Dictionary in contact.get("receipts",[]):
			contact_count += 1
			check(float(receipt.unrounded_energy_after) <= float(receipt.energy_before)+float(receipt.energy_numerical_bound),
				"quantized reciprocal impulse adds no physical energy")
			check(float(receipt.energy_after) <= float(receipt.energy_before)+float(receipt.backend_rounding_bound)+float(receipt.energy_numerical_bound),
				"actual backend energy fits explicit scalar rounding work")
			reaction += Vector2(float(receipt.body_after[0])-float(receipt.body_before[0]),
				float(receipt.body_after[1])-float(receipt.body_before[1])).length()
		var target: Dictionary = reciprocal_target(value,compact,target_id)
		samples.append({"tick":value.world.get_tick_index(),"contacts":contact,"target":target,
			"active_native":int(status.motion_active),"deposited":int(status.debris.deposited)})
	check(completed == 80,"bounded actual mixed contact trajectory completes")
	check(contact_count > 0 and reaction > 0.0,"native motion supplies a measured finite-mass target reaction")
	records.append({"case_id":"M5-native-reciprocal-%s-s%d-w%d"%[version,segments,workers],
		"representation":initial,"release":release,"segments":segments,"workers":workers,
		"completed_intervals":completed,"contact_count":contact_count,"target_velocity_change":reaction,"samples":samples,
		"original_405_identity":"NOT_AN_ORIGINAL_CASE","motion_law":"original_60_ballistic"})


func reciprocal_vertical_compact(segments: int, workers: int) -> void:
	var value: Dictionary = fixture(0,workers,0.0)
	if not value.valid:
		close(value)
		return
	var owner: RefCounted = value.owner
	for origin: Vector2i in [Vector2i(48,10),Vector2i(48,40)]:
		for y: int in range(3):
			for x: int in range(3):
				check(value.world.object_shard_edit_cell(origin+Vector2i(x,y),43,0,0,200).get("ok",false),"vertical parent authored")
		check(value.world.object_shard_edit_cell(origin+Vector2i(3,1),43,0,0,200).get("ok",false),"vertical bridge authored")
		if origin.y == 10:
			check(value.world.object_shard_edit_cell(origin+Vector2i(4,1),43,0,0,200).get("ok",false),"single native source tip authored")
		else:
			for y: int in range(3):
				for x: int in range(4,7):
					check(value.world.object_shard_edit_cell(origin+Vector2i(x,y),43,0,0,200).get("ok",false),"compact target island authored")
	if not check(owner.synchronize_population().get("accepted",false),"vertical structures admitted in same World"):
		close(value)
		return
	var source_id: int = 0
	var target_id: int = 0
	for shard: Dictionary in owner.material_snapshot().shards:
		if shard.owns_inventory and int(shard.position_y) == 9:
			source_id = int(shard.id)
		if shard.owns_inventory and int(shard.position_y) == 39:
			target_id = int(shard.id)
	if not check(source_id > 0 and target_id > 0,"vertical source and target identities"):
		close(value)
		return
	for id: int in [source_id,target_id]:
		var node: RigidBody2D = owner._material_bodies[id].node
		node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		node.linear_damp = 0.0
		node.angular_damp = 0.0
		var shard: Dictionary = owner._find_material(id)
		check(owner.request_material_action(id,2*int(shard.width)+4,"erase").get("ok",false),"vertical bridge really severed")
		check(owner.synchronize_population(false).get("accepted",false),"severance installs retained geometry")
	var release: Dictionary = owner.request_m5_transfer(source_id,true)
	if not check(release.get("accepted",false) and int(release.get("motion_admitted",0)) == 1,"actual one-cell falling native release"):
		records.append({"failure":"vertical_native_release","receipt":release})
		close(value)
		return
	var target: Dictionary = owner.request_m5_microfragment(target_id)
	if not check(target.get("accepted",false),"actual compact target below falling native material"):
		records.append({"failure":"vertical_compact_target","receipt":target})
		close(value)
		return
	observe_reciprocal(value,true,source_id,target_id,segments,workers,release)
	close(value)


func run() -> void:
	if "--native-reciprocal-recut" in OS.get_cmdline_user_args():
		reciprocal_case(true,4,1,true)
	elif "--native-reciprocal-smoke" in OS.get_cmdline_user_args():
		reciprocal_case(false,4,1)
	else:
		for compact: bool in [false,true]:
			for segments: int in [1,4,16]:
				for workers: int in [1,2]:
					reciprocal_case(compact,segments,workers)
		for segments: int in [1,4,16]:
			for workers: int in [1,2]:
				reciprocal_case(true,segments,workers,true)
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"reciprocal fixtures retire exact owners")
	print("M5_NATIVE_RECIPROCAL_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"disposition":"EXPERIMENTAL_DRAFT_HOLD"},"",true,true))
	quit(0 if failures.is_empty() else 1)
