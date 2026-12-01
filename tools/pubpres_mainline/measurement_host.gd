extends "res://tests/pubpres003_causal_gameplay.gd".ObservedMain

# Sole-owner measurement tap shared by legacy M and modern P/C. The inherited
# fixture submits ordinary commands and counts genuine production completions.
var measurement_pre_step: Dictionary = {}
var measurement_pending: Array[Dictionary] = []
var measurement_service: Dictionary = {}
var lifecycle_active := false
var lifecycle_steps: Array[Dictionary] = []

func _callback_origin() -> Dictionary:
	return {"callback_id":common_physics_serial, "start_usec":common_physics_started,
		"process_frame":common_physics_process_frame, "physics_frame":common_physics_engine_frame}

func apply_latest_rigid_body_results(snapshot: CyberSimulationSnapshot = null) -> void:
	super.apply_latest_rigid_body_results(snapshot)
	if (not common_active and not lifecycle_active) or physical_actor_session == null: return
	var session: Variant = physical_actor_session
	var slot: int = session.slot_for_instance(1)
	if slot < 0:
		common_input_error = "pilot slot absent at pre-step capture"
		return
	measurement_pre_step = {"before_step":session.tick, "preparation_usec":Time.get_ticks_usec(),
		"epoch":session.epoch, "session":session.bridge._session, "instance_id":1,
		"actor_slot":slot, "producer":str(session._definitions[slot].producer),
		"sequence":session._sequences[slot], "deadline_tick":session._deadlines[slot],
		"accepted_commands":session.accepted_commands, "input_index":common_tape_index,
		"accepted_move":_common_admitted_move()}

func append_common(row: Dictionary) -> void:
	if common_active and row.get("event") == "rapier_step":
		var item: CyberSimulationSnapshot = common_applied_snapshot
		if measurement_pre_step.is_empty() or item == null or int(measurement_pre_step.before_step)+1 != int(row.step):
			common_input_error = "physical completion did not join one pre-step observation"
			return
		row["measurement_input"] = measurement_pre_step
		measurement_pre_step = {}
		row["measurement_material"] = {"publication_present":item.render_world_generation > 0,
			"render_world_generation":item.render_world_generation, "render_snapshot_serial":item.render_snapshot_serial,
			"render_payload_bytes":item.render_patch_cells.size(), "render_patch_count":item.render_patch_rectangles.size()/6,
			"render_channels":item.render_channels, "render_full_refresh":item.render_full_refresh}
		var kind: String = row.execution_kind
		var origin: Dictionary = _callback_origin()
		if not measurement_service.is_empty():
			kind = "held_service"
			origin = measurement_service.get("origin", {})
		if origin.is_empty():
			common_input_error = "held service lacks an observed callback origin"
			return
		row["origin_callback_id"] = origin.callback_id
		row["origin_callback_start_usec"] = origin.start_usec
		row["origin_process_frame"] = origin.process_frame
		row["origin_physics_frame"] = origin.physics_frame
		row["execution_kind"] = kind
		var has_source_clock := "_workbench_completed_step_usec" in self
		var completed: int = int(get("_workbench_completed_step_usec")) if has_source_clock else int(row.time_usec)
		row["measurement_execution"] = {"kind":kind, "execution_id":measurement_service.get("execution_id", origin.callback_id),
			"start_usec":measurement_service.get("start_usec", row.start_usec), "completed_usec":completed,
			"completed_clock":"source_completed_step_usec" if has_source_clock else "post_complete_hook_entry_upper_bound",
			"end_usec":-1, "process_frame":Engine.get_process_frames(), "physics_frame":Engine.get_physics_frames()}
		row["start_usec"] = row.measurement_execution.start_usec
		measurement_pending.append(row)
	elif row.get("event") == "physics_callback":
		_close_measurement_execution("physics_callback", row.callback_id, row.time_usec)
	elif row.get("event") == "physics_continuation":
		_close_measurement_execution("physics_continuation", row.origin_callback_id, row.time_usec)
	super.append_common(row)

func _close_measurement_execution(kind: String, execution_id: int, ended: int) -> Dictionary:
	var found: Dictionary = {}
	for i in range(measurement_pending.size()-1, -1, -1):
		var row: Dictionary = measurement_pending[i]
		if row.measurement_execution.kind == kind and row.measurement_execution.execution_id == execution_id:
			row.measurement_execution.end_usec = ended
			measurement_pending.remove_at(i)
			found = row
	return found

func _record_completed_playable_course_step() -> void:
	super._record_completed_playable_course_step()
	if lifecycle_active and physical_actor_session != null:
		if lifecycle_steps.size() >= 32:
			common_input_error = "lifecycle step capacity exceeded"
			return
		lifecycle_steps.append({"time_usec":Time.get_ticks_usec(), "paused":paused,
			"step_requested":shared_workbench.step_requested,
			"step":physical_actor_session.tick, "manual_steps":rapier_bridge.manual_step_count(),
			"consumed_input":measurement_pre_step,
			"completed_body_sample":common_applied_snapshot.lab_context.get("workbench_completed_sample",-1),
			"response_accepted":rapier_bridge.last_application.get("accepted",false),
			"response_refusal":rapier_bridge.last_application.get("refusal","")})
		measurement_pre_step = {}
	if not common_active or paused or not common_input_error.is_empty(): return
	# Between authentic completions the owner may validate a retained ticket
	# and step again before a keyboard callback. Admit only an actual tape
	# transition now, while this exact boundary is current. Any held ticket
	# with an older command must then fail the original driver's identity check.
	var next_index := common_tape_index+1
	if next_index < common_tape.size() and int(common_tape[next_index].tick) == physical_actor_session.tick-common_tick_zero:
		_publish_workbench_keyboard()
