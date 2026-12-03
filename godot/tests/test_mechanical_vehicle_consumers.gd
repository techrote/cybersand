extends SceneTree

const Fixture = preload("res://tests/support/mechanical_consumer_fixture.gd")
const Forces = preload("res://scripts/mechanical_environmental_forces.gd")
const Boat = preload("res://scripts/pixelboat_controller.gd")
const BoatProfile = preload("res://scripts/pixelboat_profile.gd")
const Flight = preload("res://scripts/pixelflyers/flight_model.gd")
const Owner = preload("res://scripts/rapier_owned_session.gd")
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var actual_steps: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error("MECHANICAL_VEHICLE_CONSUMERS: " + label)

func _hull(definition: Dictionary) -> Dictionary:
	var hull: Dictionary = definition.parts[0]
	var body: Dictionary = Fixture.body(101, Vector2(100, 100), hull.inertia, false, Vector2(1.25, -0.75))
	body.mass = hull.mass
	body.shapes = []
	for rectangle: Dictionary in hull.collision_rects:
		body.shapes.append({"kind": "rectangle", "data": rectangle.size,
			"pose": Transform2D(0.0, rectangle.center), "disabled": false})
	return body

func _boats() -> void:
	for id: StringName in BoatProfile.IDS:
		var definition: Dictionary = BoatProfile.definition(id)
		var body: Dictionary = _hull(definition)
		var fixture: RefCounted = Fixture.new()
		_check(fixture.setup(self, Fixture.description([body])).ok, str(id) + " exact donor hull")
		var controller: RefCounted = Boat.new()
		_check(controller.configure(definition.boat, definition.boat_thrust), str(id) + " original controls")
		var max_linear_error: float = 0.0
		var max_angular_error: float = 0.0
		for step: int in range(120):
			var sample: Dictionary = fixture.adapter.sample()
			_check(sample.get("ok", false), str(id) + " actual completed sample")
			if not sample.get("ok", false):
				break
			var before: Dictionary = fixture.state(101)
			var action: Dictionary = {"move": Vector2(0.025, -1.0 if step < 80 else 1.0), "effort": 1.0,
				"boat": {"pump": step == 60, "unweight": step == 60}}
			var control: Dictionary = controller.advance(action, Transform2D(before.pose).get_rotation(),
				Vector2(definition.propulsor_mount) - Vector2(body.com), 1.0, Fixture.DT, before.angular, body.inertia)
			var plan: Dictionary = Forces.boat(sample, 101, control, definition.propulsor_mount, Vector2.ZERO)
			_check(plan.get("ok", false), str(id) + " original point thrust translated")
			if not plan.get("ok", false):
				break
			var expected_linear: Vector2 = Vector2(before.linear) + Vector2(control.force) * Fixture.DT / float(body.mass)
			var expected_angular: float = float(before.angular) + float(control.torque) * Fixture.DT / float(body.inertia)
			_check(fixture.deliver(sample, plan.intents).ok, str(id) + " sole owner advances vessel")
			actual_steps += 1
			var after: Dictionary = fixture.state(101)
			var linear_error: float = Vector2(after.linear).distance_to(expected_linear)
			var angular_error: float = absf(float(after.angular) - expected_angular)
			max_linear_error = maxf(max_linear_error, linear_error)
			max_angular_error = maxf(max_angular_error, angular_error)
			_check(linear_error < 0.0001 and angular_error < 0.00003, str(id) + " physical thrust and residual torque")
			if step == 60:
				_check(control.gravity_multiplier == 1.0, str(id) + " original simultaneous Pump/Unweight neutral")
		var final: Dictionary = fixture.state(101)
		_check(Transform2D(final.pose).origin.distance_to(body.pose.origin) > 5.0, str(id) + " actual propelled hull travel")
		controller.cancel()
		_check(controller.throttle == 0.0, str(id) + " original held-control cancellation")
		rows.append({"family": "boat", "vessel": str(id), "executed_steps": fixture.candidate._owner.manual_step_count(),
			"compound_rectangles": body.shapes.size(), "linear_error_max": max_linear_error,
			"angular_error_max": max_angular_error, "final_position": [final.pose.origin.x, final.pose.origin.y],
			"native_water": false})
		_check((await fixture.retire()).get("complete", false), str(id) + " natural retirement")

func _flight() -> void:
	var fixture: RefCounted = Fixture.new()
	var body: Dictionary = Fixture.body(101, Vector2(100, 120), 80.0, false, Vector2(1, -0.5))
	body.velocity = Vector2(45, -2)
	body.omega = 0.05
	body.pose = Transform2D(-0.1, body.pose.origin)
	body.rest_pose = body.pose
	body.shapes[0].data = Vector2(24, 3)
	_check(fixture.setup(self, Fixture.description([body])).ok, "aerial assembly")
	var model: RefCounted = Flight.new()
	var profile: Dictionary = Flight.default_profile("surfaces")
	profile.gravity = 0.0
	profile.max_thrust = 80.0
	profile.max_acceleration = 300.0
	profile.max_angular_acceleration = 20.0
	_check(model.configure(profile), "original distributed flight model configured")
	var max_linear_error: float = 0.0
	var max_angular_error: float = 0.0
	var host_seconds: float = 0.0
	var distinct_surface_winds: int = 0
	for step: int in range(240):
		var sample: Dictionary = fixture.adapter.sample()
		_check(sample.get("ok", false), "aerial completed frontier")
		if not sample.get("ok", false):
			break
		var before: Dictionary = fixture.state(101)
		var motion: Dictionary = {"position": before.pose.origin, "velocity": before.linear,
			"angle": before.pose.get_rotation(), "angular_velocity": before.angular,
			"mass": body.mass, "inertia": body.inertia, "center_of_mass": body.com}
		# All surfaces use the same externally owned completed-host time.
		var air: Dictionary = {"valid": true, "density": 1.2, "wind": Vector2(3 + sin(host_seconds), -0.5),
			"surface_samples": [{"id": "main_wing", "density": 1.2, "wind": Vector2(3 + sin(host_seconds), -0.5)},
				{"id": "tail", "density": 1.19, "wind": Vector2(2 + sin(host_seconds), -0.25)}]}
		var result: Dictionary = model.advance(motion, {"thrust": 0.45, "torque": 0.01, "assistance": "manual"}, air, Fixture.DT)
		_check(result.get("valid", false), "original aero law evaluated")
		var plan: Dictionary = Forces.flight(sample, 101, result)
		_check(plan.get("ok", false), "distributed aero point forces and residual torque translated")
		if not plan.get("ok", false):
			break
		var altered: Dictionary = result.duplicate(true)
		altered.total_torque += 1.0
		_check(not Forces.flight(sample, 101, altered).get("ok", false), "duplicated or mismatched aero torque refused")
		var expected_linear: Vector2 = Vector2(before.linear) + Vector2(result.total_force) * Fixture.DT / float(body.mass)
		var expected_angular: float = float(before.angular) + float(result.total_torque) * Fixture.DT / float(body.inertia)
		_check(fixture.deliver(sample, plan.intents).ok, "one aerial owner advance")
		actual_steps += 1
		host_seconds += Fixture.DT
		var after: Dictionary = fixture.state(101)
		var linear_error: float = Vector2(after.linear).distance_to(expected_linear)
		var angular_error: float = absf(float(after.angular) - expected_angular)
		max_linear_error = maxf(max_linear_error, linear_error)
		max_angular_error = maxf(max_angular_error, angular_error)
		_check(linear_error < 0.0001 and angular_error < 0.00004, "actual distributed force response matches original total wrench")
		if result.surfaces.size() == 2 and result.surfaces[0].wind != result.surfaces[1].wind:
			distinct_surface_winds += 1
	_check(distinct_surface_winds == 240, "original spatial atmosphere samples preserved each step")
	_check(absf(host_seconds - 4.0) < 0.0000001, "shared atmosphere time advances only on completed owner steps")
	rows.append({"family": "aerial", "executed_steps": fixture.candidate._owner.manual_step_count(),
		"distinct_surface_samples": distinct_surface_winds, "completed_host_seconds": host_seconds,
		"linear_error_max": max_linear_error, "angular_error_max": max_angular_error, "native_structural_damage": false})
	_check((await fixture.retire()).get("complete", false), "aerial resources retire")

func _traction(fixed_support: bool) -> void:
	var fixture: RefCounted = Fixture.new()
	var chassis: Dictionary = Fixture.body(101, Vector2(100, 100), 200.0, false, Vector2(1, 0.5))
	chassis.shapes[0].data = Vector2(48, 8)
	chassis.layer = 1
	var support: Dictionary = Fixture.body(202, Vector2(100, 120), 400.0, fixed_support, Vector2(-2, 0.25))
	support.mass = 4.0
	support.shapes[0].data = Vector2(64, 8)
	support.layer = 2
	_check(fixture.setup(self, Fixture.description([chassis, support])).ok, "tracked support assembly")
	var sample: Dictionary = fixture.adapter.sample()
	var contacts: Array = []
	var space: PhysicsDirectSpaceState2D = PhysicsServer2D.space_get_direct_state(fixture.candidate._view.world_2d.space)
	for x: float in [-18.0, -12.0, -6.0, 6.0, 12.0, 18.0]:
		var from: Vector2 = chassis.pose * Vector2(x, 3)
		var query := PhysicsRayQueryParameters2D.create(from, from + Vector2.DOWN * 30.0, 2)
		var hit: Dictionary = space.intersect_ray(query)
		_check(not hit.is_empty() and hit.get("rid") == fixture.candidate._bodies[202].get_rid(), "actual suspension ray finds admitted support")
		if hit.is_empty():
			continue
		contacts.append({"generation": sample.snapshot.generation, "step": sample.snapshot.step,
			"point": hit.position, "normal": hit.normal, "compression": 16.0 - from.distance_to(hit.position),
			"support": 1.0, "friction": 0.8, "support_id": 202,
			"support_velocity": Vector2.ZERO, "bearing_suppressed": false})
	var ratings: Dictionary = {"spring_stiffness": 40.0, "spring_damping": 4.0,
		"traction_stiffness": 8.0, "traction": 0.6, "load_limit": 20.0}
	var plan: Dictionary = Forces.virtual_contacts(sample, 101, contacts, ratings, 4.0)
	_check(plan.get("ok", false) and plan.get("contacts", []).size() == 6, "six actual virtual contacts planned")
	if plan.get("ok", false):
		var impulse := Vector2.ZERO
		var angular_a: float = 0.0
		var angular_b: float = 0.0
		for row: Dictionary in plan.contacts:
			impulse += Vector2(row.impulse)
			angular_a += (Vector2(row.point) - chassis.pose * Vector2(chassis.com)).cross(Vector2(row.impulse))
			angular_b += (Vector2(row.point) - support.pose * Vector2(support.com)).cross(-Vector2(row.impulse))
			_check(absf(float(row.traction_force)) <= 0.6 * 0.8 * float(row.normal_load) + 0.00001, "finite friction cone")
		_check(fixture.deliver(sample, plan.intents).ok, "actual suspension/traction command step")
		actual_steps += 1
		var after_a: Dictionary = fixture.state(101)
		var after_b: Dictionary = fixture.state(202)
		_check(Vector2(after_a.linear).distance_to(impulse / 2.0) < 0.00003 and absf(after_a.angular - angular_a / 200.0) < 0.00003,
			"actual chassis point response")
		if fixed_support:
			_check(after_b.linear == Vector2.ZERO and after_b.angular == 0.0 and Vector2(plan.external_impulse).distance_to(-impulse) < 0.00003,
				"fixed terrain external reaction is explicit")
		else:
			_check(Vector2(after_b.linear).distance_to(-impulse / 4.0) < 0.00003 and absf(after_b.angular - angular_b / 400.0) < 0.00003,
				"independent support gets same-point reciprocal reaction")
			_check((Vector2(after_a.linear) * 2.0 + Vector2(after_b.linear) * 4.0).length() < 0.00003, "actual total linear momentum closes")
		var fresh: Dictionary = fixture.adapter.sample()
		_check(not Forces.virtual_contacts(fresh, 101, contacts, ratings, 4.0).get("ok", false), "old contact generation/step cannot replay")
		rows.append({"family": "tracked", "fixed_support": fixed_support, "actual_queries": contacts.size(),
			"executed_steps": 1, "chassis_impulse": [impulse.x, impulse.y],
			"external_reaction": [plan.external_impulse.x, plan.external_impulse.y], "native_excavation": false})
	_check((await fixture.retire()).get("complete", false), "tracked resources retire")

func _run() -> void:
	await _boats()
	await _flight()
	await _traction(false)
	await _traction(true)
	_check((get_meta(Owner.LEASES_META, {}) as Dictionary).is_empty(), "all vehicle owners retire")
	print("MECHANICAL_VEHICLE_CONSUMERS ", JSON.stringify({"ok": failures.is_empty(), "checks": checks,
		"failures": failures, "actual_steps": actual_steps, "measurements": rows,
		"engine": Engine.get_version_info(), "physics_server": PhysicsServer2D.get_class(),
		"scope": "original vessel/aero laws and actual ray support through common owner; full applications remain unmigrated"}))
	quit(0 if failures.is_empty() else 1)
