class_name CyberMachineryCraneFixture
extends RefCounted

# One isolated apparatus shared by graphical evaluation and actual-Rapier tests.
# This fixture owns a private space; components never own or advance the clock.
const Tools = preload("res://scripts/machinery_lab/crane_tools.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0 / 60.0
var viewport: SubViewport
var scene: Node2D
var chassis: RigidBody2D
var payload: RigidBody2D
var machine: Node2D
var boom: Node2D
var support: StaticBody2D
var bridge: RefCounted
var kind: String = ""
var fault: String = ""
var ticks: int = 0
var timings := PackedFloat64Array()
var _bodies: Array[RigidBody2D] = []
var _sizes := PackedVector2Array()
var _closed: bool = false
var _is_baseline: bool = false
var _timing_summary: Dictionary = {}
var _restored: bool = false


func setup(parent: Node, requested_kind: String, options: Dictionary = {}) -> Error:
	if viewport != null or _closed: return ERR_ALREADY_IN_USE
	if requested_kind not in Tools.KINDS and requested_kind != "crane": return ERR_INVALID_PARAMETER
	kind = requested_kind
	_is_baseline = kind == "crane"
	viewport = SubViewport.new()
	viewport.name = "MachineryCraneSpace"
	viewport.size = Vector2i(960, 540)
	viewport.world_2d = World2D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(viewport)
	scene = Node2D.new()
	viewport.add_child(scene)
	var camera := Camera2D.new()
	camera.position = Vector2(215.0, 195.0)
	camera.zoom = Vector2(3.0, 3.0)
	scene.add_child(camera)
	var gravity: float = float(options.get("gravity", 0.0 if kind == "turret_azimuth" else 156.0))
	var chassis_size: Vector2 = options.get("chassis_size", Vector2(48.0, 8.0))
	chassis = _body(Vector2(185.0, 200.0), chassis_size, 10.0, gravity, Vector2.ZERO, Color("#647e94"))
	chassis.freeze = bool(options.get("fixed_base", true))
	if options.has("pedestal_width"):
		support = _floor(215.0, float(options.pedestal_width), 22.0)
		if bool(options.get("floor", true)): _floor(265.0)
	elif bool(options.get("floor", true)):
		support = _floor(232.0)
	var admitted: Error
	if _is_baseline:
		machine = Equipment.new()
		scene.add_child(machine)
		var spec: Dictionary = Equipment.default_spec("crane")
		spec.gravity = gravity
		spec.outriggers = bool(options.get("outriggers", false))
		admitted = machine.configure(chassis, spec, scene.get_world_2d().space, 1)
	else:
		machine = Tools.new()
		scene.add_child(machine)
		var spec: Dictionary = Tools.default_spec(kind)
		spec.gravity = gravity
		if options.get("spec") is Dictionary: spec.merge(options.spec, true)
		admitted = machine.configure(chassis, spec, int(options.get("generation", 1)), scene.get_world_2d().space)
	if admitted != OK:
		fault = "Component admission failed: " + str(admitted)
		return admitted
	_bodies = [chassis]
	_bodies.append_array(machine.bodies())
	_sizes = PackedVector2Array([chassis_size])
	_sizes.append_array(machine.body_sizes())
	if bool(options.get("outboard_load", false)):
		boom = Tools.new()
		scene.add_child(boom)
		var boom_spec: Dictionary = Tools.default_spec("telescope")
		boom_spec.gravity = gravity
		boom_spec.initial = 40.0
		# Deliberate stability-lab load; explicit rating differs from the new
		# component's ordinary 24,000-unit moment envelope.
		boom_spec.attachment_moment_limit = 60000.0
		if boom.configure(chassis, boom_spec, int(options.get("generation", 1)), scene.get_world_2d().space) != OK:
			fault = "Outboard laboratory boom admission failed."
			return ERR_CANT_CREATE
		_bodies.append_array(boom.bodies())
		_sizes.append_array(boom.body_sizes())
	var payload_mass: float = float(options.get("payload_mass", 0.0))
	if payload_mass > 0.0:
		var size: Vector2 = options.get("payload_size", Vector2(6.0, 6.0))
		var com: Vector2 = options.get("payload_com", Vector2.ZERO)
		var socket: Vector2 = Tools.pose(machine.bodies()[machine._bucket_index]).origin + Vector2.DOWN * 8.0 if _is_baseline else (boom.socket_point() if boom != null else machine.socket_point())
		payload = _body(socket + Vector2(0.0, size.y * 0.5), size, payload_mass, gravity, com, Color("#d3a666"))
		_bodies.append(payload)
		_sizes.append(size)
	bridge = Bridge.new()
	admitted = bridge.initialize(scene.get_world_2d().space, _bodies, _sizes)
	if admitted != OK:
		fault = "Selected Rapier bridge admission failed: " + str(admitted)
		return admitted
	bridge.step()
	if payload != null:
		var carrier: Node2D = boom if boom != null else machine
		var attached: bool = machine.attach_grapple() if _is_baseline else carrier.attach_tool(payload,
			{"id": "fixture-payload", "socket": Vector2(0.0, -_sizes[-1].y * 0.5)}, int(options.get("generation", 1)))
		if not attached:
			fault = "Physical payload socket did not attach."
			return ERR_CANT_CONNECT
	return OK


func _body(position_value: Vector2, size: Vector2, mass_value: float, gravity: float, com: Vector2, colour: Color) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = position_value
	body.mass = mass_value
	body.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = com
	body.inertia = mass_value * (size.length_squared() / 12.0 + com.length_squared())
	body.gravity_scale = gravity / float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	body.max_contacts_reported = 8
	body.contact_monitor = true
	var shape := RectangleShape2D.new()
	shape.size = size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	var graphic := Polygon2D.new()
	var half: Vector2 = size * 0.5
	graphic.polygon = PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)])
	graphic.color = colour
	body.add_child(graphic)
	scene.add_child(body)
	return body


func _floor(y: float, width: float = 480.0, height: float = 8.0) -> StaticBody2D:
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(185.0, y)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, height)
	collider.shape = shape
	floor_body.add_child(collider)
	var graphic := Polygon2D.new()
	graphic.polygon = PackedVector2Array([Vector2(-width * 0.5, -height * 0.5), Vector2(width * 0.5, -height * 0.5), Vector2(width * 0.5, height * 0.5), Vector2(-width * 0.5, height * 0.5)])
	graphic.color = Color("#364b48")
	floor_body.add_child(graphic)
	scene.add_child(floor_body)
	return floor_body


func step(input: Dictionary = {}) -> Dictionary:
	if _closed or bridge == null or not fault.is_empty(): return {"fault": fault}
	var begin: int = Time.get_ticks_usec()
	machine.advance(input, DT)
	if boom != null: boom.advance({}, DT)
	bridge.step()
	var usec: int = Time.get_ticks_usec() - begin
	if timings.size() >= 3600: timings.remove_at(0)
	timings.append(usec / 1000.0)
	ticks += 1
	if ticks % 60 == 0: _timing_summary = _percentiles()
	var result: Dictionary = observation()
	if not str(result.get("fault", "")).is_empty(): fault = str(result.fault)
	return result


func observation() -> Dictionary:
	var result: Dictionary = machine.refresh_observation() if _is_baseline else machine.observation()
	result["ticks"] = ticks
	result["fixture_kind"] = kind
	result["fixed_reaction_frame"] = chassis.freeze
	result["total_body_count"] = _bodies.size()
	result["total_joint_count"] = int(result.get("joint_count", 0))
	if boom != null:
		result["outboard_boom"] = boom.observation()
		result["total_joint_count"] += int(result.outboard_boom.joint_count)
	result["chassis_angle"] = Tools.pose(chassis).get_rotation()
	result["chassis_position"] = Tools.pose(chassis).origin
	result["solver_ms"] = _timing_summary.duplicate()
	if payload != null and is_instance_valid(payload):
		result["payload_position"] = Tools.pose(payload).origin
		result["payload_mass"] = payload.mass
		result["payload_com"] = Tools.local_com(payload)
	return result


func _percentiles() -> Dictionary:
	if timings.is_empty(): return {}
	var values: PackedFloat64Array = timings.duplicate()
	values.sort()
	return {"p50": values[mini(values.size() - 1, int(values.size() * 0.50))],
		"p95": values[mini(values.size() - 1, int(values.size() * 0.95))],
		"p99": values[mini(values.size() - 1, int(values.size() * 0.99))],
		"samples": values.size(), "scope": "component control plus selected Rapier step; hosted wall time"}


func _bare_state_available() -> bool:
	return not _closed and fault.is_empty() and not _is_baseline and boom == null and payload == null \
		and is_instance_valid(chassis) and is_instance_valid(machine) and bridge != null \
		and bridge.is_initialized() and machine.configured and _bodies.size() == 2 and _sizes.size() == 2


func _chassis_state() -> Dictionary:
	var frame: Transform2D = Tools.pose(chassis)
	var speed: Vector2 = Tools.velocity(chassis)
	var centre: Vector2 = Tools.local_com(chassis)
	return {"position": [frame.origin.x, frame.origin.y], "angle": frame.get_rotation(),
		"velocity": [speed.x, speed.y], "omega": Tools.omega(chassis), "mass": chassis.mass,
		"inertia": chassis.inertia, "centre_of_mass": [centre.x, centre.y],
		"size": [_sizes[0].x, _sizes[0].y], "frozen": chassis.freeze, "gravity_scale": chassis.gravity_scale}


func capture_state() -> Dictionary:
	# The bare fixture owns this chassis and tool. Payload/compound fixtures need
	# their external ownership contract and cannot silently omit those bodies.
	if not _bare_state_available(): return {}
	return {"schema": 1, "kind": "machinery-bare-fixture", "component_kind": kind,
		"ticks": ticks, "chassis": _chassis_state(), "machine": machine.capture_state()}


static func _finite_pair(value: Variant, bound: float) -> bool:
	return value is Array and value.size() == 2 and Tools._number(value[0]) and Tools._number(value[1]) \
		and absf(float(value[0])) <= bound and absf(float(value[1])) <= bound


func _valid_chassis_state(value: Dictionary) -> bool:
	if not _finite_pair(value.get("position"), 1000000.0) or not _finite_pair(value.get("velocity"), 10000.0): return false
	if not Tools._number(value.get("angle")) or absf(float(value.angle)) > 10000.0 \
		or not Tools._number(value.get("omega")) or absf(float(value.omega)) > 1000.0: return false
	var expected: Dictionary = _chassis_state()
	for key: String in ["mass", "inertia", "gravity_scale"]:
		if not Tools._number(value.get(key)) or not is_equal_approx(float(value[key]), float(expected[key])): return false
	if not value.get("frozen") is bool or value.frozen != expected.frozen: return false
	for key: String in ["size", "centre_of_mass"]:
		if not _finite_pair(value.get(key), 1000.0) or value[key] != expected[key]: return false
	return true


func _apply_chassis_state(value: Dictionary) -> void:
	var frame := Transform2D(float(value.angle), Vector2(float(value.position[0]), float(value.position[1])))
	chassis.global_transform = frame
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, frame)
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,
		Vector2(float(value.velocity[0]), float(value.velocity[1])))
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, float(value.omega))
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, false)


func restore_state(value: Dictionary) -> bool:
	# GUI hosts construct a candidate and swap only after this succeeds. Never
	# rewind an already operated or previously reconstructed fixture in place.
	if not _bare_state_available() or ticks != 0 or _restored: return false
	if not Tools._integer(value.get("schema"), 1, 1) or value.get("kind") != "machinery-bare-fixture" \
		or value.get("component_kind") != kind or not Tools._integer(value.get("ticks"), 0, 1000000000) \
		or not value.get("chassis") is Dictionary or not value.get("machine") is Dictionary: return false
	if not _valid_chassis_state(value.chassis): return false
	var frame := Transform2D(float(value.chassis.angle), Vector2(float(value.chassis.position[0]), float(value.chassis.position[1])))
	if not machine.can_restore_state(value.machine, frame): return false
	var previous: Dictionary = _chassis_state()
	_apply_chassis_state(value.chassis)
	if not machine.restore_state(value.machine):
		_apply_chassis_state(previous)
		bridge.refresh_all_states()
		return false
	ticks = int(value.ticks)
	_restored = true
	bridge.refresh_all_states()
	return true


func shutdown() -> void:
	if _closed: return
	_closed = true
	if bridge != null: bridge.shutdown()
	if is_instance_valid(machine): machine.shutdown()
	if is_instance_valid(boom): boom.shutdown()
	if is_instance_valid(viewport): viewport.queue_free()
	_bodies.clear()
	_sizes.clear()
