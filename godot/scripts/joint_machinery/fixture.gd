extends RefCounted
## Private, opt-in apparatus. The inherited bridge is its sole step owner.
const Act = preload("res://scripts/joint_machinery/actuation.gd")
const Body = preload("res://scripts/machinery_lab/crane_tools.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0 / 60.0
const KINDS: Array[String] = ["loaded_hinge", "reaction_wheel", "four_bar", "oscillator", "tether", "guided_suspension"]
var viewport: SubViewport
var scene: Node2D
var camera: Camera2D
var bridge: RefCounted
var bodies: Array[RigidBody2D] = []
var sizes := PackedVector2Array()
var joints: Array[Joint2D] = []
var pins: Array[Dictionary] = []
var line: Line2D
var kind: String
var fault: String = ""
var ticks: int = 0
var released: bool = false
var last: Dictionary = {}
var durations := PackedFloat64Array()
var _closed: bool = false
var load_scale_value: float = 1.0
var gravity_scale_value: float = 1.0
var restored_tick_offset: int = 0
var guides: Array[Dictionary] = []

func supported_kinds() -> Array[String]:
	return KINDS

func _build_extra(_gravity: float, _load: float) -> bool:
	return false

func _advance_extra(_command: Dictionary) -> Dictionary:
	return Act._refusal("unknown_specimen")

func setup(parent: Node, which: String, load_scale: float = 1.0, gravity_scale: float = 1.0) -> Error:
	if viewport != null or _closed or which not in supported_kinds():
		return ERR_INVALID_PARAMETER
	if not Act._number(load_scale, 0.25, 4.0) or not Act._number(gravity_scale, 0.0, 2.0):
		return ERR_INVALID_PARAMETER
	kind = which
	load_scale_value = load_scale
	gravity_scale_value = gravity_scale
	_begin_space(parent)
	var g: float = 156.0 * gravity_scale
	match kind:
		"loaded_hinge":
			var a := _body(Vector2.ZERO, Vector2(12, 18), 8.0, 0.0, true)
			var arm := _body(Vector2(25, 0), Vector2(50, 5), 2.0 * load_scale, g)
			var pin := _pin(a, arm, Vector2.ZERO)
			pin.angular_limit_enabled = true
			pin.angular_limit_lower = -1.3
			pin.angular_limit_upper = 1.3
		"reaction_wheel":
			var frame := _body(Vector2.ZERO, Vector2(56, 10), 8.0, 0.0)
			var rotor := _body(Vector2.ZERO, Vector2(5, 35), 2.0 * load_scale, 0.0)
			_pin(frame, rotor, Vector2.ZERO)
		"four_bar":
			var left := Vector2(-32, 0)
			var right := Vector2(32, 0)
			var offset := Vector2(36, 0).rotated(-0.7)
			var base := _body(Vector2.ZERO, Vector2(64, 5), 8.0, 0.0, true)
			var l := _body(left + offset * 0.5, Vector2(36, 4), 1.0, 0.0, false, -0.7)
			var crossbar := _body(offset, Vector2(64, 5), 2.0 * load_scale, 0.0)
			var rr := _body(right + offset * 0.5, Vector2(36, 4), 1.0, 0.0, false, -0.7)
			_pin(base, l, left)
			_pin(l, crossbar, left + offset)
			_pin(crossbar, rr, right + offset)
			_pin(rr, base, right)
		"oscillator":
			_body(Vector2(-40, 0), Vector2(14, 14), 2.0, 0.0)
			_body(Vector2(40, 0), Vector2(18, 18), 4.0 * load_scale, 0.0)
		"tether":
			_body(Vector2(0, -50), Vector2(16, 12), 8.0, 0.0, true)
			_body(Vector2(24, 20), Vector2(18, 18), 4.0 * load_scale, g)
		"guided_suspension":
			var frame := _body(Vector2(0, -50), Vector2(26, 10), 8.0, 0.0, true)
			var load_body := _body(Vector2(0, -30), Vector2(20, 12), 3.0 * load_scale, g)
			for offset: float in [-3.0, 3.0]:
				var rail := GrooveJoint2D.new()
				rail.position = Vector2(0, -50 + offset)
				rail.length = 95.0
				rail.initial_offset = 20.0
				_add_joint(rail, frame, load_body)
		_:
			if not _build_extra(g, load_scale):
				shutdown()
				return ERR_INVALID_PARAMETER
	return _admit_space()

func _begin_space(parent: Node) -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(960, 540)
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(viewport)
	scene = Node2D.new()
	viewport.add_child(scene)
	camera = Camera2D.new()
	camera.position = Vector2(0.0, 15.0)
	camera.zoom = Vector2(3.0, 3.0)
	scene.add_child(camera)

func _admit_space() -> Error:
	line = Line2D.new()
	line.width = 1.0
	line.default_color = Color("e9ba68")
	scene.add_child(line)
	bridge = Bridge.new()
	var admission: Error = bridge.initialize(scene.get_world_2d().space, bodies, sizes)
	if admission != OK:
		fault = "Selected Rapier refused fixture: " + str(admission)
		shutdown()
		return admission
	if not is_equal_approx(bridge.fixed_delta(), DT):
		fault = "Fixture requires inherited 60 Hz step."
		shutdown()
		return ERR_INVALID_DATA
	_refresh_line()
	return OK

func _body(position_value: Vector2, size: Vector2, mass_value: float, gravity: float, frozen: bool = false, angle: float = 0.0) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = position_value
	body.rotation = angle
	body.mass = mass_value
	body.inertia = mass_value * size.length_squared() / 12.0
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector2.ZERO
	body.freeze = frozen
	body.gravity_scale = gravity / maxf(0.001, float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	# Isolated mechanism trials: deliberately exclude incidental link contacts.
	# Contact-heavy specimens require their own comparison.
	body.collision_layer = 0
	body.collision_mask = 0
	var shape := RectangleShape2D.new()
	shape.size = size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	var graphic := Polygon2D.new()
	var h: Vector2 = size * 0.5
	graphic.polygon = PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)])
	var colours: Array[Color] = [Color("617d93"), Color("ecb36a"), Color("7ebca8"), Color("bc95d0")]
	graphic.color = colours[bodies.size() % colours.size()]
	body.add_child(graphic)
	scene.add_child(body)
	bodies.append(body)
	sizes.append(size)
	return body

func _add_joint(joint: Joint2D, a: RigidBody2D, b: RigidBody2D) -> void:
	joint.disable_collision = true
	scene.add_child(joint)
	joint.node_a = joint.get_path_to(a)
	joint.node_b = joint.get_path_to(b)
	joints.append(joint)
	if joint is GrooveJoint2D:
		var groove: GrooveJoint2D = joint
		var origin: Vector2 = groove.global_position
		var axis: Vector2 = Vector2.DOWN.rotated(groove.global_rotation)
		var frame_a: Transform2D = Body.pose(a)
		guides.append({"a": a, "b": b, "start": frame_a.affine_inverse() * origin,
			"axis": axis.rotated(-frame_a.get_rotation()), "length": groove.length,
			"lb": Body.pose(b).affine_inverse() * (origin + axis * groove.initial_offset)})

func _pin(a: RigidBody2D, b: RigidBody2D, anchor: Vector2) -> PinJoint2D:
	var joint := PinJoint2D.new()
	joint.position = anchor
	joint.softness = 0.0
	_add_joint(joint, a, b)
	pins.append({"a": a, "b": b, "la": Body.pose(a).affine_inverse() * anchor, "lb": Body.pose(b).affine_inverse() * anchor})
	return joint

func release() -> void:
	if released or _closed: return
	released = true
	# Remove actual constraints before retiring any body. Bodies keep pose/motion.
	for j: Joint2D in joints:
		j.free()
	joints.clear()
	pins.clear()
	guides.clear()

func step(command: Dictionary = {}) -> Dictionary:
	if _closed or bridge == null or not fault.is_empty():
		return {"fault": fault if not fault.is_empty() else "fixture_closed"}
	var begin: int = Time.get_ticks_usec()
	if command.get("release", false) == true: release()
	if released:
		last = {"admitted": true, "impulse": 0.0, "effort": 0.0, "released": true}
	elif kind in ["loaded_hinge", "reaction_wheel", "four_bar"]:
		var default_target: float = 1.0 if kind == "reaction_wheel" else -0.8
		var mode: String = str(command.get("mode", "velocity" if kind == "reaction_wheel" else "position"))
		last = Act.rotary(bodies[0], bodies[1], mode, float(command.get("target", default_target)), 3.0,
			float(command.get("damping", 8000.0 if kind == "loaded_hinge" else 1800.0)), 1.5,
			float(command.get("effort", 12000.0)), float(command.get("power", 40000.0)), DT)
	elif kind in ["oscillator", "tether", "guided_suspension"]:
		var rest: float = 90.0 if kind == "tether" else (45.0 if kind == "guided_suspension" else 48.0)
		var spring: float = 60.0 if kind in ["tether", "guided_suspension"] else 12.0
		last = Act.axial(bodies[0], bodies[1], Vector2.ZERO, Vector2.ZERO, float(command.get("target", rest)),
			float(command.get("stiffness", spring)), float(command.get("damping", 40.0 if kind == "tether" else (12.0 if kind != "oscillator" else 6.0))),
			float(command.get("effort", 2000.0)), float(command.get("power", 100000.0 if kind == "tether" else 10000.0)), kind == "tether", DT)
	else:
		last = _advance_extra(command)
	if not bool(last.get("admitted", false)):
		fault = str(last.get("reason", "controller_refused"))
		return observation()
	bridge.step()
	ticks += 1
	if durations.size() >= 1800: durations.remove_at(0)
	durations.append((Time.get_ticks_usec() - begin) / 1000.0)
	_refresh_line()
	var result: Dictionary = observation()
	if not bool(result.finite): fault = "Nonfinite authoritative body state"
	return result

func _refresh_line() -> void:
	if not is_instance_valid(line): return
	if released or kind not in ["oscillator", "tether", "guided_suspension"]:
		line.clear_points()
		return
	line.points = PackedVector2Array([Body.pose(bodies[0]).origin, Body.pose(bodies[1]).origin])
	line.default_color = Color("71818b") if bool(last.get("slack", false)) else Color("e9ba68")

func observation() -> Dictionary:
	var finite: bool = true
	var momentum := Vector2.ZERO
	var angular: float = 0.0
	var error: float = 0.0
	for body: RigidBody2D in bodies:
		var frame: Transform2D = Body.pose(body)
		var speed: Vector2 = Body.velocity(body)
		var omega: float = Body.omega(body)
		finite = finite and frame.is_finite() and speed.is_finite() and is_finite(omega)
		momentum += body.mass * speed
		angular += body.inertia * omega + frame.origin.cross(body.mass * speed)
	for pin: Dictionary in pins:
		error = maxf(error, ((Body.pose(pin.a) * Vector2(pin.la)) - (Body.pose(pin.b) * Vector2(pin.lb))).length())
	var rel_angle: float = wrapf(Body.pose(bodies[1]).get_rotation() - Body.pose(bodies[0]).get_rotation(), -PI, PI)
	return {"kind": kind, "ticks": ticks, "actual_steps": bridge.manual_step_count() if bridge != null else 0,
		"restored_tick_offset": restored_tick_offset,
		"finite": finite, "body_count": bodies.size(), "joint_count": joints.size(), "pin_error": error,
		"relative_angle": rel_angle, "relative_omega": Body.omega(bodies[1]) - Body.omega(bodies[0]),
		"length": Body.pose(bodies[0]).origin.distance_to(Body.pose(bodies[1]).origin),
		"momentum": momentum.length(), "angular_momentum": angular, "receipt": last.duplicate(true),
		"solver_ms": bridge.last_step_time_ms() if bridge != null else 0.0,
		"released": released, "fault": fault}

func timing() -> Dictionary:
	if durations.is_empty(): return {}
	var sorted: PackedFloat64Array = durations.duplicate()
	sorted.sort()
	return {"samples": sorted.size(), "p50_ms": sorted[int((sorted.size() - 1) * 0.50)],
		"p95_ms": sorted[int((sorted.size() - 1) * 0.95)], "p99_ms": sorted[int((sorted.size() - 1) * 0.99)],
		"scope": "controller + bridge + line update; excludes observation and draw"}

func shutdown() -> void:
	if _closed: return
	release()
	_closed = true
	if bridge != null:
		bridge.shutdown()
		bridge = null
	if is_instance_valid(viewport): viewport.free()
	bodies.clear()
	sizes.clear()
