extends SceneTree

# Actual selected-Rapier equipment apparatus. Material receipts in this focused
# test exercise only the equipment admission/mass interface; native conservation
# is qualified by the separate terramechanics and integrated Workshop tests.
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Bridge = preload("res://scripts/rapier_physics_bridge.gd")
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


func _body(parent: Node2D, position_value: Vector2, size: Vector2, mass_value: float) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.position = position_value
	body.mass = mass_value
	body.inertia = mass_value * size.length_squared() / 12.0
	body.gravity_scale = 0.0
	body.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	body.linear_damp = 0.08
	body.angular_damp = 0.12
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	return body


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"), "selected Rapier class is available")
	if not failures.is_empty():
		_finish(started)
		return
	_check(not Equipment.validate_spec({"kind": "unknown"}).is_empty(), "unknown equipment is refused")
	_check(not Equipment.validate_spec({"kind": "blade", "max_torque": NAN}).is_empty(), "nonfinite actuator limit is refused")
	_check(not Equipment.validate_spec({"kind": "blade", "version": 1.5}).is_empty(), "fractional schema version is refused")
	_check(not Equipment.validate_spec({"kind": "blade", "tether_max_force": 20000.0, "tether_break_force": 10000.0}).is_empty(), "reversed tether bounds are refused")
	_check(not Equipment.validate_spec({"kind":"crane","outrigger_mount_outset":21.0}).is_empty(),"unbounded outrigger mounting span is refused")
	_check(not Equipment.validate_spec({"kind":"crane","outrigger_mount_outset":NAN}).is_empty(),"nonfinite outrigger geometry is refused")
	for kind: String in ["none", "blade", "excavator", "crane"]:
		await _run_kind(kind)
	_finish(started)


func _run_kind(kind: String) -> void:
	var owner := Node2D.new()
	root.add_child(owner)
	var chassis: RigidBody2D = _body(owner, Vector2(80.0, 64.0), Vector2(24.0, 8.0), 8.0)
	var apparatus = Equipment.new()
	owner.add_child(apparatus)
	var specification: Dictionary = Equipment.default_spec(kind)
	specification.gravity = 0.0
	_check(apparatus.configure(chassis, specification, owner.get_world_2d().space, 1) == OK, kind + ": configure")
	var expected_parts: int = 5 if kind in ["excavator", "crane"] else (1 if kind == "blade" else 0)
	_check(apparatus.bodies().size() == expected_parts, kind + ": physical part population")
	var assembly: Array[RigidBody2D] = [chassis]
	assembly.append_array(apparatus.bodies())
	var sizes := PackedVector2Array([Vector2(24.0, 8.0)])
	sizes.append_array(apparatus.body_sizes())
	var payload: RigidBody2D = null
	if kind == "crane":
		payload = _body(owner, Vector2(160.0, 100.0), Vector2(6.0, 6.0), 1.0)
		assembly.append(payload)
		sizes.append(Vector2(6.0, 6.0))
	var bridge = Bridge.new()
	var initialized: Error = bridge.initialize(owner.get_world_2d().space, assembly, sizes)
	_check(initialized == OK, kind + ": actual Rapier bridge initializes")
	if initialized != OK:
		apparatus.shutdown()
		owner.queue_free()
		await process_frame
		return
	var maximum_anchor_error: float = 0.0
	var maximum_torque: float = 0.0
	var finite: bool = true
	var tick_count: int = 3000 if kind == "excavator" else 360
	var step_start: int = Time.get_ticks_usec()
	for tick: int in range(tick_count):
		var axis: Vector3 = Vector3(0.3, -0.2, 0.15) if tick < 70 else Vector3.ZERO
		apparatus.advance({"equipment_axis": axis, "outriggers": tick == 0}, 1.0 / 60.0)
		bridge.step()
		for body: RigidBody2D in apparatus.bodies():
			var pose: Transform2D = Equipment._pose(body)
			finite = finite and pose.is_finite() and Equipment._velocity(body).is_finite() and is_finite(Equipment._omega(body))
		for joint: Dictionary in apparatus._rotary:
			var pa: Vector2 = Equipment._pose(joint.a) * Vector2(joint.anchor_a)
			var pb: Vector2 = Equipment._pose(joint.b) * Vector2(joint.anchor_b)
			maximum_anchor_error = maxf(maximum_anchor_error, pa.distance_to(pb))
			maximum_torque = maxf(maximum_torque, absf(float(joint.torque)))
	var elapsed_ms: float = float(Time.get_ticks_usec() - step_start) / 1000.0
	_check(finite, kind + ": finite sustained motion")
	_check(maximum_anchor_error < 2.0, kind + ": pin anchors remain coincident within two cells")
	_check(maximum_torque <= float(specification.max_torque) + 0.001, kind + ": actuator effort is bounded")
	for actuator: Dictionary in apparatus.refresh_observation().actuators:
		_check(absf(float(actuator.error)) < 0.5, kind + ": commanded angle reached: " + str(actuator.name))
	var saved: Dictionary = apparatus.export_state()
	var roundtrip: Variant = JSON.parse_string(JSON.stringify(saved))
	_check(roundtrip is Dictionary and apparatus.restore_state(roundtrip) == OK, kind + ": JSON persistence reconstructs equipment")
	var corrupt: Dictionary = saved.duplicate(true)
	corrupt["bucket_cells"] = 0.5
	var before_refusal: Dictionary = apparatus.export_state()
	_check(apparatus.restore_state(corrupt) == ERR_INVALID_DATA, kind + ": fractional inventory count is refused")
	_check(apparatus.export_state() == before_refusal, kind + ": refused restore does not mutate equipment")
	if kind != "excavator":
		var impossible_cargo: Dictionary = saved.duplicate(true)
		impossible_cargo.bucket_cells = 1
		impossible_cargo.bucket_mass = Equipment.CELL_PAYLOAD_MASS
		_check(apparatus.restore_state(impossible_cargo)==ERR_INVALID_DATA,kind+": native cargo requires a real excavation carrier")
		_check(apparatus.export_state()==before_refusal,kind+": cargo refusal preserves physical state")
	if kind in ["excavator","crane"]:
		var altered_geometry: Dictionary = saved.duplicate(true)
		altered_geometry.outrigger_mount_outset = float(saved.outrigger_mount_outset)+1.0
		_check(apparatus.restore_state(altered_geometry)==ERR_INVALID_DATA,kind+": mismatched mounting geometry is refused")
		_check(apparatus.export_state()==before_refusal,kind+": mounting refusal preserves physical state")
		# Restore onto a fresh owner, as transactional runtime reopen does.
		# No step occurs between restoration and the paused observation.
		var reopened = Equipment.new()
		owner.add_child(reopened)
		_check(reopened.configure(chassis,specification,owner.get_world_2d().space,1)==OK,
			kind+": fresh support continuation apparatus admitted")
		_check(reopened.restore_state(roundtrip)==OK,kind+": fresh support poses and targets restored")
		var reopened_view: Dictionary = reopened.refresh_observation()
		_check(bool(reopened_view.outriggers_deployed) and reopened.export_state().leg_targets==saved.leg_targets,
			kind+": paused reopen retains deployed support targets")
		var chassis_pose: Transform2D = Equipment._pose(chassis)
		for leg_index: int in range(reopened._legs.size()):
			var leg: Dictionary = reopened._legs[leg_index]
			var actual_extension: float = (Equipment._pose(leg.body).origin-chassis_pose*Vector2(leg.mount)).dot(chassis_pose.y.normalized())
			_check(actual_extension>10.0 and absf(float(reopened_view.outriggers[leg_index].extension)-actual_extension)<0.0001,
				kind+": paused reopened foot reports its actual deployed geometry "+str(leg_index))
		reopened.free()
	if kind in ["blade", "excavator"]:
		for tick: int in range(20):
			apparatus.advance({"tool": true, "drive": 0.5}, 1.0 / 60.0)
			bridge.step()
		var requests: Array[Dictionary] = apparatus.material_requests()
		_check(not requests.is_empty(), kind + ": material requests emitted from actual tool pose")
		if not requests.is_empty():
			_check(requests[0].kind == ("push" if kind == "blade" else "collect"), kind + ": material operation identity")
			_check(int(requests[0].max_cells) <= 24 and int(requests[0].radius) <= 6, kind + ": material work bounded")
			if kind == "blade":
				_check(not apparatus.accept_material_receipt({"equipment_request_id":requests[0].request_id,
					"bucket_id":1,"remaining":1,"carried_mass":Equipment.CELL_PAYLOAD_MASS}),
					"blade: receipts cannot create massless carried cargo")
			if kind == "excavator":
				var bucket: RigidBody2D = apparatus.bodies()[apparatus._bucket_index]
				var mass_before: float = bucket.mass
				var receipt: Dictionary = {"request_id": int(requests[0].request_id) + 100,
					"equipment_request_id": requests[0].request_id, "bucket_id": 1, "remaining": 8,
					"carried_mass": 8.0 * Equipment.CELL_PAYLOAD_MASS}
				_check(apparatus.accept_material_receipt(receipt), "excavator: valid native receipt admitted")
				_check(bucket.mass > mass_before and is_equal_approx(bucket.mass - mass_before, 8.0 * Equipment.CELL_PAYLOAD_MASS), "excavator: cargo contributes actual mass")
				_check(not apparatus.accept_material_receipt(receipt), "excavator: duplicate receipt refused")
				_check(not apparatus.accept_material_receipt({"request_id": 99999, "bucket_id": 1, "remaining": 2}), "excavator: future request receipt refused")
				_check(not apparatus.accept_material_receipt({"request_id": NAN, "bucket_id": 1, "remaining": 2}), "excavator: nonfinite receipt identity refused")
		for tick: int in range(120):
			apparatus.advance({"tool": true, "drive": 0.5}, 1.0 / 60.0)
			bridge.step()
		_check(int(apparatus.refresh_observation().pending_material_requests) == 4, kind + ": request queue has fixed bound")
		apparatus.clear_actions()
		_check(apparatus.material_requests().is_empty(), kind + ": clear actions retires queued edits")
	if kind == "crane":
		# Explicit fixture setup positions an independently registered payload
		# beneath the real hook before deployment. The equipment never moves it.
		chassis.freeze = true
		var hook: RigidBody2D = apparatus.bodies()[apparatus._bucket_index]
		var initial: Vector2 = Equipment._pose(hook).origin + Vector2(0.0, 10.0)
		PhysicsServer2D.body_set_state(payload.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.0, initial))
		PhysicsServer2D.body_set_state(payload.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
		bridge.step()
		apparatus.exclude_assembly_bodies(assembly)
		_check(not apparatus.attach_grapple(), "crane: assembly payload cannot self-attach")
		var released_assembly: Array[RigidBody2D] = [chassis]
		released_assembly.append_array(apparatus.bodies())
		apparatus.exclude_assembly_bodies(released_assembly)
		_check(apparatus.attach_grapple(), "crane: released payload becomes a valid independent hook target")
		var before_lift: float = Equipment._pose(payload).origin.y
		for tick: int in range(180):
			apparatus.advance({"equipment_axis": Vector3(-0.5, 0.0, 0.0) if tick < 60 else Vector3.ZERO}, 1.0 / 60.0)
			bridge.step()
		_check(Equipment._pose(payload).origin.y < before_lift - 1.0, "crane: powered boom lifts the attached payload")
		apparatus.detach_grapple()
		_check(not bool(apparatus.refresh_observation().grapple_attached), "crane: release removes the lifting constraint")
		chassis.freeze = false
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(500.0, 6.0)
	floor_shape.shape = rectangle
	floor_body.add_child(floor_shape)
	var start_position: Vector2 = Equipment._pose(chassis).origin
	floor_body.position = start_position + Vector2(0.0, 70.0)
	owner.add_child(floor_body)
	bridge.step()
	_check(apparatus.attach_tether(Vector2(0.3, 1.0), true), kind + ": winch attaches to actual support")
	_check(apparatus._attachment_has_support(), kind + ": attached surface remains locally queryable")
	var initial_distance: float = 0.0
	if apparatus.refresh_observation().tether.active:
		initial_distance = Equipment._pose(chassis).origin.distance_to(Vector2(apparatus.refresh_observation().tether.point))
	var tether_trace: Array[Dictionary] = []
	for tick: int in range(120):
		if tick < 4 or tick % 20 == 0:
			tether_trace.append({"tick": tick, "tether": apparatus.refresh_observation().tether,
				"chassis": Equipment._pose(chassis).origin,
				"support": apparatus._attachment_has_support() if not apparatus._tether.is_empty() else false})
		apparatus.advance({"reel": 1.0}, 1.0 / 60.0)
		bridge.step()
	var tether_observation: Dictionary = apparatus.refresh_observation().tether
	_check(tether_observation.active, kind + ": bounded winch survives retraction / " + str(tether_observation.get("reason", "")))
	if tether_observation.active:
		_check(Equipment._pose(chassis).origin.distance_to(Vector2(tether_observation.point)) < initial_distance - 2.0, kind + ": winch force moves chassis toward attachment")
		_check(float(tether_observation.tension) <= float(specification.tether_max_force), kind + ": winch force cap")
	# Incremental terrain replacement may preserve a surface using a new RID.
	# The attachment follows retained geometry, not the retired body identity.
	var replacement_floor := StaticBody2D.new()
	var replacement_shape := CollisionShape2D.new()
	replacement_shape.shape = rectangle
	replacement_floor.add_child(replacement_shape)
	replacement_floor.position = floor_body.position
	floor_body.free()
	owner.add_child(replacement_floor)
	bridge.step()
	apparatus.advance({}, 1.0 / 60.0)
	_check(bool(apparatus.refresh_observation().tether.active), kind + ": identical replacement support retains attachment")
	replacement_floor.free()
	bridge.step()
	apparatus.advance({}, 1.0 / 60.0)
	_check(not bool(apparatus.refresh_observation().tether.active), kind + ": deleted support releases attachment")
	var state: Dictionary = apparatus.export_state()
	_check(state.tether_restore == "released" and state.grapple_restore == "released", kind + ": transient external constraints are explicitly reset on restore")
	rows.append({"kind": kind, "semantic_ticks": tick_count, "wall_ms": elapsed_ms,
		"body_count": assembly.size(), "joint_count": int(apparatus.refresh_observation().joint_count),
		"max_pin_anchor_error_cells": maximum_anchor_error, "max_actuator_torque": maximum_torque,
		"finite": finite, "tether_before_support_removal": tether_observation, "tether_trace": tether_trace})
	bridge.shutdown()
	apparatus.shutdown()
	_check(apparatus.bodies().is_empty() and int(apparatus.refresh_observation().joint_count) == 0, kind + ": shutdown retires all owned bodies and constraints")
	owner.queue_free()
	await process_frame


func _finish(started: int) -> void:
	var result: Dictionary = {"suite": "pixeltanks-equipment-v1", "checks": checks,
		"failures": failures, "rows": rows, "wall_ms": float(Time.get_ticks_usec() - started) / 1000.0,
		"physics_engine": str(ProjectSettings.get_setting("physics/2d/physics_engine", "")),
		"godot": Engine.get_version_info().string,
		"material_scope": "equipment receipt interface only; native conservation is a separate gate"}
	var encoded: String = JSON.stringify(result)
	print("PIXELTANKS_EQUIPMENT_RESULT " + encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="):
			var output := FileAccess.open(argument.trim_prefix("--pixeltanks-output="), FileAccess.WRITE)
			if output != null:
				output.store_string(encoded + "\n")
	quit(0 if failures.is_empty() else 1)
