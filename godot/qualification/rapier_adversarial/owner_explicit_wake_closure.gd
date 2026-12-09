extends RefCounted

# Public-command sleep is distinct from the preserved initial-sleep fixture.
# Every post-setup physical stimulus enters submit_commands; no direct state
# write repairs initialization or substitutes for a command delivery.
const AWAKE_STEPS := 30
const SLEEP_STEPS := 30
const WAKE_TICK := AWAKE_STEPS + SLEEP_STEPS
const MOVE_TICK := WAKE_TICK + 1
const MINIMUM_STEPS := WAKE_TICK + 30
const WARMUP_VELOCITY := Vector2(12.0, 0.0)
const WAKE_VELOCITY := Vector2(-18.0, 6.0)
const POSITION_EPSILON := 0.002
const VELOCITY_EPSILON := 0.001
const PUBLICATION_EPSILON := 0.0001
const PUBLICATION_STRIDE := 10

var cfg: Dictionary
var session: RefCounted
var generation := 0
var accepted_sequence := 0
var before: Dictionary = {}
var sleep_anchors: Dictionary = {}
var expected_command_count := 0
var delivered_batches := 0
var intended_batches := 0
var omitted := false
var phase_observations := {"awake": 0, "sleep": 0, "explicit": 0, "wake": 0}

static func cases() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: String in ["owned_sleep_false_reference", "owned_sleep_false_omitted_control"]:
		var row := {"id": id, "lane": "destruction", "steps": MINIMUM_STEPS,
			"minimum_steps": MINIMUM_STEPS, "minimum_bodies": 1, "adapters": ["owned"],
			"expected": "pass", "awake_steps": AWAKE_STEPS, "sleep_steps": SLEEP_STEPS,
			"wake_tick": WAKE_TICK, "move_tick": MOVE_TICK, "position_epsilon": POSITION_EPSILON,
			"velocity_epsilon": VELOCITY_EPSILON, "publication_epsilon": PUBLICATION_EPSILON,
			"description": "Public sleep:false wakes an actually sleeping body before the next independent velocity command",
			"tags": ["commands", "sleep", "wake", "ownership", "publication"]}
		if id == "owned_sleep_false_omitted_control":
			row["expected"] = "fail"
			row["control_for"] = "owned_sleep_false_reference"
			row["fault"] = "omit_explicit_wake"
			row["expected_failure_codes"] = ["sleep_command_consumed", "sleep_explicit_awake", "sleep_publication_phase"]
			row.tags.append("hostile_control")
		rows.append(row)
	return rows

func configure(lab, config: Dictionary) -> void:
	cfg = config
	for index: int in range(int(cfg.bodies)):
		lab.check(lab.add_body(_id(index), {"position": Vector2((index % 32) * 24, floori(float(index) / 32) * 24),
			"mass": 2.0, "gravity_scale": 0.0, "can_sleep": true, "sleeping": false,
			"collision_layer": 0, "collision_mask": 0,
			"shapes": [{"kind": "box", "size": Vector2(4, 4)}]}), "sleep_body_created")
	var prepared: bool = lab.prepare_adapter()
	lab.check(prepared, "sleep_owned_prepared")
	if not prepared:
		return
	session = lab._adapter
	generation = int(session.call("generation"))
	lab.check(generation > 0, "sleep_generation_present")
	lab.metric("sleep_command_registration", {"awake_steps": AWAKE_STEPS, "sleep_steps": SLEEP_STEPS,
		"wake_tick": WAKE_TICK, "move_tick": MOVE_TICK, "minimum_move_steps": 29,
		"warmup_velocity": WARMUP_VELOCITY, "wake_velocity": WAKE_VELOCITY,
		"position_epsilon": POSITION_EPSILON, "velocity_epsilon": VELOCITY_EPSILON,
		"publication_epsilon": PUBLICATION_EPSILON,
		"stimulus_route": "submit_commands only after initial body construction"})

func _id(index: int) -> String:
	return "sleep_command_%04d" % index

func _projection(lab) -> Dictionary:
	var result: Dictionary = {}
	for index: int in range(int(cfg.bodies)):
		var state: Dictionary = lab.state(_id(index))
		result[_id(index)] = [state.get("position"), state.get("velocity"), state.get("angle"), state.get("angular_velocity"), state.get("sleeping")]
	return result

func before_step(lab, tick: int) -> void:
	if session == null:
		return
	before.clear()
	for index: int in range(int(cfg.bodies)):
		before[_id(index)] = lab.state(_id(index))
		if tick == AWAKE_STEPS:
			sleep_anchors[_id(index)] = before[_id(index)].get("position", Vector2.INF)
	expected_command_count = 0
	if tick != 0 and tick != AWAKE_STEPS and tick != WAKE_TICK and tick != MOVE_TICK:
		return
	intended_batches += 1
	expected_command_count = int(cfg.bodies)
	if tick == WAKE_TICK and cfg.get("fault", "") == "omit_explicit_wake":
		# No fabricated admission and no compensating direct write. All ordinary
		# wake and consumption oracles still expect the intended delivery.
		omitted = true
		lab._event("sleep_wake_delivery_omitted", {"tick": tick, "intended_command_count": expected_command_count})
		return
	var commands: Array = []
	for index: int in range(int(cfg.bodies)):
		if tick == AWAKE_STEPS or tick == WAKE_TICK:
			commands.append({"kind": "sleep", "body_id": index + 1, "sleeping": tick == AWAKE_STEPS})
		else:
			commands.append({"kind": "velocity", "body_id": index + 1,
				"linear": WARMUP_VELOCITY if tick == 0 else WAKE_VELOCITY, "angular": 0.0})
	var physical_before := _projection(lab)
	var publication_before: Dictionary = session.call("observe")
	var admission: Dictionary = session.call("submit_commands", {"generation": generation,
		"sequence": accepted_sequence + 1, "target_step": int(session.call("next_step")), "commands": commands})
	var admitted: bool = admission.get("accepted") == true and int(admission.get("command_count", -1)) == expected_command_count
	lab.check(admitted, "sleep_command_admitted", {"tick": tick, "outcome": admission})
	lab.check(_projection(lab) == physical_before and session.call("observe") == publication_before,
		"sleep_command_admission_deferred", {"tick": tick})
	if admitted:
		accepted_sequence += 1
		delivered_batches += 1
	lab._event("sleep_command_submitted", {"tick": tick, "kind": "sleep" if tick == AWAKE_STEPS or tick == WAKE_TICK else "velocity", "admitted": admitted})

func after_step(lab, tick: int) -> void:
	if session == null:
		return
	var outcome: Dictionary = session.call("outcome")
	lab.check(int(outcome.get("command_count", -1)) == expected_command_count
		and int(outcome.get("applied_sequence", -1)) == accepted_sequence, "sleep_command_consumed", {"tick": tick, "outcome": outcome})
	var phase: String = "awake" if tick < AWAKE_STEPS else ("sleep" if tick < WAKE_TICK else ("explicit" if tick == WAKE_TICK else "wake"))
	var actual_states: Dictionary = {}
	for index: int in range(int(cfg.bodies)):
		var id := _id(index)
		var state: Dictionary = lab.state(id)
		lab.check(not state.is_empty() and not before.get(id, {}).is_empty(), "sleep_body_state_available", {"tick": tick, "body": id})
		if state.is_empty() or before.get(id, {}).is_empty():
			continue
		actual_states[id] = state
		var detail := {"tick": tick, "body": id}
		if phase == "sleep":
			lab.check(bool(state.sleeping), "sleep_hold_asleep", detail)
			lab.check(Vector2(state.position).distance_to(Vector2(sleep_anchors[id])) <= POSITION_EPSILON,
				"sleep_hold_stopped", detail)
		elif phase == "explicit":
			lab.check(bool(before[id].sleeping), "sleep_explicit_precondition", detail)
			lab.check(not bool(state.sleeping), "sleep_explicit_awake", detail)
			if cfg.get("fault", "") == "omit_explicit_wake":
				lab.check(bool(state.sleeping), "sleep_explicit_omission_witness", detail)
			# The next independent velocity command tests actual motion. No
			# assumption about stored velocity after sleep is made on this turn.
		else:
			var velocity: Vector2 = WARMUP_VELOCITY if phase == "awake" else WAKE_VELOCITY
			var prefix: String = "sleep_warmup" if phase == "awake" else "sleep_wake"
			lab.check(not bool(state.sleeping), "%s_awake" % prefix, detail)
			lab.check(Vector2(state.velocity).distance_to(velocity) <= VELOCITY_EPSILON,
				"%s_velocity" % prefix, detail)
			lab.check(Vector2(state.position).distance_to(Vector2(before[id].position) + velocity * lab.dt) <= POSITION_EPSILON,
				"%s_motion" % prefix, detail)
		phase_observations[phase] += 1
	_validate_publication(lab, session.call("observe"), actual_states, phase == "sleep")

func _validate_publication(lab, observation: Dictionary, actual_states: Dictionary, expected_sleep: bool) -> void:
	var schema_ok: bool = typeof(observation.get("schema")) == TYPE_INT and observation.get("schema") == 1 \
		and typeof(observation.get("generation")) == TYPE_INT and typeof(observation.get("step")) == TYPE_INT \
		and typeof(observation.get("applied_sequence")) == TYPE_INT \
		and typeof(observation.get("retired")) == TYPE_BOOL and observation.get("retired") == false \
		and typeof(observation.get("stride")) == TYPE_INT and observation.get("stride") == PUBLICATION_STRIDE \
		and typeof(observation.get("body_ids")) == TYPE_PACKED_INT64_ARRAY \
		and typeof(observation.get("states")) == TYPE_PACKED_FLOAT64_ARRAY \
		and typeof(observation.get("fixed_delta")) == TYPE_FLOAT and is_finite(float(observation.get("fixed_delta", NAN)))
	lab.check(schema_ok, "sleep_publication_schema")
	if not schema_ok:
		return
	lab.check(observation.generation == generation and observation.step == lab.step_index
		and observation.applied_sequence == accepted_sequence and absf(float(observation.fixed_delta) - lab.dt) <= 0.000000001,
		"sleep_publication_identity")
	var ids: PackedInt64Array = observation.body_ids
	var values: PackedFloat64Array = observation.states
	var shape_ok: bool = ids.size() == int(cfg.bodies) and values.size() == ids.size() * PUBLICATION_STRIDE
	lab.check(shape_ok, "sleep_publication_shape")
	if not shape_ok:
		return
	var seen: Dictionary = {}
	for slot: int in range(ids.size()):
		var id: int = ids[slot]
		var identity_ok: bool = id >= 1 and id <= int(cfg.bodies) and not seen.has(id) and actual_states.has(_id(id - 1))
		lab.check(identity_ok, "sleep_publication_body_identity", {"body_id": id})
		if not identity_ok:
			continue
		seen[id] = true
		var state: Dictionary = actual_states[_id(id - 1)]
		var position: Vector2 = state.position
		var velocity: Vector2 = state.velocity
		var expected := [position.x, position.y, float(state.angle), velocity.x, velocity.y,
			float(state.angular_velocity), float(state.mass), 4.0, 4.0, 1.0 if bool(state.sleeping) else 0.0]
		var physical_ok := true
		for component: int in range(PUBLICATION_STRIDE):
			var value: float = values[slot * PUBLICATION_STRIDE + component]
			physical_ok = physical_ok and is_finite(value) and absf(value - float(expected[component])) <= PUBLICATION_EPSILON
		lab.check(physical_ok, "sleep_publication_physical_state", {"body_id": id})
		lab.check(values[slot * PUBLICATION_STRIDE + 9] == (1.0 if expected_sleep else 0.0), "sleep_publication_phase", {"body_id": id})

func finish(lab) -> void:
	var population := int(cfg.bodies)
	lab.check(phase_observations.awake == AWAKE_STEPS * population
		and phase_observations.sleep == SLEEP_STEPS * population
		and phase_observations.explicit == population
		and phase_observations.wake == (lab.step_index - MOVE_TICK) * population
		and lab.step_index >= MINIMUM_STEPS, "sleep_phase_coverage", phase_observations)
	lab.check(intended_batches == 4 and delivered_batches == (3 if cfg.get("fault", "") == "omit_explicit_wake" else 4),
		"sleep_delivery_coverage", {"intended_batches": intended_batches, "delivered_batches": delivered_batches})
	if cfg.get("fault", "") == "omit_explicit_wake":
		lab.check(omitted, "sleep_hostile_injection_exercised")
	lab.metric("sleep_command_observations", {"phase_observations": phase_observations,
		"intended_batches": intended_batches, "delivered_batches": delivered_batches, "omitted_wake": omitted})
	session = null
