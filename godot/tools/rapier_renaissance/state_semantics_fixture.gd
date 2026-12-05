extends SceneTree

# RAPIER-RENAISSANCE-R02 research fixture.
# Opt-in only: this file is intentionally outside godot/tests discovery.
# It compares uninterrupted continuation, Godot Rapier StateManager restoration,
# repeated restoration, and the narrow CYSD1-like body projection.

const RAPIER_SERVER: StringName = &"RapierPhysicsServer2D"
const FIXED_DT: float = 1.0 / 60.0
const VALID_SCENARIOS: Array[String] = ["rest", "moving", "dense", "geometry", "articulated", "separation-ray"]
const VALID_OPERATIONS: Array[String] = [
	"same-process",
	"capture-only",
	"resume-snapshot",
	"resume-projection",
]
const VALID_FORMATS: Array[String] = ["RustBincode", "Json", "GodotBase64"]

var _viewport: SubViewport
var _space: RID
var _bodies: Array[RigidBody2D] = []
var _body_sizes: PackedVector2Array = PackedVector2Array()
var _shapes: Array[RectangleShape2D] = []
var _joints: Array[Joint2D] = []
var _state_manager: Node
var _scenario: String = ""
var _out_dir: String = ""
var _warmup: int = 0
var _horizon: int = 0


func _init() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	push_error("RAPIER_R02 " + message)
	quit(1)


func _parse_args() -> Dictionary:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 5:
		return {}
	var parsed := {
		"out_dir": str(args[0]),
		"scenario": str(args[1]),
		"operation": str(args[2]),
		"warmup": int(args[3]),
		"horizon": int(args[4]),
		"format": "RustBincode" if args.size() < 6 else str(args[5]),
		"input": "" if args.size() < 7 else str(args[6]),
	}
	return parsed


func _run() -> void:
	var config := _parse_args()
	if config.is_empty():
		_fail("usage: <out_dir> <scenario> <operation> <warmup> <horizon> [format] [input]")
		return
	_out_dir = config.out_dir
	_scenario = config.scenario
	_warmup = config.warmup
	_horizon = config.horizon
	var operation: String = config.operation
	var format: String = config.format
	var input: String = config.input
	if _scenario not in VALID_SCENARIOS or operation not in VALID_OPERATIONS:
		_fail("invalid scenario or operation")
		return
	if format not in VALID_FORMATS:
		_fail("invalid snapshot format " + format)
		return
	if _warmup < 0 or _warmup > 10000 or _horizon < 1 or _horizon > 10000:
		_fail("invalid warmup/horizon")
		return
	if not ClassDB.class_exists(RAPIER_SERVER):
		_fail("RapierPhysicsServer2D unavailable")
		return
	if not ClassDB.class_exists(&"StateManager2D"):
		_fail("StateManager2D unavailable; serde-serialize build required")
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)

	await _build_scene()
	if not _space.is_valid():
		_fail("invalid World2D space")
		return

	match operation:
		"same-process":
			await _run_same_process(format)
		"capture-only":
			await _run_capture_only()
		"resume-snapshot":
			await _run_resume_snapshot(format, input)
		"resume-projection":
			await _run_resume_projection(input)
		_:
			_fail("unhandled operation")


func _build_scene() -> void:
	_bodies.clear()
	_shapes.clear()
	_joints.clear()
	_body_sizes = PackedVector2Array()

	_viewport = SubViewport.new()
	_viewport.name = "R02World"
	_viewport.world_2d = World2D.new()
	_viewport.size = Vector2i(320, 240)
	root.add_child(_viewport)
	# Own the space before any body enters it. Waiting a process frame before
	# deactivation allowed one platform-dependent automatic physics step to occur
	# before the fixture's manual-step clock, invalidating cross-platform traces.
	_space = _viewport.world_2d.space
	if not _space.is_valid():
		_fail("invalid World2D space during construction")
		return
	PhysicsServer2D.space_set_active(_space, false)

	var floor := StaticBody2D.new()
	floor.name = "Floor"
	floor.position = Vector2(160.0, 225.0)
	var floor_shape_node := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(600.0, 20.0)
	floor_shape_node.shape = floor_shape
	floor.add_child(floor_shape_node)
	var floor_material := PhysicsMaterial.new()
	floor_material.friction = 0.82
	floor_material.bounce = 0.04
	floor.physics_material_override = floor_material
	_viewport.add_child(floor)

	match _scenario:
		"rest":
			_add_box("Body00", Vector2(160.0, 204.0), Vector2(28.0, 22.0), Vector2.ZERO, 0.0, 0.74, 0.02, 1.4)
		"moving":
			var body := _add_box("Body00", Vector2(55.0, 85.0), Vector2(24.0, 18.0), Vector2(135.0, 4.0), 1.35, 0.46, 0.16, 1.0)
			body.gravity_scale = 0.0
		"dense":
			var idx := 0
			for row in range(3):
				for col in range(4):
					var pos := Vector2(121.0 + col * 26.0 + (row % 2) * 3.0, 122.0 + row * 25.0)
					_add_box("Body%02d" % idx, pos, Vector2(24.0, 22.0), Vector2(0.4 * col, 1.0), 0.02 * (idx - 5), 0.71, 0.03, 1.0 + 0.03 * idx)
					idx += 1
		"geometry":
			_add_box("Body00", Vector2(145.0, 125.0), Vector2(28.0, 20.0), Vector2(19.0, 34.0), 0.8, 0.63, 0.08, 1.25)
			_add_box("Body01", Vector2(185.0, 176.0), Vector2(34.0, 18.0), Vector2(-4.0, 0.0), -0.2, 0.77, 0.02, 1.7)
		"articulated":
			_add_box("Body00", Vector2(135.0, 128.0), Vector2(46.0, 16.0), Vector2(9.0, 1.0), 0.4, 0.66, 0.02, 1.2)
			_add_box("Body01", Vector2(177.0, 145.0), Vector2(42.0, 15.0), Vector2(-3.0, 0.0), -0.15, 0.72, 0.02, 0.95)
			_add_box("Body02", Vector2(207.0, 176.0), Vector2(34.0, 14.0), Vector2(-1.0, 0.0), 0.1, 0.68, 0.01, 0.8)
		"separation-ray":
			_add_separation_ray_body("Body00", Vector2(160.0, 185.0), 30.0)

	await process_frame

	if _scenario == "articulated":
		_add_pin_joint("Joint00", _bodies[0], _bodies[1], Vector2(156.0, 136.0))
		_add_pin_joint("Joint01", _bodies[1], _bodies[2], Vector2(194.0, 160.0))
		await process_frame

	var manager_obj: Object = ClassDB.instantiate(&"StateManager2D")
	_state_manager = manager_obj as Node
	if _state_manager == null:
		_fail("failed to instantiate StateManager2D")
		return
	_state_manager.name = "R02StateManager"
	_viewport.add_child(_state_manager)
	_state_manager.set("root_node", _viewport)
	await process_frame


func _add_box(
	node_name: String,
	position: Vector2,
	size: Vector2,
	velocity: Vector2,
	angular_velocity: float,
	friction: float,
	bounce: float,
	mass: float
) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.name = node_name
	body.mass = mass
	body.position = position
	body.linear_velocity = velocity
	body.angular_velocity = angular_velocity
	body.linear_damp = 0.03
	body.angular_damp = 0.04
	body.gravity_scale = 1.0
	var material := PhysicsMaterial.new()
	material.friction = friction
	material.bounce = bounce
	body.physics_material_override = material
	var collision := CollisionShape2D.new()
	collision.name = "Shape"
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	_viewport.add_child(body)
	_bodies.append(body)
	_shapes.append(shape)
	_body_sizes.append(size)
	return body


func _add_separation_ray_body(node_name: String, position: Vector2, ray_length: float) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.name = node_name
	body.mass = 1.0
	body.position = position
	body.gravity_scale = 1.0
	body.linear_damp = 0.0
	body.angular_damp = 0.0
	body.lock_rotation = true
	body.can_sleep = false
	var collision := CollisionShape2D.new()
	collision.name = "SeparationRay"
	var ray := SeparationRayShape2D.new()
	ray.length = ray_length
	ray.slide_on_slope = false
	collision.shape = ray
	body.add_child(collision)
	_viewport.add_child(body)
	_bodies.append(body)
	return body


func _add_pin_joint(node_name: String, body_a: RigidBody2D, body_b: RigidBody2D, position: Vector2) -> void:
	var joint := PinJoint2D.new()
	joint.name = node_name
	joint.position = position
	_viewport.add_child(joint)
	joint.node_a = joint.get_path_to(body_a)
	joint.node_b = joint.get_path_to(body_b)
	joint.softness = 0.0
	_joints.append(joint)


func _checkpoint_mutation() -> Dictionary:
	if _scenario != "geometry":
		return {"kind": "none"}
	# Same shape count, changed dimensions, captured before another physics step.
	# This exercises StateManager's object/shape-state path without pretending that
	# shape add/remove is supported by its current loader.
	var old_size: Vector2 = _shapes[0].size
	_shapes[0].size = Vector2(76.0, 12.0)
	return {
		"kind": "rectangle-resize-before-step",
		"old_size": [old_size.x, old_size.y],
		"new_size": [_shapes[0].size.x, _shapes[0].size.y],
	}


func _step_once() -> void:
	ClassDB.class_call_static(RAPIER_SERVER, &"space_step", _space, FIXED_DT)
	ClassDB.class_call_static(RAPIER_SERVER, &"space_flush_queries", _space)


func _flush_only() -> void:
	ClassDB.class_call_static(RAPIER_SERVER, &"space_flush_queries", _space)


func _warm() -> void:
	for _i in range(_warmup):
		_step_once()


static func _bits(values: Array) -> String:
	var bytes := PackedByteArray()
	bytes.resize(values.size() * 8)
	for index: int in values.size():
		bytes.encode_double(index * 8, float(values[index]))
	return bytes.hex_encode()


func _body_values() -> Array:
	var values: Array = []
	for body: RigidBody2D in _bodies:
		var rid: RID = body.get_rid()
		var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var linear: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var sleeping: bool = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)
		values.append_array([
			transform.x.x, transform.x.y, transform.y.x, transform.y.y,
			transform.origin.x, transform.origin.y,
			linear.x, linear.y, angular,
			1.0 if sleeping else 0.0,
		])
	return values


func _body_bits() -> String:
	return _bits(_body_values())


func _trace() -> Array:
	var result: Array = []
	result.append({"step": 0, "bits": _body_bits(), "values": _body_values()})
	for step in range(1, _horizon + 1):
		_step_once()
		result.append({"step": step, "bits": _body_bits(), "values": _body_values()})
	return result


func _capture_projection() -> Dictionary:
	var records: Array = []
	for body: RigidBody2D in _bodies:
		var rid: RID = body.get_rid()
		var transform: Transform2D = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var linear: Vector2 = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		var angular: float = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)
		var sleeping: bool = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_SLEEPING)
		records.append({
			"name": body.name,
			"x": transform.origin.x,
			"y": transform.origin.y,
			"angle": transform.get_rotation(),
			"vx": linear.x,
			"vy": linear.y,
			"angular_velocity": angular,
			"sleeping": sleeping,
		})
	return {
		"schema": "R02-CYSD1-LIKE-BODY-PROJECTION-1",
		"scenario": _scenario,
		"bodies": records,
	}


func _apply_projection(projection: Dictionary) -> bool:
	var records: Array = projection.get("bodies", [])
	if records.size() != _bodies.size():
		return false
	var by_name: Dictionary = {}
	for record: Dictionary in records:
		by_name[str(record.get("name", ""))] = record
	for body: RigidBody2D in _bodies:
		if not by_name.has(str(body.name)):
			return false
		var record: Dictionary = by_name[str(body.name)]
		var rid: RID = body.get_rid()
		var transform := Transform2D(
			float(record.get("angle", 0.0)),
			Vector2(float(record.get("x", 0.0)), float(record.get("y", 0.0)))
		)
		PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, transform)
		PhysicsServer2D.body_set_state(
			rid,
			PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,
			Vector2(float(record.get("vx", 0.0)), float(record.get("vy", 0.0)))
		)
		PhysicsServer2D.body_set_state(
			rid,
			PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY,
			float(record.get("angular_velocity", 0.0))
		)
		PhysicsServer2D.body_set_state(
			rid,
			PhysicsServer2D.BODY_STATE_SLEEPING,
			bool(record.get("sleeping", false))
		)
	_flush_only()
	return true


func _export_state(format: String) -> Variant:
	return _state_manager.call("export_state", _space, format)


func _import_state(data: Variant) -> void:
	_state_manager.call("import_state", _space, data)
	_flush_only()


func _snapshot_path(format: String) -> String:
	var suffix := "bincode"
	if format == "Json":
		suffix = "json"
	elif format == "GodotBase64":
		suffix = "base64"
	return _out_dir.path_join("%s-state.%s" % [_scenario, suffix])


func _write_variant(path: String, data: Variant) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	if data is PackedByteArray:
		file.store_buffer(data)
	elif data is String:
		file.store_string(data)
	else:
		return false
	return true


func _read_variant(path: String, format: String) -> Variant:
	if format == "RustBincode":
		return FileAccess.get_file_as_bytes(path)
	return FileAccess.get_file_as_string(path)


func _write_json(path: String, value: Variant) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(value, "\t"))
	return true


func _read_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	return parsed


func _export_all_formats() -> Dictionary:
	var result: Dictionary = {}
	for format: String in VALID_FORMATS:
		var data: Variant = _export_state(format)
		if data == null:
			result[format] = {"ok": false, "path": _snapshot_path(format)}
			continue
		var path := _snapshot_path(format)
		var ok := _write_variant(path, data)
		result[format] = {
			"ok": ok,
			"path": path,
			"variant_type": type_string(typeof(data)),
			"size": data.size() if data is PackedByteArray else str(data).length(),
		}
	return result


func _provenance() -> Dictionary:
	var rapier_version: String = "unknown"
	if ClassDB.class_exists(RAPIER_SERVER):
		var version_value: Variant = ClassDB.class_call_static(RAPIER_SERVER, &"get_version")
		rapier_version = str(version_value)
	return {
		"registration": "RAPIER-RENAISSANCE-R02",
		"platform": OS.get_name(),
		"engine": Engine.get_version_info().get("string", ""),
		"rapier_plugin": rapier_version,
		"physics_engine": str(ProjectSettings.get_setting(&"physics/2d/physics_engine", "")),
		"fixed_dt": FIXED_DT,
		"scenario": _scenario,
		"warmup": _warmup,
		"horizon": _horizon,
		"body_count": _bodies.size(),
		"joint_count": _joints.size(),
	}


func _destroy_scene() -> void:
	if is_instance_valid(_viewport):
		PhysicsServer2D.space_set_active(_space, true)
		_viewport.queue_free()
		await process_frame
		await process_frame
	_viewport = null
	_state_manager = null
	_space = RID()
	_bodies.clear()
	_shapes.clear()
	_joints.clear()
	_body_sizes = PackedVector2Array()


func _run_same_process(format: String) -> void:
	_warm()
	var mutation := _checkpoint_mutation()
	var checkpoint_bits := _body_bits()
	var projection := _capture_projection()
	var projection_path := _out_dir.path_join("%s-projection.json" % _scenario)
	_write_json(projection_path, projection)
	var snapshots := _export_all_formats()
	var selected: Variant = _export_state(format)
	if selected == null:
		_fail("snapshot export failed for " + format)
		return

	var baseline := _trace()
	_import_state(selected)
	var restored := _trace()
	var repeated: Array = []
	for iteration in range(3):
		_import_state(selected)
		repeated.append({
			"iteration": iteration,
			"checkpoint_bits": _body_bits(),
			"trace": _trace(),
		})

	await _destroy_scene()
	await _build_scene()
	if not _apply_projection(projection):
		_fail("projection reconstruction failed")
		return
	var projected_checkpoint_bits := _body_bits()
	var projected := _trace()

	var report := _provenance()
	report["operation"] = "same-process"
	report["format"] = format
	report["mutation"] = mutation
	report["checkpoint_bits"] = checkpoint_bits
	report["projected_checkpoint_bits"] = projected_checkpoint_bits
	report["projection_path"] = projection_path
	report["snapshots"] = snapshots
	report["baseline"] = baseline
	report["restored"] = restored
	report["repeated"] = repeated
	report["projection"] = projected
	var output := _out_dir.path_join("%s-same-process-%s.json" % [_scenario, format.to_lower()])
	_write_json(output, report)
	print("RAPIER_R02 report=" + output)
	quit(0)


func _run_capture_only() -> void:
	_warm()
	var mutation := _checkpoint_mutation()
	var checkpoint_bits := _body_bits()
	var projection := _capture_projection()
	var projection_path := _out_dir.path_join("%s-projection.json" % _scenario)
	_write_json(projection_path, projection)
	var snapshots := _export_all_formats()
	var report := _provenance()
	report["operation"] = "capture-only"
	report["mutation"] = mutation
	report["checkpoint_bits"] = checkpoint_bits
	report["projection_path"] = projection_path
	report["snapshots"] = snapshots
	report["baseline"] = _trace()
	var output := _out_dir.path_join("%s-capture.json" % _scenario)
	_write_json(output, report)
	print("RAPIER_R02 report=" + output)
	quit(0)


func _run_resume_snapshot(format: String, input: String) -> void:
	if input.is_empty() or not FileAccess.file_exists(input):
		_fail("snapshot input missing: " + input)
		return
	var data: Variant = _read_variant(input, format)
	_import_state(data)
	var report := _provenance()
	report["operation"] = "resume-snapshot"
	report["format"] = format
	report["input"] = input
	report["checkpoint_bits"] = _body_bits()
	report["trace"] = _trace()
	var output := _out_dir.path_join("%s-resume-%s.json" % [_scenario, format.to_lower()])
	_write_json(output, report)
	print("RAPIER_R02 report=" + output)
	quit(0)


func _run_resume_projection(input: String) -> void:
	if input.is_empty() or not FileAccess.file_exists(input):
		_fail("projection input missing: " + input)
		return
	var parsed: Variant = _read_json(input)
	if not (parsed is Dictionary) or not _apply_projection(parsed):
		_fail("projection import failed")
		return
	var report := _provenance()
	report["operation"] = "resume-projection"
	report["input"] = input
	report["checkpoint_bits"] = _body_bits()
	report["trace"] = _trace()
	var output := _out_dir.path_join("%s-resume-projection.json" % _scenario)
	_write_json(output, report)
	print("RAPIER_R02 report=" + output)
	quit(0)
