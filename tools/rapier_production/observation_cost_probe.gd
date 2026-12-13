extends "res://qualification/owned_performance_frozen_probe.gd"
# Additive consumer-cost specimen. The frozen physical checks, build recipe and
# teardown are inherited. This loop adds actual observe() calls before the new
# inclusive timer ends; the historical ten-column timing record is unchanged.

var observation_cost_samples: Array = []
var observation_calls: int = 0
var observation_trace: Array = []
var previous_publication: Dictionary = {}

func build() -> void:
	var sleeping_case: bool = config.scenario == "sleeping"
	if sleeping_case: config.scenario = "free"
	super.build()
	if sleeping_case: config.scenario = "sleeping"
	expect(int(config.get("observe_every", -1)) in [0, 1, 30], "registered_observation_cadence")

func admit_drives(index: int) -> void:
	if config.scenario != "sleeping":
		super.admit_drives(index)
		return
	var control: String = str(config.get("control", ""))
	var should_sleep: bool = index == 0 and control != "omit_sleep"
	var should_wake: bool = index == int(config.warmup) + 30 and control == "spurious_wake"
	if not should_sleep and not should_wake: return
	var commands: Array = []
	for slot: int in range(bodies.size()):
		commands.append({"kind":"sleep", "body_id":slot + 1, "sleeping":should_sleep})
	command_sequence += 1
	var before: Array = sample()
	var result: Dictionary = bridge.submit_commands({"generation":bridge.generation(),
		"sequence":command_sequence, "target_step":bridge.next_step(), "commands":commands})
	expect(bool(result.get("accepted", false)), "sleep_command_batch_admitted")
	expect(before == sample(), "sleep_admission_has_no_physical_effect")
	if bool(result.get("accepted", false)): accepted_commands += commands.size()

func validate_observation(published: Dictionary, index: int) -> void:
	expect(published.get("step") == index + 1, "publication_matches_completed_step")
	expect(published.get("generation") == bridge.generation(), "publication_matches_generation")
	var ids: PackedInt64Array = published.get("body_ids", PackedInt64Array())
	var values: PackedFloat64Array = published.get("states", PackedFloat64Array())
	expect(ids.size() == bodies.size() and values.size() == bodies.size() * 10, "publication_body_count")
	if ids.size() != bodies.size() or values.size() != bodies.size() * 10: return
	# These free/empty-cellular fixtures have no native reaction after the
	# completed publication. Independent server reads can compare every field.
	for slot: int in range(bodies.size()):
		var actual: Array = body_state(bodies[slot])
		var offset: int = slot * 10
		expect(ids[slot] == slot + 1, "publication_body_identity")
		expect(values[offset] == actual[0] and values[offset + 1] == actual[1], "publication_pose_value")
		expect(is_equal_approx(values[offset + 2], atan2(float(actual[3]), float(actual[2]))), "publication_rotation_value")
		expect(values[offset + 3] == actual[4] and values[offset + 4] == actual[5]
			and values[offset + 5] == actual[6], "publication_velocity_value")
		expect(values[offset + 6] == bodies[slot].mass and values[offset + 7] == sizes[slot].x
			and values[offset + 8] == sizes[slot].y, "publication_geometry_value")
		expect(values[offset + 9] == (1.0 if bool(actual[7]) else 0.0), "publication_sleep_value")
	observation_trace.append([index + 1, values.to_byte_array().hex_encode().sha256_text()])

func one_tick(index: int) -> void:
	var started: int = Time.get_ticks_usec()
	mutate(index)
	var mutation_end: int = Time.get_ticks_usec()
	var receipt: Dictionary = {}
	if bridge != null:
		admit_drives(index)
		receipt = bridge.advance()
		expect(bool(receipt.get("accepted", false)), "owner_step_accepted")
	else:
		ClassDB.class_call_static(SERVER, &"space_step", viewport.world_2d.space, DT)
		ClassDB.class_call_static(SERVER, &"space_flush_queries", viewport.world_2d.space)
	var physics_end: int = Time.get_ticks_usec()
	var packed := PackedFloat32Array()
	if bridge != null: packed = bridge.pack_body_states()
	world.prepare_rigid_body_coupling(packed)
	var prepare_end: int = Time.get_ticks_usec()
	expect(world.simulation_tick(), "native_tick_completes")
	var native_end: int = Time.get_ticks_usec()
	if bridge != null: bridge.apply_cellular_results(index + 1, world.rigid_body_results())
	var apply_end: int = Time.get_ticks_usec()
	var interval: int = int(config.get("observe_every", 0))
	var requested: bool = interval > 0 and index % interval == 0 and bridge != null
	var invoked: bool = requested and str(config.get("control", "")) != "omit_observe"
	var published: Dictionary = {}
	if invoked:
		published = bridge.observe()
		observation_calls += 1
		if str(config.get("control", "")) == "timed_delay": OS.delay_usec(2000)
	var observer_end: int = Time.get_ticks_usec()
	var inclusive: int = observer_end - started
	# Negative apparatus control: report a plausible fast transaction while
	# deliberately dropping the consumer cost. The independent reader refuses it.
	if str(config.get("control", "")) == "exclude_observe_cost": inclusive = apply_end - started
	if index >= int(config.warmup):
		timings.append([mutation_end - started, physics_end - mutation_end, prepare_end - physics_end,
			native_end - prepare_end, apply_end - native_end, apply_end - started,
			bridge.last_active_body_count() if bridge != null else 0,
			float(bridge.last_step_time_ms()) * 1000.0 if bridge != null else 0.0,
			int(receipt.get("command_latency_usec", 0)), int(receipt.get("publication_usec", 0))])
		observation_cost_samples.append([index + 1, apply_end - started, observer_end - apply_end,
			inclusive, 1 if requested else 0, 1 if invoked else 0])
	if requested:
		expect(invoked, "requested_observation_delivered")
		if str(config.get("control", "")) == "stale_observe" and not previous_publication.is_empty():
			published = previous_publication
		if invoked: validate_observation(published, index)
		previous_publication = published
	if index % 30 == 0:
		observations.append({"tick":index + 1, "bodies":sample()})
		observe_constraints()
		if config.scenario == "sleeping":
			for state: Array in observations.back().bodies:
				expect(bool(state[7]), "sleeping_body_state")
				expect(Vector2(state[4], state[5]) == Vector2.ZERO and float(state[6]) == 0.0, "sleeping_zero_wrench_response")

func finish(report: Dictionary) -> void:
	if config.get("scenario", "") == "sleeping" and report.has("final_bodies"):
		for index: int in range(report.final_bodies.size()):
			var state: Array = report.final_bodies[index]
			expect(bool(state[7]), "sleeping_body_state")
			expect(Vector2(state[0], state[1]) == initial_positions[index], "sleeping_pose_unchanged")
	report.observation_cost_schema = "cybersand.rapier-production.observation-cost.v1"
	report.observation_cost_columns = ["tick", "transaction_us", "consumer_us", "inclusive_us", "requested", "invoked"]
	report.observation_cost_samples = observation_cost_samples
	report.observation_calls = observation_calls
	report.observation_trace = observation_trace
	report.observation_cost_scope = "Inclusive timer includes actual observe and detached result; validation/server oracle is outside timing on both sources"
	super.finish(report)
