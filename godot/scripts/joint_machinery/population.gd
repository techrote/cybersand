extends "res://scripts/joint_machinery/fixture.gd"
## Matched geometry, masses, timestep and population sizes. The existing bridge
## remains the sole space owner. Contact-free baseline; no World cost claim.
const MODES: Array[String] = ["independent", "pairs", "chain", "tree", "loop", "sleeping_loop", "powered_pairs"]
const COUNTS: Array[int] = [8, 32, 128]
var mode: String
var expected_joints: int = 0
var solver_samples := PackedFloat64Array()
var step_samples := PackedFloat64Array()
var control_samples := PackedFloat64Array()
var observation_samples := PackedFloat64Array()
var max_pin_error: float = 0.0
var min_sleeping: int = 0
var max_sleeping: int = 0
var peak_active: int = 0
var warmup: int = 60
var create_ms: float = 0.0
var start_allocator: int = 0

func start_population(parent: Node, count: int, requested_mode: String) -> Error:
	if viewport != null or _closed or count not in COUNTS or requested_mode not in MODES:
		return ERR_INVALID_PARAMETER
	mode = requested_mode
	kind = "population"
	start_allocator = OS.get_static_memory_usage()
	var begin: int = Time.get_ticks_usec()
	_begin_space(parent)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for index: int in range(count):
		var group: int = int(index / 8)
		var slot: int = index % 8
		var origin := Vector2(float(group % 4) * 100.0, float(int(group / 4)) * 100.0)
		var position_value: Vector2 = origin + Vector2(26, 0).rotated(TAU * slot / 8.0)
		_body(position_value, Vector2(7, 4), 1.0, 0.0)
	for group: int in range(int(count / 8)):
		var start: int = group * 8
		match mode:
			"pairs", "powered_pairs":
				for index: int in range(0, 8, 2): _link(start + index, start + index + 1)
			"chain", "loop", "sleeping_loop":
				for index: int in range(7): _link(start + index, start + index + 1)
				if mode != "chain": _link(start + 7, start)
			"tree":
				for index: int in range(1, 8): _link(start + int((index - 1) / 2), start + index)
	expected_joints = {"independent": 0, "pairs": count / 2, "powered_pairs": count / 2,
		"chain": count * 7 / 8, "tree": count * 7 / 8, "loop": count, "sleeping_loop": count}[mode]
	var admission: Error = _admit_space()
	if admission != OK: return admission
	for index: int in range(count):
		var part: RigidBody2D = bodies[index]
		if mode == "sleeping_loop":
			PhysicsServer2D.body_set_state(part.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING, true)
		else:
			# Same initial translational and angular velocity for every active topology.
			PhysicsServer2D.body_set_state(part.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2(4, 0))
			PhysicsServer2D.body_set_state(part.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.25 if index % 2 == 0 else -0.25)
	create_ms = (Time.get_ticks_usec() - begin) / 1000.0
	min_sleeping = count
	return OK

func _link(a: int, b: int) -> void:
	_pin(bodies[a], bodies[b], (Body.pose(bodies[a]).origin + Body.pose(bodies[b]).origin) * 0.5)

func advance_population() -> bool:
	if _closed or bridge == null or not fault.is_empty(): return false
	var begin: int = Time.get_ticks_usec()
	if mode == "powered_pairs":
		for index: int in range(0, bodies.size(), 2):
			var receipt: Dictionary = Act.rotary(bodies[index], bodies[index + 1], "velocity", 0.5, 0.0, 25.0, 1.0, 100.0, 100.0, DT)
			if not bool(receipt.get("admitted", false)):
				fault = str(receipt.get("reason", "powered_pair_refused"))
				return false
	var before_solver: int = Time.get_ticks_usec()
	bridge.step()
	var before_observation: int = Time.get_ticks_usec()
	ticks += 1
	var sleeping: int = 0
	var pin_error: float = 0.0
	for part: RigidBody2D in bodies:
		if not Body.pose(part).is_finite() or not Body.velocity(part).is_finite() or not is_finite(Body.omega(part)):
			fault = "Nonfinite population state"
			return false
		if bool(PhysicsServer2D.body_get_state(part.get_rid(), PhysicsServer2D.BODY_STATE_SLEEPING)): sleeping += 1
	for pin: Dictionary in pins:
		pin_error = maxf(pin_error, (Body.pose(pin.a) * Vector2(pin.la)).distance_to(Body.pose(pin.b) * Vector2(pin.lb)))
	if ticks > warmup:
		solver_samples.append(bridge.last_step_time_ms())
		control_samples.append((before_solver - begin) / 1000.0)
		observation_samples.append((Time.get_ticks_usec() - before_observation) / 1000.0)
		step_samples.append((Time.get_ticks_usec() - begin) / 1000.0)
		max_pin_error = maxf(max_pin_error, pin_error)
		min_sleeping = mini(min_sleeping, sleeping)
		max_sleeping = maxi(max_sleeping, sleeping)
		peak_active = maxi(peak_active, bridge.last_active_body_count())
	return true

static func quantiles(values: PackedFloat64Array) -> Dictionary:
	if values.is_empty(): return {}
	var a: PackedFloat64Array = values.duplicate()
	a.sort()
	return {"samples": a.size(), "p50_ms": a[int((a.size()-1)*0.50)], "p95_ms": a[int((a.size()-1)*0.95)],
		"p99_ms": a[int((a.size()-1)*0.99)], "mean_ms": _mean(a)}

static func _mean(values: PackedFloat64Array) -> float:
	var total: float = 0.0
	for value: float in values: total += value
	return total / values.size()

func population_receipt() -> Dictionary:
	var full: Dictionary = quantiles(step_samples)
	var mean_ms: float = float(full.get("mean_ms", 0.0))
	return {"mode": mode, "body_count": bodies.size(), "joint_count": joints.size(), "expected_joints": expected_joints,
		"ticks": ticks, "actual_steps": bridge.manual_step_count() if bridge != null else 0,
		"warmup_ticks": warmup, "measured_ticks": step_samples.size(),
		"solver": quantiles(solver_samples), "control": quantiles(control_samples),
		"observation": quantiles(observation_samples), "observed_step": full,
		"semantic_steps_per_second": 1000.0 / mean_ms if mean_ms > 0.0 else 0.0,
		"min_sleeping": min_sleeping, "max_sleeping": max_sleeping, "peak_active": peak_active,
		"max_pin_error_cells": max_pin_error, "create_ms": create_ms,
		"allocator_before_bytes": start_allocator, "allocator_live_bytes": OS.get_static_memory_usage(),
		"allocator_scope": "engine allocator only; zero means unavailable; process RSS in outer runner",
		"fault": fault, "scope": "one private real Rapier space; no native or graphical workload"}

func retire_population() -> Dictionary:
	var ids: Array[int] = []
	for part: RigidBody2D in bodies: ids.append(part.get_instance_id())
	for joint: Joint2D in joints: ids.append(joint.get_instance_id())
	var begin: int = Time.get_ticks_usec()
	shutdown()
	var retired: int = 0
	for id: int in ids:
		if not is_instance_id_valid(id): retired += 1
	return {"destroy_ms": (Time.get_ticks_usec() - begin) / 1000.0,
		"retired_nodes": retired, "expected_nodes": ids.size(),
		"allocator_after_bytes": OS.get_static_memory_usage(),
		"empty_owner": bodies.is_empty() and joints.is_empty() and bridge == null}
