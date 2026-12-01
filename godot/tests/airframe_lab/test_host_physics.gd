extends SceneTree

## Integrated native-authority/real-Rapier witnesses. The test owns one manual
## solve fence; host.gd owns its ordinary construction, damage and restore paths.
## Numerical assertions inspect actual solver motion, including the first
## impulse after thaw, instead of trusting RigidBody2D property readback.
const Host = preload("res://scripts/airframe_lab/host.gd")
const SERVER: StringName = &"RapierPhysicsServer2D"
const DT: float = 1.0 / 60.0
const GRAVITY: float = 180.0
var _assertions: int = 0
var _failures: Array[String] = []
var _viewport: SubViewport
var _host: Node2D
var _space: RID
var _trim_rows: Array = []
var _damage_rows: Array = []
var _impulse_rows: Array = []
var _fragment_rows: Array = []
var _fragment_damage_rows: Array = []
var _invalid_rows: Array = []
var _step_costs: Array[int] = []
var _reset_cycles: int = 0
var _world_cycles: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(condition: bool, label: String) -> void:
	_assertions += 1
	if not condition:
		_failures.append(label)
		push_error("AIRFRAME_HOST: " + label)


func _run() -> void:
	_expect(ClassDB.class_exists(&"CyberAirframeLab"), "source-matched native lab is registered")
	_expect(PhysicsServer2D.get_class() == "RapierPhysicsServer2D", "actual selected backend is Rapier")
	_expect(float(ProjectSettings.get_setting("physics/2d/default_gravity")) == GRAVITY, "neutral trim gravity is explicit")
	if not _failures.is_empty():
		_finish()
		return
	_new_world()
	_run_first_impulses()
	_run_trim()
	_run_damage_flight()
	_run_fragment_momentum()
	_run_fragment_second_action()
	_run_invalid_restore()
	_run_derived_bound_refusal()
	_run_lifecycle()
	_drop_world()
	_finish()


func _finish() -> void:
	_step_costs.sort()
	var costs: Dictionary = {}
	if not _step_costs.is_empty():
		costs = {"samples": _step_costs.size(), "p50_us": _step_costs[_step_costs.size() / 2],
			"p95_us": _step_costs[mini(_step_costs.size() - 1, int(_step_costs.size() * 0.95))], "max_us": _step_costs.back()}
	print("AIRFRAME_HOST_PHYSICS_RESULT=" + JSON.stringify({"schema": "cybersand-airframe-host-physics-v1",
		"engine": Engine.get_version_info(), "actual_server": PhysicsServer2D.get_class(), "dt": DT,
		"assertions": _assertions, "failures": _failures, "passed": _failures.is_empty(),
		"intact_trim": _trim_rows, "damage_flight": _damage_rows, "first_impulses": _impulse_rows,
		"fragment_momentum": _fragment_rows, "fragment_second_action": _fragment_damage_rows,
		"invalid_reconstruction": _invalid_rows,
		"reset_cycles": _reset_cycles, "world_replacement_cycles": _world_cycles, "host_solve_flush_cost": costs,
		"qualification": "cloud neutral-force host; application-state reconstruction; no solver-continuation or owner flight-feel acceptance"}))
	quit(0 if _failures.is_empty() else 1)


func _new_world() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(320, 180)
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.world_2d = World2D.new()
	root.add_child(_viewport)
	_space = _viewport.world_2d.space
	PhysicsServer2D.space_set_active(_space, false)
	_host = Host.new()
	_viewport.add_child(_host)
	_host.set_physics_process(false)
	_expect(is_instance_valid(_host.parent_body), "new world owns one coherent native aircraft")
	_world_cycles += 1


func _drop_world() -> void:
	if not is_instance_valid(_host):
		return
	var retired: Array[int] = _body_ids()
	_host._clear_physics()
	_host.free()
	_host = null
	_viewport.free()
	_viewport = null
	for identifier: int in retired:
		_expect(not is_instance_id_valid(identifier), "world replacement retires old physical owner")


func _advance(count: int = 1) -> void:
	for index: int in range(count):
		var started: int = Time.get_ticks_usec()
		_host._physics_process(DT)
		ClassDB.class_call_static(SERVER, &"space_step", _space, DT)
		ClassDB.class_call_static(SERVER, &"space_flush_queries", _space)
		_step_costs.append(Time.get_ticks_usec() - started)


func _reset(fixture: int = 0) -> void:
	_expect(_host.reset(fixture), "host fixture reset succeeds " + str(fixture))
	_host.control = 0.0
	_advance(3)
	_expect(_host._barrier == 0 and not _host.running, "frozen admission barrier drains without running")


func _damage(scenario: String) -> void:
	_host.request_damage(scenario)
	_advance(3)
	_expect(bool(_host.last_result.get("accepted", false)), "host damage transaction succeeds " + scenario)
	_expect(_host._barrier == 0, "damage admission barrier drains " + scenario)


func _actual(body: RigidBody2D) -> Dictionary:
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
	var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
	var spin: float = PhysicsServer2D.body_get_state(body.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
	return {"position": pose.origin, "angle": pose.get_rotation(), "velocity": velocity, "omega": spin,
		"finite": pose.origin.is_finite() and velocity.is_finite() and is_finite(spin) and is_finite(pose.get_rotation())}


func _ballistic() -> void:
	_host.forces_enabled = false
	_host.water_enabled = false
	for body: RigidBody2D in _host._all_bodies():
		body.gravity_scale = 0.0
		body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		body.linear_damp = 0.0
		body.angular_damp = 0.0


func _vector(value: Vector2) -> Array:
	return [value.x, value.y]


func _surface(identifier: String) -> Dictionary:
	for surface: Dictionary in _host.aero.surfaces:
		if surface.id == identifier:
			return surface
	return {}


func _force_surface(forces: Dictionary, identifier: String) -> Dictionary:
	for surface: Dictionary in forces.surfaces:
		if surface.id == identifier:
			return surface
	return {}


func _body_ids() -> Array[int]:
	var ids: Array[int] = []
	for body: RigidBody2D in _host._all_bodies():
		ids.append(body.get_instance_id())
	return ids


func _run_first_impulses() -> void:
	for fixture: int in range(4):
		for damaged: bool in [false, true]:
			_reset(fixture)
			if damaged:
				_damage("wing_root")
			var saved: Dictionary = _host.export_session()
			saved.parent_motion = [108.0, -100.0, 0.37, 7.0, -3.0, 0.6]
			for fragment: Dictionary in saved.fragment_motions:
				fragment.motion = [108.0, -100.0, -0.23, -4.0, 6.0, -0.4]
			saved.forces_enabled = false
			_expect(_host.restore_session(saved), "frozen session reconstruction succeeds before impulse")
			_ballistic()
			_advance(2)
			_host.set_running(true)
			for body: RigidBody2D in _host._all_bodies():
				var before: Dictionary = _actual(body)
				var expected_velocity := Vector2(7.0, -3.0) if body == _host.parent_body else Vector2(-4.0, 6.0)
				var expected_spin: float = 0.6 if body == _host.parent_body else -0.4
				var start_velocity_error: float = Vector2(before.velocity).distance_to(expected_velocity)
				_expect(start_velocity_error < 0.00002 and absf(float(before.omega) - expected_spin) < 0.00002,
					"paused/reconstructed motion survives admission before first impulse")
				# There has been no dynamic solve since thaw. This catches stale
				# inferred mass even when all scene-level properties look correct.
				var central_impulse: Vector2 = body.mass * Vector2(3.0, -2.0)
				body.apply_central_impulse(central_impulse)
				var central: Dictionary = _actual(body)
				var linear_error: float = (Vector2(central.velocity) - Vector2(before.velocity)).distance_to(Vector2(3.0, -2.0))
				_expect(linear_error < 0.0003, "first central impulse uses authoritative mass " + str([fixture, damaged, body.name]))
				var arm := Vector2(8.0, -4.0)
				var offset_impulse: Vector2 = body.mass * Vector2(0.4, 0.8)
				var position: Vector2 = body.center_of_mass.rotated(float(central.angle)) + arm
				body.apply_impulse(offset_impulse, position)
				var offset: Dictionary = _actual(body)
				var expected_delta: float = arm.cross(offset_impulse) / body.inertia
				var angular_error: float = absf((float(offset.omega) - float(central.omega)) - expected_delta)
				_expect(angular_error < 0.0003, "first offset impulse uses native COM and inertia " + str([fixture, damaged, body.name]))
				body.apply_torque_impulse(body.inertia * 0.3)
				var torque: Dictionary = _actual(body)
				var torque_error: float = absf((float(torque.omega) - float(offset.omega)) - 0.3)
				_expect(torque_error < 0.0003, "first torque impulse uses authoritative inertia " + str([fixture, damaged, body.name]))
				var state: PhysicsDirectBodyState2D = PhysicsServer2D.body_get_direct_state(body.get_rid())
				_impulse_rows.append({"fixture": fixture, "damaged": damaged, "body": str(body.name),
					"mass": body.mass, "com": _vector(body.center_of_mass), "inertia": body.inertia,
					"solver_inverse_mass": state.inverse_mass if state != null else -1.0,
					"solver_inverse_inertia": state.inverse_inertia if state != null else -1.0,
					"initial_velocity_error": start_velocity_error, "central_delta_error": linear_error,
					"offset_angular_error": angular_error, "torque_delta_error": torque_error})


func _run_trim() -> void:
	for fixture: int in range(4):
		_reset(fixture)
		var start: Vector2 = _actual(_host.parent_body).position
		_host.set_running(true)
		var maximum_displacement: float = 0.0
		var maximum_rotation: float = 0.0
		var finite: bool = true
		for step_index: int in range(120):
			_advance()
			var motion: Dictionary = _actual(_host.parent_body)
			finite = finite and bool(motion.finite)
			maximum_displacement = maxf(maximum_displacement, Vector2(motion.position).distance_to(start))
			maximum_rotation = maxf(maximum_rotation, absf(float(motion.angle)))
		_expect(finite, "intact trim remains finite " + str(fixture))
		_expect(maximum_displacement < 0.02 and maximum_rotation < 0.0003, "intact neutral trim remains coherent in real solver " + str(fixture))
		_expect(_host.fragments.is_empty() and _host.structure.pending_debris.is_empty(), "intact flight creates no material damage")
		_trim_rows.append({"fixture": fixture, "steps": 120, "pressure": _host.pressure,
			"mass": _host.parent_body.mass, "max_displacement": maximum_displacement, "max_rotation": maximum_rotation,
			"finite": finite, "fragment_count": _host.fragments.size()})


func _run_damage_flight() -> void:
	for scenario: String in ["puncture", "leading_edge", "wingtip", "wing_root"]:
		_reset()
		var original: Dictionary = _host.native.forces(_host.pressure, 0.0)
		var right_lift: float = Vector2(_force_surface(original, "right_wing").lift).length()
		var left_lift: float = Vector2(_force_surface(original, "left_wing").lift).length()
		_damage(scenario)
		var damaged: Dictionary = _host.native.forces(_host.pressure, 0.0)
		var damaged_left: float = Vector2(_force_surface(damaged, "left_wing").lift).length()
		var damaged_right: float = Vector2(_force_surface(damaged, "right_wing").lift).length()
		var expected_torque: float = float(damaged.torque) + _host.trim_torque
		_host.set_running(true)
		_advance(8)
		var motion: Dictionary = _actual(_host.parent_body)
		_expect(damaged_left < left_lift and absf(damaged_right - right_lift) < 0.0001,
			"local damage changes left lift while preserving right lift " + scenario)
		_expect(bool(motion.finite), "damaged aircraft remains a finite coherent body " + scenario)
		_expect(absf(float(motion.omega)) > 0.00001 and float(motion.omega) * expected_torque > 0.0,
			"asymmetric force produces observed angular consequence " + scenario)
		_damage_rows.append({"scenario": scenario, "left_lift_before": left_lift, "left_lift_after": damaged_left,
			"right_lift_before": right_lift, "right_lift_after": damaged_right, "initial_net_torque": expected_torque,
			"observed_omega_after_eight_steps": motion.omega, "position": _vector(motion.position),
			"stage": _host.structure.crash_stage, "fragments": _host.fragments.size()})
	var control_slopes: Dictionary = {}
	for scenario: String in ["intact", "control_loss", "linkage_loss"]:
		var spins: Array[float] = []
		var authority: Dictionary = {}
		for command: float in [-1.0, 1.0]:
			_reset()
			if scenario != "intact":
				_damage(scenario)
			_host.control = command
			authority = {"left": _surface("left_aileron").control_authority, "right": _surface("right_aileron").control_authority}
			_host.set_running(true)
			_advance()
			spins.append(float(_actual(_host.parent_body).omega))
		var slope: float = (spins[1] - spins[0]) * 0.5
		control_slopes[scenario] = slope
		if scenario != "intact":
			_expect(float(authority.left) == 0.0 and float(authority.right) > 0.0, "control loss remains asymmetric " + scenario)
			_expect(absf(slope) < absf(float(control_slopes.intact)) * 0.9, "lost control authority reduces actual angular response " + scenario)
		_damage_rows.append({"scenario": scenario, "left_control_authority": authority.left, "right_control_authority": authority.right,
			"omega_minus_one": spins[0], "omega_plus_one": spins[1], "observed_control_slope": slope})


func _momentum(props: Dictionary, motion: Dictionary) -> Dictionary:
	var mass: float = float(props.mass)
	var linear: Vector2 = Vector2(motion.velocity) * mass
	var center: Vector2 = Vector2(motion.position) + Vector2(props.center_of_mass).rotated(float(motion.angle))
	return {"mass": mass, "linear": linear, "angular": center.cross(linear) + float(props.inertia) * float(motion.omega)}


func _collider_count() -> int:
	var count: int = 0
	for body: RigidBody2D in _host._all_bodies():
		for child: Node in body.get_children():
			if child is CollisionShape2D:
				count += 1
	return count


func _run_fragment_momentum() -> void:
	for fixture: int in range(4):
		_reset(fixture)
		var saved: Dictionary = _host.export_session()
		saved.parent_motion = [108.0, -100.0, 0.41, 12.0, -5.0, 0.73]
		saved.forces_enabled = false
		_expect(_host.restore_session(saved), "moving aircraft application state reconstructed")
		_ballistic()
		_advance(2)
		_host.set_running(true)
		var original_motion: Dictionary = _actual(_host.parent_body)
		var before: Dictionary = _momentum(_host.structure.properties, original_motion)
		_host.request_damage("wing_root")
		_host._physics_process(DT)
		# Frozen replacement bodies may settle their collider registrations,
		# but no dynamic integration is admitted before the continuity oracle.
		_ballistic()
		_advance(2)
		_host.set_running(true)
		var total_mass: float = 0.0
		var total_linear := Vector2.ZERO
		var total_angular: float = 0.0
		var parent: Dictionary = _momentum(_host.structure.properties, _actual(_host.parent_body))
		total_mass += float(parent.mass)
		total_linear += Vector2(parent.linear)
		total_angular += float(parent.angular)
		_expect(not _host.fragments.is_empty() and _host.fragments.size() == _host.structure.fragments.size(), "native fragments have exactly one actual rigid owner")
		for fragment: Dictionary in _host.structure.fragments:
			var body: RigidBody2D = _host.fragments[int(fragment.id)]
			_expect(absf(body.mass - float(fragment.mass)) < 0.00001 and absf(body.inertia - float(fragment.inertia)) < 0.001,
				"actual fragment mass/inertia retain native matter values")
			var part: Dictionary = _momentum(fragment, _actual(body))
			total_mass += float(part.mass)
			total_linear += Vector2(part.linear)
			total_angular += float(part.angular)
		var cellular_spin: float = 0.0
		for parcel: Dictionary in _host.structure.pending_debris:
			var placement: Dictionary = _host.parcel_placements[int(parcel.serial)]
			var momentum: Vector2 = Vector2(placement.velocity) * float(parcel.mass)
			total_mass += float(parcel.mass)
			total_linear += momentum
			total_angular += Vector2(placement.position).cross(momentum)
			# Cellular parcels carry translation, not an internal rigid spin DOF.
			# Report that explicit reduction instead of claiming exact solver
			# angular conservation after changing representation.
			cellular_spin += float(parcel.mass) * float(original_motion.omega) / 6.0
		var mass_error: float = absf(total_mass - float(before.mass))
		var linear_error: float = total_linear.distance_to(Vector2(before.linear))
		var angular_error: float = absf(total_angular + cellular_spin - float(before.angular))
		_expect(mass_error < 0.00001, "fragment promotion plus debris conserves real material mass")
		_expect(linear_error < 0.001, "fragment point velocities conserve physical linear momentum")
		_expect(angular_error < 0.03, "fragment angular continuity accounts explicitly for cellular spin reduction")
		var colliders: int = _collider_count()
		_expect(colliders <= 128 and _host.fragments.size() <= 8, "actual rigid promotion stays within body and exact-collider budgets")
		_expect(int(_host.structure.ledger.cell_error) == 0 and absf(float(_host.structure.ledger.mass_error)) < 0.000001,
			"integrated material ledger balances after native/physical transfer")
		_fragment_rows.append({"fixture": fixture, "fragment_count": _host.fragments.size(),
			"rigid_body_count": _host._all_bodies().size(), "collider_count": colliders,
			"debris_cells": _host.structure.pending_debris.size(), "mass_error": mass_error,
			"linear_momentum_error": linear_error, "angular_error_after_cell_spin_accounting": angular_error,
			"cellular_intrinsic_spin_not_exported": cellular_spin})


func _run_invalid_restore() -> void:
	_reset()
	_damage("wing_root")
	_host.toggle_gear()
	_advance(3)
	var good: Dictionary = _host.export_session()
	var variations: Array = []
	var extra: Dictionary = good.duplicate(true)
	extra["opaque_solver_handle"] = 17
	variations.append({"label": "opaque_extra_field", "value": extra})
	var nan_pressure: Dictionary = good.duplicate(true)
	nan_pressure.pressure = NAN
	variations.append({"label": "nonfinite_pressure", "value": nan_pressure})
	var missing_fragment: Dictionary = good.duplicate(true)
	missing_fragment.fragment_motions = []
	variations.append({"label": "missing_physical_fragment", "value": missing_fragment})
	var gear_values: Dictionary = good.duplicate(true)
	gear_values.gear.wheels[0].position = [0.0, INF]
	variations.append({"label": "invalid_gear_pose", "value": gear_values})
	var native_values: Dictionary = good.duplicate(true)
	native_values.native.cells[0][1] = 999
	variations.append({"label": "invalid_native_custody", "value": native_values})
	# This is a semantically valid native save with one subminimum fragment.
	# Rejection happens after actual parent reservation, so it exercises rollback
	# of provisional physical owners rather than merely rejecting malformed JSON.
	var tiny: Dictionary = good.duplicate(true)
	tiny.native.mass_scale = 0.000000001
	tiny.gear = {}
	var retained_fragment_cell: bool = false
	var next_serial: int = int(tiny.native.next_parcel_serial)
	for row: Array in tiny.native.cells:
		if int(row[1]) != 2:
			continue
		if not retained_fragment_cell:
			retained_fragment_cell = true
			continue
		row[0] = 0
		row[1] = 3
		row[3] = next_serial
		next_serial += 1
	tiny.native.next_parcel_serial = next_serial
	var probe: RefCounted = ClassDB.instantiate(&"CyberAirframeLab")
	var tiny_receipt: Dictionary = probe.restore_state(tiny.native)
	_expect(bool(tiny_receipt.get("accepted", false)), "subminimum physical fixture is valid authoritative native state")
	if bool(tiny_receipt.get("accepted", false)):
		tiny.parcels = []
		for parcel: Dictionary in probe.snapshot().pending_debris:
			var location: Vector2 = Host.ORIGIN + Vector2(parcel.center)
			tiny.parcels.append({"serial": int(parcel.serial), "position": [location.x, location.y], "velocity": [0.0, 0.0]})
		var decoded: Dictionary = Host.Codec.validate_session(tiny)
		_expect(bool(decoded.get("accepted", false)), "subminimum fixture passes complete application-state decoding")
		variations.append({"label": "valid_native_below_physical_admission", "value": tiny})
	for variation: Dictionary in variations:
		var before: String = JSON.stringify(_host.export_session())
		var owners: Array[int] = _body_ids()
		var scene_owners: Array[int] = _scene_body_ids()
		var native_id: int = _host.native.get_instance_id()
		var generation: int = _host.generation
		var accepted: bool = _host.restore_session(variation.value)
		var unchanged: bool = before == JSON.stringify(_host.export_session()) and owners == _body_ids() \
			and native_id == _host.native.get_instance_id() and generation == _host.generation
		_expect(not accepted, "malformed session refuses " + str(variation.label))
		_expect(unchanged, "failed reconstruction leaves native and physical session unchanged " + str(variation.label))
		_expect(scene_owners == _scene_body_ids(), "failed admission removes every provisional scene body " + str(variation.label))
		_invalid_rows.append({"case": variation.label, "accepted": accepted, "unchanged": unchanged,
			"reason": _host.last_result.get("reason", ""),
			"scene_body_count_before": scene_owners.size(), "scene_body_count_after": _scene_body_ids().size()})


func _run_lifecycle() -> void:
	for cycle: int in range(32):
		if cycle > 0 and cycle % 4 == 0:
			_drop_world()
			_new_world()
		_reset(cycle % 4)
		_damage("wing_root" if cycle % 2 == 0 else "tail_loss")
		if cycle % 3 == 0:
			_host.toggle_gear()
			_advance(3)
		var current: Dictionary = _host.export_session()
		var retired: Array[int] = _body_ids()
		_expect(_host.restore_session(current), "damaged live session reconstructs with physical owners")
		for identifier: int in retired:
			_expect(not is_instance_id_valid(identifier), "reconstruction retires prior rigid body")
		_advance(3)
		retired = _body_ids()
		_host.request_puncture(_host.parent_body.global_position)
		_host._last_speed = 500.0
		_expect(_host.reset((cycle + 1) % 4), "replacement fixture admitted after queued old-world work")
		_advance(3)
		_expect(not _host._pending_point.is_finite() and _host._last_speed == 0.0, "reset clears stale puncture and prior crash velocity")
		_expect(_host.fragments.is_empty() and not is_instance_valid(_host.gear) and _host._all_bodies().size() == 1,
			"reset leaves only the new coherent physical owner")
		_expect(_host.structure.crash_stage == "coherent" and _host.structure.pending_debris.is_empty(),
			"queued old-world work cannot damage replacement matter")
		for identifier: int in retired:
			_expect(not is_instance_id_valid(identifier), "reset retires former bodies and gear wheels")
		_reset_cycles += 1

func _collect_rigid_ids(node: Node, result: Array[int]) -> void:
	if node is RigidBody2D:
		result.append(node.get_instance_id())
	for child: Node in node.get_children():
		_collect_rigid_ids(child, result)


func _scene_body_ids() -> Array[int]:
	var result: Array[int] = []
	_collect_rigid_ids(_host, result)
	result.sort()
	return result


func _run_derived_bound_refusal() -> void:
	for spin_overflow: bool in [true, false]:
		_reset()
		var boundary: Dictionary = _host.export_session()
		if spin_overflow:
			boundary.parent_motion[5] = Host.Codec.MAX_ANGULAR_VELOCITY
		else:
			boundary.parent_motion[0] = -Host.Codec.MAX_POSITION
		_expect(bool(Host.Codec.validate_session(boundary).get("accepted", false)),
			"boundary motion is valid application input")
		_expect(_host.restore_session(boundary), "boundary motion reconstructs while paused")
		var before: String = JSON.stringify(_host.export_session())
		var owners: Array[int] = _scene_body_ids()
		var native_id: int = _host.native.get_instance_id()
		var generation: int = _host.generation
		_host.request_damage("wing_root")
		_host._physics_process(DT)
		var accepted: bool = bool(_host.last_result.get("accepted", false))
		var unchanged: bool = before == JSON.stringify(_host.export_session()) \
			and owners == _scene_body_ids() and native_id == _host.native.get_instance_id() \
			and generation == _host.generation
		_expect(not accepted, "damage refuses derived motion or parcel placement beyond persistence bounds")
		_expect(unchanged, "derived-bound refusal preserves authority and removes every provisional scene body")
		_expect(bool(Host.Codec.validate_session(_host.export_session()).get("accepted", false)),
			"derived-bound refusal leaves the original session reconstructible")
		_invalid_rows.append({"case": "valid_spin_derived_velocity_overflow" if spin_overflow else "valid_origin_derived_position_overflow",
			"accepted": accepted, "unchanged": unchanged, "reason": _host.last_result.get("reason", ""),
			"scene_body_count_before": owners.size(), "scene_body_count_after": _scene_body_ids().size()})

func _fragment_row(identifier: int) -> Dictionary:
	for fragment: Dictionary in _host.structure.fragments:
		if int(fragment.id) == identifier:
			return fragment
	return {}


func _rectangles_match(body: RigidBody2D, rectangles: Array) -> bool:
	var actual: Array[CollisionShape2D] = []
	for child: Node in body.get_children():
		if child is CollisionShape2D:
			actual.append(child)
	if actual.size() != rectangles.size():
		return false
	var offset: Vector2 = Vector2(_host.structure.width, _host.structure.height) * 0.5
	for index: int in range(rectangles.size()):
		var rectangle: Rect2i = rectangles[index]
		var shape: RectangleShape2D = actual[index].shape as RectangleShape2D
		if shape == null or shape.size != Vector2(rectangle.size):
			return false
		var expected: Vector2 = Vector2(rectangle.position) + Vector2(rectangle.size) * 0.5 - offset
		if actual[index].position.distance_to(expected) > 0.00001:
			return false
	return true


func _collider_covers(body: RigidBody2D, point: Vector2) -> bool:
	for child: Node in body.get_children():
		if child is CollisionShape2D:
			var collider: CollisionShape2D = child as CollisionShape2D
			var rectangle: RectangleShape2D = collider.shape as RectangleShape2D
			if rectangle != null and Rect2(collider.position - rectangle.size * 0.5, rectangle.size).has_point(point):
				return true
	return false


func _run_fragment_second_action() -> void:
	for sever: bool in [false, true]:
		_reset()
		_damage("wing_root")
		_expect(_host.fragments.size() == 1, "second-action witness starts with one promoted wing")
		if _host.fragments.size() != 1:
			continue
		var identifier: int = int(_host.fragments.keys()[0])
		var original: Dictionary = _fragment_row(identifier)
		var original_mass: float = float(original.mass)
		var original_com: Vector2 = original.center_of_mass
		var previous_parcels: Dictionary = _host.parcel_placements.duplicate(true)
		var wing: RigidBody2D = _host.fragments[identifier]
		var retired_id: int = wing.get_instance_id()
		_ballistic()
		_host.set_running(true)
		wing.global_transform = Transform2D(1.1, Vector2(190.0, -120.0))
		wing.linear_velocity = Vector2(5.0, -2.0)
		wing.angular_velocity = 0.8
		var start: Dictionary = _actual(wing)
		_advance(12)
		var release: Dictionary = _actual(wing)
		_expect(Vector2(release.position).distance_to(Vector2(start.position)) > 0.5 \
			and absf(float(release.angle) - float(start.angle)) > 0.1,
			"promoted wing moves and rotates in the actual solver before second damage")
		var minimum := Vector2(INF, INF)
		var maximum := Vector2(-INF, -INF)
		var wing_cells: Array = []
		for cell: Dictionary in _host.structure.cells:
			if int(cell.custody) == 2 and int(cell.fragment_id) == identifier:
				wing_cells.append(cell)
				var center: Vector2 = cell.center
				minimum.x = minf(minimum.x, center.x)
				minimum.y = minf(minimum.y, center.y)
				maximum.x = maxf(maximum.x, center.x)
				maximum.y = maxf(maximum.y, center.y)
		var middle: Vector2 = (minimum + maximum) * 0.5
		var target: Vector2 = middle
		var radius: float = (maximum.y - minimum.y) * 0.5 + 0.6
		var selected_skin: bool = sever
		var closest: float = INF
		if not sever:
			radius = 0.6
			for cell: Dictionary in wing_cells:
				var center: Vector2 = cell.center
				if int(cell.role) != 1 or center.x <= minimum.x or center.x >= maximum.x \
					or center.y <= minimum.y or center.y >= maximum.y:
					continue
				var distance: float = center.distance_squared_to(middle)
				if distance < closest:
					closest = distance
					target = center
					selected_skin = true
		_expect(selected_skin, "targeted fragment impact chooses interior skin or a full-height cut")
		_host.request_impact(target, 1000000.0, radius, identifier, false)
		_host._physics_process(DT)
		_expect(bool(_host.last_result.get("accepted", false)), "targeted impact commits a replacement fragment cohort")
		_ballistic()
		_advance(2)
		_host.set_running(true)
		var after: Dictionary = _fragment_row(identifier)
		var remains: bool = _host.fragments.has(identifier)
		_expect(remains != sever, "punctured fragment survives; internally severed fragment retires")
		_expect(not is_instance_id_valid(retired_id), "second damage releases the old fragment physical owner")
		var remaining_mass: float = 0.0
		var impulse_error: float = 0.0
		var torque_error: float = 0.0
		if remains:
			var replacement: RigidBody2D = _host.fragments[identifier]
			remaining_mass = float(after.mass)
			_expect(bool(after.coherent) and int(after.components) == 1,
				"surviving fragment remains one connected structural component")
			_expect(absf(replacement.mass - remaining_mass) < 0.00001 \
				and absf(replacement.inertia - float(after.inertia)) < 0.001 \
				and replacement.center_of_mass.distance_to(Vector2(after.center_of_mass)) < 0.00001,
				"second damage updates physical mass, COM and inertia")
			_expect(_rectangles_match(replacement, after.rectangles) and not _collider_covers(replacement, target),
				"surviving exact collider rectangles preserve the new hole")
			var before_impulse: Dictionary = _actual(replacement)
			replacement.apply_central_impulse(Vector2(replacement.mass, 0.0))
			var after_impulse: Dictionary = _actual(replacement)
			impulse_error = Vector2(after_impulse.velocity).distance_to(Vector2(before_impulse.velocity) + Vector2(1.0, 0.0))
			replacement.apply_torque_impulse(replacement.inertia * 0.2)
			var after_torque: Dictionary = _actual(replacement)
			torque_error = absf(float(after_torque.omega) - float(after_impulse.omega) - 0.2)
			_expect(impulse_error < 0.0003 and torque_error < 0.0003,
				"first impulses use the second-action fragment's actual new physical matrix")
		else:
			_expect(after.is_empty(), "native registry retires the disconnected fragment identity")
		var new_parcels: int = 0
		var emitted_mass: float = 0.0
		var max_position_error: float = 0.0
		var max_velocity_error: float = 0.0
		for parcel: Dictionary in _host.structure.pending_debris:
			var serial: int = int(parcel.serial)
			var placement: Dictionary = _host.parcel_placements[serial]
			if previous_parcels.has(serial):
				_expect(placement == previous_parcels[serial], "earlier sealed parcel retains its first release placement")
				continue
			new_parcels += 1
			emitted_mass += float(parcel.mass)
			_expect(int(parcel.source_fragment_id) == identifier, "second-action parcel retains its actual fragment source")
			var center: Vector2 = parcel.center
			var expected_position: Vector2 = Vector2(release.position) + center.rotated(float(release.angle))
			var offset: Vector2 = (center - original_com).rotated(float(release.angle))
			var expected_velocity: Vector2 = Vector2(release.velocity) + Vector2(-offset.y, offset.x) * float(release.omega)
			max_position_error = maxf(max_position_error, Vector2(placement.position).distance_to(expected_position))
			max_velocity_error = maxf(max_velocity_error, Vector2(placement.velocity).distance_to(expected_velocity))
		_expect(new_parcels > 0 and max_position_error < 0.0001 and max_velocity_error < 0.0001,
			"new debris uses the fragment's actual release pose and COM point velocity")
		_expect(absf(original_mass - remaining_mass - emitted_mass) < 0.00001,
			"second damage preserves fragment material through survivor and native outbox")
		var published: Array[int] = _body_ids()
		published.sort()
		_expect(published == _scene_body_ids(), "second damage leaves no unpublished provisional physical owners")
		var sealed: Dictionary = _host.parcel_placements.duplicate(true)
		var saved: Dictionary = _host.export_session()
		_expect(_host.restore_session(saved), "second-action state reconstructs with surviving or retired fragment source")
		_expect(_host.parcel_placements == sealed, "reconstruction preserves every sealed release placement")
		_fragment_damage_rows.append({"case": "internal_sever" if sever else "skin_puncture",
			"fragment_id": identifier, "surviving_fragment": remains, "original_mass": original_mass,
			"remaining_mass": remaining_mass, "emitted_mass": emitted_mass, "new_parcels": new_parcels,
			"old_parcels": previous_parcels.size(), "max_release_position_error": max_position_error,
			"max_point_velocity_error": max_velocity_error, "first_impulse_error": impulse_error,
			"first_torque_impulse_error": torque_error, "scene_body_count": _scene_body_ids().size()})
