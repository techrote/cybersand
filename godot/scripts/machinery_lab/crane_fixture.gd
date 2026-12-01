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
	chassis = _body(Vector2(185.0, 200.0), Vector2(48.0, 8.0), 10.0, gravity, Vector2.ZERO, Color("#647e94"))
	chassis.freeze = bool(options.get("fixed_base", true))
	if bool(options.get("floor", true)):
		_floor(232.0)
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
	_sizes = PackedVector2Array([Vector2(48.0, 8.0)])
	_sizes.append_array(machine.body_sizes())
	var payload_mass: float = float(options.get("payload_mass", 0.0))
	if payload_mass > 0.0:
		var size: Vector2 = options.get("payload_size", Vector2(6.0, 6.0))
		var com: Vector2 = options.get("payload_com", Vector2.ZERO)
		var socket: Vector2 = Tools.pose(machine.bodies()[machine._bucket_index]).origin + Vector2.DOWN * 8.0 if _is_baseline else machine.socket_point()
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
		var attached: bool = machine.attach_grapple() if _is_baseline else machine.attach_tool(payload,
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


func _floor(y: float) -> void:
	var floor_body := StaticBody2D.new()
	floor_body.position = Vector2(200.0, y)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(480.0, 8.0)
	collider.shape = shape
	floor_body.add_child(collider)
	var graphic := Polygon2D.new()
	graphic.polygon = PackedVector2Array([Vector2(-240, -4), Vector2(240, -4), Vector2(240, 4), Vector2(-240, 4)])
	graphic.color = Color("#364b48")
	floor_body.add_child(graphic)
	scene.add_child(floor_body)


func step(input: Dictionary = {}) -> Dictionary:
	if _closed or bridge == null or not fault.is_empty(): return {"fault": fault}
	var begin: int = Time.get_ticks_usec()
	machine.advance(input, DT)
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


func shutdown() -> void:
	if _closed: return
	_closed = true
	if bridge != null: bridge.shutdown()
	if is_instance_valid(machine): machine.shutdown()
	if is_instance_valid(viewport): viewport.queue_free()
	_bodies.clear()
	_sizes.clear()
