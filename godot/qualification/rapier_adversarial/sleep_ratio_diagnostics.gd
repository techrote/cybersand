extends RefCounted

const PublicationValidator = preload("res://qualification/rapier_adversarial/command_diagnostics.gd")
const WINDOW_START := 30
const WINDOW_END := 90
const MINIMUM_STEPS := 120
const MOVING_VELOCITY := Vector2(12.0, 0.0)
const WAKE_VELOCITY := Vector2(-18.0, 6.0)
const POSITION_EPSILON := 0.002
const VELOCITY_EPSILON := 0.001

var cfg: Dictionary
var session: RefCounted
var validator: RefCounted
var sleeping_count := 0
var sequence := 0
var before: Dictionary = {}
var anchors: Dictionary = {}
var phase_counts := {"warmup": 0, "measurement": 0, "wake": 0}
var measured_turns := 0
var minimum_sleeping := 2147483647
var maximum_sleeping := 0
var deliveries := 0
var omitted := false

static func cases() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for numerator: int in [0, 5, 9, 10]:
		rows.append({"id": "sleep_ratio_%d" % (numerator * 10), "ratio_numerator": numerator, "expected": "pass"})
	rows.append({"id": "sleep_ratio_50_omitted_wake_control", "ratio_numerator": 5,
		"expected": "fail", "control_for": "sleep_ratio_50", "fault": "omit_ratio_wake",
		"expected_failure_codes": ["sleep_ratio_wake_count", "sleep_ratio_wake_awake", "sleep_ratio_wake_velocity", "sleep_ratio_wake_motion"]})
	for row: Dictionary in rows:
		row["lane"] = "destruction"
		row["steps"] = MINIMUM_STEPS
		row["minimum_steps"] = MINIMUM_STEPS
		row["minimum_bodies"] = 10
		row["adapters"] = ["direct", "owned"]
		row["ratio_denominator"] = 10
		row["sleep_count_rounding"] = "floor((bodies * numerator + 5) / 10)"
		row["measurement_start_tick"] = WINDOW_START
		row["measurement_end_tick_exclusive"] = WINDOW_END
		row["warmup"] = WINDOW_START
		row["position_epsilon"] = POSITION_EPSILON
		row["velocity_epsilon"] = VELOCITY_EPSILON
		row["description"] = "Maintain a registered sleeping count while awake bodies move, then independently witness every body's velocity-command wake; phase timing is explicit."
		row["tags"] = ["sleep_ratio", "maintained_population", "motion", "wake"]
		if row.expected == "fail":
			row.tags.append("hostile_control")
	return rows

func _id(index: int) -> String:
	return "ratio_%04d" % index

func configure(lab, settings: Dictionary) -> void:
	cfg = settings
	sleeping_count = floori(float(int(cfg.bodies) * int(cfg.ratio_numerator) + 5) / 10.0)
	lab.check(int(cfg.bodies) >= 10 and sleeping_count * 2 <= 4096, "sleep_ratio_population_supported")
	for index: int in range(int(cfg.bodies)):
		lab.check(lab.add_body(_id(index), {"position": Vector2((index % 32) * 24, floori(float(index) / 32) * 24),
			"mass": 2.0, "gravity_scale": 0.0, "can_sleep": true, "sleeping": false,
			"collision_layer": 0, "collision_mask": 0,
			"shapes": [{"kind": "box", "size": Vector2(4, 4)}]}), "sleep_ratio_body_created")
	if cfg.adapter == "owned":
		var prepared: bool = lab.prepare_adapter()
		lab.check(prepared, "sleep_ratio_owned_prepared")
		if prepared:
			session = lab._adapter
			validator = PublicationValidator.new()
			validator.set("cfg", cfg)
			validator.set("generation", int(session.call("generation")))
	lab.metric("sleep_ratio_registration", {"requested_numerator": cfg.ratio_numerator,
		"denominator": 10, "bodies": cfg.bodies, "sleeping_count": sleeping_count,
		"awake_count": int(cfg.bodies) - sleeping_count, "actual_sleep_fraction": float(sleeping_count) / int(cfg.bodies),
		"measurement_start_tick": WINDOW_START, "measurement_end_tick_exclusive": WINDOW_END,
		"measurement_turns": WINDOW_END - WINDOW_START, "warmup_velocity": MOVING_VELOCITY,
		"wake_velocity": WAKE_VELOCITY, "position_epsilon": POSITION_EPSILON,
		"velocity_epsilon": VELOCITY_EPSILON, "admission_route": "public_owned_commands" if cfg.adapter == "owned" else "direct_server_stimuli"})

func _velocity(index: int, velocity: Vector2) -> Dictionary:
	return {"kind": "velocity", "body_id": index + 1, "linear": velocity, "angular": 0.0}

func _deliver(lab, commands: Array, tick: int) -> void:
	if commands.is_empty():
		return
	if cfg.adapter == "owned":
		if session == null:
			lab.check(false, "sleep_ratio_command_admitted")
			return
		var prior: Dictionary = session.call("observe")
		var outcome: Dictionary = session.call("submit_commands", {"generation": int(session.call("generation")),
			"sequence": sequence + 1, "target_step": int(session.call("next_step")), "commands": commands})
		var admitted: bool = outcome.get("accepted") == true and int(outcome.get("command_count", -1)) == commands.size()
		lab.check(admitted, "sleep_ratio_command_admitted", {"tick": tick, "outcome": outcome})
		lab.check(session.call("observe") == prior, "sleep_ratio_deferred_publication", {"tick": tick})
		if not admitted:
			return
		sequence += 1
	else:
		for command: Dictionary in commands:
			var id := _id(int(command.body_id) - 1)
			if command.kind == "velocity":
				lab.set_velocity(id, command.linear, command.angular)
				lab.set_sleeping(id, false)
			else:
				lab.set_sleeping(id, command.sleeping)
		lab.check(true, "sleep_ratio_command_admitted", {"tick": tick, "route": "direct_server_stimuli"})
	deliveries += 1
	lab._event("sleep_ratio_delivery", {"tick": tick, "commands": commands.size(), "route": cfg.adapter})

func before_step(lab, tick: int) -> void:
	before.clear()
	for index: int in range(int(cfg.bodies)):
		before[_id(index)] = lab.state(_id(index))
		if tick == WINDOW_START:
			anchors[_id(index)] = before[_id(index)].get("position", Vector2.INF)
	var commands: Array = []
	if tick == 0 or tick == WINDOW_END:
		if tick == WINDOW_END and cfg.get("fault", "") == "omit_ratio_wake":
			omitted = true
			lab._event("sleep_ratio_wake_omitted", {"tick": tick})
			return
		for index: int in range(int(cfg.bodies)):
			commands.append(_velocity(index, MOVING_VELOCITY if tick == 0 else WAKE_VELOCITY))
	elif tick == WINDOW_START:
		for index: int in range(sleeping_count):
			commands.append(_velocity(index, Vector2.ZERO))
			commands.append({"kind": "sleep", "body_id": index + 1, "sleeping": true})
		lab._event("sleep_ratio_measurement_window_started", {"tick": tick, "expected_sleeping": sleeping_count})
	_deliver(lab, commands, tick)

func after_step(lab, tick: int) -> void:
	var phase: String = "warmup" if tick < WINDOW_START else ("measurement" if tick < WINDOW_END else "wake")
	var actual_sleeping := 0
	var publication_states: Dictionary = {}
	for index: int in range(int(cfg.bodies)):
		var id := _id(index)
		var state: Dictionary = lab.state(id)
		lab.check(not state.is_empty() and not before[id].is_empty(), "sleep_ratio_state_present")
		if state.is_empty() or before[id].is_empty():
			continue
		publication_states["command_%04d" % index] = state
		actual_sleeping += int(bool(state.sleeping))
		var expected_sleep: bool = phase == "measurement" and index < sleeping_count
		var velocity: Vector2 = Vector2.ZERO if expected_sleep else (WAKE_VELOCITY if phase == "wake" else MOVING_VELOCITY)
		var position: Vector2 = anchors[id] if expected_sleep else Vector2(before[id].position) + velocity * lab.dt
		var prefix := "sleep_ratio_member" if phase == "measurement" else "sleep_ratio_" + phase
		lab.check(bool(state.sleeping) == expected_sleep, prefix + ("_state" if phase == "measurement" else "_awake"), {"tick": tick, "body": id})
		lab.check(Vector2(state.velocity).distance_to(velocity) <= VELOCITY_EPSILON, prefix + "_velocity", {"tick": tick, "body": id})
		lab.check(Vector2(state.position).distance_to(position) <= POSITION_EPSILON, prefix + "_motion", {"tick": tick, "body": id})
		phase_counts[phase] += 1
	if phase == "measurement":
		measured_turns += 1
		minimum_sleeping = mini(minimum_sleeping, actual_sleeping)
		maximum_sleeping = maxi(maximum_sleeping, actual_sleeping)
		lab.check(actual_sleeping == sleeping_count, "sleep_ratio_window_count", {"tick": tick, "expected": sleeping_count, "actual": actual_sleeping})
	elif phase == "wake":
		lab.check(actual_sleeping == 0, "sleep_ratio_wake_count", {"tick": tick, "actual": actual_sleeping})
	if cfg.adapter == "owned" and session != null:
		validator.set("accepted_sequence", sequence)
		validator.call("_validate_publication", lab, session.call("observe"), publication_states)
	if tick + 1 == WINDOW_END:
		lab._event("sleep_ratio_measurement_window_finished", {"completed_turns": tick + 1})

func finish(lab) -> void:
	lab.check(measured_turns == 60 and minimum_sleeping == sleeping_count and maximum_sleeping == sleeping_count,
		"sleep_ratio_maintained", {"turns": measured_turns, "minimum_sleeping": minimum_sleeping, "maximum_sleeping": maximum_sleeping, "expected": sleeping_count})
	lab.check(phase_counts.warmup == int(cfg.bodies) * 30 and phase_counts.measurement == int(cfg.bodies) * 60
		and phase_counts.wake == int(cfg.bodies) * (lab.step_index - WINDOW_END), "sleep_ratio_phase_coverage", phase_counts)
	var expected_deliveries := (2 if sleeping_count == 0 else 3) - (1 if cfg.get("fault", "") == "omit_ratio_wake" else 0)
	lab.check(deliveries == expected_deliveries, "sleep_ratio_delivery_coverage", {"expected": expected_deliveries, "actual": deliveries})
	if cfg.get("fault", "") == "omit_ratio_wake":
		lab.check(omitted, "sleep_ratio_hostile_injection_exercised")
	lab.metric("sleep_ratio_observations", {"phase_body_observations": phase_counts,
		"measurement_turns": measured_turns, "sleeping_minimum": minimum_sleeping,
		"sleeping_maximum": maximum_sleeping, "target_sleeping_count": sleeping_count,
		"delivered_batches": deliveries, "omitted_wake": omitted})
	validator = null
	session = null
