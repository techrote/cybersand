extends "res://tests/pixeltanks/test_mechanogenesis_locomotion.gd"
## Actual ordinary-vehicle geometry, payload and impact comparisons.
var _overlap_witness: Dictionary = {}

func _run() -> void:
	var initial_children: int = root.get_child_count()
	check(ClassDB.class_exists("RapierPhysicsServer2D"), "real selected Rapier required for traversal")
	if failures.is_empty():
		for height: int in [4, 8, 12]:
			for bevel: float in [0.0, 4.0]:
				await _step_obstacle(height, bevel)
		for load_mass: float in [0.0, 3.0, 9.0]:
			await _carried_load(load_mass)
		for height: float in [24.0, 60.0]:
			for braced: bool in [false, true]:
				await _impact(height, braced)
		await _airborne_brace()
	check(evidence.size() == 14, "all fourteen traversal/payload/impact specimens completed")
	check(root.get_child_count() == initial_children, "no incomplete specimen leaves scene owners behind")
	var sources: Dictionary = {}
	for path: String in ["scripts/pixeltanks/pixeltanks_vehicle.gd", "track_lab/models/raycast_track.gd", "tests/pixeltanks/test_mechanogenesis_traversal.gd", "tests/pixeltanks/test_mechanogenesis_locomotion.gd"]:
		sources[path] = FileAccess.get_sha256("res://" + path)
	var report: Dictionary = {"schema_version": 1, "specimen": "mechanogenesis_traversal", "checks": checks, "failures": failures, "semantic_steps": ticks, "godot": Engine.get_version_info(), "source_files_sha256": sources, "source_sha": OS.get_environment("MECHANOGENESIS_SOURCE_SHA"), "observations": evidence, "native_materials_included": false, "physical_owner_acceptance": false}
	var output: String = OS.get_environment("CYBERSAND_MECHANOGENESIS_TRAVERSAL_REPORT")
	if not output.is_empty():
		var file: FileAccess = FileAccess.open(output, FileAccess.WRITE)
		check(file != null, "traversal receipt opens")
		if file != null:
			report.checks = checks
			file.store_string(JSON.stringify(report, "\t") + "\n")
			file.close()
	print("MECHANOGENESIS_TRAVERSAL " + JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func _step_obstacle(height: int, bevel: float) -> void:
	_overlap_witness.clear()
	var f: Dictionary = _vehicle_fixture(true, {"hull_bevel": bevel})
	f.bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array([-1000, 180, 4000, 64, 160, 180 - height, 160, height]))
	await process_frame
	_vehicle_steps(f, {"brake": true}, 300)
	var result: Dictionary = _vehicle_steps(f, {"drive": 0.7}, 720)
	var crossed: bool = float(result.last.position.x) > 360.0
	check(bool(result.finite) and absf(float(result.last.angular_velocity)) < 50.0, "step %d bevel %.0f stays finite" % [height, bevel])
	if height == 4 or (height == 8 and bevel == 4.0):
		check(crossed, "step %d bevel %.0f actually traverses obstacle" % [height, bevel])
	elif height >= 12:
		check(not crossed, "tall step remains an explicit finite refusal without step teleport")
	evidence.append({"case": "hull_step_comparison", "height": height, "bevel": bevel, "crossed": crossed, "final_position": result.last.position, "peak_pitch": result.maximum_pitch, "final_slip": result.last.slip_ratio, "contact_count": result.last.contact_count, "projected_overlap_witness": _overlap_witness.duplicate(true)})
	_destroy_vehicle(f)
	await process_frame

func _observe_vehicle_tick(fixture: Dictionary, observation: Dictionary) -> void:
	if not _overlap_witness.is_empty(): return
	var contacts: Array[Dictionary] = fixture.vehicle.raycast_contact_rows()
	var intervals: Array[Dictionary] = []
	for row: Dictionary in contacts:
		if not bool(row.contact) or str(row.track_side) != "left": continue
		var length: float = ceilf(Vector2(row.footprint).x * absf(Vector2(row.tangent).x))
		var left: float = floorf(Vector2(row.position).x - length * 0.5)
		var value: Dictionary = {"station": row.station, "left": left, "right": left + length, "surface_y": floorf(Vector2(row.position).y)}
		for earlier: Dictionary in intervals:
			if left < float(earlier.right) and float(earlier.left) < left + length:
				var portable: Array = []
				for original: Dictionary in contacts:
					var copy: Dictionary = original.duplicate()
					for key: String in copy:
						if copy[key] is Vector2: copy[key] = [copy[key].x, copy[key].y]
					portable.append(copy)
				_overlap_witness = {"tick": observation.tick, "interval_a": earlier, "interval_b": value, "rows": portable, "scope": "real Rapier ray observations; native soil projection is a separate owner"}
				return
		intervals.append(value)

func _carried_load(amount: float, overrides: Dictionary = {}) -> void:
	var f: Dictionary = _vehicle_fixture(true, overrides)
	var payload: RigidBody2D
	var pin: PinJoint2D
	var ids: Array[int] = []
	if amount > 0.0:
		payload = RigidBody2D.new()
		payload.position = Vector2(100, 119)
		payload.mass = amount
		payload.inertia = amount * 208.0 / 12.0
		payload.gravity_scale = GRAVITY / float(ProjectSettings.get_setting("physics/2d/default_gravity", 980.0))
		payload.collision_layer = 1
		payload.collision_mask = 1
		var shape := RectangleShape2D.new()
		shape.size = Vector2(12, 8)
		var collision := CollisionShape2D.new()
		collision.shape = shape
		payload.add_child(collision)
		f.host.add_child(payload)
		pin = PinJoint2D.new()
		pin.position = Vector2(100, 124)
		pin.disable_collision = true
		pin.angular_limit_enabled = true
		pin.angular_limit_lower = -0.05
		pin.angular_limit_upper = 0.05
		f.host.add_child(pin)
		pin.node_a = pin.get_path_to(f.vehicle.chassis_body())
		pin.node_b = pin.get_path_to(payload)
		var parts: Array[RigidBody2D] = [payload]
		f.vehicle.register_equipment_bodies(parts)
		ids = [payload.get_instance_id(), pin.get_instance_id()]
		f.bridge.shutdown()
		var bodies: Array[RigidBody2D] = f.vehicle.bodies()
		bodies.append(payload)
		var sizes: PackedVector2Array = f.vehicle.body_sizes()
		sizes.append(Vector2(12, 8))
		check(f.bridge.initialize(f.host.get_world_2d().space, bodies, sizes) == OK, "actual attached payload joins the sole bridge")
		f.bridge.rebuild_hard_surface_colliders_from_rectangles(PackedInt32Array([-2000, 180, 6000, 64]))
	await process_frame
	var settled: Dictionary = _vehicle_steps(f, {"brake": true}, 480)
	var start: Vector2 = settled.last.position
	var driven: Dictionary = _vehicle_steps(f, {"drive": 0.7}, 300)
	var stopped: Dictionary = _vehicle_steps(f, {"brake": true}, 240)
	check(bool(settled.finite) and bool(driven.finite) and bool(stopped.finite), "carried load %.0f stays finite" % amount)
	check(is_equal_approx(float(driven.last.mass), 3.0 + amount), "carried load %.0f contributes actual assembly mass" % amount)
	var travel: float = float(driven.last.position.x) - start.x
	if amount <= 3.0:
		check(travel > 100.0 and float(stopped.pose_tail_mean_abs_speed) < 0.1, "rated carried load %.0f travels and stops by completed poses" % amount)
		check(float(settled.pose_tail_mean_abs_speed) < 0.05, "rated carried load %.0f maintains a settled pose before drive" % amount)
	if payload != null:
		check(_pose(payload).origin.distance_to(_pose(f.vehicle.chassis_body()).origin) < 16.0, "actual payload attachment remains bounded")
		check(not bool(settled.last.track_lab.explicit_sleep_admitted), "attached payload cannot lose suspension through chassis-only sleep")
	evidence.append({"case": "actual_carried_payload", "payload_mass": amount, "assembly_mass": driven.last.mass, "travel": travel, "driven_speed": driven.last.chassis_speed, "stopped_endpoint_speed": stopped.last.chassis_speed, "stopped_pose_tail_mean_abs_speed": stopped.pose_tail_mean_abs_speed, "settled_pose_tail_mean_abs_speed": settled.pose_tail_mean_abs_speed, "settled_height": settled.last.position.y, "settled_extension": settled.last.wheels[0].extension, "peak_driven_pitch": driven.maximum_pitch, "body_count": driven.last.body_count, "rated_for_this_specimen": amount <= 3.0, "tuning": overrides})
	if pin != null: pin.free()
	_destroy_vehicle(f)
	for id: int in ids: check(not is_instance_id_valid(id), "attached payload and joint actually retire")
	await process_frame

func _impact(height: float, braced: bool) -> void:
	var f: Dictionary = _vehicle_fixture()
	await process_frame
	# Initial condition only: no transform edits occur during the experiment.
	PhysicsServer2D.body_set_state(f.vehicle.chassis_body().get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, Transform2D(0.12, Vector2(100, 167.7 - height)))
	var phase: Dictionary = _vehicle_steps(f, {"brace": braced, "brake": true}, 600)
	check(bool(phase.finite) and bool(phase.constant_gravity), "drop %.0f brace %s keeps finite physical motion" % [height, str(braced)])
	check(absf(float(phase.last.rotation)) < 0.3 and absf(float(phase.last.angular_velocity)) < 0.1, "drop %.0f brace %s settles after actual impact" % [height, str(braced)])
	evidence.append({"case": "suspension_impact", "drop_cells": height, "initial_pitch": 0.12, "brace": braced, "peak_pitch": phase.maximum_pitch, "lowest_body_y": phase.maximum_y, "final_position": phase.last.position, "final_rotation": phase.last.rotation, "final_velocity": phase.last.linear_velocity})
	_destroy_vehicle(f)
	await process_frame

func _airborne_brace() -> void:
	var states: Array[Dictionary] = []
	for braced: bool in [false, true]:
		var f: Dictionary = _vehicle_fixture(false)
		await process_frame
		PhysicsServer2D.body_set_state(f.vehicle.chassis_body().get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 1.0)
		var phase: Dictionary = _vehicle_steps(f, {"brace": braced}, 60)
		states.append({"position": phase.last.position, "rotation": phase.last.rotation, "angular_velocity": phase.last.angular_velocity})
		_destroy_vehicle(f)
		await process_frame
	check(states[0] == states[1], "Brace cannot remove unsupported angular momentum through an extra chassis-damping bonus")
	evidence.append({"case": "airborne_brace_control", "neutral": states[0], "braced": states[1]})
