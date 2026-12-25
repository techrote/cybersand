extends "res://scripts/pixeltanks/pixeltanks_vehicle.gd"

# Two ordinary drive/suspension owners joined by one real limited hinge.
# The host still steps a single flattened Rapier space and native ownership map.
const Segment = preload("res://scripts/pixeltanks/pixeltanks_vehicle.gd")
var _rear: Node2D
var _hinge: PinJoint2D
var _front_anchor := Vector2.ZERO
var _rear_anchor := Vector2.ZERO

func configure(specification: Dictionary, origin: Vector2, space: RID = RID()) -> Error:
	if int(specification.get("section_count", 1)) != 2: return ERR_INVALID_DATA
	var result: Error = super.configure(specification, origin, space)
	if result != OK: return result
	var rear_definition: Dictionary = specification.duplicate(true)
	rear_definition["id"] = str(specification.id) + "_rear"
	rear_definition["name"] = str(specification.name) + " REAR"
	rear_definition["section_count"] = 1
	# Initial ballast stock belongs to the lead section once, like Drop Weight.
	if rear_definition.has("initial_ballast_mass"): rear_definition["initial_ballast_mass"] = 0.0
	rear_definition.erase("initial_ballast_offset_x")
	rear_definition["equipment"] = {"kind": "none"}
	_rear = Segment.new()
	_rear.name = "RearSection"
	add_child(_rear)
	var spacing: float = Vector2(specification.chassis_size).x + float(specification.section_gap)
	result = _rear.configure(rear_definition, origin - Vector2(spacing, 0.0), _space)
	if result != OK:
		shutdown()
		return result
	_rear._coupled_suspension = true
	var rear_chassis: RigidBody2D = _rear.chassis_body()
	var anchor: Vector2 = origin - Vector2(spacing * 0.5, 0.0)
	_front_anchor = _pose(_chassis).affine_inverse() * anchor
	_rear_anchor = _pose(rear_chassis).affine_inverse() * anchor
	_hinge = PinJoint2D.new()
	_hinge.name = "ArticulationHinge"
	_hinge.position = to_local(anchor)
	_hinge.disable_collision = true
	_hinge.softness = 0.002
	_hinge.angular_limit_enabled = true
	_hinge.angular_limit_lower = -float(specification.articulation_limit)
	_hinge.angular_limit_upper = float(specification.articulation_limit)
	add_child(_hinge)
	_hinge.node_a = _hinge.get_path_to(_chassis)
	_hinge.node_b = _hinge.get_path_to(rear_chassis)
	PhysicsServer2D.joint_set_param(_hinge.get_rid(), PhysicsServer2D.JOINT_PARAM_MAX_FORCE, 100000.0)
	for front_body: RigidBody2D in _bodies:
		for rear_body: RigidBody2D in _rear.bodies():
			front_body.add_collision_exception_with(rear_body)
			rear_body.add_collision_exception_with(front_body)
	_rebuild_exclusions()
	_apply_loading(1.0)
	refresh_observation()
	return OK

func bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = super.bodies()
	if is_instance_valid(_rear): result.append_array(_rear.bodies())
	return result

func body_sizes() -> PackedVector2Array:
	var result: PackedVector2Array = super.body_sizes()
	if is_instance_valid(_rear): result.append_array(_rear.body_sizes())
	return result

func collision_rects(part_index: int = 0) -> Array[Dictionary]:
	if part_index < _sizes.size(): return super.collision_rects(part_index)
	if is_instance_valid(_rear): return _rear.collision_rects(part_index - _sizes.size())
	return []

func assembly_bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = super.assembly_bodies()
	if is_instance_valid(_rear):
		for body: RigidBody2D in _rear.assembly_bodies():
			if body not in result: result.append(body)
	return result

func _physical_body_count() -> int:
	var all: Array[RigidBody2D] = bodies()
	for body: RigidBody2D in _equipment_bodies:
		if is_instance_valid(body) and body not in all: all.append(body)
	return all.size()

func _rebuild_exclusions() -> void:
	super._rebuild_exclusions()
	if is_instance_valid(_rear):
		# A rear suspension query must not mistake the other chassis or its
		# equipment for terrain. This does not create a second gravity owner.
		_rear._exclusions.assign(_exclusions)

func register_equipment_bodies(parts: Array[RigidBody2D]) -> void:
	var previous: Array[RigidBody2D] = _equipment_bodies.duplicate()
	super.register_equipment_bodies(parts)
	if not is_instance_valid(_rear): return
	for former: RigidBody2D in previous:
		if is_instance_valid(former) and former not in _equipment_bodies:
			for body: RigidBody2D in _rear.bodies():
				if former != body:
					former.remove_collision_exception_with(body)
					body.remove_collision_exception_with(former)
	for attached: RigidBody2D in _equipment_bodies:
		for body: RigidBody2D in _rear.bodies():
			if attached != body:
				attached.add_collision_exception_with(body)
				body.add_collision_exception_with(attached)
	_rebuild_exclusions()

func advance(input: Dictionary, delta: float, material_probe: Callable = Callable()) -> void:
	var started: int = Time.get_ticks_usec()
	super.advance(input, delta, material_probe)
	if not configured or not is_instance_valid(_rear) or not fault.is_empty(): return
	var rear_input: Dictionary = input.duplicate()
	# Ballast, trim and released payloads belong to the lead section. Loading,
	# drive, braking, ride adjustment, Brace and Kick reach both sections.
	rear_input["ballast"] = false
	rear_input["trim"] = 0.0
	rear_input["drop_weight"] = false
	rear_input["brake"] = brake_latched or bool(input.get("brake", false))
	_rear.tune_slew = tune_slew
	_rear.tune_brake = tune_brake
	_rear.advance(rear_input, delta, material_probe)
	_motor_torque += float(_rear._motor_torque)
	_applied_traction += float(_rear._applied_traction)
	_ray_queries += int(_rear._ray_queries)
	_native_queries += int(_rear._native_queries)
	_surface_frame_samples += int(_rear._surface_frame_samples)
	_surface_height_samples += int(_rear._surface_height_samples)
	if not str(_rear.fault).is_empty(): fault = "rear section: " + str(_rear.fault)
	_last_step_usec = Time.get_ticks_usec() - started

func set_visual_belt(enabled: bool) -> void:
	super.set_visual_belt(enabled)
	if is_instance_valid(_rear): _rear.set_visual_belt(enabled)

func wheel_contacts() -> Array[Dictionary]:
	var result: Array[Dictionary] = super.wheel_contacts()
	for entry: Dictionary in result: entry["section"] = 0
	if is_instance_valid(_rear):
		var rear_contacts: Array[Dictionary] = _rear.wheel_contacts()
		for entry: Dictionary in rear_contacts:
			entry["section"] = 1
			result.append(entry)
	return result

func raycast_contact_rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = super.raycast_contact_rows()
	for row: Dictionary in result: row["section"] = 0
	if is_instance_valid(_rear):
		var rear_rows: Array[Dictionary] = _rear.raycast_contact_rows()
		for row: Dictionary in rear_rows:
			row["section"] = 1
			row["station"] = int(row.station) + _mounts.size()
			row["contact_id"] = int(row.contact_id) + _mounts.size() * 2
			result.append(row)
	return result

func complete_step() -> Dictionary:
	if is_instance_valid(_rear): _rear.complete_step()
	return super.complete_step()

func clear_actions() -> void:
	if is_instance_valid(_rear): _rear.clear_actions()
	super.clear_actions()

func rear_chassis_body() -> RigidBody2D:
	return _rear.chassis_body() if is_instance_valid(_rear) else null

func articulation_observation() -> Dictionary:
	if not is_instance_valid(_rear) or not is_instance_valid(_hinge): return {}
	var front_pose: Transform2D = _pose(_chassis)
	var rear_pose: Transform2D = _pose(_rear.chassis_body())
	var angle: float = wrapf(rear_pose.get_rotation() - front_pose.get_rotation(), -PI, PI)
	return {"angle": angle, "angular_velocity": _omega(_rear.chassis_body()) - _omega(_chassis),
		"limit": float(definition.articulation_limit),
		"anchor_error": (front_pose * _front_anchor).distance_to(rear_pose * _rear_anchor),
		"joint_count": 1, "reaction_load_measured": false,
		"ballast_scope": "lead section", "drive_torque_scope": "configured budget per section"}

func refresh_observation() -> Dictionary:
	var result: Dictionary = super.refresh_observation()
	if result.is_empty() or not is_instance_valid(_rear): return result
	var rear_state: Dictionary = _rear.refresh_observation()
	var front_contacts: int = int(result.get("contact_count", 0))
	var rear_contacts: int = int(rear_state.get("contact_count", 0))
	result["section_count"] = 2
	result["rear_section"] = rear_state
	result["articulation"] = articulation_observation()
	result["joint_count"] = int(result.get("joint_count", 0)) + int(rear_state.get("joint_count", 0)) + (1 if is_instance_valid(_hinge) else 0)
	result["contact_count"] = front_contacts + rear_contacts
	result["native_contact_query_limit"] = int(result.get("native_contact_query_limit",0)) + int(rear_state.get("native_contact_query_limit",0))
	result["contact_observation_valid"] = bool(result.get("contact_observation_valid",false)) and bool(rear_state.get("contact_observation_valid",false))
	result["slip_ratio"] = (float(result.get("slip_ratio", 0.0)) * front_contacts + float(rear_state.get("slip_ratio", 0.0)) * rear_contacts) / float(maxi(1, front_contacts + rear_contacts))
	result["normal_load_estimate"] = float(result.get("normal_load_estimate", 0.0)) + float(rear_state.get("normal_load_estimate", 0.0))
	result["wheels"] = wheel_contacts()
	if _raycast_track != null:
		var front_track: Dictionary = result.track_lab
		var rear_track: Dictionary = rear_state.track_lab
		var combined: Dictionary = front_track.duplicate(true)
		combined["model"] = "raycast_articulated"
		combined["sections"] = [front_track, rear_track]
		for key: String in ["ray_count", "contact_stations", "footprint_rows", "normal_rejections", "suspension_saturated", "suspension_actuator_stalled"]:
			combined[key] = int(front_track.get(key, 0)) + int(rear_track.get(key, 0))
		for key: String in ["normal_load", "traction_applied", "traction_absolute", "drive_power_bound_used", "brake_power_bound_used", "maximum_brake_force", "maximum_brake_power", "suspension_actuator_work", "suspension_absorbed_work", "suspension_actuator_power"]:
			combined[key] = float(front_track.get(key, 0.0)) + float(rear_track.get(key, 0.0))
		combined["maximum_slip"] = maxf(float(front_track.get("maximum_slip", 0.0)), float(rear_track.get("maximum_slip", 0.0)))
		combined["suspension_rest"] = Array(front_track.get("suspension_rest", [])).duplicate()
		combined.suspension_rest.append_array(rear_track.get("suspension_rest", []))
		combined["section_local_mass"] = [_locomotion_mass(), _rear._locomotion_mass()]
		result["track_lab"] = combined
	var mass_sum: float = 0.0
	var weighted_center := Vector2.ZERO
	for body: RigidBody2D in assembly_bodies():
		weighted_center += (_pose(body) * body.center_of_mass) * body.mass
		mass_sum += body.mass
	result["assembly_center_of_mass"] = weighted_center / maxf(0.001, mass_sum)
	result["measurement_notes"] = str(result.measurement_notes) + "; lead-section chassis fields; assembly COM is mass-weighted current pose"
	_observation = result
	return _observation.duplicate(true)

# Both sections must accept the same live command. Restoration still
# honours each section separately for older asymmetric continuations.
func accepts_track_strength(value: float) -> bool:
	return super.accepts_track_strength(value) and is_instance_valid(_rear) and _rear.accepts_track_strength(value)

func set_approach_run(value: float) -> bool:
	return super.set_approach_run(value) and _rear.set_approach_run(value)

func set_traction_control(value: float) -> bool:
	return super.set_traction_control(value) and _rear.set_traction_control(value)

func capture_state() -> Dictionary:
	var result: Dictionary = super.capture_state()
	result["articulation_schema"] = 1
	result["rear_section"] = _rear.capture_state() if is_instance_valid(_rear) else {}
	return result

func can_restore_state(value: Dictionary) -> bool:
	if not super.can_restore_state(value) or value.get("articulation_schema") != 1:
		return false
	if not is_instance_valid(_rear) or not value.get("rear_section") is Dictionary:
		return false
	return _rear.can_restore_state(value.rear_section)

func restore_state(value: Dictionary) -> bool:
	# Both complete sections are validated before any pose or mass changes.
	if not can_restore_state(value): return false
	if not super.restore_state(value): return false
	if not _rear.restore_state(value.rear_section): return false
	_rebuild_exclusions()
	clear_actions()
	refresh_observation()
	return true

func shutdown() -> void:
	clear_actions()
	var none: Array[RigidBody2D] = []
	register_equipment_bodies(none)
	if is_instance_valid(_hinge): _hinge.free()
	_hinge = null
	if is_instance_valid(_rear):
		_rear.shutdown()
		_rear.free()
	_rear = null
	super.shutdown()

func _draw() -> void:
	super._draw()
	if not configured or not is_instance_valid(_rear) or not is_instance_valid(_hinge): return
	var local_from_world: Transform2D = global_transform.affine_inverse()
	var front_pose: Transform2D = _pose(_chassis)
	var rear_pose: Transform2D = _pose(_rear.chassis_body())
	var front_point: Vector2 = local_from_world * (front_pose * _front_anchor)
	var rear_point: Vector2 = local_from_world * (rear_pose * _rear_anchor)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_line(local_from_world * front_pose.origin, front_point, Color(0.21, 0.24, 0.19), 3.0)
	draw_line(local_from_world * rear_pose.origin, rear_point, Color(0.21, 0.24, 0.19), 3.0)
	draw_circle((front_point + rear_point) * 0.5, 2.0, Color(0.82, 0.86, 0.52))
