extends "res://tests/pubpres_mainline_gameplay.gd"

var terminal: Dictionary = {}
var lifecycle: Array[Dictionary] = []

func observer_host_script() -> GDScript:
	if OS.get_environment("CYBERSAND_MEASUREMENT_SOURCE_ROLE") == "M":
		return load("res://tests/measurement_host.gd")
	return load("res://tests/measurement_modern_host.gd")

func identity() -> Dictionary:
	var result: Dictionary = super.identity()
	for path: String in ["res://tests/measurement_gameplay.gd", "res://tests/measurement_host.gd"]:
		result.files[path] = FileAccess.get_sha256(path)
	if OS.get_environment("CYBERSAND_MEASUREMENT_SOURCE_ROLE") != "M":
		result.files["res://tests/measurement_modern_host.gd"] = FileAccess.get_sha256("res://tests/measurement_modern_host.gd")
	return result

func finish() -> void:
	if host != null and host.physical_actor_session != null:
		terminal = {"step":host.physical_actor_session.tick, "manual_steps":host.rapier_bridge.manual_step_count(),
			"epoch":host.physical_actor_session.epoch,"session":host.rapier_bridge._session}
		check(host.measurement_pending.is_empty(), "all measured transactions ended")
	await super.finish()

func measurement_receipt_fields() -> Dictionary:
	return {"measurement_source_role":OS.get_environment("CYBERSAND_MEASUREMENT_SOURCE_ROLE"),
		"measurement_terminal":terminal, "measurement_lifecycle":lifecycle,
		"measurement_lifecycle_steps":host.lifecycle_steps if is_instance_valid(host) else []}

func _lifecycle_observation(edge: String, accepted: bool = true) -> void:
	lifecycle.append({"event":edge,"accepted":accepted,"time_usec":Time.get_ticks_usec(),"paused":host.paused,
		"step":host.physical_actor_session.tick,"manual_steps":host.rapier_bridge.manual_step_count(),
		"epoch":host.physical_actor_session.epoch,"session":host.rapier_bridge._session,
		"step_serial":host.shared_workbench.step_serial,"step_requested":host.shared_workbench.step_requested,
		"step_pending":host.shared_workbench.step_pending})

func after_measurement_capture() -> void:
	if OS.get_environment("CYBERSAND_MEASUREMENT_LIFECYCLE") != "1" or terminal.is_empty() or not problems.is_empty(): return
	var ui: Control = host.shared_workbench
	host.lifecycle_active = true
	_lifecycle_observation("running_before_pause")
	var accepted: bool = ui.toggle_pause()
	_lifecycle_observation("pause_requested", accepted)
	if not check(accepted and host.paused, "focused pause admitted"): return
	if not check(await until(func() -> bool: return host.latest_snapshot.paused and not ui.busy()),
			"focused native pause acknowledged"): return
	_lifecycle_observation("paused")
	for _frame in range(3): await process_frame
	if not check(host.physical_actor_session.tick == terminal.step and host.rapier_bridge.manual_step_count() == terminal.manual_steps,
			"no physical progress while paused"): return
	accepted = ui.step_once()
	_lifecycle_observation("manual_step_requested", accepted)
	if not check(accepted and host.paused, "focused manual Step admitted"): return
	if not check(await until(func() -> bool:
		return host.paused and not ui.step_requested and not ui.step_pending and host.physical_actor_session.tick == terminal.step+1),
			"focused manual Step acknowledged"): return
	_lifecycle_observation("manual_step_completed")
	if not check(host.rapier_bridge.manual_step_count() == terminal.manual_steps+1 and host.lifecycle_steps.size() == 1
			and host.lifecycle_steps[0].paused and host.lifecycle_steps[0].step_requested,
			"one genuine paused Rapier Step recorded"): return
	accepted = ui.toggle_pause()
	_lifecycle_observation("resume_requested", accepted)
	if not check(accepted and not host.paused, "focused resume admitted"): return
	if not check(await until(func() -> bool: return host.physical_actor_session.tick >= terminal.step+2),
			"focused resume physically progressed"): return
	_lifecycle_observation("resumed_completion")
	host.lifecycle_active = false
	check(host.physical_actor_session.epoch == terminal.epoch and host.rapier_bridge._session == terminal.session,
		"focused lifecycle retained exact physical owner")
	check(host.common_input_error.is_empty(), "bounded focused control retained")
