extends SceneTree

const Tools = preload("res://scripts/machinery_lab/crane_tools.gd")
const Fixture = preload("res://scripts/machinery_lab/crane_fixture.gd")
const DT: float = 1.0 / 60.0
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		push_error(label)


func _run() -> void:
	var started: int = Time.get_ticks_usec()
	_check(ClassDB.class_exists("RapierPhysicsServer2D"), "Selected Rapier must be present")
	if not failures.is_empty():
		_finish(started)
		return
	var bad: Dictionary = Tools.default_spec()
	bad.max_force = NAN
	_check(not Tools.validate_spec(bad).is_empty(), "Nonfinite actuator capacity is refused")
	bad = Tools.default_spec()
	bad.version = 1.5
	_check(not Tools.validate_spec(bad).is_empty(), "Fractional schema is refused")
	bad = Tools.default_spec("turret_azimuth")
	bad.gravity = 156.0
	_check(not Tools.validate_spec(bad).is_empty(), "Planar azimuth cannot masquerade as elevation")
	for kind: String in Tools.KINDS:
		await _bounded_case(kind)
	await _ballast_case()
	await _socket_case()
	await _fixture_reconstruction()
	await _crane_matrix()
	await _lifecycle()
	_finish(started)


func _bounded_case(kind: String) -> void:
	var fixture = Fixture.new()
	var admitted: Error = fixture.setup(root, kind, {"fixed_base": true, "floor": false})
	_check(admitted == OK, kind + ": actual apparatus admitted")
	if admitted != OK:
		fixture.shutdown()
		await process_frame
		return
	var finite: bool = true
	var max_limit: float = 0.0
	var max_axis: float = 0.0
	var max_effort: float = 0.0
	var capped: bool = true
	var positions := PackedFloat64Array()
	for tick: int in range(720):
		var drive: float = 1.0 if tick < 240 else (-1.0 if tick < 480 else 0.0)
		var observed: Dictionary = fixture.step({"actuator": drive, "pump": tick == 0, "kick": tick == 400})
		finite = finite and bool(observed.get("finite", false)) and str(observed.get("fault", "")).is_empty()
		max_limit = maxf(max_limit, float(observed.get("limit_error", 1000.0)))
		max_axis = maxf(max_axis, float(observed.get("rail_lateral_error", observed.get("pin_anchor_error", 0.0))))
		max_effort = maxf(max_effort, absf(float(observed.applied_effort)))
		capped = capped and absf(float(observed.applied_effort)) <= float(observed.effort_cap) + 0.001
		if tick in [239, 479, 719]: positions.append(float(observed.get("extension", observed.get("angle", 0.0))))
	var final: Dictionary = fixture.observation()
	_check(finite, kind + ": sustained states are finite")
	_check(capped, kind + ": measured actuator effort remains capped")
	_check(max_limit < (1.0 if kind in ["ballast", "telescope"] else 0.12), kind + ": actual constraint limits remain bounded")
	_check(max_axis < 0.5, kind + ": actual guide/pin anchors remain aligned")
	_check(positions[0] - positions[1] > (10.0 if kind in ["ballast", "telescope"] else 1.5), kind + ": actual bidirectional reach is demonstrated")
	_check(absf(positions[2] - float(final.target)) < (0.5 if kind in ["ballast", "telescope"] else 0.1), kind + ": released input holds finite mechanical target")
	var state: Dictionary = fixture.machine.capture_state()
	var portable: Variant = JSON.parse_string(JSON.stringify(state))
	_check(portable is Dictionary and fixture.machine.restore_state(portable), kind + ": portable state is admitted")
	var before: Dictionary = fixture.machine.capture_state()
	var invalid: Dictionary = state.duplicate(true)
	invalid.bodies[0].velocity[0] = NAN
	_check(not fixture.machine.restore_state(invalid), kind + ": malformed velocity is refused")
	_check(fixture.machine.capture_state() == before, kind + ": refused state does not mutate bodies")
	invalid = state.duplicate(true)
	invalid.bodies[0].position[0] += 1000.0
	_check(not fixture.machine.restore_state(invalid), kind + ": finite disconnected reconstruction is refused")
	_check(fixture.machine.capture_state() == before, kind + ": disconnected refusal preserves prior state")
	var moved_body: RigidBody2D = fixture.machine.bodies()[0]
	PhysicsServer2D.body_set_state(moved_body.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, true)
	for tick: int in range(60): fixture.step({"actuator": 1.0})
	_check(not bool(fixture.machine.observation().sleeping), kind + ": actuator wakes the body")
	rows.append({"case": kind, "ticks": 780, "finite": finite, "maximum_limit_error": max_limit,
		"maximum_axis_error_cells": max_axis, "maximum_effort": max_effort, "reach": positions,
		"final": final, "scope": "fixed reaction frame; one real moving component"})
	fixture.shutdown()
	await process_frame
	var reconstructed = Fixture.new()
	_check(reconstructed.setup(root, kind, {"fixed_base": true, "floor": false}) == OK, kind + ": fresh space admitted")
	_check(reconstructed.machine.restore_state(portable), kind + ": saved public state reconstructs in fresh space")
	for tick: int in range(30): reconstructed.step()
	_check(bool(reconstructed.observation().finite), kind + ": reconstructed mechanism continues finite")
	reconstructed.shutdown()
	await process_frame


func _total_momentum(fixture: RefCounted) -> Vector2:
	var value: Vector2 = Tools.velocity(fixture.chassis) * fixture.chassis.mass
	for body: RigidBody2D in fixture.machine.bodies(): value += Tools.velocity(body) * body.mass
	return value


func _assembly_com(fixture: RefCounted) -> Vector2:
	var mass_value: float = fixture.chassis.mass
	var value: Vector2 = (Tools.pose(fixture.chassis) * Tools.local_com(fixture.chassis)) * mass_value
	for body: RigidBody2D in fixture.machine.bodies():
		mass_value += body.mass
		value += (Tools.pose(body) * Tools.local_com(body)) * body.mass
	return value / mass_value


func _ballast_case() -> void:
	var fixture = Fixture.new()
	_check(fixture.setup(root, "ballast", {"fixed_base": false, "gravity": 0.0, "floor": false}) == OK, "Ballast: isolated free assembly admitted")
	var weight: RigidBody2D = fixture.machine.bodies()[0]
	weight.linear_damp = 0.0
	weight.angular_damp = 0.0
	var origin: Vector2 = _assembly_com(fixture)
	var mass_before: float = fixture.chassis.mass + weight.mass
	var gravity_before: Vector2 = Vector2(fixture.chassis.gravity_scale, weight.gravity_scale)
	var initial: Vector2 = _total_momentum(fixture)
	fixture.machine.advance({"actuator": 1.0, "kick": true, "pump": true}, DT)
	var residual: float = (_total_momentum(fixture) - initial).length()
	_check(residual < 0.0001, "Kick: reciprocal actual impulses do not create linear momentum")
	_check(absf(float(fixture.machine.observation().pulse_impulse)) <= 18.0, "Kick: finite impulse budget")
	fixture.bridge.step()
	for tick: int in range(240): fixture.step({"trim": 1.0})
	var right: float = float(fixture.machine.observation().extension)
	for tick: int in range(240): fixture.step({"unweight": true})
	var left: float = float(fixture.machine.observation().extension)
	_check(right > 12.0 and left < -12.0, "Trim/Unweight: actual rail mass moves in both directions")
	_check((_assembly_com(fixture) - origin).length() < 0.02, "Ballast: internal displacement preserves free assembly COM")
	_check(Vector2(fixture.chassis.gravity_scale, weight.gravity_scale) == gravity_before, "Maneuvers preserve gravitational loading")
	var before_pose: Transform2D = Tools.pose(weight)
	var before_speed: Vector2 = Tools.velocity(weight)
	var identity: int = weight.get_instance_id()
	_check(fixture.machine.drop_weight(), "Drop Weight: release admitted once")
	_check(not fixture.machine.drop_weight(), "Drop Weight: duplicate release refused")
	_check(weight.get_instance_id() == identity and fixture.machine.bodies().size() == 1, "Drop Weight: physical body identity retained")
	_check(Tools.pose(weight) == before_pose and Tools.velocity(weight) == before_speed, "Drop Weight: no pose or velocity reset")
	_check(fixture.chassis.mass + weight.mass == mass_before, "Drop Weight: total modeled mass conserved")
	_check(int(fixture.machine.observation().joint_count) == 0, "Drop Weight: rail constraints retired")
	var saved: Dictionary = fixture.machine.capture_state()
	_check(fixture.machine.restore_state(JSON.parse_string(JSON.stringify(saved))), "Detached weight persistence reconstructs without duplication")
	for tick: int in range(60): fixture.step({"actuator": 1.0, "pump": true, "kick": true})
	_check(float(fixture.machine.observation().applied_effort) == 0.0, "Released weight cannot receive actuator effort")
	rows.append({"case": "physical_ballast", "right_extension": right, "left_extension": left,
		"reciprocal_impulse_momentum_residual": residual, "com_drift_cells": (_assembly_com(fixture) - origin).length(),
		"mass": mass_before, "retained_body_identity": identity, "final": fixture.observation()})
	fixture.shutdown()
	await process_frame


func _socket_case() -> void:
	var fixture = Fixture.new()
	_check(fixture.setup(root, "telescope", {"fixed_base": true, "gravity": 156.0, "floor": false,
		"payload_mass": 2.0, "generation": 17}) == OK, "Socket: actual payload admitted")
	if not fixture.fault.is_empty():
		fixture.shutdown()
		await process_frame
		return
	var payload: RigidBody2D = fixture.payload
	_check(fixture.machine.attached_payload_bodies() == [payload], "Socket: external body remains identifiable")
	_check(not fixture.machine.attach_tool(payload, {"id": "duplicate", "socket": Vector2(0.0, -3.0)}, 17), "Socket: duplicate attachment refused")
	var rival = Tools.new()
	fixture.scene.add_child(rival)
	_check(rival.configure(fixture.chassis, Tools.default_spec("telescope"), 18) == OK, "Socket: competing bounded owner admitted")
	_check(not rival.attach_tool(payload, {"id": "double-claim", "socket": Vector2(0.0, -3.0)}, 18), "Socket: simultaneous second owner refused")
	rival.shutdown()
	rival.queue_free()
	await process_frame
	var maximum_error: float = 0.0
	for tick: int in range(240):
		var observed: Dictionary = fixture.step({"actuator": 1.0 if tick < 90 else -0.4})
		maximum_error = maxf(maximum_error, float(observed.get("attachment_anchor_error", 1000.0)))
	_check(maximum_error < 0.5, "Socket: actual carried payload constraint remains coincident")
	var state: Dictionary = fixture.machine.capture_state()
	_check(fixture.machine.restore_state(JSON.parse_string(JSON.stringify(state))), "Socket: public-state reconstruction admitted")
	_check(not bool(fixture.machine.observation().attachment_active), "Socket: reconstruction explicitly releases external attachment")
	_check(is_instance_valid(payload) and payload.is_inside_tree(), "Socket: reconstruction preserves independently owned payload")
	_check(not payload.has_meta(Tools.CLAIM_KEY), "Socket: release clears process-local claim")
	_check(not fixture.machine.attach_tool(payload, {"id": "stale", "socket": Vector2.ZERO}, 16), "Socket: stale generation refused")
	_check(not fixture.machine.attach_tool(payload, {"id": "far", "socket": Vector2(60.0, 0.0)}, 17), "Socket: distant socket cannot teleport attachment")
	var local_socket: Vector2 = Tools.pose(payload).affine_inverse() * fixture.machine.socket_point()
	_check(fixture.machine.attach_tool(payload, {"id": "reacquired", "socket": local_socket}, 17), "Socket: released payload can be deliberately reacquired")
	payload.mass = 5.0
	fixture.machine.advance({}, DT)
	_check(not bool(fixture.machine.observation().attachment_active), "Socket: external mass change exceeding rating releases the actual pin")
	_check(str(fixture.machine.observation().attachment_reason) == "load_envelope_exceeded", "Socket: overload release is explicitly reported")
	_check(is_instance_valid(payload) and payload.is_inside_tree(), "Socket: overload leaves payload in its original ownership")
	_check(not fixture.machine.attach_tool(payload, {"id": "overloaded", "socket": local_socket}, 17), "Socket: above-rating admission is refused")
	payload.mass = 2.0
	var old_com: Vector2 = payload.center_of_mass
	payload.center_of_mass = Vector2(120.0, 0.0)
	_check(not fixture.machine.attach_tool(payload, {"id": "impossible-leverage", "socket": local_socket}, 17), "Socket: finite but excessive COM leverage is refused")
	payload.center_of_mass = old_com
	_check(fixture.machine.attach_tool(payload, {"id": "restored-rating", "socket": local_socket}, 17), "Socket: corrected physical load can reacquire")
	fixture.machine.shutdown()
	_check(is_instance_valid(payload) and payload.is_inside_tree(), "Socket: component shutdown does not own external payload lifetime")
	_check(not payload.has_meta(Tools.CLAIM_KEY), "Socket: shutdown removes external body claim")
	rows.append({"case": "tool_attachment", "maximum_anchor_error_cells": maximum_error,
		"body_identity": payload.get_instance_id(), "generation": 17,
		"policy": "proximity bounded; one external body; lifetime generation; release on reconstruction"})
	fixture.shutdown()
	await process_frame


func _crane_matrix() -> void:
	var masses: Array[float] = [0.5, 1.0, 4.0, 12.0, 40.0]
	var widths: Array[float] = [4.0, 6.0, 12.0, 20.0, 28.0]
	var offsets: Array[float] = [0.0, 1.5, -4.0, 7.0, -10.0]
	for index: int in range(masses.size()):
		var fixture = Fixture.new()
		var size := Vector2(widths[index], maxf(4.0, widths[index] * 0.7))
		var admitted: Error = fixture.setup(root, "crane", {"fixed_base": true, "floor": false,
			"payload_mass": masses[index], "payload_size": size, "payload_com": Vector2(offsets[index], 0.0)})
		var label: String = "Crane mass " + str(masses[index])
		_check(admitted == OK, label + ": physical varied payload attached")
		if admitted != OK:
			fixture.shutdown()
			await process_frame
			continue
		var finite: bool = true
		var maximum_error: float = 0.0
		var max_effort: float = 0.0
		var saturation_ticks: int = 0
		var hold_error: float = 0.0
		var before_height: float = 0.0
		var after_height: float = 0.0
		var retained: bool = true
		for tick: int in range(600):
			var axes := Vector3(-0.35, 0.15, -0.15) if tick >= 180 and tick < 240 else Vector3.ZERO
			var observed: Dictionary = fixture.step({"equipment_axis": axes})
			for body: RigidBody2D in fixture._bodies:
				finite = finite and Tools.pose(body).is_finite() and Tools.velocity(body).is_finite() and is_finite(Tools.omega(body))
			retained = retained and bool(observed.grapple_attached)
			maximum_error = maxf(maximum_error, float(observed.grapple_anchor_error_cells))
			var saturated: bool = false
			for actuator: Dictionary in observed.actuators:
				max_effort = maxf(max_effort, absf(float(actuator.applied_torque)))
				saturated = saturated or bool(actuator.saturated)
				if tick >= 540: hold_error += absf(float(actuator.error)) / 180.0
			if saturated: saturation_ticks += 1
			if tick == 179: before_height = Tools.pose(fixture.payload).origin.y
			if tick == 539: after_height = Tools.pose(fixture.payload).origin.y
		_check(finite, label + ": all physical states remain finite")
		_check(retained, label + ": independent payload is not silently lost")
		if masses[index] <= 4.0:
			_check(maximum_error < 2.0, label + ": accepted hook remains within unchanged two-cell limit")
			_check(hold_error < 0.15, label + ": accepted payload holds target within 0.15 radians")
		elif masses[index] == 40.0:
			# Preserve the observed REJECT oracle, without enlarging acceptance.
			_check(maximum_error > 2.0, label + ": retained rejected hook-deformation counterexample")
			_check(saturation_ticks > 500, label + ": rejected overload saturates actual bounded actuation")
		else:
			_check(hold_error > 0.15, label + ": retained rejected target-holding counterexample")
		_check(max_effort <= 60000.001, label + ": applied actuator torque stays capped")
		if masses[index] <= 4.0:
			_check(before_height - after_height > 2.0, label + ": actual loaded lift is demonstrated")
		var identity: int = fixture.payload.get_instance_id()
		var before_drop: float = Tools.pose(fixture.payload).origin.y
		fixture.machine.detach_grapple()
		_check(is_instance_valid(fixture.payload) and fixture.payload.get_instance_id() == identity, label + ": released load keeps identity")
		for tick: int in range(90): fixture.step()
		_check(Tools.pose(fixture.payload).origin.y > before_drop + 8.0, label + ": released payload actually falls")
		rows.append({"case": "crane_payload_matrix", "payload_mass": masses[index], "size": [size.x, size.y],
			"local_com": [offsets[index], 0.0], "semantic_ticks": 690, "finite": finite,
			"maximum_hook_anchor_error_cells": maximum_error, "max_applied_torque": max_effort,
			"saturation_ticks": saturation_ticks, "mean_hold_error_radians": hold_error,
			"lift_cells": before_height - after_height, "fixed_reaction_frame": true,
			"two_cell_hook_acceptance": maximum_error < 2.0, "target_hold_acceptance": hold_error < 0.15,
			"disposition": "REJECT: overload reference" if masses[index] > 4.0 else "PRODUCTION CANDIDATE: fixed-frame loaded mechanism",
			"final": fixture.observation()})
		fixture.shutdown()
		await process_frame


func _fixture_reconstruction() -> void:
	var cases: Array[Dictionary] = []
	for kind: String in Tools.KINDS:
		var options: Dictionary = {"fixed_base": kind != "ballast", "floor": false,
			"gravity": 0.0 if kind in ["ballast", "turret_azimuth"] else 156.0}
		var source = Fixture.new()
		_check(source.setup(root, kind, options) == OK, kind + ": complete fixture source admitted")
		if not source.fault.is_empty():
			source.shutdown()
			await process_frame
			continue
		for tick: int in range(60): source.step({"actuator": 0.65})
		var saved: Dictionary = JSON.parse_string(JSON.stringify(source.capture_state()))
		_check(not saved.is_empty() and int(saved.ticks) == 60, kind + ": portable snapshot includes the completed clock")
		var saved_chassis: Vector2 = Vector2(float(saved.chassis.position[0]), float(saved.chassis.position[1]))
		for tick: int in range(120): source.step({"actuator": -0.8})
		var chassis_excursion: float = Tools.pose(source.chassis).origin.distance_to(saved_chassis)
		if kind == "ballast": _check(chassis_excursion > 0.5, "Ballast persistence: the saved chassis actually moved before reconstruction")
		var advanced: Dictionary = source.capture_state()
		_check(not source.restore_state(saved) and source.capture_state() == advanced, kind + ": operated live fixture cannot rewind in place")
		var candidate = Fixture.new()
		_check(candidate.setup(root, kind, options) == OK, kind + ": fresh fixture candidate admitted")
		var untouched: Dictionary = candidate.capture_state()
		var malformed: Array[Dictionary] = []
		var bad: Dictionary = saved.duplicate(true)
		bad.chassis.velocity[0] = NAN
		malformed.append(bad)
		bad = saved.duplicate(true)
		bad.chassis.mass = float(bad.chassis.mass) + 1.0
		malformed.append(bad)
		bad = saved.duplicate(true)
		bad.chassis.position[1] = float(bad.chassis.position[1]) + 1000.0
		malformed.append(bad)
		bad = saved.duplicate(true)
		bad.machine.bodies[0].position[0] = float(bad.machine.bodies[0].position[0]) + 1000.0
		malformed.append(bad)
		bad = saved.duplicate(true)
		bad.ticks = 0.5
		malformed.append(bad)
		bad = saved.duplicate(true)
		bad.chassis.frozen = not bool(bad.chassis.frozen)
		malformed.append(bad)
		for index: int in range(malformed.size()):
			_check(not candidate.restore_state(malformed[index]), kind + ": malformed complete snapshot refused " + str(index))
			_check(candidate.capture_state() == untouched, kind + ": refusal preserves both bodies, mechanism and clock " + str(index))
		_check(candidate.restore_state(saved), kind + ": complete snapshot reconstructs into a fresh owner")
		_check(candidate.ticks == 60 and candidate.machine.capture_state().target == saved.machine.target,
			kind + ": semantic time and mechanical target restored")
		for index: int in range(candidate._bodies.size()):
			var body: RigidBody2D = candidate._bodies[index]
			var expected: Dictionary = saved.chassis if index == 0 else saved.machine.bodies[index - 1]
			var position_value := Vector2(float(expected.position[0]), float(expected.position[1]))
			var speed := Vector2(float(expected.velocity[0]), float(expected.velocity[1]))
			_check(Tools.pose(body).origin.distance_to(position_value) < 0.0001
				and absf(wrapf(Tools.pose(body).get_rotation() - float(expected.angle), -PI, PI)) < 0.0001,
				kind + ": body pose restored before any new step " + str(index))
			_check(Tools.velocity(body).distance_to(speed) < 0.0001
				and absf(Tools.omega(body) - float(expected.omega)) < 0.0001 and is_equal_approx(body.mass, float(expected.mass)),
				kind + ": public body velocity, spin and mass preserved " + str(index))
		_check(candidate.bridge.body_transform(0).origin.distance_to(saved_chassis) < 0.0001,
			kind + ": selected bridge cache refreshed without stepping")
		_check(candidate.scene.get_world_2d().space != source.scene.get_world_2d().space and source.capture_state() == advanced,
			kind + ": candidate restoration never mutates the live source owner")
		var restored: Dictionary = candidate.capture_state()
		_check(not candidate.restore_state(saved) and candidate.capture_state() == restored, kind + ": admitted candidate cannot restore twice")
		var retired: Array[int] = [source.viewport.get_instance_id()]
		for body: RigidBody2D in source._bodies: retired.append(body.get_instance_id())
		source.shutdown()
		await process_frame
		for identity: int in retired: _check(not is_instance_id_valid(identity), kind + ": original fixture and both bodies retire independently")
		var finite: bool = true
		for tick: int in range(30): finite = finite and bool(candidate.step({}).get("finite", false))
		_check(finite and candidate.ticks == 90, kind + ": fresh reconstructed fixture continues at the saved clock")
		cases.append({"kind": kind, "saved_ticks": 60, "source_ticks_before_retirement": 180,
			"continued_ticks": candidate.ticks, "chassis_excursion_after_save": chassis_excursion,
			"malformed_snapshots_refused": malformed.size(), "fresh_space": true})
		candidate.shutdown()
		await process_frame
	_check(cases.size() == Tools.KINDS.size(), "Every bare fixture kind completes chassis-inclusive reconstruction")
	rows.append({"case": "fixture_reconstruction", "cases": cases,
		"scope": "public chassis and tool state; candidate owner only; no solver cache serialization"})


func _lifecycle() -> void:
	for iteration: int in range(12):
		var fixture = Fixture.new()
		_check(fixture.setup(root, "ballast", {"fixed_base": true, "floor": false}) == OK, "Lifecycle: create " + str(iteration))
		for tick: int in range(20): fixture.step({"actuator": -1.0 if iteration % 2 == 0 else 1.0})
		var body: WeakRef = weakref(fixture.machine.bodies()[0])
		var world: WeakRef = weakref(fixture.viewport)
		fixture.shutdown()
		fixture.shutdown()
		await process_frame
		_check(body.get_ref() == null and world.get_ref() == null, "Lifecycle: owned body and private World retire " + str(iteration))
	rows.append({"case": "lifecycle", "private_world_replacements": 12, "body_retirement_checked": true})


func _finish(started: int) -> void:
	_check(rows.size() == 13, "Every declared apparatus case must complete")
	_check(checks >= 150, "The complete mechanical assertion corpus must execute")
	var result: Dictionary = {"suite": "machinery-crane-tools-v1", "checks": checks, "failures": failures,
		"rows": rows, "wall_ms": (Time.get_ticks_usec() - started) / 1000.0,
		"godot": Engine.get_version_info().string,
		"physics_engine": ProjectSettings.get_setting("physics/2d/physics_engine", ""), "owner_physically_qualified": false}
	var encoded: String = JSON.stringify(result)
	print("MACHINERY_CRANE_TOOLS_RESULT " + encoded)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--machinery-output="):
			var output := FileAccess.open(argument.trim_prefix("--machinery-output="), FileAccess.WRITE)
			if output != null: output.store_string(encoded + "\n")
	quit(0 if failures.is_empty() else 1)
