extends SceneTree

# Loaded-actuator witness using the production equipment owner and selected
# Rapier solver. A fixed chassis is the laboratory reaction frame. Every arm
# link and lifting payload is a real moving body; there is no pose animation.
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
const DT: float = 1.0 / 60.0
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error(label)


func _body(owner: Node2D, position_value: Vector2, size: Vector2, mass_value: float) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = position_value
	body.mass = mass_value
	body.inertia = mass_value * size.length_squared() / 12.0
	body.gravity_scale = 156.0 / float(ProjectSettings.get_setting("physics/2d/default_gravity",980.0))
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.05
	body.angular_damp = 0.08
	var collider := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	collider.shape = rectangle
	body.add_child(collider)
	owner.add_child(body)
	return body


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"),"selected Rapier backend required")
	if not failures.is_empty():
		_finish(started)
		return
	_check(not Equipment.validate_spec({"kind":"blade","gravity_compensation":1}).is_empty(),
		"gravity compensation authoring requires an explicit boolean")
	for kind: String in ["blade","excavator","crane"]:
		var baseline: Dictionary = await _case(kind,false)
		var compensated: Dictionary = await _case(kind,true)
		if not baseline.is_empty() and not compensated.is_empty():
			_check(float(compensated.normal_load_error) < float(baseline.normal_load_error)*0.5,
				kind+": actual loaded target error improves with bounded gravity feedforward")
	_finish(started)


func _case(kind: String, compensated: bool) -> Dictionary:
	var label: String = kind + (" compensated" if compensated else " feedback only")
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner,Vector2(120.0,180.0),Vector2(24.0,8.0),8.0)
	chassis.freeze = true
	var equipment = Equipment.new()
	owner.add_child(equipment)
	var specification: Dictionary = Equipment.default_spec(kind)
	specification.outriggers = false
	specification.gravity_compensation = compensated
	_check(equipment.configure(chassis,specification,owner.get_world_2d().space,1)==OK,label+": equipment admitted")
	var bodies: Array[RigidBody2D] = [chassis]
	bodies.append_array(equipment.bodies())
	var sizes := PackedVector2Array([Vector2(24.0,8.0)])
	sizes.append_array(equipment.body_sizes())
	var payload: RigidBody2D = null
	if kind == "crane":
		var hook: RigidBody2D = equipment.bodies()[equipment._bucket_index]
		payload = _body(owner,Equipment._pose(hook).origin+Vector2(0.0,10.0),Vector2(6.0,6.0),1.0)
		payload.freeze = true
		bodies.append(payload)
		sizes.append(Vector2(6.0,6.0))
	var bridge = Bridge.new()
	var admitted: Error = bridge.initialize(owner.get_world_2d().space,bodies,sizes)
	_check(admitted==OK,label+": actual physics admitted")
	if admitted != OK:
		equipment.shutdown()
		owner.queue_free()
		await process_frame
		return {}
	bridge.step()
	if payload != null:
		_check(equipment.attach_grapple(),label+": hook attaches independent loaded payload")
		payload.freeze = false
	var base_scales: Array[float] = []
	for body: RigidBody2D in bodies:
		base_scales.append(body.gravity_scale)
	var finite: bool = true
	var max_anchor_error: float = 0.0
	var max_torque: float = 0.0
	var error_sums := PackedFloat64Array([0.0,0.0,0.0])
	var error_counts := PackedInt32Array([0,0,0])
	var before_angle: float = 0.0
	var after_angle: float = 0.0
	var before_lift: float = 0.0
	var after_lift: float = 0.0
	var start: int = Time.get_ticks_usec()
	var checkpoints: Array[Dictionary] = []
	for tick: int in range(900):
		var multiplier: float = 2.0 if tick>=540 and tick<720 else (0.2 if tick>=720 else 1.0)
		for index: int in range(bodies.size()):
			bodies[index].gravity_scale = base_scales[index]*multiplier
		var axes: Vector3 = Vector3(-0.35,0.15,-0.15) if tick>=300 and tick<360 else Vector3.ZERO
		equipment.advance({"equipment_axis":axes},DT)
		bridge.step()
		for body: RigidBody2D in bodies:
			finite = finite and Equipment._pose(body).is_finite() and Equipment._velocity(body).is_finite() and is_finite(Equipment._omega(body))
		var observed: Dictionary = equipment.refresh_observation()
		if tick in [0,1,2,10,60,299,539,719,899]:
			checkpoints.append({"tick":tick,"actuators":observed.actuators})
		var joint_error: float = 0.0
		for actuator: Dictionary in observed.actuators:
			joint_error = maxf(joint_error,absf(float(actuator.error)))
			max_torque = maxf(max_torque,absf(float(actuator.applied_torque)))
		for joint: Dictionary in equipment._rotary:
			var a: Vector2 = Equipment._pose(joint.a)*Vector2(joint.anchor_a)
			var b: Vector2 = Equipment._pose(joint.b)*Vector2(joint.anchor_b)
			max_anchor_error = maxf(max_anchor_error,a.distance_to(b))
		var phase: int = 0 if tick>=240 and tick<300 else (1 if tick>=660 and tick<720 else (2 if tick>=840 else -1))
		if phase >= 0:
			error_sums[phase] += joint_error
			error_counts[phase] += 1
		if tick == 299:
			before_angle = float(observed.actuators[0].angle)
			if payload != null: before_lift = Equipment._pose(payload).origin.y
		if tick == 539:
			after_angle = float(observed.actuators[0].angle)
			if payload != null: after_lift = Equipment._pose(payload).origin.y
	var row: Dictionary = {"kind":kind,"gravity_compensation":compensated,
		"semantic_ticks":900,"wall_ms":(Time.get_ticks_usec()-start)/1000.0,
		"normal_load_error":error_sums[0]/maxi(1,error_counts[0]),
		"pump_load_error":error_sums[1]/maxi(1,error_counts[1]),
		"unweight_load_error":error_sums[2]/maxi(1,error_counts[2]),
		"max_pin_anchor_error_cells":max_anchor_error,"max_applied_torque":max_torque,
		"boom_angle_change":after_angle-before_angle,"payload_lift_cells":before_lift-after_lift,
		"body_count":bodies.size(),"joint_count":int(equipment.refresh_observation().joint_count),
		"finite":finite,"checkpoints":checkpoints,"final":equipment.refresh_observation(),
		"scope":"fixed laboratory reaction frame; moving gravity-loaded links and crane payload"}
	rows.append(row)
	_check(finite,label+": every loaded body remains finite")
	_check(max_anchor_error<2.0,label+": loaded pin anchors remain coincident")
	_check(max_torque<=float(specification.max_torque)+0.001,label+": actual torque stays capped")
	if compensated:
		_check(float(row.normal_load_error)<0.15,label+": normal load tracks target")
		_check(float(row.pump_load_error)<0.20,label+": doubled effective loading tracks target")
		_check(float(row.unweight_load_error)<0.15,label+": reduced effective loading tracks target")
		_check(absf(after_angle-before_angle)>0.2,label+": commanded boom actually rotates under load")
		if payload != null:
			_check(before_lift-after_lift>2.0,label+": powered boom lifts actual loaded payload")
	equipment.detach_grapple()
	bridge.shutdown()
	equipment.shutdown()
	owner.queue_free()
	await process_frame
	return row


func _finish(started: int) -> void:
	var encoded: String = JSON.stringify({"suite":"pixeltanks-equipment-loaded-v1",
		"checks":checks,"failures":failures,"rows":rows,
		"wall_ms":(Time.get_ticks_usec()-started)/1000.0,
		"godot":Engine.get_version_info().string,
		"physics_engine":ProjectSettings.get_setting("physics/2d/physics_engine",""),
		"owner_physically_qualified":false})
	print("PIXELTANKS_EQUIPMENT_LOADED_RESULT "+encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="),FileAccess.WRITE)
			if output != null: output.store_string(encoded+"\n")
	quit(0 if failures.is_empty() else 1)
