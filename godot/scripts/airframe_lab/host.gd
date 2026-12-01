extends Node2D
## Native values own matter. This main-thread adapter owns a bounded Rapier cohort.
signal state_changed
const Visual = preload("res://scripts/airframe_lab/airframe_visual.gd")
const Gear = preload("res://scripts/airframe_lab/gear_fixture.gd")
const Codec = preload("res://scripts/airframe_lab/session_codec.gd")
const ORIGIN := Vector2(108.0, 57.0)
const GROUND_Y := 137.0
const GRAVITY := 180.0
var native: RefCounted
var parent_body: RigidBody2D
var fragments: Dictionary = {}
var gear: Node2D
var structure: Dictionary = {}
var aero: Dictionary = {}
var last_result: Dictionary = {}
var source_motions: Dictionary = {}
var parcel_placements: Dictionary = {}
var quiet_steps: Dictionary = {}
var generation := 0
var running := false
var forces_enabled := true
var water_enabled := false
var pressure := 1.0
var control := 0.0
var trim_thrust := 0.0
var trim_torque := 0.0
var overlay := "material"
var damage_microseconds := 0
var physics_microseconds := 0.0
var steps := 0
var last_forces: Dictionary = {}
var _impact_cooldown: Dictionary = {}
var _body_activity: Dictionary = {}
var _barrier := 0
var _admitted := false
var _pending_damage := ""
var _pending_point := Vector2(INF, INF)
var _pending_impact: Dictionary = {}
var _last_speed := 0.0
var _ground: StaticBody2D

func _ready() -> void:
	if not ClassDB.class_exists(&"CyberAirframeLab"):
		last_result = {"accepted": false, "reason": "source_matched_native_extension_missing"}
		return
	_ground = StaticBody2D.new()
	_ground.name = "Ground"
	_ground.collision_layer = 1
	_ground.collision_mask = 6
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(1200, 20)
	collider.shape = shape
	collider.position = Vector2(100, GROUND_Y + 10)
	_ground.add_child(collider)
	add_child(_ground)
	reset(0)

func _exit_tree() -> void:
	_clear_physics()

func _default_motion() -> Dictionary:
	return {"position": ORIGIN, "angle": 0.0, "velocity": Vector2.ZERO, "angular_velocity": 0.0, "com": Vector2.ZERO}

func _motion(body: RigidBody2D) -> Dictionary:
	if not is_instance_valid(body):
		return {}
	if body.freeze and body.has_meta("intended_motion"):
		return body.get_meta("intended_motion").duplicate(true)
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	return {"position": pose.origin, "angle": pose.get_rotation(),
		"velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity": PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"com": body.center_of_mass}

func _at_com(motion: Dictionary, next_com: Vector2) -> Dictionary:
	var next := motion.duplicate(true)
	var offset: Vector2 = (next_com - Vector2(motion.com)).rotated(float(motion.angle))
	next.velocity = Vector2(motion.velocity) + Vector2(-offset.y, offset.x) * float(motion.angular_velocity)
	next.com = next_com
	return next

func _make_body(props: Dictionary, rects: Array, motion: Dictionary, fragment_id: int, source: Dictionary) -> RigidBody2D:
	if int(props.get("cells", 0)) <= 0 or float(props.get("mass", 0.0)) < 0.00002 or float(props.get("inertia", 0.0)) < 0.00002:
		return null
	if rects.is_empty() or rects.size() > 128:
		return null
	var body := RigidBody2D.new()
	body.name = "Airframe" if fragment_id == 0 else "Fragment_%d" % fragment_id
	body.freeze = true
	body.collision_layer = 0
	body.collision_mask = 0
	body.mass = float(props.mass)
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector2(props.center_of_mass)
	body.inertia = float(props.inertia)
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.contact_monitor = true
	body.max_contacts_reported = 16
	body.can_sleep = false
	var next := _at_com(motion, body.center_of_mass)
	if Codec.encode_motion(next).is_empty():
		body.free()
		return null
	body.transform = global_transform.affine_inverse() * Transform2D(float(next.angle), Vector2(next.position))
	body.set_meta("intended_motion", next)
	body.set_meta("initial_velocity", next.velocity)
	body.set_meta("initial_omega", next.angular_velocity)
	body.set_meta("area_cells", int(props.cells))
	var local_bounds := Rect2()
	var has_bounds: bool = false
	for rect: Rect2i in rects:
		var box := Rect2(Vector2(rect.position) - Vector2(source.width, source.height) * 0.5, Vector2(rect.size))
		local_bounds = local_bounds.merge(box) if has_bounds else box
		has_bounds = true
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(rect.size)
		collider.shape = shape
		collider.position = Vector2(rect.position) + Vector2(rect.size) * 0.5 - Vector2(source.width, source.height) * 0.5
		body.add_child(collider)
	body.set_meta("local_bounds", local_bounds)
	var visual := Visual.new()
	visual.name = "Matter"
	visual.overlay = overlay
	visual.configure(source, fragment_id)
	body.add_child(visual)
	add_child(body)
	body.linear_velocity = next.velocity
	body.angular_velocity = next.angular_velocity
	return body

func _activate(body: RigidBody2D) -> void:
	body.collision_layer = 2
	body.collision_mask = 1

func _freeze(body: RigidBody2D) -> void:
	body.constant_force = Vector2.ZERO
	body.constant_torque = 0.0
	if body.freeze:
		return
	body.set_meta("intended_motion", _motion(body))
	body.freeze = true

func _synchronize_mass(body: RigidBody2D) -> bool:
	# Narrow retained-addon adaptation: v0.35.2 / 172c66f5a88bf1164c2b8cf2d775ed889edefd75.
	# Its all-custom mass path can skip the pending flag. Mark automatic inertia,
	# restore the authored value, then flush that pending update with zero impulse.
	# No solver step or pose/velocity change is introduced. First-impulse tests
	# independently measure the physical matrix rather than trusting getters.
	var rid: RID = body.get_rid()
	if PhysicsServer2D.body_get_mode(rid) != PhysicsServer2D.BODY_MODE_RIGID:
		return false
	if not is_finite(body.mass) or body.mass <= 0.0 or not is_finite(body.inertia) or body.inertia <= 0.0:
		return false
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_MASS, body.mass)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_CENTER_OF_MASS, body.center_of_mass)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, 0.0)
	PhysicsServer2D.body_set_param(rid, PhysicsServer2D.BODY_PARAM_INERTIA, body.inertia)
	PhysicsServer2D.body_apply_central_impulse(rid, Vector2.ZERO)
	var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(rid)
	return direct != null and is_finite(direct.inverse_mass) and is_finite(direct.inverse_inertia) \
		and absf(direct.inverse_mass * body.mass - 1.0) < 0.00001 \
		and absf(direct.inverse_inertia * body.inertia - 1.0) < 0.00001

func _thaw(body: RigidBody2D) -> bool:
	if not body.freeze:
		return true
	var motion: Dictionary = body.get_meta("intended_motion", _motion(body))
	body.freeze = false
	if not _synchronize_mass(body):
		body.freeze = true
		return false
	body.linear_velocity = motion.velocity
	body.angular_velocity = motion.angular_velocity
	body.sleeping = false
	return true

func _all_bodies() -> Array[RigidBody2D]:
	var result: Array[RigidBody2D] = []
	if is_instance_valid(parent_body):
		result.append(parent_body)
	for body: RigidBody2D in fragments.values():
		if is_instance_valid(body):
			result.append(body)
	if is_instance_valid(gear):
		for wheel: RigidBody2D in gear.wheels():
			if is_instance_valid(wheel):
				result.append(wheel)
	return result

func _retire(body: RigidBody2D) -> void:
	if is_instance_valid(body):
		body.collision_layer = 0
		body.collision_mask = 0
		body.freeze = true
		body.free()

func _clear_physics() -> void:
	if is_instance_valid(gear):
		gear.close()
		gear.free()
	gear = null
	_retire(parent_body)
	parent_body = null
	for body: RigidBody2D in fragments.values():
		_retire(body)
	fragments.clear()

func set_running(value: bool) -> void:
	running = value
	if not value:
		for body: RigidBody2D in _all_bodies():
			_freeze(body)
		_admitted = false
	elif _barrier == 0:
		_admit_cohort()
	state_changed.emit()

func _admit_cohort() -> bool:
	for body: RigidBody2D in _all_bodies():
		if not _thaw(body):
			for rollback: RigidBody2D in _all_bodies():
				_freeze(rollback)
			running = false
			_admitted = false
			last_result = {"accepted": false, "reason": "physical_mass_synchronization_refused"}
			return false
	_admitted = true
	return true


func _capture_motions() -> Dictionary:
	var result: Dictionary = source_motions.duplicate(true)
	if is_instance_valid(parent_body):
		result[0] = _motion(parent_body)
	for id: int in fragments:
		if is_instance_valid(fragments[id]):
			result[id] = _motion(fragments[id])
	return result

func _seal_parcels(snapshot: Dictionary, motions: Dictionary, previous: Dictionary) -> Dictionary:
	var sealed: Dictionary = {}
	for parcel: Dictionary in snapshot.pending_debris:
		var serial: int = int(parcel.serial)
		if previous.has(serial):
			var retained: Dictionary = previous[serial]
			if not retained.get("position") is Vector2 or not retained.get("velocity") is Vector2 \
				or not _bounded_vector(Vector2(retained.position), Codec.MAX_POSITION) \
				or not _bounded_vector(Vector2(retained.velocity), Codec.MAX_VELOCITY):
				return {"accepted": false, "reason": "invalid_retained_parcel_placement"}
			sealed[serial] = retained.duplicate(true)
			continue
		var source_id: int = int(parcel.source_fragment_id)
		if not motions.has(source_id):
			return {"accepted": false, "reason": "missing_source_pose_for_parcel_%d" % serial}
		var motion: Dictionary = motions[source_id]
		if Codec.encode_motion(motion).is_empty() or not motion.get("com") is Vector2:
			return {"accepted": false, "reason": "invalid_source_motion_for_parcel"}
		var center: Vector2 = Vector2(parcel.center)
		var offset: Vector2 = (center - Vector2(motion.com)).rotated(float(motion.angle))
		sealed[serial] = {
			"position": Vector2(motion.position) + center.rotated(float(motion.angle)),
			"velocity": Vector2(motion.velocity) + Vector2(-offset.y, offset.x) * float(motion.angular_velocity)}
		if not _bounded_vector(sealed[serial].position, Codec.MAX_POSITION) \
			or not _bounded_vector(sealed[serial].velocity, Codec.MAX_VELOCITY):
			return {"accepted": false, "reason": "derived_parcel_placement_outside_persistence_bounds"}
	return {"accepted": true, "placements": sealed}

func _bounded_vector(value: Vector2, limit: float) -> bool:
	return value.is_finite() and absf(value.x) <= limit and absf(value.y) <= limit

func _discard_stage(stage: Dictionary) -> void:
	var staged_gear: Node2D = stage.get("gear")
	if is_instance_valid(staged_gear):
		staged_gear.close()
		staged_gear.free()
	for body: RigidBody2D in stage.get("allocated", []):
		_retire(body)

func _stage_refusal(stage: Dictionary, reason: String) -> Dictionary:
	_discard_stage(stage)
	return {"accepted": false, "reason": reason}

func _reserve_cohort(candidate: RefCounted, motions: Dictionary, previous_parcels: Dictionary,
		gear_state: Dictionary, promote: bool) -> Dictionary:
	var stage := {"accepted": false, "native": candidate, "parent": null, "fragments": {},
		"allocated": [], "gear": null, "motions": motions.duplicate(true)}
	if not is_inside_tree() or absf(global_transform.x.length() - 1.0) > 0.000001 \
		or absf(global_transform.y.length() - 1.0) > 0.000001 \
		or absf(global_transform.x.dot(global_transform.y)) > 0.000001 or global_transform.determinant() <= 0.0:
		return _stage_refusal(stage, "host_requires_unscaled_physics_world_transform")
	var before: Dictionary = candidate.snapshot()
	if not bool(before.get("accepted", false)):
		return _stage_refusal(stage, "native_candidate_snapshot_refused")
	var plan: Dictionary = {}
	if promote:
		plan = candidate.prepare_breakup(false)
		if not bool(plan.get("accepted", false)):
			return _stage_refusal(stage, "breakup_plan:" + str(plan.get("reason", "refused")))
	var parent_props: Dictionary = plan.parent_after if promote else before.properties
	var parent_rects: Array = plan.parent_rectangles if promote else before.rectangles
	var collider_slots: int = 0
	if int(parent_props.cells) > 0:
		if not motions.has(0):
			return _stage_refusal(stage, "missing_parent_motion")
		stage.parent = _make_body(parent_props, parent_rects, motions[0], 0, before)
		if not is_instance_valid(stage.parent):
			return _stage_refusal(stage, "parent_physical_capacity_or_inertia")
		stage.allocated.append(stage.parent)
		collider_slots += parent_rects.size()
	for fragment: Dictionary in before.fragments:
		if not bool(fragment.get("coherent", false)):
			return _stage_refusal(stage, "saved_fragment_has_disconnected_islands")
		var id: int = int(fragment.id)
		if not motions.has(id):
			return _stage_refusal(stage, "missing_live_fragment_motion_%d" % id)
		var body: RigidBody2D = _make_body(fragment, fragment.rectangles, motions[id], id, before)
		if body == null:
			return _stage_refusal(stage, "fragment_physical_capacity_or_inertia")
		stage.allocated.append(body)
		stage.fragments[id] = body
		collider_slots += fragment.rectangles.size()
	var new_fragments: Array[RigidBody2D] = []
	if promote:
		for fragment: Dictionary in plan.fragments:
			if not motions.has(0):
				return _stage_refusal(stage, "missing_detachment_source_motion")
			var body: RigidBody2D = _make_body(fragment, fragment.rectangles, motions[0], -1, before)
			if body == null:
				return _stage_refusal(stage, "new_fragment_physical_reservation")
			stage.allocated.append(body)
			new_fragments.append(body)
			collider_slots += fragment.rectangles.size()
	if collider_slots > 128 or stage.fragments.size() + new_fragments.size() > 8:
		return _stage_refusal(stage, "cohort_physical_capacity")
	if promote:
		var outbox_reservation: Array = []
		outbox_reservation.resize(int(plan.required_debris))
		var committed: Dictionary = candidate.commit_breakup(int(plan.generation), new_fragments.size(),
			collider_slots, outbox_reservation.size(), true)
		if not bool(committed.get("accepted", false)):
			return _stage_refusal(stage, "breakup_commit:" + str(committed.get("reason", "refused")))
		var created: Array = committed.get("created_fragments", [])
		if created.size() != new_fragments.size():
			return _stage_refusal(stage, "fragment_commit_identity_roster")
		for index: int in range(created.size()):
			var id: int = int(created[index])
			if stage.fragments.has(id):
				return _stage_refusal(stage, "duplicate_fragment_identity")
			stage.fragments[id] = new_fragments[index]
			new_fragments[index].name = "Fragment_%d" % id
	var final_snapshot: Dictionary = candidate.snapshot()
	var sealed: Dictionary = _seal_parcels(final_snapshot, motions, previous_parcels)
	if not bool(sealed.get("accepted", false)):
		return _stage_refusal(stage, str(sealed.reason))
	stage.parcels = sealed.placements
	stage.structure = final_snapshot
	stage.aero = candidate.aerodynamic_state()
	if not bool(stage.aero.get("accepted", false)):
		return _stage_refusal(stage, "native_aerodynamic_candidate_refused")
	if not gear_state.is_empty():
		if not is_instance_valid(stage.parent):
			return _stage_refusal(stage, "gear_requires_surviving_chassis")
		var staged_gear := Gear.new()
		add_child(staged_gear)
		stage.gear = staged_gear
		if not staged_gear.reconstruct(stage.parent, generation + 1, gear_state):
			return _stage_refusal(stage, "gear_candidate:" + str(staged_gear.fault))
		for wheel: RigidBody2D in staged_gear.wheels():
			_freeze(wheel)
			wheel.collision_layer = 0
			wheel.collision_mask = 0
	if is_instance_valid(stage.parent):
		stage.parent.get_node("Matter").configure(final_snapshot, 0)
	for id: int in stage.fragments:
		stage.fragments[id].get_node("Matter").configure(final_snapshot, id)
	# Qualify every replacement against the actual solver matrix before retiring
	# any old owner. Masks remain zero and no solver step occurs during this fence.
	var qualified: Array = stage.allocated.duplicate()
	if is_instance_valid(stage.gear):
		qualified.append_array(stage.gear.wheels())
	for body: RigidBody2D in qualified:
		if not _thaw(body):
			return _stage_refusal(stage, "provisional_physical_mass_synchronization_refused")
		_freeze(body)
	stage.accepted = true
	stage.reason = "cohort_reserved"
	stage.collider_slots = collider_slots
	return stage


func _adopt(stage: Dictionary, keep_running: bool) -> void:
	# No simulation step occurs between releasing old ownership and publishing
	# this fully reserved native/physical cohort.
	_clear_physics()
	native = stage.native
	parent_body = stage.parent
	fragments = stage.fragments
	gear = stage.gear
	structure = stage.structure
	aero = stage.aero
	source_motions = stage.motions
	parcel_placements = stage.parcels
	generation += 1
	quiet_steps.clear()
	for body: RigidBody2D in _all_bodies():
		_activate(body)
	if is_instance_valid(gear):
		for wheel: RigidBody2D in gear.wheels():
			wheel.collision_layer = 4
	running = keep_running
	_admitted = false
	_barrier = 2
	last_result = {"accepted": true, "reason": "native_and_physical_cohort_adopted",
		"physical_bodies": _all_bodies().size(), "airframe_colliders": stage.collider_slots}
	state_changed.emit()
	queue_redraw()

func _clone_native() -> RefCounted:
	if native == null:
		return null
	var candidate: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	var restored: Dictionary = candidate.restore_state(native.save_state())
	if not bool(restored.get("accepted", false)):
		last_result = restored
		return null
	return candidate

func reset(fixture: int = 0) -> bool:
	if not ClassDB.class_exists(&"CyberAirframeLab"):
		last_result = {"accepted": false, "reason": "source_matched_native_extension_missing"}
		return false
	var candidate: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	var configured: Dictionary = candidate.configure(fixture)
	if not bool(configured.get("accepted", false)):
		last_result = configured
		return false
	var stage: Dictionary = _reserve_cohort(candidate, {0: _default_motion()}, {}, {}, false)
	if not bool(stage.get("accepted", false)):
		last_result = stage
		return false
	var unit: Dictionary = candidate.forces(1.0, 0.0)
	if not bool(unit.get("accepted", false)) or Vector2(unit.lift).y >= -0.000001:
		_discard_stage(stage)
		last_result = {"accepted": false, "reason": "fixture_has_no_neutral_trim_lift"}
		return false
	var next_pressure: float = float(stage.structure.properties.mass) * GRAVITY / -Vector2(unit.lift).y
	var trimmed: Dictionary = candidate.forces(next_pressure, 0.0)
	if not bool(trimmed.get("accepted", false)):
		_discard_stage(stage)
		last_result = trimmed
		return false
	_adopt(stage, false)
	pressure = next_pressure
	trim_thrust = -Vector2(trimmed.force).x
	trim_torque = -float(trimmed.torque)
	control = 0.0
	forces_enabled = true
	water_enabled = false
	steps = 0
	damage_microseconds = 0
	last_forces = {}
	_last_speed = 0.0
	_impact_cooldown.clear()
	_body_activity.clear()
	_pending_damage = ""
	_pending_point = Vector2(INF, INF)
	_pending_impact = {}
	state_changed.emit()
	return true

func request_damage(scenario: String) -> void:
	if scenario.length() > 64:
		last_result = {"accepted": false, "reason": "damage_scenario_length"}
		return
	_pending_damage = scenario
	_pending_point = Vector2(INF, INF)
	_pending_impact = {}

func request_puncture(global_point: Vector2) -> void:
	if not is_instance_valid(parent_body) or not global_point.is_finite():
		return
	var motion: Dictionary = _motion(parent_body)
	var local_point: Vector2 = (global_point - Vector2(motion.position)).rotated(-float(motion.angle))
	_pending_point = local_point + Vector2(float(structure.width), float(structure.height)) * 0.5
	_pending_damage = ""
	_pending_impact = {}

func request_impact(local_point: Vector2, normal_impulse: float, radius: float = 3.0,
		fragment_id: int = 0, water: bool = false) -> void:
	if not local_point.is_finite() or not is_finite(normal_impulse) or normal_impulse < 0.0 \
		or not is_finite(radius) or radius <= 0.0 or radius > 64.0:
		last_result = {"accepted": false, "reason": "invalid_impact_input"}
		return
	_pending_impact = {"generation": generation, "point": local_point, "impulse": normal_impulse,
		"radius": radius, "fragment": fragment_id, "water": water}
	_pending_damage = ""
	_pending_point = Vector2(INF, INF)

func _apply_pending_damage() -> void:
	var started: int = Time.get_ticks_usec()
	var command: String = _pending_damage
	var point: Vector2 = _pending_point
	var impact: Dictionary = _pending_impact.duplicate(true)
	_pending_damage = ""
	_pending_point = Vector2(INF, INF)
	_pending_impact = {}
	if not impact.is_empty() and int(impact.generation) != generation:
		last_result = {"accepted": false, "reason": "stale_impact_generation"}
		return
	var motions: Dictionary = _capture_motions()
	var gear_state: Dictionary = gear.export_state() if is_instance_valid(gear) else {}
	var candidate: RefCounted = _clone_native()
	if candidate == null:
		return
	var edited: Dictionary
	if point.is_finite():
		edited = candidate.damage_disc(point, 1.6)
	elif not impact.is_empty():
		edited = candidate.impact(impact.point, float(impact.impulse), float(impact.radius),
			int(impact.fragment), bool(impact.water))
	else:
		edited = candidate.damage_scenario(command)
	if not bool(edited.get("accepted", false)):
		last_result = edited
		damage_microseconds = Time.get_ticks_usec() - started
		state_changed.emit()
		return
	if candidate.snapshot().signature == structure.signature:
		last_result = edited
		damage_microseconds = Time.get_ticks_usec() - started
		state_changed.emit()
		return
	var repaired: Dictionary = candidate.repair_fragments()
	if not bool(repaired.get("accepted", false)):
		last_result = repaired
		return
	var stage: Dictionary = _reserve_cohort(candidate, motions, parcel_placements, gear_state, true)
	if not bool(stage.get("accepted", false)):
		last_result = stage
		damage_microseconds = Time.get_ticks_usec() - started
		state_changed.emit()
		return
	var was_running: bool = running
	_adopt(stage, was_running)
	damage_microseconds = Time.get_ticks_usec() - started
	last_result["damage_changed_cells"] = edited.get("changed_cells", 0)
	state_changed.emit()


func _matter_bodies() -> Dictionary:
	var bodies: Dictionary = fragments.duplicate()
	if is_instance_valid(parent_body):
		bodies[0] = parent_body
	return bodies

func _observe_contacts() -> void:
	var largest: float = 0.0
	var selected: Dictionary = {}
	for id: int in _matter_bodies():
		var body: RigidBody2D = parent_body if id == 0 else fragments[id]
		var motion: Dictionary = _motion(body)
		var speed: float = Vector2(motion.velocity).length()
		var spin: float = absf(float(motion.angular_velocity))
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		var supported: bool = direct != null and direct.get_contact_count() > 0
		if id != 0:
			quiet_steps[id] = mini(int(quiet_steps.get(id, 0)) + 1, 1000000000) \
				if supported and speed <= 0.5 and spin <= 0.1 else 0
		if direct != null and float(_body_activity.get(id, 0.0)) > 10.0 \
			and steps - int(_impact_cooldown.get(id, -100000)) >= 12:
			for contact: int in range(direct.get_contact_count()):
				var impulse: float = direct.get_contact_impulse(contact).length()
				if impulse > maxf(60.0, body.mass * 2.0) and impulse > largest:
					# Godot calls this "local" contact, but the point is in
					# world coordinates. Transform it into original airframe
					# coordinates before passing the native bounded edit.
					var world_point: Vector2 = direct.get_contact_local_position(contact)
					var local_point: Vector2 = (world_point - Vector2(motion.position)).rotated(-float(motion.angle))
					selected = {"generation": generation, "point": local_point, "impulse": impulse,
						"radius": 3.0, "fragment": id, "water": false}
					largest = impulse
		_body_activity[id] = speed + spin * 24.0
		if id == 0:
			_last_speed = speed
	if not selected.is_empty() and _pending_damage.is_empty() and not _pending_point.is_finite():
		_pending_impact = selected
		_impact_cooldown[int(selected.fragment)] = steps

func _propulsion_scale() -> float:
	for region: Dictionary in structure.regions:
		if int(region.kind) == 4 and int(region.initial_cells) > 0:
			return float(aero.propulsion_fraction)
	# A glider has no fictitious engine. Its neutral fixed-flow experiment
	# uses an external horizontal balance, analogous to the imposed flow.
	return 1.0

func _apply_water_proxy() -> void:
	for id: int in _matter_bodies():
		var body: RigidBody2D = parent_body if id == 0 else fragments[id]
		var motion: Dictionary = _motion(body)
		var minimum_y: float = INF
		var maximum_y: float = -INF
		var mass_cells: int = int(body.get_meta("area_cells", 0))
		var bounds: Rect2 = body.get_meta("local_bounds", Rect2())
		for corner: Vector2 in [bounds.position, bounds.end,
			Vector2(bounds.position.x, bounds.end.y), Vector2(bounds.end.x, bounds.position.y)]:
			var world_y: float = (Vector2(motion.position) + corner.rotated(float(motion.angle))).y
			minimum_y = minf(minimum_y, world_y)
			maximum_y = maxf(maximum_y, world_y)
		if not is_finite(minimum_y) or maximum_y <= minimum_y:
			continue
		var submerged: float = clampf((maximum_y - 111.0) / (maximum_y - minimum_y), 0.0, 1.0)
		# Water density uses the fixture's 1e-5 mass scale; rectangular-area
		# immersion is a visible neutral approximation, not native fluid solve.
		var displaced_mass: float = float(mass_cells) * 0.01 * submerged
		body.constant_force += Vector2(0.0, -displaced_mass * GRAVITY) \
			- Vector2(motion.velocity) * body.mass * submerged * 2.0

func _physics_process(_delta: float) -> void:
	if native == null:
		return
	var started: int = Time.get_ticks_usec()
	if not _pending_damage.is_empty() or _pending_point.is_finite() or not _pending_impact.is_empty():
		_apply_pending_damage()
		physics_microseconds = float(Time.get_ticks_usec() - started)
		return
	if _barrier > 0:
		_barrier -= 1
		# Do not thaw in the frame that drains the barrier. An explicit resume
		# may now admit the cohort without any preceding dynamic solver step.
		physics_microseconds = float(Time.get_ticks_usec() - started)
		return
	if not running:
		return
	if not _admitted and not _admit_cohort():
		return
	if is_instance_valid(gear):
		gear.after_step(generation)
		gear.before_step(generation)
	steps += 1
	_observe_contacts()
	# The pinned backend's apply_force path applies an impulse immediately;
	# persistent forces integrate alongside gravity across the same substeps.
	# Publish a complete force budget each tick, including the zero-force case.
	for body: RigidBody2D in _all_bodies():
		body.constant_force = Vector2.ZERO
		body.constant_torque = 0.0
	if forces_enabled and is_instance_valid(parent_body):
		last_forces = native.forces(pressure, control)
		if bool(last_forces.get("accepted", false)):
			var angle: float = float(_motion(parent_body).angle)
			parent_body.constant_force = (Vector2(last_forces.force) \
				+ Vector2(trim_thrust * _propulsion_scale(), 0.0)).rotated(angle)
			parent_body.constant_torque = float(last_forces.torque) + trim_torque
	if water_enabled:
		_apply_water_proxy()
	physics_microseconds = float(Time.get_ticks_usec() - started)
	if steps % 6 == 0:
		state_changed.emit()
	queue_redraw()

func toggle_gear() -> void:
	if not is_instance_valid(parent_body):
		last_result = {"accepted": false, "reason": "gear_requires_parent_body"}
		return
	if is_instance_valid(gear):
		gear.request_extension(0.0 if gear.extension > 0.5 else 1.0, generation)
		if not running:
			gear.before_step(generation)
		state_changed.emit()
		return
	var candidate := Gear.new()
	add_child(candidate)
	if not candidate.configure(parent_body, generation):
		last_result = {"accepted": false, "reason": candidate.fault}
		candidate.close()
		candidate.free()
		return
	gear = candidate
	for body: RigidBody2D in _all_bodies():
		_freeze(body)
	for wheel: RigidBody2D in gear.wheels():
		wheel.collision_layer = 4
		wheel.collision_mask = 1
	_barrier = 2
	_admitted = false
	state_changed.emit()

func demote_settled() -> void:
	if native == null:
		return
	var motions: Dictionary = _capture_motions()
	var eligible: Array[int] = []
	for id: int in fragments:
		var body: RigidBody2D = fragments[id]
		var motion: Dictionary = motions[id]
		var direct: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
		var allowed: Dictionary = native.assess_demotion(id, Vector2(motion.velocity).length(),
			absf(float(motion.angular_velocity)), int(quiet_steps.get(id, 0)),
			direct != null and direct.get_contact_count() > 0)
		if bool(allowed.get("accepted", false)):
			eligible.append(id)
	if eligible.is_empty():
		last_result = {"accepted": false, "reason": "no_fragments_meet_quiet_supported_demotion"}
		state_changed.emit()
		return
	var candidate: RefCounted = _clone_native()
	if candidate == null:
		return
	for id: int in eligible:
		var changed: Dictionary = candidate.demote_fragment(id)
		if not bool(changed.get("accepted", false)):
			last_result = changed
			return
	var gear_state: Dictionary = gear.export_state() if is_instance_valid(gear) else {}
	var stage: Dictionary = _reserve_cohort(candidate, motions, parcel_placements, gear_state, false)
	if not bool(stage.get("accepted", false)):
		last_result = stage
		return
	_adopt(stage, running)
	last_result["demoted_fragments"] = eligible.size()


func export_session() -> Dictionary:
	if native == null:
		return {}
	var fragment_rows: Array = []
	for id: int in fragments:
		fragment_rows.append({"id": id, "motion": Codec.encode_motion(_motion(fragments[id]))})
	var parcel_rows: Array = []
	for parcel: Dictionary in structure.pending_debris:
		var serial: int = int(parcel.serial)
		if not parcel_placements.has(serial):
			last_result = {"accepted": false, "reason": "unsealed_parcel_cannot_be_saved"}
			return {}
		var placement: Dictionary = parcel_placements[serial]
		parcel_rows.append({"serial": serial, "position": [placement.position.x, placement.position.y],
			"velocity": [placement.velocity.x, placement.velocity.y]})
	return {"schema": "cybersand-airframe-session-v1", "native": native.save_state(),
		"parent_motion": Codec.encode_motion(_motion(parent_body)) if is_instance_valid(parent_body) else [],
		"fragment_motions": fragment_rows, "parcels": parcel_rows,
		"gear": gear.export_state() if is_instance_valid(gear) else {},
		"pressure": pressure, "control": control, "trim_thrust": trim_thrust, "trim_torque": trim_torque,
		"forces_enabled": forces_enabled, "water_enabled": water_enabled}

func restore_session(saved: Dictionary) -> bool:
	var decoded: Dictionary = Codec.validate_session(saved)
	if not bool(decoded.get("accepted", false)):
		last_result = decoded
		return false
	var motions: Dictionary = decoded.fragment_motions.duplicate(true)
	if not decoded.parent_motion.is_empty():
		motions[0] = decoded.parent_motion
	var stage: Dictionary = _reserve_cohort(decoded.native, motions, decoded.parcel_placements, decoded.gear_state, false)
	if not bool(stage.get("accepted", false)):
		last_result = stage
		return false
	_adopt(stage, false)
	pressure = float(decoded.pressure)
	control = float(decoded.control)
	trim_thrust = float(decoded.trim_thrust)
	trim_torque = float(decoded.trim_torque)
	forces_enabled = bool(decoded.forces_enabled)
	water_enabled = bool(decoded.water_enabled)
	steps = 0
	_last_speed = 0.0
	_impact_cooldown.clear()
	_body_activity.clear()
	_pending_damage = ""
	_pending_point = Vector2(INF, INF)
	_pending_impact = {}
	last_result["reason"] = "reconstructed_application_state"
	state_changed.emit()
	return true


func setup_impact(index: int) -> void:
	var names: Array[String] = ["belly", "nose", "wingtip", "cartwheel", "crash", "ditching"]
	if index < 0 or index >= names.size():
		last_result = {"accepted": false, "reason": "unknown_impact_specimen"}
		return
	launch_impact(names[index])

func launch_impact(kind: String) -> void:
	var angles: Dictionary = {"belly": 0.0, "nose": PI * 0.5, "wingtip": 0.65,
		"cartwheel": 1.0, "crash": 0.4, "ditching": 0.05}
	if not angles.has(kind):
		last_result = {"accepted": false, "reason": "unknown_impact_specimen"}
		return
	if not reset(int(structure.get("fixture", 0))):
		return
	var saved: Dictionary = export_session()
	var speed: float = 550.0 if kind == "crash" else 110.0
	var omega: float = 3.0 if kind == "cartwheel" else 0.0
	saved.parent_motion = [ORIGIN.x, ORIGIN.y, float(angles[kind]), 40.0, speed, omega]
	saved.forces_enabled = false
	saved.water_enabled = kind == "ditching"
	if not restore_session(saved):
		return
	if kind == "belly":
		toggle_gear()
	_body_activity[0] = Vector2(40.0, speed).length() + absf(omega) * 24.0
	_last_speed = Vector2(40.0, speed).length()
	set_running(true)

func set_overlay(value: Variant) -> void:
	overlay = str(value)
	if is_instance_valid(parent_body):
		parent_body.get_node("Matter").overlay = overlay
		parent_body.get_node("Matter").queue_redraw()
	for body: RigidBody2D in fragments.values():
		body.get_node("Matter").overlay = overlay
		body.get_node("Matter").queue_redraw()
	queue_redraw()

func _draw() -> void:
	for x: int in range(0, 280, 8):
		draw_line(Vector2(x, 15), Vector2(x, GROUND_Y), Color(0.12, 0.22, 0.30, 0.32), 0.12)
	for y: int in range(16, 145, 8):
		draw_line(Vector2(0, y), Vector2(280, y), Color(0.12, 0.22, 0.30, 0.32), 0.12)
	draw_rect(Rect2(-100, GROUND_Y, 1200, 60), Color("182b35"))
	draw_line(Vector2(-100, GROUND_Y), Vector2(1100, GROUND_Y), Color("719199"), 0.6)
	if water_enabled:
		draw_rect(Rect2(0, 111, 280, GROUND_Y - 111), Color(0.10, 0.43, 0.62, 0.25))
		draw_line(Vector2(0, 111), Vector2(280, 111), Color("4aadc4"), 0.5)
	for placement: Dictionary in parcel_placements.values():
		draw_rect(Rect2(to_local(placement.position) - Vector2(0.42, 0.42), Vector2(0.84, 0.84)), Color("db9a68"))
