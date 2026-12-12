extends RefCounted

# Workload pressure on the selected synthesis command boundary. This module
# neither implements an owner nor changes its command/step ordering.
const REQUIRED_COMMAND_CAPACITY := 4096
const REQUIRED_BURST_SIZES := [1, 10, 32, 64, 128, 256, 512, 1000, 4096]
const PUBLICATION_STRIDE := 10
const PUBLICATION_VALUE_EPSILON := 0.0001
const PUBLICATION_DELTA_EPSILON := 0.000000001
var cfg: Dictionary
var session: RefCounted
var capacity := 0
var accepted_sequence := 0
var counts: Array[int] = []
var before: Dictionary = {}
var expected_velocity: Dictionary = {}
var expected_count := 0
var generation := 0
var batch_statistics: Dictionary = {}
var rejection_witnesses := 0
var delivery_witnesses := 0
var injected := false
var held_observation: Dictionary = {}
var held_copy: Dictionary = {}

static func cases() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: String in ["owned_command_bursts", "owned_command_partial_refusal_control", "owned_command_omitted_batch_control"]:
		var row := {"id": id, "lane": "pathological", "steps": 120, "minimum_steps": 90,
			"minimum_bodies": 1, "adapters": ["owned"], "expected": "pass",
			"required_command_capacity": REQUIRED_COMMAND_CAPACITY,
			"description": "Ordered command bursts through declared capacity, atomic overflow refusal, backpressure and detached publications",
			"tags": ["commands", "capacity", "ownership", "publication"]}
		if id != "owned_command_bursts":
			row["expected"] = "fail"
			row["control_for"] = "owned_command_bursts"
			row["expected_failure_codes"] = ["command_refusal_atomicity"] if id == "owned_command_partial_refusal_control" else ["command_burst_velocity", "command_burst_motion", "command_burst_consumption"]
			row["fault"] = "partial_refusal" if id == "owned_command_partial_refusal_control" else "omit_batch"
			row.tags.append("hostile_control")
		rows.append(row)
	return rows

func configure(lab, config: Dictionary) -> void:
	cfg = config
	for index: int in range(int(cfg.bodies)):
		lab.check(lab.add_body(_id(index), {"position": Vector2((index % 32) * 24, floori(float(index) / 32) * 24),
			"mass": 2.0, "gravity_scale": 0.0, "can_sleep": false, "collision_layer": 0, "collision_mask": 0,
			"shapes": [{"kind": "box", "size": Vector2(4, 4)}]}), "command_body_created")
	if not lab.prepare_adapter():
		return
	session = lab._adapter
	capacity = int(session.get_script().get_script_constant_map().get("MAX_COMMANDS", 0))
	lab.check(capacity >= REQUIRED_COMMAND_CAPACITY and capacity <= 32768, "command_capacity_declared", {"capacity": capacity, "required": REQUIRED_COMMAND_CAPACITY, "apparatus_maximum": 32768})
	if capacity <= 0 or capacity > 32768:
		return
	generation = int(session.call("generation"))
	# Required pressure is fixed by the laboratory, not by a candidate that
	# could obtain a green result by advertising a smaller queue.
	counts.assign(REQUIRED_BURST_SIZES)
	held_observation = session.call("observe")
	held_copy = held_observation.duplicate(true)
	lab.metric("command_capacity", capacity)
	lab.metric("command_required_capacity", REQUIRED_COMMAND_CAPACITY)
	lab.metric("command_burst_sizes", counts)
	lab.metric("command_publication_oracles", {"schema": 1, "stride": PUBLICATION_STRIDE, "physical_value_epsilon": PUBLICATION_VALUE_EPSILON, "fixed_delta_epsilon": PUBLICATION_DELTA_EPSILON, "declared_bounds": [4.0, 4.0]})

func _id(index: int) -> String:
	return "command_%04d" % index

func _envelope(commands: Array, sequence: int) -> Dictionary:
	return {"generation": generation, "sequence": sequence, "target_step": int(session.call("next_step")), "commands": commands}

func _commands(count: int) -> Array:
	var commands: Array = []
	for index: int in range(count):
		# Adjacent velocity/impulse operations target the same body even when
		# population is even. Grouping operations by kind changes the result.
		var body_index := floori(float(index) / 2.0) % int(cfg.bodies)
		if index % 2 == 0:
			commands.append({"kind": "velocity", "body_id": body_index + 1, "linear": Vector2(8 + index % 7, 0), "angular": 0.0})
		else:
			commands.append({"kind": "impulse", "body_id": body_index + 1, "impulse": Vector2(2, 0), "torque": 0.0})
	return commands

func _physical_projection(lab) -> Dictionary:
	var projection: Dictionary = {}
	for index: int in range(int(cfg.bodies)):
		var state: Dictionary = lab.state(_id(index))
		projection[_id(index)] = [state.position, state.velocity, state.angle, state.angular_velocity, state.sleeping]
	return projection

func before_step(lab, tick: int) -> void:
	if session == null or counts.is_empty():
		return
	before.clear()
	expected_velocity.clear()
	for index: int in range(int(cfg.bodies)):
		var id := _id(index)
		before[id] = lab.state(id)
		expected_velocity[id] = before[id].velocity
	if tick % counts.size() == 0:
		var prior := _physical_projection(lab)
		var publication: Dictionary = session.call("observe")
		var refusal: Dictionary = session.call("submit_commands", _envelope(_commands(capacity + 1), accepted_sequence + 1))
		lab.check(not bool(refusal.get("accepted", true)) and str(refusal.get("reason", "")) == "command_capacity", "command_overflow_refused", refusal)
		# Inject one physical write from a refused batch, then restore only after
		# its dedicated witness. Subsequent delivery checks remain independent.
		var inject_partial: bool = cfg.get("fault", "") == "partial_refusal" and not injected
		if inject_partial:
			lab.set_velocity(_id(0), Vector2(before[_id(0)].velocity) + Vector2(17, 0))
			injected = true
			lab._event("command_fault_injected", {"fault": "partial_refusal", "tick": tick})
		lab.check(_physical_projection(lab) == prior and session.call("observe") == publication, "command_refusal_atomicity")
		if inject_partial:
			lab.set_velocity(_id(0), before[_id(0)].velocity)
		rejection_witnesses += 1
	expected_count = counts[tick % counts.size()]
	var commands := _commands(expected_count)
	for command: Dictionary in commands:
		var id := _id(int(command.body_id) - 1)
		if command.kind == "velocity":
			expected_velocity[id] = command.linear
		else:
			expected_velocity[id] = Vector2(expected_velocity[id]) + Vector2(command.impulse) / 2.0
	var prior_projection := _physical_projection(lab)
	var admission: Dictionary
	var start := Time.get_ticks_usec()
	var omitted: bool = cfg.get("fault", "") == "omit_batch" and tick == 0
	if omitted:
		# Deliberately acknowledge without delivering. A counter or acknowledgement
		# cannot substitute for the independent server-motion witness below.
		admission = {"accepted": true, "reason": "deliberate_false_acknowledgement", "command_count": expected_count}
		injected = true
		lab._event("command_fault_injected", {"fault": "omit_batch", "tick": tick})
	else:
		admission = session.call("submit_commands", _envelope(commands, accepted_sequence + 1))
	var elapsed := Time.get_ticks_usec() - start
	lab.check(bool(admission.get("accepted", false)) and int(admission.get("command_count", -1)) == expected_count, "command_burst_admitted", admission)
	lab.check(_physical_projection(lab) == prior_projection, "command_admission_deferred")
	if not omitted:
		accepted_sequence += 1
		var overflow: Dictionary = session.call("submit_commands", _envelope(_commands(1), accepted_sequence + 1))
		lab.check(not bool(overflow.get("accepted", true)) and str(overflow.get("reason", "")) == "queue_full", "command_queue_backpressure", overflow)
	for command: Dictionary in commands:
		if command.kind == "velocity":
			command.linear = Vector2(-777, 0)
		else:
			command.impulse = Vector2(-999, 0)
	var key := str(expected_count)
	if not batch_statistics.has(key):
		batch_statistics[key] = {"batches": 0, "submission_usec": 0, "submission_max_usec": 0}
	batch_statistics[key].batches += 1
	batch_statistics[key].submission_usec += elapsed
	batch_statistics[key].submission_max_usec = maxi(int(batch_statistics[key].submission_max_usec), elapsed)
	lab._event("command_batch_submitted", {"tick": tick, "command_count": expected_count, "submission_usec": elapsed, "omitted": omitted})

func after_step(lab, tick: int) -> void:
	if session == null or counts.is_empty():
		return
	var result: Dictionary = session.call("outcome")
	lab.check(int(result.get("command_count", -1)) == expected_count and int(result.get("applied_sequence", -1)) == accepted_sequence, "command_burst_consumption", result)
	var actual_states: Dictionary = {}
	for index: int in range(int(cfg.bodies)):
		var id := _id(index)
		var current: Dictionary = lab.state(id)
		actual_states[id] = current
		var expected: Vector2 = expected_velocity[id]
		lab.check(Vector2(current.velocity).distance_to(expected) <= 0.001, "command_burst_velocity", {"tick": tick, "body": id, "expected": expected, "actual": current.velocity})
		lab.check(Vector2(current.position).distance_to(Vector2(before[id].position) + expected * lab.dt) <= 0.02, "command_burst_motion", {"tick": tick, "body": id})
		delivery_witnesses += 1
	var observation: Dictionary = session.call("observe")
	_validate_publication(lab, observation, actual_states)
	lab.check(held_observation == held_copy, "command_old_observation_immutable")
	var detached: Dictionary = session.call("observe")
	if detached.has("states") and detached.states.size() > 0:
		detached.states[0] = -999999.0
	if detached.has("body_ids") and detached.body_ids.size() > 0:
		detached.body_ids[0] = -999
	lab.check(session.call("observe") == observation, "command_publication_detached")

func _validate_publication(lab, observation: Dictionary, actual_states: Dictionary) -> void:
	var schema_ok: bool = typeof(observation.get("schema")) == TYPE_INT and observation.get("schema") == 1 \
		and typeof(observation.get("generation")) == TYPE_INT and typeof(observation.get("step")) == TYPE_INT \
		and typeof(observation.get("applied_sequence")) == TYPE_INT \
		and typeof(observation.get("retired")) == TYPE_BOOL and observation.get("retired") == false \
		and typeof(observation.get("stride")) == TYPE_INT and observation.get("stride") == PUBLICATION_STRIDE \
		and typeof(observation.get("body_ids")) == TYPE_PACKED_INT64_ARRAY \
		and typeof(observation.get("states")) == TYPE_PACKED_FLOAT64_ARRAY \
		and typeof(observation.get("fixed_delta")) == TYPE_FLOAT and is_finite(float(observation.get("fixed_delta", NAN)))
	lab.check(schema_ok, "command_publication_schema")
	if not schema_ok:
		return
	lab.check(observation.generation == generation and observation.step == lab.step_index and observation.applied_sequence == accepted_sequence and absf(float(observation.fixed_delta) - lab.dt) <= PUBLICATION_DELTA_EPSILON, "command_publication_identity")
	var ids: PackedInt64Array = observation.body_ids
	var values: PackedFloat64Array = observation.states
	var shape_ok: bool = ids.size() == int(cfg.bodies) and values.size() == ids.size() * PUBLICATION_STRIDE
	lab.check(shape_ok, "command_publication_shape", {"body_ids": ids.size(), "state_values": values.size(), "expected_bodies": cfg.bodies})
	if not shape_ok:
		return
	var seen: Dictionary = {}
	for slot: int in range(ids.size()):
		var logical_id: int = ids[slot]
		var identity_ok: bool = logical_id >= 1 and logical_id <= int(cfg.bodies) and not seen.has(logical_id)
		lab.check(identity_ok, "command_publication_body_identity", {"slot": slot, "body_id": logical_id})
		if not identity_ok:
			continue
		seen[logical_id] = true
		var state: Dictionary = actual_states[_id(logical_id - 1)]
		var position: Vector2 = state.position
		var velocity: Vector2 = state.velocity
		var expected := [position.x, position.y, float(state.angle), velocity.x, velocity.y,
			float(state.angular_velocity), float(state.mass), 4.0, 4.0, 1.0 if bool(state.sleeping) else 0.0]
		var physical_ok := true
		var maximum_error := 0.0
		for component: int in range(PUBLICATION_STRIDE):
			var value: float = values[slot * PUBLICATION_STRIDE + component]
			var error: float = absf(value - float(expected[component]))
			physical_ok = physical_ok and is_finite(value) and error <= PUBLICATION_VALUE_EPSILON
			if is_finite(error):
				maximum_error = maxf(maximum_error, error)
		lab.check(physical_ok, "command_publication_physical_state", {"body_id": logical_id, "maximum_error": maximum_error})

func finish(lab) -> void:
	lab.check(rejection_witnesses > 1 and delivery_witnesses == lab.step_index * int(cfg.bodies), "command_burst_coverage")
	if cfg.get("expected", "pass") == "fail":
		lab.check(injected, "command_hostile_injection_exercised")
	lab.metric("command_submission_by_size", batch_statistics)
	lab.metric("command_rejection_witnesses", rejection_witnesses)
	lab.metric("command_delivery_witnesses", delivery_witnesses)
