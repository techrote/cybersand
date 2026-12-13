extends "res://qualification/mechanical_command_observation.gd"
# Inherits the existing complete native/owned transaction, independent motion
# oracle, requested-observation checks and natural teardown. Only the command
# schedule changes: every free body receives a bounded velocity demand each
# turn, as a steady consumer would. Both variants run this same code.
const KeySession = preload("res://qualification/mechanical_command_key_session.gd")
var command_cost_samples: Array = []

func build() -> void:
	super.build()
	if bridge == null: return
	bridge.shutdown()
	bridge = KeySession.new() if config.get("key_variant", "reference") == "candidate" else Session.new()
	expect(bridge.initialize(viewport.world_2d.space, bodies, sizes) == OK, "command_cost_session_admitted")
	bridge.rebuild_hard_surface_colliders_from_rectangles_chunked(world.get_hard_surface_rectangles(),
		int(config.extent[0]), int(config.extent[1]))
	for slot: int in range(bodies.size()): bridge.reset_body(slot, initial_positions[slot], 0.0)

func admit_drives(index: int) -> void:
	var commands: Array = []
	var started: int = Time.get_ticks_usec()
	for slot: int in range(bodies.size()):
		if config.get("control", "") == "omit_last_body" and slot + 1 == bodies.size(): continue
		commands.append({"kind":"velocity", "body_id":slot + 1, "linear":Vector2(12, 0), "angular":0.0})
	var constructed: int = Time.get_ticks_usec()
	command_sequence += 1
	var before: Array = sample() if index == 0 else []
	var admitted_at: int = Time.get_ticks_usec()
	var result: Dictionary = bridge.submit_commands({"generation":bridge.generation(),
		"sequence":command_sequence, "target_step":bridge.next_step(), "commands":commands})
	var completed: int = Time.get_ticks_usec()
	expect(bool(result.get("accepted", false)), "command_cost_batch_admitted")
	expect(result.get("command_count", -1) == bodies.size(), "command_cost_exact_population")
	if result.get("accepted", false): accepted_commands += commands.size()
	if index == 0: expect(before == sample(), "command_admission_has_no_physical_effect")
	if index >= int(config.warmup):
		command_cost_samples.append([index + 1, constructed - started, completed - admitted_at, commands.size()])

func finish(report: Dictionary) -> void:
	report.command_cost_schema = "cybersand.mechanical-005.command-cost.v1"
	report.command_cost_columns = ["tick", "construction_us", "admission_us", "commands"]
	report.command_cost_samples = command_cost_samples
	report.command_cost_scope = "Every-body constant velocity demands with actual native and selected Rapier steps; validation, dispatch and observation remain enabled."
	super.finish(report)
