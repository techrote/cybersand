extends SceneTree

# Ordinary catalogue implements on authored landscapes. Placement goes through
# owner-facing admission. Operational motion uses existing finite actuators,
# tracks, supports and native tool transactions, never live transform edits.
const Runtime = preload("res://scripts/machinery_lab/machinery_runtime.gd")
const Equipment = preload("res://scripts/pixeltanks/pixeltanks_equipment.gd")
const Definitions = preload("res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd")
const Expedition = preload("res://scripts/pixeltanks/pixeltanks_expedition.gd")
const DT: float = 1.0 / 60.0
var checks: int = 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var actual_ticks: int = 0
var terrain_moves: int = 0
var maximum_examined: int = 0
var maximum_work_ratio: float = 0.0
var maximum_torque_ratio: float = 0.0
var maximum_hook_error: float = 0.0
var limited_turns: int = 0

func source_identity() -> Dictionary:
	var result: Dictionary = {}
	for path: String in ["res://scripts/pixeltanks/pixeltanks_runtime.gd", "res://scripts/pixeltanks/pixeltanks_vehicle.gd",
		"res://scripts/pixeltanks/pixeltanks_vehicle_definition.gd", "res://scripts/pixeltanks/pixeltanks_equipment.gd",
		"res://scripts/pixeltanks/pixeltanks_terrain.gd", "res://scripts/pixeltanks/pixeltanks_objects.gd",
		"res://scripts/pixeltanks/pixeltanks_expedition.gd", "res://scripts/machinery_lab/machinery_runtime.gd",
		"res://scripts/machinery_lab/equipment.gd", "res://scripts/machinery_lab/recovery.gd",
		"res://scripts/machinery_lab/excavation.gd", "res://tests/machinery_lab/mechanogenesis_implements.gd"]:
		result[path] = FileAccess.get_sha256(path)
	return result

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("MECHANOGENESIS_IMPLEMENTS_FAIL: " + label)

func fresh(model: String, environment: String, extent: Vector2i, specification: Dictionary = {}) -> Node:
	var runtime: Node = Runtime.new()
	root.add_child(runtime)
	var config: Dictionary = {"vehicle": model, "architecture": "raycast_virtual",
		"environment": environment, "extent": extent, "workers": 1}
	if not specification.is_empty(): config["definition"] = specification
	check(runtime.configure(config), model + ": ordinary coupled World construction: " + runtime.last_error)
	return runtime

func position(runtime: Node) -> Vector2:
	return Equipment._pose(runtime.vehicle.chassis_body()).origin

func hook_position(runtime: Node) -> Vector2:
	return Equipment._pose(runtime.equipment.bodies()[runtime.equipment._bucket_index]).origin

func target_command(runtime: Node, target: Vector3) -> Vector3:
	var observed: Dictionary = runtime.equipment.refresh_observation()
	var command := Vector3.ZERO
	for index: int in range(mini(3, observed.actuators.size())):
		# Full keyboard axes only. Stop within half one ordinary target increment;
		# no analogue command, physical pose edit or direct target assignment.
		var difference: float = target[index] - float(observed.actuators[index].target)
		command[index] = signf(difference) if absf(difference) > 1.2 * DT * 0.501 else 0.0
	return command

func step(runtime: Node, input: Dictionary) -> bool:
	var before: int = runtime.tick
	var observed: Dictionary = runtime.step(input, true)
	actual_ticks += runtime.tick - before
	if runtime.failed or runtime.tick != before + 1 or runtime.tick != int(runtime.world.get_tick_index()):
		check(false, "complete native/Rapier turn: " + runtime.last_error)
		return false
	var terrain: Dictionary = observed.material.terramechanics
	if not bool(terrain.get("ok", false)) or int(terrain.get("tick", -1)) != before \
		or int(terrain.get("lost_cells", -1)) != 0 \
		or int(terrain.get("removed_cells", -1)) != int(terrain.get("deposited_cells", -2)) \
		or int(terrain.get("examined_cells", 999999)) > 24576 or int(terrain.get("removed_cells", 999)) > 48:
		check(false, "bounded conservative native soil transaction")
		return false
	terrain_moves += int(terrain.removed_cells)
	maximum_examined = maxi(maximum_examined, int(terrain.examined_cells))
	var work: Dictionary = observed.equipment.actuator_work
	maximum_work_ratio = maxf(maximum_work_ratio, float(work.get("positive_work_bound", 0.0)) / maxf(0.0001, float(work.get("energy_budget", 1.0))))
	var limited: bool = false
	for actuator: Dictionary in observed.equipment.actuators:
		maximum_torque_ratio = maxf(maximum_torque_ratio, absf(float(actuator.applied_torque)) / maxf(0.0001, float(actuator.max_torque)))
		limited = limited or bool(actuator.get("power_limited", false)) or bool(actuator.get("saturated", false))
	if limited: limited_turns += 1
	if bool(observed.equipment.grapple_attached):
		maximum_hook_error = maxf(maximum_hook_error, float(observed.equipment.grapple_anchor_error_cells))
	return true

func hold(runtime: Node, target: Vector3, count: int, supports: bool = false) -> bool:
	for index: int in range(count):
		if not step(runtime, {"brake": true, "equipment_axis": target_command(runtime, target), "outriggers": supports and index == 0}): return false
	return true

func inventory(runtime: Node) -> Dictionary:
	var extent: Vector2i = runtime.config.extent
	var totals: Dictionary = {}
	# Phase-only census, separate from bounded physical turns.
	for y: int in range(0, extent.y, 512):
		for x: int in range(0, extent.x, 1024):
			var crop: Dictionary = runtime.world.mechanical_terrain_snapshot(Vector2i(x, y), Vector2i(mini(1024, extent.x - x), mini(512, extent.y - y)))
			if not bool(crop.get("ok", false)): return {}
			var cells: PackedByteArray = crop.cells
			for material: int in cells:
				if material > 0: totals[material] = int(totals.get(material, 0)) + 1
	var parcels: PackedInt32Array = runtime.world.mechanical_cargo_state().parcels
	for offset: int in range(0, parcels.size(), 5):
		var material: int = parcels[offset + 1]
		totals[material] = int(totals.get(material, 0)) + 1
	return totals

func sample(runtime: Node, label: String) -> Dictionary:
	var row: Dictionary = {"phase": label, "tick": runtime.tick, "position": position(runtime),
		"focus": runtime.equipment.tool_focus_point(), "equipment": runtime.equipment.refresh_observation(),
		"vehicle": runtime.vehicle.refresh_observation(), "objects": runtime.objects.capture_state()}
	print("IMPLEMENTS_PHASE " + label + " tick=" + str(runtime.tick) + " position=" + str(position(runtime)) + " focus=" + str(row.focus))
	return row

func same_objects(before: Dictionary, after: Dictionary) -> bool:
	if before.schema != after.schema or before.next_id != after.next_id or before.entries.size() != after.entries.size(): return false
	for index: int in range(before.entries.size()):
		var a: Dictionary = before.entries[index]
		var b: Dictionary = after.entries[index]
		if a.id != b.id or a.kind != b.kind or Vector2(a.position).distance_to(b.position) > 0.001 \
			or Vector2(a.velocity).distance_to(b.velocity) > 0.001 or absf(wrapf(float(a.angle) - float(b.angle), -PI, PI)) > 0.001 \
			or absf(float(a.angular_velocity) - float(b.angular_velocity)) > 0.001: return false
	return true

func close_runtime(runtime: Node) -> void:
	var instances: Array[int] = []
	var joints: Array[int] = []
	var native_identity: int = runtime.world.get_instance_id()
	for member: Dictionary in runtime.fleet:
		for body: RigidBody2D in member.vehicle.bodies() + member.equipment.bodies(): instances.append(body.get_instance_id())
		for joint: Joint2D in member.equipment._constraints: joints.append(joint.get_instance_id())
	for body: RigidBody2D in runtime.objects.bodies(): instances.append(body.get_instance_id())
	runtime.close()
	check(not runtime.active() and runtime.fleet.is_empty(), "complete machinery World retirement")
	for id: int in instances: check(not is_instance_id_valid(id), "retired mechanical body has no surviving owner")
	for id: int in joints: check(not is_instance_id_valid(id), "retired powered constraint has no surviving owner")
	check(not is_instance_id_valid(native_identity), "shared authoritative native World retires with its runtime")
	runtime.free()

func _blade() -> void:
	var runtime: Node = fresh("terraformer", "quarry_works", Vector2i(4096, 1024))
	if not runtime.active():
		runtime.free()
		return
	var phases: Array[Dictionary] = []
	var raised := Vector3(-0.8, 0.0, 0.0)
	var lowered := Vector3(0.5, 0.0, 0.0)
	if not hold(runtime, raised, 180):
		close_runtime(runtime)
		return
	var initial_inventory: Dictionary = inventory(runtime)
	var start: Vector2 = position(runtime)
	phases.append(sample(runtime, "blade_departure"))
	for index: int in range(1500):
		if position(runtime).x >= 355.0: break
		if not step(runtime, {"drive": 1.0, "equipment_axis": target_command(runtime, raised)}): break
	check(position(runtime).x > start.x + 100.0, "Terraformer reaches the original Quarry borrow bank through its tracks")
	if not hold(runtime, lowered, 180):
		close_runtime(runtime)
		return
	phases.append(sample(runtime, "blade_lowered"))
	check(runtime.equipment.recenter_grade() == OK, "ordinary L action authors a local grade at the actual powered blade")
	var grade: PackedVector2Array = runtime.equipment.excavation.grade_points()
	var tip: Vector2 = runtime.equipment.tool_focus_point()
	check(grade.size() == 2 and absf(grade[0].y - tip.y) < 0.001, "grade height follows the measured tool pose")
	var before_push: int = int(runtime.equipment.excavation.telemetry().pushed)
	var work_start: Vector2 = position(runtime)
	for index: int in range(1800):
		if position(runtime).x >= 445.0: break
		if not step(runtime, {"drive": 0.25, "tool": true, "equipment_axis": target_command(runtime, lowered)}): break
	var after: Dictionary = runtime.equipment.excavation.telemetry()
	phases.append(sample(runtime, "blade_graded"))
	check(int(after.pushed) - before_push >= 32, "physical blade produces acknowledged conservative native relocation")
	check(position(runtime).x > work_start.x + 25.0, "Terraformer advances through its original material work area")
	check(runtime.equipment.excavation.grade_points() == grade, "driving cannot drag the authored grade plane through the World")
	check(bool(after.accounting_verified) and int(after.carried) == 0, "blade displacement creates no competing cargo custody")
	check(inventory(runtime) == initial_inventory, "every original Quarry material quantity survives blade work")
	var saved: Dictionary = runtime.capture_state()
	check(bool(saved.get("ok", false)) and runtime.restore_state(saved), "altered grade and actual machine reconstruct through existing continuation: " + runtime.last_error)
	check(runtime.equipment.excavation.grade_points() == grade and inventory(runtime) == initial_inventory, "blade continuation retains native quantities and exact authored grade")
	var restored_position: Vector2 = position(runtime)
	await process_frame
	check(position(runtime).distance_to(restored_position) < 0.001 and runtime.tick == int(saved.tick), "later scene frame preserves the reconstructed blade machine and clock")
	rows.append({"case": "ordinary_terraformer_grade", "inventory": initial_inventory, "grade": grade,
		"new_native_pushes": int(after.pushed) - before_push, "travel_during_work": position(runtime).x - work_start.x, "phases": phases})
	close_runtime(runtime)

func _atlas(kind: String = "crate", rating: float = 0.0) -> void:
	var definition: Dictionary = Definitions.entry("atlas", "raycast_virtual")
	if rating > 0.0: definition.equipment["hook_max_mass"] = rating
	var runtime: Node = fresh("atlas", "proving_ground", Vector2i(1024, 512), definition)
	if not runtime.active():
		runtime.free()
		return
	var phases: Array[Dictionary] = []
	var neutral := Vector3(-0.65, 1.3, -0.45)
	var lowered := Vector3(-0.2, 1.3, -0.45)
	var raised := Vector3(-1.35, 1.05, -0.8)
	if not hold(runtime, neutral, 240, true):
		close_runtime(runtime)
		return
	var ground: float = roundf(Expedition.height_at("proving_ground", 0.2) * 512.0)
	var placement := Vector2(hook_position(runtime).x, ground - 8.0)
	check(runtime.spawn_object(kind, placement), "owner admits an independent " + kind + " under the crane: " + runtime.last_error)
	if runtime.objects.count() != 1:
		phases.append(sample(runtime, "atlas_object_refused"))
		rows.append({"case": "ordinary_atlas_" + kind, "phases": phases})
		close_runtime(runtime)
		return
	if not hold(runtime, neutral, 120):
		close_runtime(runtime)
		return
	var payload: RigidBody2D = runtime.objects.bodies()[0]
	var identity: int = payload.get_instance_id()
	var mass: float = payload.mass
	var payload_before: Vector2 = Equipment._pose(payload).origin
	var joint_count: int = int(runtime.equipment.refresh_observation().joint_count)
	phases.append(sample(runtime, "atlas_before_hook"))
	for index: int in range(240):
		if not step(runtime, {"brake": true, "equipment_axis": target_command(runtime, lowered), "tool": index % 4 == 0}): break
		var attempted: Dictionary = runtime.equipment.refresh_observation()
		if bool(attempted.grapple_attached) or (rating > 0.0 and attempted.hook_rating.reason == "payload_exceeds_hook_rating"): break
	var hook_view: Dictionary = runtime.equipment.refresh_observation()
	phases.append(sample(runtime, "atlas_hook_attempt"))
	if rating > 0.0:
		check(not bool(hook_view.grapple_attached) and hook_view.hook_rating.reason == "payload_exceeds_hook_rating", "authored finite hook rating explicitly refuses the heavier independent object")
		check(int(hook_view.joint_count) == joint_count and is_instance_valid(payload) and payload.mass == mass, "overload refusal adds no joint and leaves object ownership and mass intact")
		rows.append({"case": "atlas_hook_overload_refusal", "hook_rating": rating, "payload_mass": mass, "phases": phases})
		close_runtime(runtime)
		return
	check(bool(hook_view.grapple_attached) and payload in runtime.equipment.attached_payload_bodies(), "ordinary M hook claims the actual independently owned object")
	if not bool(hook_view.grapple_attached):
		rows.append({"case": "ordinary_atlas_" + kind, "phases": phases})
		close_runtime(runtime)
		return
	check(int(hook_view.joint_count) == joint_count + 1, "one physical hook joint connects the existing independent bodies")
	var hook_identity: int = runtime.equipment._grapple.node.get_instance_id()
	check(not runtime.equipment.can_retire(), "attached payload blocks machinery retirement")
	if not hold(runtime, raised, 300):
		close_runtime(runtime)
		return
	var payload_raised: Vector2 = Equipment._pose(payload).origin
	phases.append(sample(runtime, "atlas_lifted"))
	check(payload_before.y - payload_raised.y > 15.0, "ordinary braced Atlas lifts the independent object through powered joints")
	check(payload.get_instance_id() == identity and payload.mass == mass and runtime.objects.count() == 1, "lifting preserves actual object identity, mass and sole owner")
	check(bool(runtime.equipment.refresh_observation().grapple_attached), "rated object remains attached throughout the lift")
	check(maximum_hook_error < 2.0, "ordinary supported lift retains the existing two-cell hook integrity bound")
	var before_restore: Dictionary = runtime.objects.capture_state()
	var held: Dictionary = runtime.capture_state()
	check(bool(held.get("ok", false)), "lifted independent object participates in existing semantic capture")
	check(step(runtime, {"brake": true, "dump": true}) and not bool(runtime.equipment.refresh_observation().grapple_attached), "ordinary N releases the live physical hook")
	check(int(runtime.equipment.refresh_observation().joint_count) == joint_count and payload.get_instance_id() == identity and payload.mass == mass,
		"manual release retires exactly the hook joint while preserving the payload")
	if not hold(runtime, raised, 180):
		close_runtime(runtime)
		return
	check(Equipment._pose(payload).origin.y > payload_raised.y + 15.0, "manually released payload falls under the existing gravity")
	phases.append(sample(runtime, "atlas_manual_release"))
	var restored_ok: bool = runtime.restore_state(held)
	check(restored_ok, "lifted independent object reconstructs through existing continuation: " + runtime.last_error)
	if not restored_ok:
		rows.append({"case": "ordinary_atlas_" + kind, "phases": phases})
		close_runtime(runtime)
		return
	check(not is_instance_id_valid(identity), "continuation retires the previous object body")
	check(not is_instance_id_valid(hook_identity), "the original released hook has no orphaned constraint after reconstruction")
	check(same_objects(before_restore, runtime.objects.capture_state()) and runtime.objects.count() == 1, "continuation preserves the sole semantic object, pose and motion within 0.001")
	check(not bool(runtime.equipment.refresh_observation().grapple_attached), "continuation explicitly releases the process-local hook")
	await process_frame
	check(same_objects(before_restore, runtime.objects.capture_state()) and runtime.tick == int(held.tick), "later scene frame preserves restored independent object pose, motion and clock")
	var restored: RigidBody2D = runtime.objects.bodies()[0]
	var release_height: float = Equipment._pose(restored).origin.y
	if not hold(runtime, raised, 180):
		close_runtime(runtime)
		return
	check(Equipment._pose(restored).origin.y > release_height + 15.0 and restored.mass == mass, "released restored object falls under the existing gravity with its mass intact")
	phases.append(sample(runtime, "atlas_released"))
	check(runtime.spawn_vehicle(Definitions.entry("scout", "raycast_virtual"), Vector2(850, 320)), "empty peer permits ordinary crane retirement")
	var retained_object: int = restored.get_instance_id()
	check(runtime.retire_vehicle(0), "released crane retires without losing the independent payload: " + runtime.last_error)
	check(runtime.objects.count() == 1 and is_instance_id_valid(retained_object), "independent payload outlives crane retirement")
	rows.append({"case": "ordinary_atlas_" + kind, "payload_mass": mass, "lift_cells": payload_before.y - payload_raised.y,
		"maximum_hook_error_cells": maximum_hook_error, "phases": phases})
	close_runtime(runtime)

func _run() -> void:
	var started: int = Time.get_ticks_usec()
	var source: Dictionary = source_identity()
	var selected: String = OS.get_environment("CYBERSAND_IMPLEMENTS_CASE")
	check(selected in ["", "blade", "atlas", "overload"], "declared implement qualification selection")
	if selected.is_empty() or selected == "blade": await _blade()
	if selected.is_empty() or selected == "atlas": await _atlas()
	if selected.is_empty() or selected == "overload": await _atlas("heavy_crate", 2.0)
	check(rows.size() == (3 if selected.is_empty() else 1), "every selected implement witness reached its result boundary")
	check(maximum_work_ratio <= 1.00001 and maximum_torque_ratio <= 1.00001, "all powered work remains inside actual finite power and torque ratings")
	check(source_identity() == source, "operated source remains frozen throughout qualification")
	var result: Dictionary = {"suite": "mechanogenesis-ordinary-implements-v1", "checks": checks,
		"failures": failures, "cases": rows, "actual_native_rapier_ticks": actual_ticks,
		"source_files_sha256": source,
		"control_envelope": "full keyboard axes -1/0/1; full drive or existing quarter-demand Precision drive; ordinary M/N/O/L actions",
		"native_soil_relocations": terrain_moves, "maximum_soil_examinations": maximum_examined,
		"maximum_actuator_positive_work_ratio": maximum_work_ratio, "maximum_torque_ratio": maximum_torque_ratio,
		"limited_turns": limited_turns, "maximum_hook_error_cells": maximum_hook_error,
		"wall_ms": (Time.get_ticks_usec() - started) / 1000.0,
		"godot": Engine.get_version_info().string, "owner_physically_qualified": false}
	var destination: String = OS.get_environment("CYBERSAND_MECHANOGENESIS_IMPLEMENTS_REPORT")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--pixeltanks-output="): destination = argument.trim_prefix("--pixeltanks-output=")
	if not destination.is_empty():
		var output := FileAccess.open(destination, FileAccess.WRITE)
		check(output != null, "ordinary implement receipt destination opens")
		result.checks = checks
		if output != null: output.store_string(JSON.stringify(result, "\t") + "\n")
	print("MECHANOGENESIS_IMPLEMENTS_RESULT " + JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
