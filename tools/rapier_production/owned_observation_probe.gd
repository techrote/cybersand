extends "res://qualification/owned_performance_frozen_probe.gd"
# The inherited synthesis probe and all existing physical checks are unchanged.
# This additive scenario makes sleeping publication measurable and falsifiable.

func build() -> void:
	# Keep the same empty cellular World, geometry and zero-gravity bodies as
	# the active case. Sleeping differs through an admitted value command.
	var sleeping_case: bool = config.scenario == "sleeping"
	if sleeping_case:
		config.scenario = "free"
	super.build()
	if sleeping_case:
		config.scenario = "sleeping"

func admit_drives(index: int) -> void:
	if config.scenario != "sleeping":
		super.admit_drives(index)
		return
	var control: String = str(config.get("control", ""))
	var should_sleep: bool = index == 0 and control != "omit_sleep"
	var should_wake: bool = index == int(config.warmup) + 30 and control == "spurious_wake"
	if not should_sleep and not should_wake:
		return
	var commands: Array = []
	for slot: int in range(bodies.size()):
		commands.append({"kind":"sleep", "body_id":slot + 1, "sleeping":should_sleep})
	command_sequence += 1
	var before: Array = sample()
	var result: Dictionary = bridge.submit_commands({"generation":bridge.generation(),
		"sequence":command_sequence, "target_step":bridge.next_step(), "commands":commands})
	expect(bool(result.get("accepted", false)), "sleep_command_batch_admitted")
	expect(before == sample(), "sleep_admission_has_no_physical_effect")
	if bool(result.get("accepted", false)):
		accepted_commands += commands.size()

func one_tick(index: int) -> void:
	super.one_tick(index)
	if config.scenario == "sleeping" and index % 30 == 0:
		for state: Array in observations.back().bodies:
			expect(bool(state[7]), "sleeping_body_state")
			expect(Vector2(state[4], state[5]) == Vector2.ZERO and float(state[6]) == 0.0,
				"sleeping_zero_wrench_response")

func finish(report: Dictionary) -> void:
	if config.get("scenario", "") == "sleeping" and report.has("final_bodies"):
		for index: int in range(report.final_bodies.size()):
			var state: Array = report.final_bodies[index]
			expect(bool(state[7]), "sleeping_body_state")
			expect(Vector2(state[0], state[1]) == initial_positions[index], "sleeping_pose_unchanged")
		report.sleeping_oracle = "Actual backend sleep bit, zero velocity and exact stationary pose; no altered inherited tolerances"
	super.finish(report)
