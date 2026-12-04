extends "res://tests/test_object_shard_m5_micro_material.gd"


func body_com(physical: Dictionary) -> Vector2:
	var pose: Array = Array(physical.pose)
	var centre: Array = Array(physical.com)
	return Transform2D(float(pose[2]),Vector2(float(pose[0]),float(pose[1]))) * Vector2(float(centre[0]),float(centre[1]))


func body_velocity(physical: Dictionary) -> Vector2:
	var pose: Array = Array(physical.pose)
	return Vector2(float(pose[3]),float(pose[4]))


func frozen_source_readback(owner: RefCounted, id: int) -> Dictionary:
	var node: RigidBody2D = owner._material_bodies[id].node
	var rid: RID = node.get_rid()
	var pose: Transform2D = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var angular: float = float(PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))
	var com: Vector2 = PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS)
	return {"resource":str(rid.get_id()),"space":str(PhysicsServer2D.body_get_space(rid).get_id()),
		"mode":PhysicsServer2D.body_get_mode(rid),"layer":PhysicsServer2D.body_get_collision_layer(rid),
		"mask":PhysicsServer2D.body_get_collision_mask(rid),"node_freeze":node.freeze,
		"pose":[pose.origin.x,pose.origin.y,pose.get_rotation(),velocity.x,velocity.y,angular],
		"node_pose":[node.position.x,node.position.y,node.rotation],
		"mass":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_MASS),
		"inertia":PhysicsServer2D.body_get_param(rid,PhysicsServer2D.BODY_PARAM_INERTIA),
		"com":[com.x,com.y],"shape_count":PhysicsServer2D.body_get_shape_count(rid)}



func inherited_specimen() -> void:
	var value: Dictionary = fixture(16,1,156.0)
	var owner: RefCounted = value.owner
	if not value.valid:
		close(value)
		return
	var id: int = int(owner.roster_status().body_ids[0])
	var commanded: Array[Dictionary] = [{"kind":"impulse","body_id":id,
		"impulse":Vector2(900.0,0.0),"torque":200.0}]
	var moved: Dictionary = owner.run_material_interval(4,commanded)
	if not check(moved.get("accepted",false),"actual sole-owner source impulse and completed motion"):
		records.append({"case_id":"M5-supp-micro-inherited-motion-001","failure":moved})
		close(value)
		return
	var source: Dictionary = owner._find_material(id)
	var width: int = int(source.width)
	var bridge: int = (int(source.height) / 2) * width + width / 2
	check(owner.request_material_action(id,bridge,"erase").get("ok",false),
		"actual structural severance after completed translating and rotating motion")
	if not check(owner.synchronize_population(false).get("accepted",false),"actual moving cut geometry installed"):
		close(value)
		return
	var initial: Dictionary = complete_inventory(owner)
	check(census(owner) == 303,"one actual authored bridge debit")
	var before_tick: int = value.world.get_tick_index()
	var transfer: Dictionary = owner.request_m5_microfragment(id)
	if not check(transfer.get("accepted",false),"actual moving and rotating parent micro transfer"):
		records.append({"case_id":"M5-supp-micro-inherited-motion-001","failure":transfer,
			"status":owner.m5_status(),"native":value.world.mechanical_interval_status(),
			"actual_frozen":frozen_source_readback(owner,id)})
		close(value)
		return
	transfer = transfer.duplicate(true)
	var actual: Dictionary = actual_micro(owner)
	if not check(not actual.is_empty(),"independent actual inherited micro state"):
		close_micro(value,"M5-supp-micro-inherited-motion-001")
		return
	var before: Dictionary = transfer.physical_before
	# Geometry acknowledgement observes a genuinely stopped resource. The
	# momentum oracle instead reads the actual reactivated retained parent.
	var retained: Dictionary = frozen_source_readback(owner,id)
	check(int(retained.mode) == PhysicsServer2D.BODY_MODE_RIGID
		and int(retained.space) == value.view.world_2d.space.get_id()
		and int(retained.layer) == 1 and int(retained.mask) == 1,
		"actual retained parent reactivated in the same space")
	var parent_velocity: Vector2 = body_velocity(before)
	var parent_omega: float = float(before.pose[5])
	var origin_com: Vector2 = body_com(before)
	var offset: Vector2 = Vector2(actual.world_com) - origin_com
	var expected: Vector2 = parent_velocity + Vector2(-parent_omega * offset.y,parent_omega * offset.x)
	var velocity_residual: float = (Vector2(actual.velocity) - expected).length()
	var angular_residual: float = absf(float(actual.angular_velocity) - parent_omega)
	check(parent_velocity.length() > 1.0 and absf(parent_omega) > 0.1,
		"actual completed source has nonzero translation and rotation")
	check(velocity_residual <= 0.0001 and angular_residual <= 0.00001,
		"actual inherited COM-point velocity and intrinsic angular velocity")
	var linear_before: Vector2 = float(before.mass) * parent_velocity
	var linear_after: Vector2 = float(retained.mass) * body_velocity(retained) + float(actual.mass) * Vector2(actual.velocity)
	var angular_before: float = float(before.inertia) * parent_omega
	var angular_after: float = float(retained.inertia) * float(retained.pose[5]) + float(actual.inertia) * float(actual.angular_velocity)
	angular_after += (body_com(retained) - origin_com).cross(float(retained.mass) * body_velocity(retained))
	angular_after += offset.cross(float(actual.mass) * Vector2(actual.velocity))
	var energy_before: float = 0.5 * float(before.mass) * parent_velocity.length_squared() + 0.5 * float(before.inertia) * parent_omega * parent_omega
	var energy_after: float = 0.5 * float(retained.mass) * body_velocity(retained).length_squared() + 0.5 * float(retained.inertia) * float(retained.pose[5]) * float(retained.pose[5])
	energy_after += 0.5 * float(actual.mass) * Vector2(actual.velocity).length_squared() + 0.5 * float(actual.inertia) * float(actual.angular_velocity) * float(actual.angular_velocity)
	var linear_error: float = (linear_after - linear_before).length()
	var angular_error: float = absf(angular_after - angular_before)
	var energy_error: float = absf(energy_after - energy_before)
	check(linear_error <= 0.00001 * (1.0 + linear_before.length()),"actual initial represented linear momentum")
	check(angular_error <= 0.00001 * (1.0 + absf(angular_before)),"actual initial total angular momentum")
	check(energy_error <= 0.00001 * (1.0 + energy_before),"actual initial kinetic energy under common unit-square policy")
	exact_source_partition(transfer,"inherited-motion")
	check(value.world.get_tick_index() == before_tick,"moving transfer consumes no semantic time")
	check(complete_inventory(owner).complete_material_counts == initial.complete_material_counts,
		"moving transfer exact complete per-material inventory")
	var continued: int = 0
	for index: int in range(12):
		var step: Dictionary = owner.run_material_interval(4)
		if not check(step.get("accepted",false),"continuing inherited compact and full-body motion"):
			records.append({"case_id":"inherited-continuation-failure","interval":index,"result":step,"status":owner.m5_status()})
			break
		continued += 1
	check(census(owner) == 303 and continued == 12,"continued exact moving-source custody")
	records.append({"case_id":"M5-supp-micro-inherited-motion-001","transfer":transfer,
		"actual_micro_initial":numeric_actual(actual),"actual_retained_parent_after_activation":retained,
		"expected_micro_velocity":[expected.x,expected.y],
		"velocity_residual":velocity_residual,"angular_velocity_residual":angular_residual,
		"linear_momentum_residual":linear_error,"angular_momentum_residual":angular_error,"kinetic_energy_residual":energy_error,
		"initial_kinetic_energy":energy_before,"completed_intervals":continued,"final":owner.m5_status(),
		"mass_policy":"unit occupied square; quantities are gameplay units, not calibrated SI"})
	close_micro(value,"M5-supp-micro-inherited-motion-001")


func run() -> void:
	inherited_specimen()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"moving owner lease retired")
	print("M5_MICRO_INHERITANCE_RESULT ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"scope":"actual completed translating and rotating parent; exact compact material transfer; Draft/HOLD"}))
	quit(0 if failures.is_empty() else 1)
