extends SceneTree

# Actual selected Rapier space. Pure request algebra is supplementary only.
const Recovery = preload("res://scripts/machinery_lab/recovery.gd")
const Segmented = preload("res://scripts/machinery_lab/segmented_cable.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0 / 60.0
const GENERATION: int = 37
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MACHINERY_RECOVERY: " + label)


func _body(owner: Node2D, point: Vector2, size: Vector2, mass_value: float) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = point
	body.mass = mass_value
	body.inertia = mass_value * size.length_squared() / 12.0
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.max_contacts_reported = 8
	body.contact_monitor = true
	var shape := RectangleShape2D.new()
	shape.size = size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	owner.add_child(body)
	return body


func _fixture(dynamic: bool = false) -> Dictionary:
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner, Vector2(80, 100), Vector2(24, 8), 8.0)
	var equipment = Recovery.new()
	owner.add_child(equipment)
	var specification: Dictionary = Recovery.default_spec("none")
	specification.gravity = 0.0
	_check(equipment.configure(chassis, specification, owner.get_world_2d().space, 1) == OK,
		"recovery equipment admitted")
	equipment.set_world_generation(GENERATION)
	var bodies: Array[RigidBody2D] = [chassis]
	var sizes := PackedVector2Array([Vector2(24, 8)])
	var target: PhysicsBody2D
	if dynamic:
		target = _body(owner, Vector2(160, 98), Vector2(8, 8), 4.0)
		bodies.append(target as RigidBody2D)
		sizes.append(Vector2(8, 8))
	else:
		var support := StaticBody2D.new()
		support.position = Vector2(200, 100)
		var shape := RectangleShape2D.new()
		shape.size = Vector2(4, 400)
		var collider := CollisionShape2D.new()
		collider.shape = shape
		support.add_child(collider)
		owner.add_child(support)
		target = support
	var bridge = Bridge.new()
	_check(bridge.initialize(owner.get_world_2d().space, bodies, sizes) == OK, "actual Rapier roster admitted")
	bridge.step()
	return {"owner": owner, "chassis": chassis, "equipment": equipment,
		"target": target, "bridge": bridge, "bodies": bodies, "sizes": sizes}


func _retire(fixture: Dictionary) -> void:
	fixture.bridge.shutdown()
	if fixture.has("rope"):
		fixture.rope.retire("test_complete")
	fixture.equipment.shutdown()
	fixture.owner.queue_free()
	await process_frame


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"), "actual selected Rapier is required")
	if not failures.is_empty():
		_finish(started)
		return
	await _admission_and_reconstruction()
	await _source_space_retirement()
	var direct: Dictionary = await _dynamic_case("direct")
	var line: Dictionary = await _dynamic_case("line")
	_check(Vector2(direct.chassis).distance_to(Vector2(line.chassis)) < 0.0001 \
		and Vector2(direct.target).distance_to(Vector2(line.target)) < 0.0001,
		"direct and simplified line preserve the same endpoint physics")
	await _static_support_and_sleep()
	await _power_and_overload()
	await _resistance_recovery()
	await _passive_endpoint_case("direct")
	await _passive_endpoint_case("line")
	for count: int in [4, 8, 12]:
		await _segmented_case(count)
	await _long_loaded_soak()
	await _lifecycle_soak()
	_finish(started)


func _admission_and_reconstruction() -> void:
	var f: Dictionary = _fixture(true)
	var e = f.equipment
	var before: Dictionary = e.recovery_limits()
	var invalid: Dictionary = before.duplicate(true)
	invalid.max_motor_power = NAN
	_check(not e.set_recovery_limits(invalid) and e.recovery_limits() == before,
		"nonfinite settings refuse without partial mutation")
	invalid = before.duplicate(true)
	invalid.extra = true
	_check(not e.set_recovery_limits(invalid), "unknown recovery settings refuse")
	invalid = before.duplicate(true)
	invalid.overload_steps = 1.5
	_check(not e.set_recovery_limits(invalid), "fractional overload duration refuses")
	_check(e.set_recovery_limits(before), "original bounded settings accepted")
	_check(not e.attach_tether(Vector2.ZERO, true), "empty aim refuses")
	_check(not e.attach_tether(Vector2(NAN, 1), true), "nonfinite aim refuses")
	_check(not e.attach_tether(Vector2.LEFT, true), "anchor cannot attach to empty space")
	_check(not e.attach_tether(Vector2.RIGHT, true), "unadmitted dynamic body refuses")
	var targets: Array[RigidBody2D] = [f.target]
	_check(not e.set_winch_targets(targets, GENERATION - 1), "stale target admission refuses")
	_check(e.set_winch_targets(targets, GENERATION), "fresh independent target admitted")
	_check(not e.attach_tether(Vector2.RIGHT, false), "ground anchor refuses a dynamic target")
	_check(e.attach_tether(Vector2(1.0e30, 0), true), "large finite aim safely normalizes")
	var pose_before: Transform2D = Recovery._pose(f.chassis)
	var velocity_before: Vector2 = Recovery._velocity(f.chassis)
	var snapshot: Dictionary = e.export_state()
	var broken: Dictionary = snapshot.duplicate(true)
	broken.recovery_limits.reel_speed = -1.0
	_check(e.restore_state(broken) == ERR_INVALID_DATA and e.export_state() == snapshot \
		and bool(e.refresh_observation().tether.active), "invalid recovery restore is atomic")
	var restored: Variant = JSON.parse_string(JSON.stringify(snapshot))
	_check(restored is Dictionary and e.restore_state(restored) == OK, "value reconstruction survives JSON")
	_check(not bool(e.refresh_observation().tether.active) \
		and int(e.refresh_observation().recovery.admitted_dynamic_targets) == 0,
		"restore releases external attachment and requires fresh target admission")
	_check(Recovery._pose(f.chassis) == pose_before and Recovery._velocity(f.chassis) == velocity_before,
		"releasing attachments on restore preserves external chassis momentum")
	e.set_winch_targets(targets, GENERATION)
	_check(e.attach_tether(Vector2.RIGHT, true), "reconstructed world admits renewed attachment")
	var empty: Array[RigidBody2D] = []
	e.set_winch_targets(empty, GENERATION)
	_check(not bool(e.refresh_observation().tether.active) \
		and e.refresh_observation().tether.reason == "target_admission_withdrawn",
		"ownership withdrawal immediately releases the target")
	e.set_winch_targets(targets, GENERATION)
	e.attach_tether(Vector2.RIGHT, true)
	_check(not e.advance_in_world({"reel": 1.0}, DT, GENERATION - 1), "stale world command refuses")
	_check(not bool(e.refresh_observation().tether.active), "stale world input leaves no live attachment")
	e.attach_tether(Vector2.RIGHT, true)
	e.set_world_generation(GENERATION + 1)
	_check(not bool(e.refresh_observation().tether.active) \
		and int(e.refresh_observation().recovery.admitted_dynamic_targets) == 0,
		"world replacement invalidates attachments and target identities")
	_check(is_instance_valid(f.target) and f.target.is_inside_tree(), "recovery never takes target lifetime ownership")
	e.set_winch_targets(targets, GENERATION + 1)
	_check(e.attach_tether(Vector2.RIGHT, true), "new generation permits explicit new target admission")
	f.target.free()
	e.advance({}, DT)
	_check(not bool(e.refresh_observation().tether.active) and e.refresh_observation().tether.reason == "attachment_destroyed",
		"destroyed dynamic target invalidates weak attachment before force")
	await _retire(f)


func _source_space_retirement() -> void:
	var f: Dictionary = _fixture(false)
	var e = f.equipment
	var original_space: RID = f.owner.get_world_2d().space
	var replacement_space: RID = PhysicsServer2D.space_create()
	_check(e.attach_tether(Vector2.RIGHT, true), "source-space witness starts attached")
	# Simulate owner handoff, not a machinery operation. No stale bridge step
	# occurs after this endpoint leaves the admitted physics space.
	f.bridge.shutdown()
	PhysicsServer2D.body_set_space(f.chassis.get_rid(), replacement_space)
	var pose_before: Transform2D = Recovery._pose(f.chassis)
	var velocity_before: Vector2 = Recovery._velocity(f.chassis)
	_check(e.reference_attachment().is_empty(), "source-space departure refuses segmented handoff before control")
	_check(not e.advance_in_world({"reel": 1.0}, DT, GENERATION) and not e.configured,
		"source departure retires equipment before applying force")
	_check(e._last_tether_reason == "chassis_space_changed" and e._tether.is_empty() \
		and Recovery._pose(f.chassis) == pose_before and Recovery._velocity(f.chassis) == velocity_before,
		"source-space retirement preserves external pose and momentum")
	_check(not e.attach_tether(Vector2.RIGHT, true), "retired source cannot make a new attachment")
	PhysicsServer2D.body_set_space(f.chassis.get_rid(), original_space)
	PhysicsServer2D.free_rid(replacement_space)
	await _retire(f)


func _dynamic_case(representation: String) -> Dictionary:
	var f: Dictionary = _fixture(true)
	var e = f.equipment
	var targets: Array[RigidBody2D] = [f.target]
	e.set_winch_targets(targets, GENERATION)
	e.set_cable_representation(representation)
	_check(e.attach_tether(Vector2.RIGHT, true), representation + ": attach moving endpoint")
	var initial_distance: float = Recovery._pose(f.chassis).origin.distance_to(Recovery._pose(f.target).origin)
	var maximum_momentum: float = 0.0
	var maximum_force: float = 0.0
	var maximum_power: float = 0.0
	var step_times: Array[float] = []
	var total_times: Array[float] = []
	var finite: bool = true
	for tick: int in range(240):
		var start: int = Time.get_ticks_usec()
		e.advance_in_world({"reel": 1.0 if tick < 120 else 0.0}, DT, GENERATION)
		var physical_start: int = Time.get_ticks_usec()
		f.bridge.step()
		step_times.append(float(Time.get_ticks_usec() - physical_start))
		total_times.append(float(Time.get_ticks_usec() - start))
		var momentum: Vector2 = Recovery._velocity(f.chassis) * f.chassis.mass \
			+ Recovery._velocity(f.target) * f.target.mass
		maximum_momentum = maxf(maximum_momentum, momentum.length())
		var observation: Dictionary = e.refresh_observation()
		maximum_force = maxf(maximum_force, float(observation.recovery.step.get("applied_tension", 0.0)))
		maximum_power = maxf(maximum_power, float(observation.recovery.step.get("motor_power", 0.0)))
		finite = finite and Recovery._pose(f.chassis).is_finite() and Recovery._pose(f.target).is_finite()
	var final_distance: float = Recovery._pose(f.chassis).origin.distance_to(Recovery._pose(f.target).origin)
	_check(bool(e.refresh_observation().tether.active) and finite, representation + ": live finite recovery")
	_check(final_distance < initial_distance - 10.0, representation + ": actual endpoint separation decreases")
	_check(Recovery._pose(f.chassis).origin.x > 82.0 and Recovery._pose(f.target).origin.x < 158.0,
		representation + ": equal and opposite impulses move both bodies")
	_check(maximum_momentum < 0.01, representation + ": isolated total linear momentum conserved")
	_check(maximum_force > 0.0 and maximum_force <= float(e.recovery_limits().max_force) + 0.01,
		representation + ": applied force is nonzero and bounded")
	_check(maximum_power <= float(e.recovery_limits().max_motor_power) + 0.01,
		representation + ": positive motor work remains bounded")
	_check(e.cable_points().size() == (2 if representation == "direct" else 9),
		representation + ": bounded visual line representation")
	var row: Dictionary = {"case": "dynamic_" + representation, "ticks": 240,
		"chassis": Recovery._pose(f.chassis).origin, "target": Recovery._pose(f.target).origin,
		"initial_separation": initial_distance, "final_separation": final_distance,
		"max_momentum_residual": maximum_momentum, "max_tension": maximum_force,
		"max_positive_motor_power": maximum_power, "body_count": 2, "joint_count": 0,
		"physics_step_us": _timings(step_times), "controller_and_step_us": _timings(total_times)}
	rows.append(row)
	var before_release: Transform2D = Recovery._pose(f.chassis)
	var before_velocity: Vector2 = Recovery._velocity(f.chassis)
	e.advance({"release": true, "winch": true, "reel": 1.0}, DT)
	_check(not bool(e.refresh_observation().tether.active) and Recovery._pose(f.chassis) == before_release \
		and Recovery._velocity(f.chassis) == before_velocity, "release wins over simultaneous reel/attach without teleportation")
	await _retire(f)
	return row


func _static_support_and_sleep() -> void:
	var f: Dictionary = _fixture(false)
	var e = f.equipment
	_check(e.attach_tether(Vector2.RIGHT, false), "ground anchor requires an actual static surface")
	PhysicsServer2D.body_set_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, true)
	e.advance({}, DT)
	_check(bool(PhysicsServer2D.body_get_state(f.chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)),
		"slack anchor does not wake a sleeping body")
	_check(float(e.refresh_observation().tether.tension) == 0.0, "unextended anchor applies zero force")
	PhysicsServer2D.body_apply_central_impulse(f.chassis.get_rid(), Vector2(32, 0))
	var length: float = float(e.refresh_observation().tether.length)
	var maximum_slack_force: float = 0.0
	for tick: int in range(60):
		e.advance({"reel": 1.0}, DT)
		f.bridge.step()
		maximum_slack_force = maxf(maximum_slack_force, float(e.refresh_observation().tether.tension))
	_check(maximum_slack_force < 0.001 and is_equal_approx(float(e.refresh_observation().tether.length), length),
		"ground anchor neither pushes into slack nor responds to powered reel")
	_check(not f.chassis.freeze and Recovery._pose(f.chassis).origin.x > 82.0,
		"honest anchor leaves chassis physically movable")
	f.target.free()
	e.advance({}, DT)
	_check(not bool(e.refresh_observation().tether.active) and e.refresh_observation().tether.reason == "terrain_support_removed",
		"removing exact support releases anchor before applying force")
	rows.append({"case": "static_slack_support_loss", "ticks": 61, "maximum_slack_force": maximum_slack_force,
		"final": e.refresh_observation().tether})
	await _retire(f)


func _power_and_overload() -> void:
	var f: Dictionary = _fixture(false)
	var e = f.equipment
	var limits: Dictionary = e.recovery_limits()
	limits.max_motor_power = 20.0
	e.set_recovery_limits(limits)
	_check(e.attach_tether(Vector2.RIGHT, true), "power witness attaches real static support")
	var initial_length: float = float(e.refresh_observation().tether.length)
	var maximum_power: float = 0.0
	var limited_ticks: int = 0
	for tick: int in range(120):
		PhysicsServer2D.body_apply_central_impulse(f.chassis.get_rid(), -Recovery._velocity(f.chassis) * (40.0 * DT))
		e.advance({"reel": 1.0}, DT)
		f.bridge.step()
		var observation: Dictionary = e.refresh_observation().recovery.step
		maximum_power = maxf(maximum_power, float(observation.get("motor_power", 0.0)))
		limited_ticks += 1 if bool(observation.get("power_limited", false)) else 0
	_check(limited_ticks > 0 and maximum_power <= 20.001, "current-step motor power cap actually limits retraction")
	var final_length: float = float(e.refresh_observation().tether.get("length", 0.0))
	_check(final_length < initial_length and final_length > initial_length - 31.0,
		"power-limited winch retracts less than its unloaded speed request")
	rows.append({"case": "power_limited", "ticks": 120, "limited_ticks": limited_ticks,
		"rated_power": 20.0, "max_motor_power": maximum_power, "initial_length": initial_length, "final_length": final_length})
	await _retire(f)
	f = _fixture(false)
	e = f.equipment
	limits = e.recovery_limits()
	limits.max_force = 1000.0
	limits.break_force = 1200.0
	e.set_recovery_limits(limits)
	_check(e.attach_tether(Vector2.RIGHT, false), "overload starts with validated anchor")
	PhysicsServer2D.body_apply_central_impulse(f.chassis.get_rid(), Vector2(-2000, 0))
	f.bridge.step()
	var break_step: int = -1
	var maximum_force: float = 0.0
	var maximum_request: float = 0.0
	for tick: int in range(10):
		e.advance({}, DT)
		var row: Dictionary = e.refresh_observation().recovery.step
		maximum_force = maxf(maximum_force, float(row.get("applied_tension", 0.0)))
		maximum_request = maxf(maximum_request, float(row.get("requested_tension", 0.0)))
		f.bridge.step()
		if not bool(e.refresh_observation().tether.active):
			break_step = tick + 1
			break
	_check(break_step == 3 and e.refresh_observation().tether.reason == "overload",
		"three consecutive measured overload steps release cable")
	_check(maximum_request > 1200.0 and maximum_force <= 1000.001,
		"overload evidence preserves uncapped demand and capped applied force")
	_check(Recovery._pose(f.chassis).is_finite() and Recovery._velocity(f.chassis).is_finite(),
		"overloaded mechanism remains finite")
	rows.append({"case": "overload", "break_step": break_step, "maximum_request": maximum_request,
		"maximum_applied_force": maximum_force, "final": e.refresh_observation().tether})
	await _retire(f)


func _resistance_recovery() -> void:
	var f: Dictionary = _fixture(false)
	var e = f.equipment
	var origin: Vector2 = Recovery._pose(f.chassis).origin
	for tick: int in range(60):
		e.advance({}, DT)
		f.bridge.step()
	_check(Recovery._pose(f.chassis).origin.distance_to(origin) < 0.001,
		"unpowered resistance control does not move by itself")
	_check(e.attach_tether(Vector2.RIGHT, true), "recovery proxy validates distant support")
	var maximum_force: float = 0.0
	var positive_work: float = 0.0
	for tick: int in range(300):
		# Neutral viscous resistance proxy; this is not a mud/soil law.
		var drag: Vector2 = (-Recovery._velocity(f.chassis) * 160.0).limit_length(4000.0)
		PhysicsServer2D.body_apply_central_impulse(f.chassis.get_rid(), drag * DT)
		e.advance({"reel": 1.0}, DT)
		f.bridge.step()
		var row: Dictionary = e.refresh_observation().recovery.step
		maximum_force = maxf(maximum_force, float(row.get("applied_tension", 0.0)))
		positive_work += maxf(0.0, float(row.get("motor_power", 0.0))) * DT
	var displacement: Vector2 = Recovery._pose(f.chassis).origin - origin
	_check(displacement.x > 12.0 and positive_work > 0.0, "bounded winch overcomes a real opposing-force proxy")
	_check(maximum_force <= float(e.recovery_limits().max_force) + 0.001,
		"resisted recovery never bypasses installed force limit")
	rows.append({"case": "viscous_stuck_proxy", "ticks": 360, "displacement": displacement,
		"maximum_tension": maximum_force, "positive_motor_work": positive_work,
		"scope": "external viscous resistance, not deformable mud"})
	await _retire(f)


func _segmented_case(count: int) -> void:
	var f: Dictionary = _fixture(false)
	_check(f.equipment.attach_tether(Vector2.RIGHT, false), "segmented reference starts from an honest anchor")
	f.bridge.shutdown()
	var rope = Segmented.new()
	f.owner.add_child(rope)
	var admission: Error = rope.configure(f.equipment, count, 0.16)
	_check(admission == OK, "segmented reference admits bounded real links: " + str(count))
	if admission != OK:
		rope.queue_free()
		await _retire(f)
		return
	f.rope = rope
	var bodies: Array[RigidBody2D] = f.bodies.duplicate()
	bodies.append_array(rope.bodies())
	var sizes: PackedVector2Array = f.sizes.duplicate()
	sizes.append_array(rope.body_sizes())
	f.bridge = Bridge.new()
	_check(f.bridge.initialize(f.owner.get_world_2d().space, bodies, sizes) == OK, "segmented final body roster admitted")
	f.bridge.step()
	_check(not bool(f.equipment.refresh_observation().tether.active), "segmented reference replaces, never duplicates, endpoint spring")
	PhysicsServer2D.body_apply_central_impulse(f.chassis.get_rid(), Vector2(-96, -16))
	var times: Array[float] = []
	var max_gap: float = 0.0
	var finite: bool = true
	var peak_contacts: int = 0
	for tick: int in range(600):
		finite = rope.advance(GENERATION) and finite
		var started: int = Time.get_ticks_usec()
		f.bridge.step()
		times.append(float(Time.get_ticks_usec() - started))
		var observation: Dictionary = rope.observation()
		finite = finite and bool(observation.finite) and Recovery._pose(f.chassis).is_finite()
		max_gap = maxf(max_gap, float(observation.maximum_joint_gap))
		peak_contacts = maxi(peak_contacts, int(observation.contacts))
	_check(finite and max_gap < 3.0, "segmented reference is finite with bounded pin separation: " + str(count))
	_check(rope.bodies().size() == count and int(rope.observation().joints) == count + 1,
		"segmented cost includes every actual body and joint")
	_check(not bool(rope.observation().force_cap) and rope.observation().reaction_force == null,
		"reference does not invent unobserved solver force or a winch rating")
	rows.append({"case": "segmented_reference", "links": count, "ticks": 600,
		"body_count": count + 1, "joint_count": count + 1, "extra_mass": 0.16,
		"maximum_pin_gap": max_gap, "peak_cable_contacts": peak_contacts,
		"physics_step_us": _timings(times), "end": rope.observation(),
		"scope": "massful pin chain, no powered reel or force-cap equivalence"})
	f.bridge.shutdown()
	var retirement_cause: String = "world_replaced"
	var next_generation: int = GENERATION + 1
	if count == 8:
		next_generation = GENERATION
		retirement_cause = "static_support_removed"
		PhysicsServer2D.body_set_shape_disabled(f.target.get_rid(), 0, true)
	elif count == 12:
		next_generation = GENERATION
		retirement_cause = "static_support_moved"
		var moved: Transform2D = PhysicsServer2D.body_get_state(f.target.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM)
		moved.origin += Vector2(2, 0)
		PhysicsServer2D.body_set_state(f.target.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, moved)
	_check(not rope.advance(next_generation) and rope.bodies().is_empty() \
		and rope.reason == retirement_cause,
		"invalid support retires every segmented body and pin: " + retirement_cause)
	rows.back()["retirement"] = rope.observation()
	_check(is_instance_valid(f.chassis) and is_instance_valid(f.target), "segmented teardown preserves external endpoints")
	await _retire(f)


func _passive_endpoint_case(representation: String) -> void:
	var f: Dictionary = _fixture(false)
	var e = f.equipment
	e.set_cable_representation(representation)
	_check(e.attach_tether(Vector2.RIGHT, false), "matched endpoint control has actual static support")
	var initial_length: float = float(e.refresh_observation().tether.length)
	# Same initial endpoints and source impulse as every segmented case.
	PhysicsServer2D.body_apply_central_impulse(f.chassis.get_rid(), Vector2(-96, -16))
	var times: Array[float] = []
	var max_extension: float = 0.0
	var max_tension: float = 0.0
	var finite: bool = true
	for tick: int in range(600):
		e.advance({}, DT)
		var started: int = Time.get_ticks_usec()
		f.bridge.step()
		times.append(float(Time.get_ticks_usec() - started))
		var observed: Dictionary = e.refresh_observation().tether
		finite = finite and Recovery._pose(f.chassis).is_finite() and bool(observed.active)
		if bool(observed.active):
			max_extension = maxf(max_extension, e._tether_origin().distance_to(Vector2(observed.point)) - initial_length)
			max_tension = maxf(max_tension, float(observed.tension))
	_check(finite and max_tension > 0.0 and max_tension <= float(e.recovery_limits().max_force),
		"matched passive endpoint is finite and obeys force rating: " + representation)
	rows.append({"case": "matched_passive_" + representation, "ticks": 600,
		"body_count": 1, "joint_count": 0, "extra_mass": 0.0, "initial_length": initial_length,
		"initial_impulse": Vector2(-96, -16), "maximum_extension": max_extension,
		"maximum_tension": max_tension, "physics_step_us": _timings(times),
		"scope": "same endpoint geometry and excitation as segmented references; spring compliance differs"})
	await _retire(f)


func _long_loaded_soak() -> void:
	var f: Dictionary = _fixture(false)
	var e = f.equipment
	f.chassis.gravity_scale = 156.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	_check(e.attach_tether(Vector2.RIGHT, true), "loaded endurance anchor admitted")
	var finite: bool = true
	var completed: int = 0
	var maximum_force: float = 0.0
	var maximum_power: float = 0.0
	var maximum_span: float = 0.0
	var maximum_speed: float = 0.0
	var trace: Array[Dictionary] = []
	for tick: int in range(36000):
		# Repeated loaded shortening and payout; no pose/velocity assignments.
		e.advance({"reel": 0.8 * sin(float(tick) * 0.008)}, DT)
		f.bridge.step()
		completed += 1
		var pose: Transform2D = Recovery._pose(f.chassis)
		var velocity: Vector2 = Recovery._velocity(f.chassis)
		finite = finite and pose.is_finite() and velocity.is_finite() and is_finite(Recovery._omega(f.chassis))
		var observation: Dictionary = e.refresh_observation()
		maximum_force = maxf(maximum_force, float(observation.recovery.step.get("applied_tension", 0.0)))
		maximum_power = maxf(maximum_power, float(observation.recovery.step.get("motor_power", 0.0)))
		maximum_speed = maxf(maximum_speed, velocity.length())
		if bool(observation.tether.active):
			maximum_span = maxf(maximum_span, Vector2(observation.tether.mount).distance_to(Vector2(observation.tether.point)))
		if tick % 3600 == 0 or not finite or not bool(observation.tether.active):
			trace.append({"tick": tick, "position": pose.origin, "speed": velocity.length(),
				"force": observation.recovery.step.get("applied_tension", 0.0), "tether": observation.tether})
		if not finite or not bool(observation.tether.active):
			break
		# The bridge owns fixed stepping and leaves the space inactive. Yielding
		# flushes engine frame resources without adding simulation steps.
		if completed % 120 == 0:
			await process_frame
	_check(completed == 36000 and finite and bool(e.refresh_observation().tether.active),
		"ten simulated minutes of loaded reeling remain finite and attached")
	_check(maximum_force <= float(e.recovery_limits().max_force) + 0.001 \
		and maximum_power <= float(e.recovery_limits().max_motor_power) + 0.01,
		"endurance never bypasses installed force or positive-power limits")
	_check(maximum_span < 320.0, "endurance remains within the bounded attachment envelope")
	rows.append({"case": "loaded_winch_endurance", "ticks": completed, "simulated_seconds": completed * DT,
		"maximum_tension": maximum_force, "maximum_positive_motor_power": maximum_power,
		"maximum_span": maximum_span, "maximum_speed": maximum_speed,
		"body_count": 1, "joint_count": 0, "trace": trace,
		"scope": "ten-minute simulated 156-cell/s2 gravity load with repeated reel/payout; not process-memory proof"})
	await _retire(f)


func _lifecycle_soak() -> void:
	var completed_ticks: int = 0
	for cycle: int in range(24):
		var f: Dictionary = _fixture(true)
		var e = f.equipment
		var targets: Array[RigidBody2D] = [f.target]
		e.set_winch_targets(targets, GENERATION)
		_check(e.attach_tether(Vector2.RIGHT, true), "create/operate cycle attaches: " + str(cycle))
		for tick: int in range(120):
			e.advance({"reel": sin(float(tick) / 20.0)}, DT)
			f.bridge.step()
			completed_ticks += 1
		_check(Recovery._pose(f.chassis).is_finite() and Recovery._pose(f.target).is_finite(),
			"create/operate cycle remains finite: " + str(cycle))
		var pose_before: Transform2D = Recovery._pose(f.chassis)
		var velocity_before: Vector2 = Recovery._velocity(f.chassis)
		e.advance({"reel": NAN}, DT)
		_check(not bool(e.refresh_observation().tether.active) and Recovery._pose(f.chassis) == pose_before \
			and Recovery._velocity(f.chassis) == velocity_before, "invalid controls cannot apply an impulse: " + str(cycle))
		e.shutdown()
		_check(not e.configured and e.bodies().is_empty() and e._tether.is_empty() and e._winch_targets.is_empty(),
			"teardown leaves no owned bodies, attachment or weak admission: " + str(cycle))
		await _retire(f)
	rows.append({"case": "create_operate_destroy", "cycles": 24, "ticks": completed_ticks,
		"scope": "actual Rapier operations and explicit ownership retirement; not process-memory leak proof"})


func _timings(values: Array[float]) -> Dictionary:
	values.sort()
	if values.is_empty():
		return {}
	return {"count": values.size(), "p50": values[int(ceil(0.50 * values.size())) - 1],
		"p95": values[int(ceil(0.95 * values.size())) - 1],
		"p99": values[int(ceil(0.99 * values.size())) - 1], "max": values.back()}


func _finish(started: int) -> void:
	var encoded: String = JSON.stringify(_json_value({"suite": "machinery-recovery-v1", "checks": checks,
		"failures": failures, "rows": rows, "wall_ms": float(Time.get_ticks_usec() - started) / 1000.0,
		"godot": Engine.get_version_info().string, "physics_engine": ProjectSettings.get_setting("physics/2d/physics_engine", ""),
		"physical_owner_acceptance": false, "scope": "actual selected Rapier; neutral static/viscous fixtures, not native soil evolution"}))
	print("MACHINERY_RECOVERY_RESULT " + encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--machinery-output="):
			var output := FileAccess.open(argument.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if output != null:
				output.store_string(encoded + "\n")
	quit(0 if failures.is_empty() else 1)


func _json_value(value: Variant) -> Variant:
	if value is Vector2:
		return [value.x, value.y]
	if value is Dictionary:
		var result: Dictionary = {}
		for key: Variant in value:
			result[str(key)] = _json_value(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value:
			result.append(_json_value(item))
		return result
	return value
