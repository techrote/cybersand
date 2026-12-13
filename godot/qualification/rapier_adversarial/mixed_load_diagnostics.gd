extends RefCounted

# Additive integration witness under load. Original matrix cases stay unchanged.
# The control's completed turns continue after real integrations stop; this
# fixture intentionally derives expected motion from the requested turn index.
const GRAVITY := 156.0
const CHECK_INTERVAL := 15
const WARMUP_STEPS := 30
const VELOCITY_ERROR := 0.02
const POSITION_SLACK := 0.01
const WITNESS_ORIGIN := Vector2(-256.0, -128.0)
const WITNESS_VELOCITY := Vector2(12.0, 0.0)
const WITNESS_ID := "mixed_load_witness"
const COLLIDER_COUNTS := [1, 4, 16, 32]

var _cfg: Dictionary
var _load_ids: Array[String] = []
var _expected_shapes: Dictionary = {}
var _checkpoints := 0
var _post_warmup_checkpoints := 0
var _contact_peak_before_cutoff := 0
var _contact_points_at_cutoff := -1
var _contact_peak := 0
var _contact_observations := 0
var _maximum_position_error := 0.0
var _maximum_velocity_error := 0.0
var _checkpoint_rows: Array[Dictionary] = []


static func cases() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [
		{"id": "mixed_load_live_witness", "expected": "pass",
			"description": "An awake analytic freefall witness advances beside a contacting population with 1/4/16/32 colliders per body; repeated physical checks cannot be replaced by finite stale state."},
		{"id": "mixed_load_skipped_after_warmup_control", "expected": "fail",
			"control_for": "mixed_load_live_witness", "fault": "skip_step_after_warmup", "fault_after_step": WARMUP_STEPS,
			"expected_failure_codes": ["mixed_load_witness_position", "mixed_load_witness_velocity"],
			"description": "After 30 real integrations, retain completed turns and stale observations while omitting solver advancement; unchanged analytic position and velocity checks must both fail."},
		{"id": "mixed_load_single_collider_reference", "expected": "pass",
			"load_geometry": "single_collider_reference", "reference_for": "mixed_load_live_witness",
			"description": "Separately named one-collider reference with identical body footprints, masses, pile, witness and physical bounds; the compound stress gate remains unchanged."},
		{"id": "mixed_load_single_collider_skipped_after_warmup_control", "expected": "fail",
			"load_geometry": "single_collider_reference", "control_for": "mixed_load_single_collider_reference",
			"fault": "skip_step_after_warmup", "fault_after_step": WARMUP_STEPS,
			"expected_failure_codes": ["mixed_load_witness_position", "mixed_load_witness_velocity"],
			"description": "The one-collider reference stops after 30 real integrations; unchanged position, velocity and cutoff-contact requirements still apply."}
	]
	for row: Dictionary in rows:
		row["lane"] = "pathological"
		row["steps"] = 180
		row["minimum_steps"] = 120
		row["minimum_bodies"] = 5
		row["static_overhead"] = 3
		row["warmup"] = WARMUP_STEPS
		row["tags"] = ["mixed_load", "compound", "contact", "analytic_witness"]
		if row.get("load_geometry") == "single_collider_reference":
			row["tags"] = ["mixed_load", "single_collider_reference", "contact", "analytic_witness"]
		if row.expected == "fail":
			row.tags.append("hostile_control")
	return rows


func _tiles(count: int) -> Array:
	var columns := 1 if count == 1 else 2 if count == 4 else 4
	var rows := count / columns
	var size := Vector2(8.0 / float(columns), 8.0 / float(rows))
	var shapes: Array = []
	for index: int in range(count):
		shapes.append({"kind": "box", "size": size,
			"position": Vector2(-4.0 + size.x * (float(index % columns) + 0.5),
				-4.0 + size.y * (float(index / columns) + 0.5))})
	return shapes


func configure(lab, config: Dictionary) -> void:
	_cfg = config.duplicate(true)
	lab.check(int(config.bodies) >= 5, "mixed_load_minimum_population")
	var load_count := maxi(0, int(config.bodies) - 1)
	var collider_cycle: Array = [1] if config.get("load_geometry") == "single_collider_reference" else COLLIDER_COUNTS
	var columns := maxi(1, ceili(sqrt(float(load_count))))
	var width := maxf(80.0, float(columns) * 10.0 + 40.0)
	var height := maxf(160.0, ceilf(float(load_count) / float(columns)) * 10.0 + 32.0)
	var boundaries := [
		{"id": "mixed_load_floor", "position": Vector2(width * 0.5, 132.0), "size": Vector2(width + 16.0, 8.0)},
		{"id": "mixed_load_left", "position": Vector2(-4.0, 128.0 - height * 0.5), "size": Vector2(8.0, height + 16.0)},
		{"id": "mixed_load_right", "position": Vector2(width + 4.0, 128.0 - height * 0.5), "size": Vector2(8.0, height + 16.0)}
	]
	for boundary: Dictionary in boundaries:
		lab.check(lab.add_body(boundary.id, {"mode": "static", "position": boundary.position,
			"shapes": [{"kind": "box", "size": boundary.size}]}), "mixed_load_boundary_created", {"id": boundary.id})
	for index: int in range(load_count):
		var id := "mixed_load_body_%04d" % index
		var count: int = int(collider_cycle[index % collider_cycle.size()])
		var position := Vector2(20.0 + float(index % columns) * 7.75,
			124.25 - float(index / columns) * 7.75)
		lab.check(lab.add_body(id, {"position": position, "mass": 1.0 + float(index % 3),
			"can_sleep": false, "gravity_scale": 1.0, "friction": 0.7, "bounce": 0.0,
			"shapes": _tiles(count)}), "mixed_load_body_created", {"id": id, "colliders": count})
		_load_ids.append(id)
		_expected_shapes[id] = count
	lab.check(lab.add_body(WITNESS_ID, {"position": WITNESS_ORIGIN, "velocity": WITNESS_VELOCITY,
		"gravity_scale": 1.0, "can_sleep": false, "collision_layer": 2, "collision_mask": 2,
		"shapes": [{"kind": "box", "size": Vector2(4.0, 4.0)}]}), "mixed_load_witness_created")
	lab.metric("mixed_load_registration", {"gravity": GRAVITY, "checkpoint_interval": CHECK_INTERVAL,
		"fault_after_step": WARMUP_STEPS, "velocity_error_max": VELOCITY_ERROR,
		"position_error_bound": "gravity * requested_elapsed * dt + 0.01",
		"position_slack": POSITION_SLACK, "collider_counts_cycle": collider_cycle,
		"minimum_reported_contact_points_before_cutoff": 1,
		"minimum_reported_contact_points_at_cutoff": 1,
		"population": "requested bodies includes the witness; three additional static boundaries",
		"semantic_count_scope": "shared runner records only actual invoked integrations; witness checks requested completed turns"})


func before_step(_lab, _tick: int) -> void:
	pass


func after_step(lab, tick: int) -> void:
	var contacts := 0
	for id: String in _load_ids:
		var current: Dictionary = lab.state(id)
		if not current.is_empty():
			contacts += int(current.contacts)
	_contact_peak = maxi(_contact_peak, contacts)
	_contact_observations += 1
	if tick < WARMUP_STEPS:
		_contact_peak_before_cutoff = maxi(_contact_peak_before_cutoff, contacts)
	if tick + 1 == WARMUP_STEPS:
		_contact_points_at_cutoff = contacts
	var completed := tick + 1
	if completed % CHECK_INTERVAL != 0 and completed != int(_cfg.steps):
		return
	_checkpoints += 1
	if completed > WARMUP_STEPS:
		_post_warmup_checkpoints += 1
	var geometry_matches: bool = lab.body_ids().size() == int(_cfg.bodies) + 3
	for id: String in _load_ids:
		var current: Dictionary = lab.state(id)
		geometry_matches = geometry_matches and not current.is_empty() and int(current.get("shape_count", -1)) == int(_expected_shapes[id]) and current.get("mode") == "dynamic" and current.get("sleeping") == false
	lab.check(geometry_matches, "mixed_load_population_delivered", {"completed_turn": completed})
	var witness: Dictionary = lab.state(WITNESS_ID)
	var available := not witness.is_empty()
	lab.check(available, "mixed_load_witness_present", {"completed_turn": completed})
	if not available:
		return
	lab.check(witness.get("mode") == "dynamic" and witness.get("sleeping") == false and int(witness.get("shape_count", -1)) == 1,
		"mixed_load_witness_awake_dynamic", {"completed_turn": completed})
	lab.check(int(witness.contacts) == 0, "mixed_load_witness_isolated", {"completed_turn": completed, "reported_points": witness.contacts})
	var elapsed := float(completed) * float(lab.dt)
	var expected_position := WITNESS_ORIGIN + WITNESS_VELOCITY * elapsed + Vector2(0.0, 0.5 * GRAVITY * elapsed * elapsed)
	var expected_velocity := WITNESS_VELOCITY + Vector2(0.0, GRAVITY * elapsed)
	var position_error: float = Vector2(witness.position).distance_to(expected_position)
	var velocity_error: float = Vector2(witness.velocity).distance_to(expected_velocity)
	var position_bound: float = GRAVITY * elapsed * float(lab.dt) + POSITION_SLACK
	_maximum_position_error = maxf(_maximum_position_error, position_error)
	_maximum_velocity_error = maxf(_maximum_velocity_error, velocity_error)
	var details := {"completed_turn": completed, "expected_position": expected_position, "actual_position": witness.position,
		"expected_velocity": expected_velocity, "actual_velocity": witness.velocity,
		"position_error": position_error, "position_bound": position_bound, "velocity_error": velocity_error,
		"velocity_bound": VELOCITY_ERROR, "load_reported_contact_points": contacts}
	lab.check(position_error <= position_bound, "mixed_load_witness_position", details)
	lab.check(velocity_error <= VELOCITY_ERROR, "mixed_load_witness_velocity", details)
	_checkpoint_rows.append(details)


func finish(lab) -> void:
	var required := ceili(float(_cfg.steps) / float(CHECK_INTERVAL))
	lab.check(_checkpoints == required and _post_warmup_checkpoints == required - WARMUP_STEPS / CHECK_INTERVAL,
		"mixed_load_checkpoint_coverage", {"actual": _checkpoints, "required": required, "after_cutoff": _post_warmup_checkpoints})
	lab.check(_contact_observations == int(_cfg.steps), "mixed_load_contact_observation_coverage")
	lab.check(_contact_peak_before_cutoff >= 1 and _contact_points_at_cutoff >= 1, "mixed_load_contact_population_exercised",
		{"peak_reported_points_before_step_30": _contact_peak_before_cutoff, "reported_points_at_step_30": _contact_points_at_cutoff})
	lab.metric("mixed_load_observations", {"checkpoints": _checkpoints, "after_cutoff_checkpoints": _post_warmup_checkpoints,
		"peak_reported_contact_points": _contact_peak, "peak_reported_contact_points_before_cutoff": _contact_peak_before_cutoff,
		"reported_contact_points_at_cutoff": _contact_points_at_cutoff,
		"maximum_position_error": _maximum_position_error, "maximum_velocity_error": _maximum_velocity_error,
		"checkpoint_rows": _checkpoint_rows,
		"scope": "same-space integration under contacting compound load; no claim of independent per-island scheduling fairness"})
