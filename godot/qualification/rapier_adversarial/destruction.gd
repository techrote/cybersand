extends RefCounted

# Neutral rigid-body demands extracted from ObjectShard and Workbench use.
# This module neither imports ObjectShard nor implements material ownership.
# Bounds below are corpus policy, declared before observing a candidate.
const REGISTRATION := {
	"schema": "rapier-adversarial-destruction-v1",
	"minimum_tower_drop_pixels": 40.0,
	"floor_center_escape_pixels": 2.0,
	"sleep_fraction": 0.95,
	"wake_fraction": 0.95,
	"minimum_wake_travel_pixels": 1.0,
	"rest_speed_pixels_per_second": 0.25,
	"rest_angular_speed_radians_per_second": 0.015,
	"long_rest_drift_pixels": 0.25,
	"long_rest_angle_radians": 0.01,
	"demotion_drift_pixels": 0.0001,
	"minimum_promotion_travel_pixels": 1.0,
	"replacement_pose_epsilon": 0.0001,
	"ballistic_path_epsilon_pixels": 0.05,
	"mass_epsilon": 0.0001,
	"momentum_absolute_epsilon": 0.005,
	"momentum_relative_epsilon": 0.00001,
	"minimum_contact_points_per_body": 1.5,
	"long_rest_anchor_step": 900,
	"long_rest_total_steps": 3600,
	"sleep_probe_step": 600,
	"breakup_step": 60,
	"capacity_refusal_step": 20,
	"capacity_retry_step": 40,
	"capacity_second_refusal_step": 60
}

static func cases() -> Array[Dictionary]:
	return [
		{"id": "destruction_tower_collapse", "lane": "destruction", "steps": 300, "minimum_steps": 240, "minimum_bodies": 1, "static_overhead": 4, "expected": "pass", "tags": ["destruction", "tower", "support-removal", "contact"], "description": "Remove the actual support under stacked rigid blocks in a walled chamber; require measured falling and floor containment."},
		{"id": "destruction_fragment_pile", "lane": "destruction", "steps": 600, "minimum_steps": 360, "minimum_bodies": 1, "static_overhead": 3, "expected": "pass", "tags": ["destruction", "fragments", "contact"], "description": "Seeded independent fragments fall into a walled floor pile; roster, contact and containment remain observable."},
		{"id": "destruction_high_contact_pile", "lane": "destruction", "steps": 900, "minimum_steps": 600, "minimum_bodies": 10, "static_overhead": 3, "expected": "pass", "tags": ["destruction", "high-contact", "pile"], "description": "A narrow four-column fragment well demands a measured contact-rich pile without making contact count a proxy for throughput."},
		{"id": "destruction_coherent_breakup", "lane": "destruction", "steps": 360, "minimum_steps": 180, "minimum_bodies": 4, "static_overhead": 3, "expected": "pass", "tags": ["destruction", "compound", "breakup", "mass", "momentum"], "description": "Replace connected compound carriers by their exact pieces in a walled chamber, preserving aggregate mass and inherited linear plus angular velocity at the handoff."},
		{"id": "destruction_retained_parent_control", "lane": "destruction", "steps": 360, "minimum_steps": 180, "minimum_bodies": 4, "static_overhead": 3, "expected": "fail", "control_for": "destruction_coherent_breakup", "expected_failure_codes": ["breakup_parent_retired"], "tags": ["hostile-control", "destruction", "duplicate-owner"], "description": "Intentionally leave one obsolete parent collider alive during breakup; the physical roster oracle must reject it."},
		{"id": "destruction_settle_sleep_wake", "lane": "destruction", "steps": 720, "minimum_steps": 660, "minimum_bodies": 1, "static_overhead": 1, "expected": "pass", "tags": ["destruction", "sleep", "wake", "rest"], "description": "Naturally settle separated fragments, prove sleeping before a fixed impulse, then require actual wake and travel."},
		{"id": "destruction_omitted_wake_control", "lane": "destruction", "steps": 720, "minimum_steps": 660, "minimum_bodies": 1, "static_overhead": 1, "expected": "fail", "control_for": "destruction_settle_sleep_wake", "expected_failure_codes": ["sleep_wake_awake", "sleep_wake_motion"], "tags": ["hostile-control", "destruction", "sleep", "wake"], "description": "Omit the registered wake impulse while retaining the positive wake oracle; sleeping green numbers must not pass."},
		{"id": "destruction_create_destroy_churn", "lane": "destruction", "steps": 240, "minimum_steps": 120, "minimum_bodies": 1, "static_overhead": 0, "expected": "pass", "tags": ["destruction", "churn", "generation", "ghost-contact"], "description": "Repeatedly retire and recreate every body under new IDs in overlapping old footprints; reject stale roster entries and ghost contacts."},
		{"id": "destruction_body_demotion", "lane": "destruction", "steps": 300, "minimum_steps": 240, "minimum_bodies": 1, "static_overhead": 1, "expected": "pass", "tags": ["destruction", "demotion", "promotion", "lifecycle"], "description": "Turn settled dynamics into true static bodies, prove immobility, then reactivate and impulse the same IDs."},
		{"id": "destruction_capacity_recovery", "lane": "destruction", "steps": 90, "minimum_steps": 70, "minimum_bodies": 1, "static_overhead": 0, "expected": "pass", "tags": ["destruction", "capacity", "refusal", "recovery"], "description": "Fill the declared total laboratory capacity, require refusal, retire one body and prove exact-slot recovery without a World reset."},
		{"id": "destruction_rapid_shape_replacement", "lane": "destruction", "steps": 180, "minimum_steps": 120, "minimum_bodies": 1, "static_overhead": 0, "expected": "pass", "tags": ["destruction", "replacement", "compound", "lifecycle"], "description": "Alternate one rectangle and four exact covering rectangles during motion; read back shape counts and reject teleportation or ghost contact."},
		{"id": "destruction_debris_storm", "lane": "destruction", "steps": 600, "minimum_steps": 360, "minimum_bodies": 1, "static_overhead": 4, "expected": "pass", "tags": ["destruction", "debris", "velocity", "ccd", "contact"], "description": "Seeded small fast bodies collide inside a bounded thin-walled chamber; retain actual contacts, escapes and high-energy failures."},
		{"id": "destruction_long_rest", "lane": "destruction", "steps": 3600, "minimum_steps": 3600, "minimum_bodies": 1, "static_overhead": 1, "expected": "pass", "tags": ["destruction", "long-rest", "sleep", "soak"], "description": "After fifteen simulated seconds of settling, observe forty-five seconds of undisturbed rest and bound translation and angle drift."},
		{"id": "destruction_missing_floor_control", "lane": "destruction", "steps": 600, "minimum_steps": 600, "minimum_bodies": 1, "static_overhead": 3, "expected": "fail", "control_for": "destruction_fragment_pile", "expected_failure_codes": ["destruction_floor_containment"], "tags": ["hostile-control", "destruction", "collision-mask"], "description": "Deliberately disable only the floor collider's mask/layer; the unchanged containment oracle must expose tunnelling through absent terrain."}
	]

var _config: Dictionary
var _case: String
var _count: int
var _ids: Array[String] = []
var _static_ids: Array[String] = []
var _initial: Dictionary = {}
var _anchors: Dictionary = {}
var _clusters: Array[Dictionary] = []
var _retired_ids: Array[String] = []
var _reported_failures: Dictionary = {}
var _floor_y: float = -1.0
var _floor_width: float = 0.0
var _maximum_contacts: int = 0
var _maximum_contact_bodies: int = 0
var _maximum_speed: float = 0.0
var _maximum_wake_travel: float = 0.0
var _minimum_wake_travel: float = INF
var _maximum_rest_drift: float = 0.0
var _maximum_rest_angle: float = 0.0
var _maximum_static_drift: float = 0.0
var _maximum_ballistic_error: float = 0.0
var _sleeping_before_impulse: int = -1
var _awake_after_impulse: int = -1
var _sleeping_at_long_rest_anchor: int = -1
var _generation: int = 0
var _churn_cycles: int = 0
var _replacement_rounds: int = 0
var _capacity_fill: int = 0
var _capacity_refused: bool = false
var _capacity_recovered: bool = false
var _capacity_refused_again: bool = false
var _breakup_happened: bool = false
var _demotion_happened: bool = false
var _promotion_happened: bool = false
var _support_removed: bool = false
var _tower_drop: float = 0.0
var _promotion_travel: float = 0.0
var _mass_error: float = 0.0
var _momentum_error: float = 0.0
var _shape_count_expected: int = 1

func configure(lab, config: Dictionary) -> void:
	_config = config.duplicate(true)
	_case = str(config.id)
	_count = int(config.get("bodies", 32))
	lab.metric("destruction_registration", REGISTRATION)
	lab.metric("destruction_scope", "Neutral isolated rigid-body demands; not native ObjectShard inventory, material ownership, or production admission acceptance.")
	lab.metric("requested_dynamic_bodies", _count)
	lab.check(_count >= int(config.get("minimum_bodies", 1)), "destruction_minimum_bodies", {"requested": _count, "minimum": config.get("minimum_bodies", 1)})
	if _count < 1:
		return
	match _case:
		"destruction_tower_collapse":
			_build_tower(lab)
		"destruction_fragment_pile", "destruction_missing_floor_control":
			_build_pile(lab, false)
		"destruction_high_contact_pile":
			_build_pile(lab, true)
		"destruction_coherent_breakup", "destruction_retained_parent_control":
			_build_compounds(lab)
		"destruction_settle_sleep_wake", "destruction_omitted_wake_control", "destruction_body_demotion", "destruction_long_rest":
			_build_rest_row(lab)
		"destruction_create_destroy_churn":
			_create_generation(lab)
		"destruction_capacity_recovery":
			_build_capacity(lab)
		"destruction_rapid_shape_replacement":
			_build_replacement(lab)
		"destruction_debris_storm":
			_build_storm(lab)
		_:
			lab.check(false, "destruction_unknown_case", {"id": _case})

func before_step(lab, tick: int) -> void:
	if _count < 1:
		return
	match _case:
		"destruction_tower_collapse":
			if tick == 30:
				_support_removed = lab.remove_body("tower_support")
				_static_ids.erase("tower_support")
				lab.check(_support_removed and lab.state("tower_support").is_empty(), "tower_support_retired")
				for index: int in range(0, _ids.size(), 32):
					lab.apply_impulse(_ids[index], Vector2(18.0, 0.0), 0.4)
		"destruction_coherent_breakup", "destruction_retained_parent_control":
			if tick == int(REGISTRATION.breakup_step):
				_breakup(lab)
		"destruction_settle_sleep_wake", "destruction_omitted_wake_control":
			if tick == int(REGISTRATION.sleep_probe_step):
				_sleeping_before_impulse = _sleeping_count(lab)
				lab.check(_sleeping_before_impulse >= ceili(float(_count) * float(REGISTRATION.sleep_fraction)), "settle_natural_sleep", {"sleeping": _sleeping_before_impulse, "bodies": _count})
				_capture_anchors(lab)
				if _case != "destruction_omitted_wake_control":
					for id: String in _ids:
						lab.apply_impulse(id, Vector2(0.0, -30.0))
		"destruction_create_destroy_churn":
			if tick > 0 and tick % 12 == 0:
				_retire_generation(lab)
				_generation += 1
				_create_generation(lab)
				_churn_cycles += 1
		"destruction_body_demotion":
			if tick == 120:
				_capture_anchors(lab)
				for id: String in _ids:
					lab.set_mode(id, "static")
					lab.check(str(lab.state(id).get("mode", "missing")) == "static", "demotion_actual_static", {"id": id})
				_demotion_happened = true
			elif tick == 180:
				for id: String in _ids:
					lab.set_mode(id, "dynamic")
					lab.set_sleeping(id, false)
					lab.apply_impulse(id, Vector2(0.0, -30.0))
					lab.check(str(lab.state(id).get("mode", "missing")) == "dynamic", "promotion_actual_dynamic", {"id": id})
				_promotion_happened = true
		"destruction_capacity_recovery":
			_capacity_events(lab, tick)
		"destruction_rapid_shape_replacement":
			if tick > 0 and tick % 6 == 0:
				_replace_all_shapes(lab)
		"destruction_long_rest":
			if tick == int(REGISTRATION.long_rest_anchor_step):
				_capture_anchors(lab)
				_sleeping_at_long_rest_anchor = _sleeping_count(lab)
				lab.check(_sleeping_at_long_rest_anchor >= ceili(float(_count) * float(REGISTRATION.sleep_fraction)), "long_rest_natural_sleep", {"sleeping": _sleeping_at_long_rest_anchor, "bodies": _count})

func after_step(lab, tick: int) -> void:
	var contacts: int = 0
	var contact_bodies: int = 0
	var wake_minimum: float = INF
	var row_present: int = 0
	for id: String in _ids:
		var observed: Dictionary = lab.state(id)
		if observed.is_empty():
			_fail_once(lab, "destruction_live_body_missing", {"id": id, "tick": tick})
			continue
		row_present += 1
		var position: Vector2 = observed.position
		var velocity: Vector2 = observed.velocity
		var count: int = int(observed.contacts)
		contacts += count
		contact_bodies += int(count > 0)
		_maximum_speed = maxf(_maximum_speed, velocity.length())
		if _floor_y >= 0.0 and position.y > _floor_y + float(REGISTRATION.floor_center_escape_pixels):
			_fail_once(lab, "destruction_floor_containment", {"id": id, "position": position, "floor_y": _floor_y, "tick": tick})
		if _case == "destruction_debris_storm" and (position.x < -2.0 or position.x > 642.0 or position.y < -2.0):
			_fail_once(lab, "debris_wall_containment", {"id": id, "position": position, "tick": tick})
		if _case in ["destruction_settle_sleep_wake", "destruction_omitted_wake_control"] and tick >= int(REGISTRATION.sleep_probe_step) and _anchors.has(id):
			var distance: float = position.distance_to(Vector2(_anchors[id].position))
			_maximum_wake_travel = maxf(_maximum_wake_travel, distance)
			wake_minimum = minf(wake_minimum, distance)
		if _case == "destruction_body_demotion" and _anchors.has(id):
			var drift: float = position.distance_to(Vector2(_anchors[id].position))
			if tick >= 120 and tick < 180:
				_maximum_static_drift = maxf(_maximum_static_drift, drift)
			elif tick >= 180:
				_promotion_travel = maxf(_promotion_travel, drift)
		if _case == "destruction_long_rest" and _anchors.has(id):
			_maximum_rest_drift = maxf(_maximum_rest_drift, position.distance_to(Vector2(_anchors[id].position)))
			_maximum_rest_angle = maxf(_maximum_rest_angle, absf(wrapf(float(observed.angle) - float(_anchors[id].angle), -PI, PI)))
			if velocity.length() > float(REGISTRATION.rest_speed_pixels_per_second) or absf(float(observed.angular_velocity)) > float(REGISTRATION.rest_angular_speed_radians_per_second):
				_fail_once(lab, "long_rest_velocity", {"id": id, "velocity": velocity, "angular_velocity": observed.angular_velocity, "tick": tick})
		if _case == "destruction_rapid_shape_replacement":
			var expected: Vector2 = Vector2(_initial[id]) + Vector2(12.0, 0.0) * (float(tick + 1) * float(lab.dt))
			_maximum_ballistic_error = maxf(_maximum_ballistic_error, position.distance_to(expected))
			if int(observed.shape_count) != _shape_count_expected:
				_fail_once(lab, "replacement_actual_shape_count", {"id": id, "actual": observed.shape_count, "expected": _shape_count_expected, "tick": tick})
	_maximum_contacts = maxi(_maximum_contacts, contacts)
	_maximum_contact_bodies = maxi(_maximum_contact_bodies, contact_bodies)
	if _case in ["destruction_create_destroy_churn", "destruction_rapid_shape_replacement", "destruction_capacity_recovery"] and contacts > 0:
		_fail_once(lab, "destruction_ghost_contact", {"contacts": contacts, "tick": tick})
	if _case == "destruction_tower_collapse" and tick >= 30 and not _ids.is_empty():
		var bottom: Dictionary = lab.state(_ids[0])
		if not bottom.is_empty():
			_tower_drop = maxf(_tower_drop, float(bottom.position.y) - float(_initial[_ids[0]].y))
	if _case in ["destruction_settle_sleep_wake", "destruction_omitted_wake_control"]:
		if tick == int(REGISTRATION.sleep_probe_step):
			_awake_after_impulse = row_present - _sleeping_count(lab)
			lab.check(_awake_after_impulse >= ceili(float(_count) * float(REGISTRATION.wake_fraction)), "sleep_wake_awake", {"awake": _awake_after_impulse, "bodies": _count})
		if tick == int(REGISTRATION.sleep_probe_step) + 15:
			_minimum_wake_travel = 0.0 if not is_finite(wake_minimum) else wake_minimum
			lab.check(_minimum_wake_travel >= float(REGISTRATION.minimum_wake_travel_pixels), "sleep_wake_motion", {"minimum_body_travel": _minimum_wake_travel, "maximum_body_travel": _maximum_wake_travel})

func finish(lab) -> void:
	if _count < 1:
		return
	match _case:
		"destruction_tower_collapse":
			lab.check(_support_removed, "tower_support_event_executed")
			lab.check(_tower_drop >= float(REGISTRATION.minimum_tower_drop_pixels), "tower_actual_collapse", {"maximum_bottom_drop": _tower_drop})
			lab.check(_maximum_contacts > 0, "tower_contacts_observed", {"maximum_reported_contacts": _maximum_contacts})
		"destruction_fragment_pile", "destruction_high_contact_pile":
			var required: int = maxi(1, ceili(float(_count) * float(REGISTRATION.minimum_contact_points_per_body))) if _case == "destruction_high_contact_pile" else 1
			lab.check(_maximum_contacts >= required, "fragment_contacts_observed", {"maximum_reported_contact_points": _maximum_contacts, "required": required})
		"destruction_coherent_breakup", "destruction_retained_parent_control":
			lab.check(_breakup_happened, "breakup_event_executed")
			lab.check(_ids.size() == _count, "breakup_piece_count", {"actual": _ids.size(), "expected": _count})
			for cluster: Dictionary in _clusters:
				lab.check(lab.state(str(cluster.id)).is_empty(), "breakup_parent_retired", {"parent": cluster.id})
		"destruction_settle_sleep_wake", "destruction_omitted_wake_control":
			lab.check(_sleeping_before_impulse >= 0 and _awake_after_impulse >= 0 and is_finite(_minimum_wake_travel), "sleep_wake_checkpoints_executed")
		"destruction_create_destroy_churn":
			lab.check(_churn_cycles >= 9, "churn_cycles_executed", {"cycles": _churn_cycles})
			lab.check(lab.body_ids().size() == _count, "churn_exact_live_count", {"live": lab.body_ids().size(), "expected": _count})
			for id: String in _retired_ids:
				if not lab.state(id).is_empty():
					_fail_once(lab, "churn_retired_identity_absent", {"id": id})
		"destruction_body_demotion":
			lab.check(_demotion_happened and _promotion_happened, "demotion_promotion_events_executed")
			lab.check(_maximum_static_drift <= float(REGISTRATION.demotion_drift_pixels), "demotion_immobile", {"maximum_drift": _maximum_static_drift})
			lab.check(_promotion_travel >= float(REGISTRATION.minimum_promotion_travel_pixels), "promotion_actual_motion", {"maximum_travel": _promotion_travel})
		"destruction_capacity_recovery":
			lab.check(_capacity_refused and _capacity_recovered and _capacity_refused_again, "capacity_complete_sequence", {"refused": _capacity_refused, "recovered": _capacity_recovered, "refused_again": _capacity_refused_again})
			lab.check(lab.body_ids().size() == _capacity_fill, "capacity_exact_live_count", {"actual": lab.body_ids().size(), "capacity": _capacity_fill})
		"destruction_rapid_shape_replacement":
			lab.check(_replacement_rounds >= 19, "replacement_rounds_executed", {"rounds": _replacement_rounds})
			lab.check(_maximum_ballistic_error <= float(REGISTRATION.ballistic_path_epsilon_pixels), "replacement_uninterrupted_trajectory", {"maximum_error": _maximum_ballistic_error})
		"destruction_debris_storm":
			lab.check(_maximum_contacts > 0, "debris_real_contacts", {"maximum_reported_contacts": _maximum_contacts})
		"destruction_long_rest":
			lab.check(_anchors.size() == _count and _sleeping_at_long_rest_anchor >= 0, "long_rest_anchor_executed")
			lab.check(_maximum_rest_drift <= float(REGISTRATION.long_rest_drift_pixels), "long_rest_translation", {"maximum_drift": _maximum_rest_drift})
			lab.check(_maximum_rest_angle <= float(REGISTRATION.long_rest_angle_radians), "long_rest_rotation", {"maximum_drift": _maximum_rest_angle})
			lab.check(_sleeping_count(lab) >= ceili(float(_count) * float(REGISTRATION.sleep_fraction)), "long_rest_final_sleep", {"sleeping": _sleeping_count(lab), "bodies": _count})
	var expected_ids: Array = _ids.duplicate()
	expected_ids.append_array(_static_ids)
	expected_ids.sort()
	var actual_ids: Array = lab.body_ids()
	actual_ids.sort()
	# The obsolete-parent control deliberately retains the offending live ID;
	# report it through the same parent oracle, without disguising a roster pass.
	if _case == "destruction_retained_parent_control":
		lab.check(actual_ids == expected_ids, "breakup_parent_retired", {"actual": actual_ids, "expected": expected_ids})
	else:
		lab.check(actual_ids == expected_ids, "destruction_exact_final_roster", {"actual_count": actual_ids.size(), "expected_count": expected_ids.size()})
	lab.metric("destruction_observations", {
		"maximum_reported_contact_points": _maximum_contacts,
		"maximum_contact_bodies": _maximum_contact_bodies,
		"maximum_speed_pixels_per_second": _maximum_speed,
		"tower_bottom_drop_pixels": _tower_drop,
		"sleeping_before_impulse": _sleeping_before_impulse,
		"awake_after_impulse": _awake_after_impulse,
		"minimum_wake_travel_pixels": _minimum_wake_travel if is_finite(_minimum_wake_travel) else null,
		"maximum_wake_travel_pixels": _maximum_wake_travel,
		"maximum_rest_drift_pixels": _maximum_rest_drift,
		"maximum_rest_angle_radians": _maximum_rest_angle,
		"maximum_static_drift_pixels": _maximum_static_drift,
		"promotion_travel_pixels": _promotion_travel,
		"maximum_ballistic_error_pixels": _maximum_ballistic_error,
		"churn_cycles": _churn_cycles,
		"replacement_rounds": _replacement_rounds,
		"capacity_fill_count": _capacity_fill,
		"breakup_mass_error": _mass_error,
		"breakup_linear_momentum_error": _momentum_error,
		"final_dynamic_cohort_size": _ids.size()
	})

func _box(size: Vector2) -> Dictionary:
	return {"kind": "box", "size": size}

func _add(lab, id: String, spec: Dictionary, dynamic: bool = true) -> bool:
	var admitted: bool = lab.add_body(id, spec)
	lab.check(admitted, "destruction_fixture_body_admitted", {"id": id, "capacity": _config.get("capacity")})
	if admitted:
		if dynamic:
			_ids.append(id)
			_initial[id] = spec.get("position", Vector2.ZERO)
		else:
			_static_ids.append(id)
	return admitted

func _floor(lab, width: float, y: float, disabled: bool = false) -> void:
	_floor_y = y
	_floor_width = width
	_add(lab, "floor", {"position": Vector2(width * 0.5, y + 4.0), "mode": "static", "collision_layer": 0 if disabled else 1, "collision_mask": 0 if disabled else 1, "shapes": [_box(Vector2(width, 8.0))]}, false)

func _build_tower(lab) -> void:
	var columns: int = ceili(float(_count) / 32.0)
	var width: float = maxf(128.0, float(columns) * 24.0 + 64.0)
	_floor(lab, width, 640.0)
	# The containment oracle requires a closed horizontal footprint. The first
	# retained development receipt exposed a fixture defect: a tall block stack
	# toppled past the edge of a narrow, unbounded floor. Add actual side walls;
	# do not relax the original two-pixel floor predicate or collapse threshold.
	_add(lab, "tower_left", {"position": Vector2(-2.0, 320.0), "mode": "static", "shapes": [_box(Vector2(4.0, 640.0))]}, false)
	_add(lab, "tower_right", {"position": Vector2(width + 2.0, 320.0), "mode": "static", "shapes": [_box(Vector2(4.0, 640.0))]}, false)
	_add(lab, "tower_support", {"position": Vector2(width * 0.5, 562.5), "mode": "static", "shapes": [_box(Vector2(width - 32.0, 155.0))]}, false)
	for i: int in range(_count):
		var row: int = i % 32
		var column: int = int(i / 32)
		var position := Vector2(40.0 + float(column) * 24.0 + float(row % 2) * 0.2, 480.0 - float(row) * 10.02)
		_add(lab, "tower_%04d" % i, {"position": position, "mass": 1.0, "shapes": [_box(Vector2(8.0, 10.0))]})

func _build_pile(lab, high_contacts: bool) -> void:
	var columns: int = 4 if high_contacts else maxi(1, ceili(sqrt(float(_count))))
	var rows: int = ceili(float(_count) / float(columns))
	var width: float = float(columns) * 12.0 + 64.0
	var floor_y: float = maxf(640.0, float(rows) * 9.0 + 128.0)
	_floor(lab, width, floor_y, _case == "destruction_missing_floor_control")
	if high_contacts:
		_add(lab, "left_wall", {"position": Vector2(25.0, floor_y * 0.5), "mode": "static", "shapes": [_box(Vector2(4.0, floor_y))]}, false)
		_add(lab, "right_wall", {"position": Vector2(71.0, floor_y * 0.5), "mode": "static", "shapes": [_box(Vector2(4.0, floor_y))]}, false)
	else:
		_side_walls(lab, "pile", width, floor_y)
	for i: int in range(_count):
		var column: int = i % columns
		var row: int = int(i / columns)
		var x: float = 32.0 + float(column) * (10.0 if high_contacts else 12.0) + (_jitter(i, 1) - 0.5) * 0.15
		var position := Vector2(x, floor_y - 70.0 - float(row) * 9.0)
		_add(lab, "fragment_%04d" % i, {"position": position, "angle": 0.0 if high_contacts else (_jitter(i, 2) - 0.5) * 0.12, "mass": 1.0, "shapes": [_box(Vector2(8.0, 8.0))]})

func _build_compounds(lab) -> void:
	var groups: int = ceili(float(_count) / 4.0)
	var width: float = maxf(160.0, float(groups) * 36.0 + 64.0)
	_floor(lab, width, 640.0)
	_side_walls(lab, "compound", width, 640.0)
	for group: int in range(groups):
		var parts: int = mini(4, _count - group * 4)
		var offsets: Array[Vector2] = []
		var center := Vector2.ZERO
		for part: int in range(parts):
			var offset := Vector2(float(part % 2) * 8.0, float(int(part / 2)) * 8.0)
			offsets.append(offset)
			center += offset
		center /= float(parts)
		var shapes: Array = []
		for index: int in range(offsets.size()):
			offsets[index] -= center
			shapes.append({"kind": "box", "size": Vector2(8.0, 8.0), "position": offsets[index]})
		var id: String = "carrier_%04d" % group
		var position := Vector2(40.0 + float(group) * 36.0, 460.0)
		if _add(lab, id, {"position": position, "mass": float(parts), "velocity": Vector2(4.0, 0.0), "angular_velocity": 0.2, "shapes": shapes}):
			_clusters.append({"id": id, "offsets": offsets, "first_piece": group * 4})

func _breakup(lab) -> void:
	var before_mass: float = 0.0
	var after_mass: float = 0.0
	# Sum scalar doubles. Vector2 accumulation itself rounds to float32 and can
	# manufacture a high-count conservation failure in the observer.
	var before_px: float = 0.0
	var before_py: float = 0.0
	var after_px: float = 0.0
	var after_py: float = 0.0
	var children: Array[Dictionary] = []
	for cluster: Dictionary in _clusters:
		var id: String = str(cluster.id)
		var s: Dictionary = lab.state(id)
		lab.check(not s.is_empty(), "breakup_parent_present", {"parent": id})
		if s.is_empty():
			continue
		before_mass += float(s.mass)
		before_px += float(s.velocity.x) * float(s.mass)
		before_py += float(s.velocity.y) * float(s.mass)
		var part: int = 0
		for offset: Vector2 in cluster.offsets:
			var world_offset: Vector2 = offset.rotated(float(s.angle))
			var inherited: Vector2 = Vector2(s.velocity) + Vector2(-world_offset.y, world_offset.x) * float(s.angular_velocity)
			children.append({"id": "piece_%04d" % (int(cluster.first_piece) + part), "spec": {"position": Vector2(s.position) + world_offset, "angle": float(s.angle), "velocity": inherited, "angular_velocity": float(s.angular_velocity), "mass": 1.0, "shapes": [_box(Vector2(8.0, 8.0))]}})
			part += 1
		if _case != "destruction_retained_parent_control" or id != str(_clusters[0].id):
			lab.check(lab.remove_body(id), "breakup_parent_removed", {"parent": id})
		lab.check(lab.state(id).is_empty(), "breakup_parent_retired", {"parent": id})
	_ids.clear()
	for child: Dictionary in children:
		var id: String = str(child.id)
		if not _add(lab, id, child.spec):
			continue
		var s: Dictionary = lab.state(id)
		after_mass += float(s.mass)
		after_px += float(s.velocity.x) * float(s.mass)
		after_py += float(s.velocity.y) * float(s.mass)
		lab.check(Vector2(s.position).distance_to(Vector2(child.spec.position)) <= float(REGISTRATION.replacement_pose_epsilon), "breakup_piece_pose", {"id": id})
		lab.check(Vector2(s.velocity).distance_to(Vector2(child.spec.velocity)) <= float(REGISTRATION.replacement_pose_epsilon), "breakup_inherited_velocity", {"id": id})
	_mass_error = absf(after_mass - before_mass)
	_momentum_error = sqrt((after_px - before_px) * (after_px - before_px) + (after_py - before_py) * (after_py - before_py))
	var before_magnitude: float = sqrt(before_px * before_px + before_py * before_py)
	lab.check(_mass_error <= float(REGISTRATION.mass_epsilon), "breakup_mass_conservation", {"before": before_mass, "after": after_mass, "error": _mass_error})
	lab.check(_momentum_error <= maxf(float(REGISTRATION.momentum_absolute_epsilon), before_magnitude * float(REGISTRATION.momentum_relative_epsilon)), "breakup_linear_momentum_conservation", {"before": [before_px, before_py], "after": [after_px, after_py], "error": _momentum_error})
	_breakup_happened = true

func _build_rest_row(lab) -> void:
	_floor(lab, maxf(128.0, float(_count) * 16.0 + 64.0), 640.0)
	for i: int in range(_count):
		_add(lab, "rest_%04d" % i, {"position": Vector2(32.0 + float(i) * 16.0, 636.0), "mass": 1.0, "shapes": [_box(Vector2(8.0, 8.0))]})

func _side_walls(lab, prefix: String, width: float, height: float) -> void:
	# Floor-traversal assertions apply to a bounded chamber, not to legitimate
	# ballistic travel beyond a finite platform. The real walls enforce scope.
	_add(lab, prefix + "_left", {"position": Vector2(-2.0, height * 0.5), "mode": "static", "shapes": [_box(Vector2(4.0, height))]}, false)
	_add(lab, prefix + "_right", {"position": Vector2(width + 2.0, height * 0.5), "mode": "static", "shapes": [_box(Vector2(4.0, height))]}, false)

func _capture_anchors(lab) -> void:
	_anchors.clear()
	for id: String in _ids:
		var s: Dictionary = lab.state(id)
		if not s.is_empty():
			_anchors[id] = s.duplicate(true)

func _sleeping_count(lab) -> int:
	var sleeping: int = 0
	for id: String in _ids:
		var s: Dictionary = lab.state(id)
		if not s.is_empty() and bool(s.sleeping):
			sleeping += 1
	return sleeping

func _create_generation(lab) -> void:
	for i: int in range(_count):
		var id: String = "churn_%04d_generation_%04d" % [i, _generation]
		var position := Vector2(32.0 + float(i % 32) * 20.0 + float(_generation % 2) * 3.0, 32.0 + float(int(i / 32)) * 20.0)
		var velocity := Vector2(12.0 if _generation % 2 == 0 else -12.0, 0.0)
		if _add(lab, id, {"position": position, "velocity": velocity, "gravity_scale": 0.0, "can_sleep": false, "shapes": [_box(Vector2(8.0, 8.0))]}):
			var s: Dictionary = lab.state(id)
			lab.check(Vector2(s.position).distance_to(position) <= float(REGISTRATION.replacement_pose_epsilon), "churn_new_pose", {"id": id})
			lab.check(Vector2(s.velocity).distance_to(velocity) <= float(REGISTRATION.replacement_pose_epsilon), "churn_new_velocity", {"id": id})

func _retire_generation(lab) -> void:
	for id: String in _ids:
		lab.check(lab.remove_body(id) and lab.state(id).is_empty(), "churn_retired_identity_absent", {"id": id})
		_retired_ids.append(id)
	_ids.clear()
	lab.check(lab.body_ids().is_empty(), "churn_empty_between_generations", {"live": lab.body_ids().size()})

func _build_capacity(lab) -> void:
	_capacity_fill = int(_config.get("capacity", 32))
	lab.metric("capacity_contract", "All bodies consume one laboratory slot, including statics. This case fills the configured total capacity; its actual body count may differ from requested_dynamic_bodies. It is not ObjectShard production-capacity evidence.")
	lab.check(_capacity_fill >= 1 and _capacity_fill <= 4096, "capacity_fixture_feasible", {"capacity": _capacity_fill})
	if _capacity_fill < 1 or _capacity_fill > 4096:
		return
	for i: int in range(_capacity_fill):
		_add(lab, "capacity_%04d" % i, _capacity_spec(i))

func _capacity_spec(index: int) -> Dictionary:
	return {"position": Vector2(32.0 + float(index % 64) * 16.0, 32.0 + float(int(index / 64)) * 16.0), "gravity_scale": 0.0, "shapes": [_box(Vector2(4.0, 4.0))]}

func _capacity_events(lab, tick: int) -> void:
	if tick == int(REGISTRATION.capacity_refusal_step):
		_capacity_refused = not lab.add_body("capacity_overflow", _capacity_spec(_capacity_fill))
		lab.check(_capacity_refused and lab.state("capacity_overflow").is_empty(), "capacity_refusal_visible", {"capacity": _capacity_fill, "actual_live": lab.body_ids().size()})
		lab.check(lab.body_ids().size() == _capacity_fill, "capacity_no_over_admission", {"capacity": _capacity_fill, "actual_live": lab.body_ids().size()})
	elif tick == int(REGISTRATION.capacity_retry_step):
		lab.check(lab.remove_body("capacity_0000") and lab.state("capacity_0000").is_empty(), "capacity_slot_released")
		_ids.erase("capacity_0000")
		_capacity_recovered = lab.add_body("capacity_retry", _capacity_spec(0))
		lab.check(_capacity_recovered and not lab.state("capacity_retry").is_empty(), "capacity_recovery_admitted")
		if _capacity_recovered:
			_ids.append("capacity_retry")
			lab.set_velocity("capacity_retry", Vector2(1.0, 0.0))
			_initial["capacity_retry"] = Vector2(lab.state("capacity_retry").position)
	elif tick == int(REGISTRATION.capacity_second_refusal_step):
		_capacity_refused_again = not lab.add_body("capacity_second_overflow", _capacity_spec(_capacity_fill + 1))
		lab.check(_capacity_refused_again and lab.state("capacity_second_overflow").is_empty(), "capacity_refusal_after_recovery")
		var s: Dictionary = lab.state("capacity_retry")
		lab.check(not s.is_empty() and Vector2(s.get("position", Vector2.ZERO)).distance_to(Vector2(_initial.get("capacity_retry", Vector2.ZERO))) >= 0.2, "capacity_recovered_body_advances")

func _build_replacement(lab) -> void:
	for i: int in range(_count):
		_add(lab, "replacement_%04d" % i, {"position": Vector2(32.0 + float(i % 32) * 20.0, 32.0 + float(int(i / 32)) * 20.0), "gravity_scale": 0.0, "can_sleep": false, "mass": 4.0, "velocity": Vector2(12.0, 0.0), "shapes": [_box(Vector2(8.0, 8.0))]})

func _replace_all_shapes(lab) -> void:
	_replacement_rounds += 1
	_shape_count_expected = 4 if _replacement_rounds % 2 == 1 else 1
	var shapes: Array = [_box(Vector2(8.0, 8.0))]
	if _shape_count_expected == 4:
		shapes.clear()
		for y: float in [-2.0, 2.0]:
			for x: float in [-2.0, 2.0]:
				shapes.append({"kind": "box", "size": Vector2(4.0, 4.0), "position": Vector2(x, y)})
	for id: String in _ids:
		var before: Dictionary = lab.state(id)
		lab.replace_shapes(id, shapes)
		var after: Dictionary = lab.state(id)
		lab.check(int(after.get("shape_count", -1)) == _shape_count_expected, "replacement_actual_shape_count", {"id": id, "actual": after.get("shape_count"), "expected": _shape_count_expected})
		lab.check(Vector2(after.position).distance_to(Vector2(before.position)) <= float(REGISTRATION.replacement_pose_epsilon), "replacement_pose_continuity", {"id": id})
		lab.check(absf(float(after.mass) - float(before.mass)) <= float(REGISTRATION.mass_epsilon), "replacement_mass_continuity", {"id": id})

func _build_storm(lab) -> void:
	_floor(lab, 640.0, 640.0)
	_add(lab, "storm_ceiling", {"position": Vector2(320.0, -2.0), "mode": "static", "shapes": [_box(Vector2(648.0, 4.0))]}, false)
	_add(lab, "storm_left", {"position": Vector2(-2.0, 320.0), "mode": "static", "shapes": [_box(Vector2(4.0, 640.0))]}, false)
	_add(lab, "storm_right", {"position": Vector2(642.0, 320.0), "mode": "static", "shapes": [_box(Vector2(4.0, 640.0))]}, false)
	var columns: int = maxi(1, ceili(sqrt(float(_count))))
	for i: int in range(_count):
		var position := Vector2(24.0 + float(i % columns) * (584.0 / float(columns)), 24.0 + float(int(i / columns)) * (500.0 / float(columns)))
		var side: float = 2.0 + float(i % 3) * 2.0
		_add(lab, "debris_%04d" % i, {"position": position, "mass": side * side / 4.0, "angle": _jitter(i, 4) * PI, "velocity": Vector2((_jitter(i, 5) - 0.5) * 360.0, 100.0 + _jitter(i, 6) * 200.0), "angular_velocity": (_jitter(i, 7) - 0.5) * 10.0, "bounce": 0.25, "ccd": true, "shapes": [_box(Vector2(side, side))]})

func _jitter(index: int, salt: int) -> float:
	var seed: int = posmod(int(_config.get("seed", 1)), 104729)
	var value: int = posmod(seed * 48271 + (index + 1) * 69621 + salt * 31337, 104729)
	return float(value) / 104729.0

func _fail_once(lab, code: String, details: Dictionary) -> void:
	if _reported_failures.has(code):
		return
	_reported_failures[code] = true
	lab.check(false, code, details)
