extends "res://tests/test_object_shard_m5_lifecycle.gd"

# Source motion comes from a fenced selected-owner velocity command and a
# real Rapier/native interval. No fixture teleport or predicted pose is used.
func translating_fixture(velocity: Vector2, segments: int) -> Dictionary:
	var value: Dictionary = fixture(1,1,0.0)
	if not value.valid:
		return value
	var id: int = int(value.owner._material_bodies.keys()[0])
	var node: RigidBody2D = value.owner._material_bodies[id].node
	# Explicit fixture damping preserves exact translation without rounding.
	node.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.linear_damp = 0.0
	node.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	node.angular_damp = 0.0
	var initial: Transform2D = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var tick: int = value.world.get_tick_index()
	var commands: Array[Dictionary] = [{"kind":"velocity","body_id":id,"linear":velocity,"angular":0.0}]
	var advanced: Dictionary = value.owner.run_material_interval(segments,commands)
	if not check(advanced.get("accepted",false),"actual selected owner applies translating velocity command"):
		value.valid = false
		value["motion_failure"] = advanced
		return value
	var completed: Transform2D = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var actual_velocity: Vector2 = PhysicsServer2D.body_get_state(node.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	check(value.world.get_tick_index() == tick+1,"source motion completes exactly one native interval")
	check(completed.origin != initial.origin,"actual source translates before structural destruction")
	check(actual_velocity.is_equal_approx(velocity),"actual backend retains commanded finite translation")
	var shard: Dictionary = value.owner._find_material(id)
	var bridge_cell: int = 2 * int(shard.width) + 4
	check(int(shard.materials[bridge_cell]) == 43,"actual body-local bridge remains material before cut")
	var erased: Dictionary = value.owner.request_material_action(id,bridge_cell,"erase")
	if not check(erased.get("ok",false),"moving coherent parent undergoes actual structural bridge debit"):
		value.valid = false
		return value
	var geometry: Dictionary = value.owner.synchronize_population(false)
	if not check(geometry.get("accepted",false),"moving source installs its post-cut exact geometry"):
		value.valid = false
		return value
	value["source_id"] = id
	value["source_motion"] = {"command":{"vx":velocity.x,"vy":velocity.y,"segments":segments},
		"initial_position":[initial.origin.x,initial.origin.y],"completed_position":[completed.origin.x,completed.origin.y],
		"completed_velocity":[actual_velocity.x,actual_velocity.y],"initial_tick":tick,"completed_tick":value.world.get_tick_index(),
		"resource_id":str(node.get_rid().get_id()),"space_id":str(value.view.world_2d.space.get_id()),
		"linear_damping":0.0,"angular_damping":0.0,"gravity_scale":node.gravity_scale}
	return value


# Versioned terminal contract for the native normal-contact policy. A horizontal
# floor reaction does not remove tangential momentum. Retain the historical
# 300-interval observation, then derive the remaining side-contact horizon from
# the actual q256 position/velocity and the fixture's unchanged native boundary.
func translating_terminal_sample(value: Dictionary, status: Dictionary, previous: Array = []) -> Dictionary:
	var sample: Dictionary = {"tick":value.world.get_tick_index(),
		"physics_step":value.owner._manual_step_count,
		"world_identity":status.world_identity,"transaction":status.transaction,
		"motion_frontier":status.motion_frontier,"motion_active":status.motion_active,
		"motion_held":status.motion_held,"motion":status.motion.duplicate(true),
		"debris":status.debris.duplicate(true),"actual_cells":[],"newly_deposited":[],
		"complete_material_counts":complete_material_counts(value.owner)}
	var live_serials: Dictionary = {}
	for claim: Dictionary in status.motion:
		live_serials[str(claim.serial)] = true
		var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
		var below := point+Vector2i.DOWN
		sample.actual_cells.append({"serial":claim.serial,"position":claim.position,
			"actual":value.world.object_shard_inspect_cell(point),
			"mask":value.world.rigid_body_id_at(point.x,point.y),
			"below":value.world.object_shard_inspect_cell(below),
			"below_mask":value.world.rigid_body_id_at(below.x,below.y)})
	for claim: Dictionary in previous:
		if live_serials.has(str(claim.serial)):
			continue
		var point := Vector2i(int(claim.position[0]),int(claim.position[1]))
		var actual: Dictionary = value.world.object_shard_inspect_cell(point)
		var mask: int = value.world.rigid_body_id_at(point.x,point.y)
		check(actual.get("ok",false) and actual.get("owner","") == "World"
			and int(actual.get("material",-1)) == 43 and int(actual.get("state_a",-1)) == 0
			and int(actual.get("state_b",-1)) == 0 and int(actual.get("temperature",-1)) == 200 and mask == 0,
			"newly deposited claim remains actual unmasked native material at its prior occupied cell")
		sample.newly_deposited.append({"serial":claim.serial,"previous":claim.duplicate(true),
			"position":claim.position,"actual":actual,"mask":mask})
	return sample


func settle_translating_v2(value: Dictionary, expected: Array[int]) -> Dictionary:
	const ORIGINAL_WINDOW: int = 300
	const WORLD_WIDTH: int = 512 # Authored by the unchanged fixture() constructor.
	const Q: int = 256
	var timings: Array[int] = []
	var start: int = value.world.get_tick_index()
	var status: Dictionary = value.owner.m5_status()
	for index: int in range(ORIGINAL_WINDOW):
		if int(status.motion_active) == 0:
			break
		var advanced: Dictionary = lifecycle_step(value,expected)
		if not advanced.ok:
			return advanced
		timings.append(int(advanced.interval_usec))
		status = advanced.status
	var original: Dictionary = translating_terminal_sample(value,status)
	if not check(timings.size() == ORIGINAL_WINDOW and int(status.motion_active) > 0
		and not status.motion_held,"frictionless floor retains actual tangential motion at the historical window"):
		return {"ok":false,"status":status,"historical_window":original}
	check(str(status.debris.contact_law) == "unit_cell_integer_unilateral_v2"
		and str(status.debris.gravity_law) == "original_60_ballistic",
		"terminal horizon uses the declared native flight and normal-contact laws")
	var flight_bound: int = 0
	var claims: Array[Dictionary] = []
	for claim: Dictionary in status.motion:
		var x_q: int = int(claim.subcell_position_q[0])
		var speed_q: int = int(claim.velocity_q[0])
		if not check(speed_q == Q and int(claim.velocity_q[1]) == 0
			and int(claim.velocity_residual) == 0 and x_q >= 0 and x_q < WORLD_WIDTH*Q,
			"each continuing claim preserves its launch tangential velocity on completed support"):
			return {"ok":false,"status":status,"historical_window":original}
		var distance_q: int = WORLD_WIDTH*Q-x_q
		var intervals: int = (distance_q+speed_q-1)/speed_q
		flight_bound = maxi(flight_bound,intervals)
		claims.append({"serial":claim.serial,"x_q":x_q,"speed_q":speed_q,
			"distance_q":distance_q,"intervals":intervals})
	# The support graph points strictly downward. Once the side reaction removes
	# horizontal motion, at most one surviving live layer retires per interval;
	# the number of live claims is a conservative finite bound on its depth.
	var support_depth_bound: int = int(status.motion_active)
	var extension_bound: int = flight_bound+support_depth_bound
	var continuation: Array[Dictionary] = [original]
	for index: int in range(extension_bound):
		if int(status.motion_active) == 0:
			break
		var advanced: Dictionary = lifecycle_step(value,expected)
		if not advanced.ok:
			return advanced
		timings.append(int(advanced.interval_usec))
		status = advanced.status
		continuation.append(translating_terminal_sample(value,status,continuation.back().motion))
	check(int(status.motion_active) == 0,"derived side-contact and support horizon retires every actual claim")
	check(not status.motion_held and int(status.debris.revoked) == 0,
		"actual stopping contact deposits material without HOLD or claim revocation")
	return {"ok":int(status.motion_active) == 0,"status":status,
		"completed_intervals":value.world.get_tick_index()-start,"interval_usec":timings,
		"contract":"frictionless-boundary-horizon-v2","historical_window":{
			"intervals":ORIGINAL_WINDOW,"retirement_pass":int(original.motion_active)==0,"sample":original},
		"derived_bound":{"world_extent":[WORLD_WIDTH,256],"right_frontier_q":WORLD_WIDTH*Q,
			"claims":claims,"flight_intervals":flight_bound,"support_depth_intervals":support_depth_bound,
			"maximum_extension":extension_bound},"continuation":continuation}


func translating_release() -> void:
	var value: Dictionary = translating_fixture(Vector2(60.0,60.0),1)
	if not value.valid:
		records.append({"case_id":"synthesis-translating-fixture-failed","motion":value.get("motion_failure",{})})
		close(value)
		return
	var owner: RefCounted = value.owner
	var id: int = value.source_id
	var expected: Array[int] = complete_material_counts(owner)
	check(expected[43] == 18,"moving cut retains exactly eighteen RedBrick cells")
	var before_tick: int = value.world.get_tick_index()
	var retained: Dictionary = owner.request_m5_transfer(id,false)
	check(not retained.get("accepted",false) and retained.get("reason","") == "Unsupported",
		"stationary reference destination remains ineligible for moving source")
	check(value.world.get_tick_index() == before_tick and complete_material_counts(owner) == expected,
		"moving reference refusal changes neither material nor time")
	var transfer: Dictionary = owner.request_m5_transfer(id,true)
	remember_transfer("synthesis-translating-native-release",transfer)
	if not transfer.get("accepted",false):
		close(value)
		return
	var pose: Array = transfer.capture.parent_pose
	check(float(pose[0]) == floorf(float(pose[0])) and float(pose[1]) == floorf(float(pose[1]))
		and float(pose[2]) == 0.0 and float(pose[5]) == 0.0,"actual capture has exact integer unrotated mapping")
	check(is_equal_approx(float(pose[3]),60.0) and is_equal_approx(float(pose[4]),60.0),
		"actual completed parent COM translation enters canonical capture")
	check(int(transfer.motion_admitted) == 9 and transfer.motion.size() == 9,
		"every actually credited atom receives one inherited motion claim")
	var sum_q := Vector2i.ZERO
	for claim: Dictionary in transfer.motion:
		var velocity_q := Vector2i(int(claim.velocity_q[0]),int(claim.velocity_q[1]))
		check(velocity_q == Vector2i(256,256),"sixty-cell-per-second source motion maps exactly to q256 per interval")
		sum_q += velocity_q
	motion_balance(transfer,"translating launch")
	var parent: RigidBody2D = owner._material_bodies[id].node
	var retained_velocity: Vector2 = PhysicsServer2D.body_get_state(parent.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var mass_before: float = float(transfer.physical_before.mass)
	var mass_after: float = float(transfer.physical_after.mass)
	var source_velocity := Vector2(float(pose[3]),float(pose[4]))
	var represented := Vector2(sum_q) * (60.0/256.0)
	var momentum_residual: Vector2 = source_velocity * mass_before - retained_velocity * mass_after - represented
	var source_energy: float = .5 * mass_before * source_velocity.length_squared()
	var retained_energy: float = .5 * mass_after * retained_velocity.length_squared()
	var destination_energy: float = 0.0
	var width: int = int(transfer.capture.source_bounds[2])
	var source_origin := Vector2(float(pose[0]),float(pose[1]))
	var original_com := source_origin + Vector2(float(transfer.capture.parent_mass[1]),float(transfer.capture.parent_mass[2]))
	var source_orbital: float = 0.0
	var retained_orbital: float = 0.0
	var destination_orbital: float = 0.0
	var maximum_velocity_quantization_error: float = 0.0
	for atom: Dictionary in transfer.source_before.atoms:
		var at: int = int(atom.source_index)
		var point := source_origin + Vector2(float(at % width)+.5,float(at / width)+.5)
		source_orbital += (point-original_com).cross(source_velocity)
	for atom: Dictionary in transfer.source_after.atoms:
		var at: int = int(atom.source_index)
		var point := source_origin + Vector2(float(at % width)+.5,float(at / width)+.5)
		retained_orbital += (point-original_com).cross(retained_velocity)
	for claim: Dictionary in transfer.motion:
		var v := Vector2(float(claim.velocity_q[0]),float(claim.velocity_q[1])) * (60.0/256.0)
		var point := Vector2(float(claim.position[0])+.5,float(claim.position[1])+.5)
		destination_energy += .5 * v.length_squared()
		destination_orbital += (point-original_com).cross(v)
		maximum_velocity_quantization_error = maxf(maximum_velocity_quantization_error,(v-source_velocity).length())
	check(momentum_residual.length() < .001,"unit occupied-cell launch linear momentum closes")
	check(absf(source_energy-retained_energy-destination_energy) < .01,"matched unit-mass zero-spin launch energy closes")
	check(absf(source_orbital-retained_orbital-destination_orbital) < .001,
		"retained and released orbital angular momentum closes about original physical COM")
	check(value.world.get_tick_index() == before_tick and complete_material_counts(owner) == expected,
		"actual translating transfer preserves exact inventory without an extra native tick")
	var samples: Array[Dictionary] = []
	for segments: int in [1,2,4,8,16]:
		var advanced: Dictionary = lifecycle_step(value,expected,segments)
		if not advanced.ok:
			close(value)
			return
		samples.append({"segments":segments,"tick":value.world.get_tick_index(),
			"status":advanced.status,"owner_interval_usec":advanced.interval_usec})
	var rest: Dictionary = settle_translating_v2(value,expected)
	if rest.ok:
		check(int(rest.status.debris.admitted) == 9
			and int(rest.status.debris.deposited)+int(rest.status.debris.revoked) == 9,
			"each inherited claim reaches explicit natural or revoked retirement")
		records.append({"case_id":"synthesis-translating-native-lifecycle","source_motion":value.source_motion,
			"reference_refusal":retained,"initial_material_counts":expected,
			"final_material_counts":complete_material_counts(owner),"segment_samples":samples,"rest":rest,
			"launch_momentum_residual":[momentum_residual.x,momentum_residual.y],
			"launch_energy":{"source":source_energy,"retained":retained_energy,"destination":destination_energy,
				"residual":source_energy-retained_energy-destination_energy},
			"launch_orbital_angular_momentum":{"source":source_orbital,"retained":retained_orbital,
				"destination":destination_orbital,"residual":source_orbital-retained_orbital-destination_orbital},
			"maximum_launch_velocity_quantization_error":maximum_velocity_quantization_error,
			"comparison_mass_policy":"one gameplay mass unit per occupied cell; no density/SI calibration",
			"unrepresented_intrinsic_spin":0.0,"automatic_native_wake":false})
	close(value)


func fractional_release_refusal() -> void:
	var value: Dictionary = translating_fixture(Vector2(30.0,0.0),1)
	if not value.valid:
		close(value)
		return
	var before: Array[int] = complete_material_counts(value.owner)
	var tick: int = value.world.get_tick_index()
	var result: Dictionary = value.owner.request_m5_transfer(int(value.source_id),true)
	check(not result.get("accepted",false) and result.get("reason","") == "Unsupported",
		"actual fractional source refuses rather than rounding material coordinates")
	check(not value.owner.m5_status().get("pending",false)
		and value.world.get_tick_index() == tick and complete_material_counts(value.owner) == before,
		"fractional mapping refusal retains complete source material and time")
	records.append({"case_id":"synthesis-translating-fractional-refusal","source_motion":value.source_motion,
		"refusal":result,"initial_material_counts":before,"final_material_counts":complete_material_counts(value.owner)})
	close(value)


func inherited_speed_refusal() -> void:
	var value: Dictionary = translating_fixture(Vector2(600.0,0.0),16)
	if not value.valid:
		close(value)
		return
	var before: Array[int] = complete_material_counts(value.owner)
	var tick: int = value.world.get_tick_index()
	var result: Dictionary = value.owner.request_m5_transfer(int(value.source_id),true)
	check(not result.get("accepted",false)
		and result.get("reason","") == "native_inherited_velocity_outside_q256_domain",
		"actual excessive inherited speed refuses before debit without integer overflow or clamping")
	check(not value.owner.m5_status().get("pending",false)
		and value.world.get_tick_index() == tick and complete_material_counts(value.owner) == before,
		"inherited-speed refusal retains complete source material and time")
	records.append({"case_id":"synthesis-translating-speed-refusal","source_motion":value.source_motion,
		"refusal":result,"initial_material_counts":before,"final_material_counts":complete_material_counts(value.owner)})
	close(value)


func run() -> void:
	translating_release()
	fractional_release_refusal()
	inherited_speed_refusal()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),
		"translating specimen retires completed actual owner leases")
	print("M5_SYNTHESIS_TRANSLATING ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"completed_transfers":lifecycle_transfers,
		"independent_native_motion_readbacks":native_motion_readbacks,
		"scope":"actual finite translating source; exact integer placement; zero spin; ambient RedBrick",
		"terminal_contract":"frictionless-boundary-horizon-v2",
		"canonical_405_matched_cases":"NOT_RUN","disposition":"EXPERIMENTAL_DRAFT_HOLD"}))
	quit(0 if failures.is_empty() else 1)
