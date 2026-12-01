extends RefCounted

# Neutral mechanical specimens. No catalogue, controller, native terrain or
# production ownership implementation is imported or changed by this module.
# All oracle thresholds are fixed before execution; see machinery.md.
const PIN_PASS: float = 0.6
const PIN_FAIL: float = 4.0
const RAIL_PASS: float = 0.15
const RAIL_FAIL: float = 0.6
const FLOOR_PASS: float = 0.6
const FLOOR_FAIL: float = 2.0
const FLOOR_Y: float = 96.0
const BREAK_TICK: int = 120
const IMPULSE_TICK: int = 120
const PROJECTILE_MOMENTUM_ERROR: float = 0.01

var _config: Dictionary
var _scenario: String = ""
var _control: String = ""
var _requested: int = 0
var _unit_size: int = 0
var _units: int = 0
var _ready: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _rigs: Array[Dictionary] = []
var _pins: Array[Dictionary] = []
var _rails: Array[Dictionary] = []
var _body_specs: Dictionary = {}
var _contacts: Dictionary = {}
var _ranges: Dictionary = {}
var _max_pin_error: float = 0.0
var _max_pin_at: Dictionary = {}
var _max_rail_error: float = 0.0
var _max_rail_at: Dictionary = {}
var _max_floor_penetration: float = 0.0
var _max_impulse_error: float = 0.0
var _break_performed: bool = false
var _impulses_measured: int = 0
var _envelope: String = "PASS"
var _envelope_reasons: Array[String] = []


static func _case(id: String, scenario: String, steps: int, minimum_steps: int,
		minimum_bodies: int, description: String, tags: Array) -> Dictionary:
	return {"id": id, "lane": "machinery", "scenario": scenario,
		"steps": steps, "warmup": 0, "minimum_steps": minimum_steps,
		"minimum_bodies": minimum_bodies, "description": description,
		"expected": "pass", "tags": tags}


static func cases() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		_case("machinery_wheels", "wheels", 360, 240, 3,
			"Driven circle wheels, chassis pins and flat hard-terrain contact.",
			["wheels", "pin", "ground_contact", "drive"]),
		_case("machinery_suspension", "suspension", 480, 360, 5,
			"A drop onto hard terrain with paired groove guides, springs and free wheel axles.",
			["suspension", "spring", "groove", "impact", "wheels"]),
		_case("machinery_tracked_approximation", "tracked", 480, 360, 7,
			"Six separately colliding roadwheels beneath one chassis crossing low hard ridges.",
			["tracked_approximation", "wheels", "contacts", "terrain"]),
		_case("machinery_turret_mass_ratio_10", "turret", 360, 240, 2,
			"An off-centre turret pin under torque and impulse, with a 10:1 mass ratio.",
			["turret", "pin", "mass_ratio", "impulse"]),
		_case("machinery_slope", "slope", 240, 180, 2,
			"A circular wheel rolls downhill beside a frictional payload on a 15-degree slope.",
			["slope", "terrain_contact", "wheel", "gravity"]),
		_case("machinery_projectile_impulse", "projectile", 240, 180, 2,
			"A small CCD projectile hits a free target; a later known impulse has a direct velocity oracle.",
			["projectile", "ccd", "impulse", "mass", "contact"]),
		_case("machinery_breakup", "breakup", 360, 240, 3,
			"Retire the actual wheel joints, preserve instantaneous momentum, then separate debris.",
			["structural_breakup", "joint_lifetime", "debris", "impulse"]),
		_case("machinery_debris", "debris", 600, 480, 8,
			"A driven wheel cart meets a deterministic five-piece loose rubble pile.",
			["wheels", "debris", "terrain", "high_contact", "drive"])
	]
	result[3]["mass_ratio"] = 10.0
	# These report-path failures must not be described as geometric tunnelling
	# when the independent momentum witness proves a physical collision occurred.
	result[5]["failure_scopes"] = {
		"machinery_contact_missing": "reported_contact_observation",
		"machinery_projectile_no_impact": "reported_contact_observation"}
	for ratio: int in [100, 1000, 10000]:
		var row: Dictionary = _case("machinery_turret_mass_ratio_%d" % ratio,
			"turret", 360, 240, 2,
			"The same turret geometry and oracle at a %d:1 mass ratio." % ratio,
			["turret", "pin", "mass_ratio", "impulse"])
		row["mass_ratio"] = float(ratio)
		result.append(row)
	var controls: Array[Dictionary] = [
		{"source": 0, "id": "machinery_wheels_no_ground", "control": "no_ground",
			"code": "machinery_contact_missing",
			"description": "Hostile paired control: remove the ground, retain the wheel/contact/containment oracles."},
		{"source": 3, "id": "machinery_turret_unjointed", "control": "no_joint",
			"code": "machinery_pin_anchor_separation",
			"description": "Hostile paired control: omit the turret pin but retain its geometric anchor oracle."},
		{"source": 5, "id": "machinery_impulse_suppressed", "control": "no_impulse",
			"code": "machinery_impulse_response",
			"description": "Hostile paired control: suppress the known impulse but retain the mass/velocity oracle."},
		{"source": 6, "id": "machinery_breakup_retained_joint", "control": "retain_joints",
			"code": "machinery_breakup_separation",
			"description": "Hostile paired control: retain live joints after the declared breakup boundary."}
	]
	for control: Dictionary in controls:
		var row: Dictionary = result[int(control.source)].duplicate(true)
		row["control_for"] = row.id
		row["id"] = str(control.id)
		row["control"] = str(control.control)
		row["description"] = str(control.description)
		row["expected"] = "fail"
		row["expected_failure_codes"] = [str(control.code)]
		row.tags.append("hostile_control")
		result.append(row)
	return result


func configure(lab, config: Dictionary) -> void:
	_config = config.duplicate(true)
	_scenario = str(config.get("scenario", ""))
	_control = str(config.get("control", ""))
	_requested = int(config.get("bodies", 32))
	_rng.seed = int(config.get("seed", 20261201))
	var sizes: Dictionary = {"wheels": 3, "suspension": 5, "tracked": 7,
		"turret": 2, "slope": 2, "projectile": 2, "breakup": 3, "debris": 8}
	_unit_size = int(sizes.get(_scenario, 0))
	_check(lab, _unit_size > 0, "machinery_unknown_scenario", {"scenario": _scenario})
	if _unit_size == 0:
		return
	_check(lab, _requested >= _unit_size, "machinery_fixture_too_small",
		{"requested_dynamic_bodies": _requested, "minimum_dynamic_bodies": _unit_size})
	_check(lab, int(config.steps) >= int(config.minimum_steps), "machinery_duration_too_short",
		{"steps": int(config.steps), "minimum_steps": int(config.minimum_steps)})
	if _requested < _unit_size:
		return
	_units = floori(float(_requested) / float(_unit_size))
	if _scenario in ["wheels", "suspension", "tracked", "debris"] and _control != "no_ground":
		var right: float = 64.0 + float(_units - 1) * 160.0 + 128.0
		_body(lab, "terrain_floor", Vector2((right - 32.0) * 0.5, FLOOR_Y + 6.0),
			[{"kind": "box", "size": Vector2(right + 32.0, 12.0)}], 1.0,
			{"mode": "static", "gravity_scale": 0.0})
	for index: int in range(_units):
		var origin: Vector2 = Vector2(64.0 + float(index) * 160.0, 0.0)
		var prefix: String = "machine_%04d" % index
		match _scenario:
			"wheels", "debris", "breakup":
				_build_cart(lab, prefix, origin)
			"suspension":
				_build_suspension(lab, prefix, origin)
			"tracked":
				_build_tracked(lab, prefix, origin)
			"turret":
				_build_turret(lab, prefix, origin)
			"slope":
				_build_slope(lab, prefix, Vector2(300.0 + float(index) * 640.0, 0.0))
			"projectile":
				_build_projectile(lab, prefix, origin)
	# Body budgets never silently round up to a whole vehicle. Remainders are
	# explicitly counted neutral loose bodies, outside the per-rig success oracle.
	for index: int in range(_requested - _units * _unit_size):
		var gravity: float = 0.0 if _scenario in ["turret", "projectile", "breakup"] else 1.0
		_body(lab, "remainder_%04d" % index,
			Vector2(64.0 + float(_units - 1) * 160.0 + 68.0 + float(index) * 6.0, 42.0),
			[{"kind": "circle", "radius": 1.25}], 0.2, {"gravity_scale": gravity})
	_ready = true
	lab.metric("machinery_requested_dynamic_bodies", _requested)
	lab.metric("machinery_complete_rigs", _units)
	lab.metric("machinery_bodies_per_rig", _unit_size)
	lab.metric("machinery_remainder_bodies", _requested - _units * _unit_size)
	lab.metric("machinery_declared_pin_pass_cells", PIN_PASS)
	lab.metric("machinery_declared_pin_fail_cells", PIN_FAIL)
	lab.metric("machinery_declared_rail_pass_cells", RAIL_PASS)
	lab.metric("machinery_declared_rail_fail_cells", RAIL_FAIL)


func _body(lab, id: String, position: Vector2, shapes: Array, mass: float,
		extra: Dictionary = {}) -> void:
	var spec: Dictionary = {"position": position, "shapes": shapes,
		"mass": mass, "friction": 0.8, "bounce": 0.0, "can_sleep": true, "ccd": true}
	spec.merge(extra, true)
	_check(lab, lab.add_body(id, spec), "machinery_body_admission", {"body": id})
	_body_specs[id] = spec
	_contacts[id] = 0
	_ranges[id] = {"min_x": position.x, "max_x": position.x,
		"min_angle": float(spec.get("angle", 0.0)), "max_angle": float(spec.get("angle", 0.0))}


func _pin(lab, id: String, a: String, b: String, anchor: Vector2, suppressed: bool = false) -> void:
	var a_spec: Dictionary = _body_specs[a]
	var b_spec: Dictionary = _body_specs[b]
	var a_pose: Transform2D = Transform2D(float(a_spec.get("angle", 0.0)), a_spec.position)
	var b_pose: Transform2D = Transform2D(float(b_spec.get("angle", 0.0)), b_spec.position)
	_pins.append({"id": id, "a": a, "b": b,
		"local_a": a_pose.affine_inverse() * anchor, "local_b": b_pose.affine_inverse() * anchor,
		"retired": false})
	if not suppressed:
		_check(lab, lab.add_joint(id, {"kind": "pin", "a": a, "b": b, "anchor": anchor}),
			"machinery_joint_admission", {"joint": id})


func _rail(lab, id: String, a: String, b: String, low: Vector2, high: Vector2,
		anchor: Vector2) -> void:
	var a_pose: Transform2D = Transform2D(0.0, _body_specs[a].position)
	var b_pose: Transform2D = Transform2D(0.0, _body_specs[b].position)
	_rails.append({"id": id, "a": a, "b": b,
		"local_low": a_pose.affine_inverse() * low, "local_high": a_pose.affine_inverse() * high,
		"local_b": b_pose.affine_inverse() * anchor, "min_travel": INF, "max_travel": -INF})
	_check(lab, lab.add_joint(id, {"kind": "groove", "a": a, "b": b,
		"groove_a": low, "groove_b": high, "anchor_b": anchor}),
		"machinery_joint_admission", {"joint": id})


func _build_cart(lab, prefix: String, origin: Vector2) -> void:
	var chassis: String = prefix + "_chassis"
	var gravity: float = 0.0 if _scenario == "breakup" else 1.0
	_body(lab, chassis, origin + Vector2(0, 80),
		[{"kind": "box", "size": Vector2(18, 4)}], 4.0, {"gravity_scale": gravity})
	var wheels: Array[String] = []
	var joints: Array[String] = []
	for side: int in [-1, 1]:
		var wheel: String = prefix + "_wheel_%d" % side
		var position: Vector2 = origin + Vector2(float(side) * 8.0, 87.0)
		_body(lab, wheel, position, [{"kind": "circle", "radius": 4.0}], 0.5,
			{"gravity_scale": gravity, "friction": 1.0})
		var joint: String = prefix + "_axle_%d" % side
		_pin(lab, joint, chassis, wheel, position)
		wheels.append(wheel)
		joints.append(joint)
	_rigs.append({"actor": chassis, "wheels": wheels, "joints": joints,
		"contact_ids": wheels, "initial": origin + Vector2(0, 80),
		"break_separation": 0.0})
	if _scenario == "debris":
		for index: int in range(5):
			var position: Vector2 = origin + Vector2(24.0 + float(index % 3) * 4.2,
				92.0 - float(floori(float(index) / 3.0)) * 4.3)
			position.x += _rng.randf_range(-0.15, 0.15)
			var shape: Dictionary = {"kind": "circle", "radius": 1.6}
			if index % 2 == 1:
				shape = {"kind": "box", "size": Vector2(3, 3)}
			_body(lab, prefix + "_rubble_%d" % index, position, [shape], 0.25,
				{"angle": _rng.randf_range(-0.12, 0.12), "friction": 0.75})


func _build_suspension(lab, prefix: String, origin: Vector2) -> void:
	var chassis: String = prefix + "_chassis"
	_body(lab, chassis, origin + Vector2(0, 38),
		[{"kind": "box", "size": Vector2(20, 4)}], 3.0)
	var wheels: Array[String] = []
	for side: int in [-1, 1]:
		var x: float = float(side) * 8.0
		var carrier: String = prefix + "_carrier_%d" % side
		var wheel: String = prefix + "_wheel_%d" % side
		_body(lab, carrier, origin + Vector2(x, 45),
			[{"kind": "box", "size": Vector2(1.0, 4.0)}], 0.2)
		_body(lab, wheel, origin + Vector2(x, 48),
			[{"kind": "circle", "radius": 3.5}], 0.5, {"friction": 1.0})
		for guide: int in range(2):
			var offset: float = float(guide) * 2.0
			_rail(lab, prefix + "_guide_%d_%d" % [side, guide], chassis, carrier,
				origin + Vector2(x, 41.5 + offset), origin + Vector2(x, 48.5 + offset),
				origin + Vector2(x, 45.0 + offset))
		_check(lab, lab.add_joint(prefix + "_spring_%d" % side,
			{"kind": "spring", "a": chassis, "b": carrier,
			"anchor_a": origin + Vector2(x, 38), "anchor_b": origin + Vector2(x, 45),
			"rest_length": 7.0, "stiffness": 75.0, "damping": 1.0}),
			"machinery_joint_admission", {"joint": prefix + "_spring_%d" % side})
		_pin(lab, prefix + "_axle_%d" % side, carrier, wheel, origin + Vector2(x, 48))
		wheels.append(wheel)
	_rigs.append({"actor": chassis, "wheels": wheels, "contact_ids": wheels,
		"initial": origin + Vector2(0, 38)})


func _build_tracked(lab, prefix: String, origin: Vector2) -> void:
	var chassis: String = prefix + "_chassis"
	_body(lab, chassis, origin + Vector2(0, 80),
		[{"kind": "box", "size": Vector2(31, 4)}], 6.0)
	var wheels: Array[String] = []
	for index: int in range(6):
		var wheel: String = prefix + "_roadwheel_%d" % index
		var position: Vector2 = origin + Vector2(-15.0 + float(index) * 6.0, 87.0)
		_body(lab, wheel, position, [{"kind": "circle", "radius": 2.9}], 0.4,
			{"friction": 1.0})
		_pin(lab, prefix + "_axle_%d" % index, chassis, wheel, position)
		wheels.append(wheel)
	for ridge: int in range(3):
		_body(lab, prefix + "_ridge_%d" % ridge,
			origin + Vector2(27.0 + float(ridge) * 9.0, FLOOR_Y - 0.75),
			[{"kind": "box", "size": Vector2(3.0, 1.5)}], 1.0,
			{"mode": "static", "gravity_scale": 0.0})
	_rigs.append({"actor": chassis, "wheels": wheels, "contact_ids": wheels,
		"initial": origin + Vector2(0, 80)})


func _build_turret(lab, prefix: String, origin: Vector2) -> void:
	var chassis: String = prefix + "_chassis"
	var turret: String = prefix + "_turret"
	var ratio: float = float(_config.get("mass_ratio", 10.0))
	_check(lab, ratio >= 1.0 and ratio <= 10000.0, "machinery_mass_ratio_invalid", {"ratio": ratio})
	if ratio < 1.0 or ratio > 10000.0:
		return
	_body(lab, chassis, origin + Vector2(0, 60),
		[{"kind": "box", "size": Vector2(30, 6)}], 20.0, {"gravity_scale": 0.0})
	_body(lab, turret, origin + Vector2(0, 52),
		[{"kind": "box", "size": Vector2(14, 3)}], 20.0 / ratio,
		{"gravity_scale": 0.0})
	_pin(lab, prefix + "_turret_pin", chassis, turret, origin + Vector2(-4, 52),
		_control == "no_joint")
	_rigs.append({"actor": chassis, "turret": turret, "turret_mass": 20.0 / ratio,
		"contact_ids": [], "initial": origin + Vector2(0, 60), "max_relative_angle": 0.0})
	lab.metric("machinery_mass_ratio", ratio)


func _build_slope(lab, prefix: String, origin: Vector2) -> void:
	_body(lab, prefix + "_slope", origin + Vector2(0, FLOOR_Y),
		[{"kind": "box", "size": Vector2(520, 8)}], 1.0,
		{"mode": "static", "gravity_scale": 0.0, "angle": -PI / 12.0})
	var wheel: String = prefix + "_wheel"
	_body(lab, wheel, origin + Vector2(0, 80), [{"kind": "circle", "radius": 4.0}], 1.0)
	_body(lab, prefix + "_payload", origin + Vector2(24, 72),
		[{"kind": "box", "size": Vector2(8, 5)}], 4.0)
	_rigs.append({"actor": wheel, "wheels": [wheel], "contact_ids": [wheel],
		"initial": origin + Vector2(0, 80)})


func _build_projectile(lab, prefix: String, origin: Vector2) -> void:
	var target: String = prefix + "_target"
	var projectile: String = prefix + "_projectile"
	_body(lab, target, origin + Vector2(0, 50),
		[{"kind": "box", "size": Vector2(12, 12)}], 4.0, {"gravity_scale": 0.0})
	_body(lab, projectile, origin + Vector2(-45, 50),
		[{"kind": "circle", "radius": 1.0}], 0.25,
		{"gravity_scale": 0.0, "velocity": Vector2(180, 0), "ccd": true})
	_rigs.append({"actor": target, "projectile": projectile, "contact_ids": [target],
		"initial": origin + Vector2(0, 50), "projectile_hit": false,
		"pre_impulse_momentum_error": 0.0, "pre_impulse_target_peak_vx": 0.0,
		"pre_impulse_projectile_min_vx": 180.0, "first_momentum_response": {},
		"first_reported_contact": {}, "pre_impulse_target_contacts": 0,
		"pre_impulse_projectile_contacts": 0})


func before_step(lab, tick: int) -> void:
	if not _ready:
		return
	if _scenario in ["wheels", "suspension", "tracked", "debris"]:
		if tick < int(_config.steps) - 60:
			var torque: float = 6.0 if _scenario == "tracked" else 8.0
			if _scenario == "debris":
				torque = 12.0
			for rig: Dictionary in _rigs:
				for wheel: String in rig.wheels:
					lab.apply_impulse(wheel, Vector2.ZERO, torque * float(lab.dt))
	elif _scenario == "turret":
		for rig: Dictionary in _rigs:
			var mass: float = float(rig.turret_mass)
			var direction: float = 1.0 if tick < 180 else -1.0
			lab.apply_impulse(str(rig.turret), Vector2.ZERO, direction * 5.0 * mass * float(lab.dt))
			if tick == 60:
				lab.apply_impulse(str(rig.turret), Vector2(18.0 * mass, 0))
	elif _scenario == "projectile" and tick == IMPULSE_TICK:
		for rig: Dictionary in _rigs:
			var before: Dictionary = lab.state(str(rig.actor))
			if before.is_empty():
				_check(lab, false, "machinery_state_missing", {"body": rig.actor})
				continue
			var impulse: Vector2 = Vector2(8, 0)
			if _control != "no_impulse":
				lab.apply_impulse(str(rig.actor), impulse)
			var after: Dictionary = lab.state(str(rig.actor))
			if after.is_empty():
				_check(lab, false, "machinery_state_missing", {"body": rig.actor})
				continue
			var expected_delta: Vector2 = impulse / float(before.mass)
			var observed_delta: Vector2 = Vector2(after.velocity) - Vector2(before.velocity)
			var error: float = observed_delta.distance_to(expected_delta)
			_max_impulse_error = maxf(_max_impulse_error, error)
			_impulses_measured += 1
			_check(lab, error <= 0.0001, "machinery_impulse_response",
				{"body": rig.actor, "expected_delta_v": [expected_delta.x, expected_delta.y],
				"observed_delta_v": [observed_delta.x, observed_delta.y], "error": error})
	elif _scenario == "breakup" and tick == BREAK_TICK:
		_break_performed = true
		for rig: Dictionary in _rigs:
			var before: Dictionary = {}
			for wheel: String in rig.wheels:
				before[wheel] = lab.state(wheel)
			if _control != "retain_joints":
				for joint: String in rig.joints:
					_check(lab, lab.remove_joint(joint), "machinery_joint_retirement", {"joint": joint})
				for pin: Dictionary in _pins:
					if str(pin.id) in rig.joints:
						pin.retired = true
			for wheel: String in rig.wheels:
				var previous: Dictionary = before[wheel]
				var current: Dictionary = lab.state(wheel)
				if previous.is_empty() or current.is_empty():
					_check(lab, false, "machinery_state_missing", {"body": wheel})
					continue
				_check(lab, Vector2(current.position).distance_to(previous.position) <= 0.00001
					and Vector2(current.velocity).distance_to(previous.velocity) <= 0.00001
					and absf(float(current.angular_velocity) - float(previous.angular_velocity)) <= 0.00001,
					"machinery_breakup_momentum_changed", {"body": wheel})
			var left: Dictionary = lab.state(str(rig.wheels[0]))
			var right: Dictionary = lab.state(str(rig.wheels[1]))
			if not left.is_empty() and not right.is_empty():
				rig.break_separation = Vector2(left.position).distance_to(right.position)
			lab.apply_impulse(str(rig.wheels[0]), Vector2(-4, 0))
			lab.apply_impulse(str(rig.wheels[1]), Vector2(4, 0))


func _point(lab, id: String, local: Vector2) -> Vector2:
	var row: Dictionary = lab.state(id)
	if row.is_empty():
		_check(lab, false, "machinery_state_missing", {"body": id})
		return Vector2.ZERO
	return Transform2D(float(row.angle), Vector2(row.position)) * local


func after_step(lab, tick: int) -> void:
	if not _ready:
		return
	for id: String in _body_specs:
		var row: Dictionary = lab.state(id)
		if row.is_empty():
			_check(lab, false, "machinery_state_missing", {"body": id})
			continue
		_contacts[id] = int(_contacts[id]) + int(row.get("contacts", 0))
		var bounds: Dictionary = _ranges[id]
		bounds.min_x = minf(float(bounds.min_x), float(row.position.x))
		bounds.max_x = maxf(float(bounds.max_x), float(row.position.x))
		bounds.min_angle = minf(float(bounds.min_angle), float(row.angle))
		bounds.max_angle = maxf(float(bounds.max_angle), float(row.angle))
	for pin: Dictionary in _pins:
		if bool(pin.retired):
			continue
		var error: float = _point(lab, str(pin.a), pin.local_a).distance_to(
			_point(lab, str(pin.b), pin.local_b))
		if error > _max_pin_error:
			_max_pin_error = error
			_max_pin_at = {"joint": pin.id, "tick": tick, "error_cells": error}
	for rail: Dictionary in _rails:
		var low: Vector2 = _point(lab, str(rail.a), rail.local_low)
		var high: Vector2 = _point(lab, str(rail.a), rail.local_high)
		var anchor: Vector2 = _point(lab, str(rail.b), rail.local_b)
		var length: float = low.distance_to(high)
		var axis: Vector2 = (high - low).normalized()
		var travel: float = (anchor - low).dot(axis)
		var perpendicular: float = absf((anchor - low).cross(axis))
		var endstop: float = maxf(0.0, maxf(-travel, travel - length))
		var error: float = maxf(perpendicular, endstop)
		rail.min_travel = minf(float(rail.min_travel), travel)
		rail.max_travel = maxf(float(rail.max_travel), travel)
		if error > _max_rail_error:
			_max_rail_error = error
			_max_rail_at = {"joint": rail.id, "tick": tick, "error_cells": error,
				"cross_axis_cells": perpendicular, "endstop_excess_cells": endstop}
	for rig: Dictionary in _rigs:
		var actor: Dictionary = lab.state(str(rig.actor))
		if actor.is_empty():
			continue
		if _scenario == "turret":
			var turret: Dictionary = lab.state(str(rig.turret))
			if not turret.is_empty():
				rig.max_relative_angle = maxf(float(rig.max_relative_angle),
					absf(float(turret.angle) - float(actor.angle)))
		elif _scenario == "projectile" and tick < IMPULSE_TICK:
			if int(actor.get("contacts", 0)) > 0 and absf(float(actor.velocity.x)) > 0.05:
				rig.projectile_hit = true
			var projectile: Dictionary = lab.state(str(rig.projectile))
			if not projectile.is_empty():
				var momentum: Vector2 = Vector2(actor.velocity) * float(actor.mass) \
					+ Vector2(projectile.velocity) * float(projectile.mass)
				rig.pre_impulse_momentum_error = maxf(float(rig.pre_impulse_momentum_error),
					momentum.distance_to(Vector2(45, 0)))
				rig.pre_impulse_target_peak_vx = maxf(float(rig.pre_impulse_target_peak_vx),
					float(actor.velocity.x))
				rig.pre_impulse_projectile_min_vx = minf(float(rig.pre_impulse_projectile_min_vx),
					float(projectile.velocity.x))
				rig.pre_impulse_target_contacts += int(actor.get("contacts", 0))
				rig.pre_impulse_projectile_contacts += int(projectile.get("contacts", 0))
				var observation: Dictionary = {"tick": tick, "target_position": actor.position,
					"projectile_position": projectile.position, "target_velocity": actor.velocity,
					"projectile_velocity": projectile.velocity,
					"target_contacts": actor.get("contacts", 0),
					"projectile_contacts": projectile.get("contacts", 0), "momentum": momentum}
				if float(actor.velocity.x) > 0.05 and rig.first_momentum_response.is_empty():
					rig.first_momentum_response = observation
				if int(actor.get("contacts", 0)) + int(projectile.get("contacts", 0)) > 0 \
						and rig.first_reported_contact.is_empty():
					rig.first_reported_contact = observation
		elif _scenario == "wheels":
			for wheel: String in rig.wheels:
				var row: Dictionary = lab.state(wheel)
				if not row.is_empty():
					_max_floor_penetration = maxf(_max_floor_penetration,
						float(row.position.y) + 4.0 - FLOOR_Y)


func finish(lab) -> void:
	if not _ready:
		lab.metric("physical_envelope", "FAIL")
		lab.metric("physical_envelope_reasons", _envelope_reasons)
		return
	_check(lab, _rigs.size() == _units, "machinery_rig_coverage",
		{"expected": _units, "actual": _rigs.size()})
	if not _pins.is_empty():
		_band(lab, _max_pin_error, PIN_PASS, PIN_FAIL, "machinery_pin_anchor_separation", _max_pin_at)
	if not _rails.is_empty():
		_band(lab, _max_rail_error, RAIL_PASS, RAIL_FAIL, "machinery_suspension_rail_escape", _max_rail_at)
		var moving_rails: int = 0
		for rail: Dictionary in _rails:
			if float(rail.max_travel) - float(rail.min_travel) >= 0.2:
				moving_rails += 1
		_check(lab, moving_rails == _rails.size(), "machinery_suspension_no_compression",
			{"moving_rails": moving_rails, "expected_rails": _rails.size(), "minimum_travel_cells": 0.2})
		lab.metric("machinery_moving_suspension_guides", moving_rails)
	if _scenario == "wheels":
		_band(lab, _max_floor_penetration, FLOOR_PASS, FLOOR_FAIL,
			"machinery_ground_containment", {"penetration_cells": _max_floor_penetration})
	var min_progress: float = INF
	var min_angular_span: float = INF
	var rig_rows: Array[Dictionary] = []
	var projectile_rows: Array[Dictionary] = []
	var physical_projectile_responses: int = 0
	var contact_projectile_responses: int = 0
	for rig: Dictionary in _rigs:
		var row: Dictionary = lab.state(str(rig.actor))
		if row.is_empty():
			_check(lab, false, "machinery_state_missing", {"body": rig.actor})
			continue
		var contacts: int = 0
		var contacted_parts: int = 0
		for id: String in rig.contact_ids:
			contacts += int(_contacts.get(id, 0))
			contacted_parts += int(int(_contacts.get(id, 0)) > 0)
		if not rig.contact_ids.is_empty() and _scenario != "breakup":
			_check(lab, contacts > 0, "machinery_contact_missing", {"actor": rig.actor})
		var bounds: Dictionary = _ranges[str(rig.actor)]
		var progress: float = float(bounds.max_x) - float(bounds.min_x)
		min_progress = minf(min_progress, progress)
		var angular_span: float = 0.0
		for wheel: String in rig.get("wheels", []):
			var wheel_range: Dictionary = _ranges[wheel]
			angular_span = maxf(angular_span, float(wheel_range.max_angle) - float(wheel_range.min_angle))
		if rig.has("wheels"):
			min_angular_span = minf(min_angular_span, angular_span)
		if _scenario in ["wheels", "tracked", "debris"]:
			_check(lab, progress >= 2.0, "machinery_drive_no_progress",
				{"actor": rig.actor, "span_cells": progress, "minimum_cells": 2.0})
			_check(lab, angular_span >= 0.05, "machinery_wheels_not_rotating",
				{"actor": rig.actor, "span_radians": angular_span})
		if _scenario == "tracked":
			_check(lab, contacted_parts >= 2, "machinery_track_contacts_missing",
				{"actor": rig.actor, "contacted_roadwheels": contacted_parts})
		elif _scenario == "turret":
			_check(lab, float(rig.max_relative_angle) >= 0.1, "machinery_turret_not_articulating",
				{"actor": rig.actor, "relative_angle_radians": rig.max_relative_angle})
		elif _scenario == "slope":
			var downhill: float = float(rig.initial.x) - float(row.position.x)
			_check(lab, downhill >= 1.0, "machinery_slope_no_downhill_motion",
				{"actor": rig.actor, "downhill_cells": downhill})
		elif _scenario == "projectile":
			_check(lab, bool(rig.projectile_hit), "machinery_projectile_no_impact",
				{"actor": rig.actor, "witness_before_tick": IMPULSE_TICK,
				"scope": "reported_contact_observation; independent momentum witness recorded separately"})
			var response: bool = not rig.first_momentum_response.is_empty() \
				and float(rig.pre_impulse_target_peak_vx) > 0.05 \
				and float(rig.pre_impulse_projectile_min_vx) < 179.95
			var conserved: bool = float(rig.pre_impulse_momentum_error) <= PROJECTILE_MOMENTUM_ERROR
			_check(lab, response, "machinery_projectile_no_momentum_transfer", {"actor": rig.actor})
			_check(lab, conserved, "machinery_projectile_momentum_not_conserved",
				{"actor": rig.actor, "maximum_error": rig.pre_impulse_momentum_error,
				"maximum_allowed_error": PROJECTILE_MOMENTUM_ERROR})
			physical_projectile_responses += int(response and conserved)
			contact_projectile_responses += int(bool(rig.projectile_hit))
			projectile_rows.append({"actor": rig.actor, "projectile": rig.projectile,
				"first_momentum_response": rig.first_momentum_response,
				"first_reported_contact": rig.first_reported_contact,
				"pre_impulse_momentum_error": rig.pre_impulse_momentum_error,
				"pre_impulse_target_peak_vx": rig.pre_impulse_target_peak_vx,
				"pre_impulse_projectile_min_vx": rig.pre_impulse_projectile_min_vx,
				"pre_impulse_target_contacts": rig.pre_impulse_target_contacts,
				"pre_impulse_projectile_contacts": rig.pre_impulse_projectile_contacts,
				"physical_response": response and conserved,
				"reported_contact_witness": bool(rig.projectile_hit)})
		elif _scenario == "breakup":
			var left: Dictionary = lab.state(str(rig.wheels[0]))
			var right: Dictionary = lab.state(str(rig.wheels[1]))
			if not left.is_empty() and not right.is_empty():
				var separation_gain: float = Vector2(left.position).distance_to(right.position) - float(rig.break_separation)
				_check(lab, _break_performed and separation_gain >= 4.0, "machinery_breakup_separation",
					{"actor": rig.actor, "separation_gain_cells": separation_gain, "minimum_cells": 4.0})
			else:
				_check(lab, false, "machinery_state_missing", {"actor": rig.actor})
		rig_rows.append({"actor": rig.actor, "horizontal_span_cells": progress,
			"wheel_rotation_span_radians": angular_span, "reported_contact_points_sum": contacts,
			"contacted_parts": contacted_parts})
	if _scenario == "projectile":
		_check(lab, _impulses_measured == _units, "machinery_impulse_coverage",
			{"measured": _impulses_measured, "required": _units})
		lab.metric("machinery_projectile_response_rows", projectile_rows)
		lab.metric("machinery_projectile_physical_responses", physical_projectile_responses)
		lab.metric("machinery_projectile_reported_contact_responses", contact_projectile_responses)
		lab.metric("machinery_projectile_physical_response",
			"PASS" if physical_projectile_responses == _units else "FAIL")
		lab.metric("machinery_projectile_contact_observation",
			"PASS" if contact_projectile_responses == _units else "FAIL")
	lab.metric("machinery_max_pin_error_cells", _max_pin_error)
	lab.metric("machinery_max_pin_error_at", _max_pin_at)
	lab.metric("machinery_max_rail_error_cells", _max_rail_error)
	lab.metric("machinery_max_rail_error_at", _max_rail_at)
	lab.metric("machinery_max_floor_penetration_cells", _max_floor_penetration)
	lab.metric("machinery_max_impulse_delta_v_error", _max_impulse_error)
	lab.metric("machinery_measured_impulses", _impulses_measured)
	lab.metric("machinery_min_horizontal_span_cells", min_progress if is_finite(min_progress) else 0.0)
	lab.metric("machinery_min_wheel_rotation_span_radians", min_angular_span if is_finite(min_angular_span) else 0.0)
	lab.metric("machinery_rigs", rig_rows)
	lab.metric("physical_envelope", _envelope)
	lab.metric("physical_envelope_reasons", _envelope_reasons)


func _check(lab, condition: bool, code: String, details: Dictionary = {}) -> void:
	lab.check(condition, code, details)
	if not condition:
		_envelope = "FAIL"
		if code not in _envelope_reasons:
			_envelope_reasons.append(code)


func _band(lab, value: float, pass_limit: float, fail_limit: float,
		code: String, details: Dictionary) -> void:
	_check(lab, is_finite(value) and value <= fail_limit, code, details)
	if value > pass_limit and value <= fail_limit:
		if _envelope != "FAIL":
			_envelope = "DEGRADED"
		if code not in _envelope_reasons:
			_envelope_reasons.append(code)
