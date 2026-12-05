extends SceneTree

# Observe the production Mixed Actor Workshop on its ordinary launcher policies.
# frame_post_draw describes submitted display work. Headless samples only Main's
# resolved geometry; the report identifies which observation was possible.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const MEMBER_COUNT := 24
const ACTOR_COUNT := 6
const OBSERVATION_MSEC := 14000
const MAX_EXAMPLES := 24

# Independently read the real PhysicsServer2D RIDs at the completion signal
# origin. A later process/draw observer can already be one or more steps ahead.
class ObservedHost extends "res://scripts/main.gd":
	var physical_oracle := {}
	func _capture_workbench_actor_frame(snapshot: CyberSimulationSnapshot, initial: Dictionary = {}) -> void:
		super._capture_workbench_actor_frame(snapshot, initial)
		if physical_actor_session == null or snapshot == null or not rapier_bridge is WorkbenchBridge: return
		var poses := {}
		for rid: RID in rapier_bridge._body_rids:
			poses[rid.get_id()] = PhysicsServer2D.body_get_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM)
		var step: int = physical_actor_session.tick
		physical_oracle[step % 16] = {"session":rapier_bridge._session,"epoch":rapier_bridge._epoch,
			"world":snapshot.physics_world_generation, "step":step, "completed_usec":_workbench_completed_step_usec,
			"manual_steps":rapier_bridge.manual_step_count(),"poses":poses}

var host: Control
var ui: Control
var phase := ""
var last_draw_usec := -1
var failures: Array[String] = []
var counts := {}
var examples: Array[Dictionary] = []
var unresolved_actor_losses := 0
var controls := {}
var prior_members := {}
var prior_actors := {}
var phase_members := {}
var pause_transition := {}


func _initialize() -> void:
	set_meta("cybersand_feature", "shared_workbench")
	run.call_deferred()


func until_ready(actors: int) -> bool:
	var deadline := Time.get_ticks_msec() + Watchdogs.milliseconds("operation_seconds")
	while Time.get_ticks_msec() < deadline:
		await process_frame
		ui = host.shared_workbench
		if ui != null and not ui.applied.is_empty() and not ui.busy() \
				and ui.applied.get("actors", []).size() == actors \
				and host.pending_microscenario_apply.is_empty() and host._pending_physical_candidate == null \
				and (actors == 0 or host._physical_terrain_ready):
			return true
		if host.simulation_worker.has_failed():
			break
	return false


func check(value: bool, detail: String) -> bool:
	controls[detail] = value
	if not value: failures.append(detail + (" ("+str(ui.message)+")" if ui!=null else ""))
	return value

func current_observations_match(frame: Dictionary) -> bool:
	var physical: Dictionary = frame.get("physical_frame", {})
	if frame.get("actor_authority") != "completed_physics" or physical.get("step", -1) != frame.rapier_step:
		return false
	var bridge: Variant = host.rapier_bridge
	var oracle: Dictionary = host.physical_oracle.get(int(frame.rapier_step) % 16, {})
	if oracle.get("step",-1) != frame.rapier_step or oracle.get("manual_steps",-1) != frame.rapier_step \
			or oracle.get("session",-1) != frame.session or oracle.get("epoch",-1) != frame.epoch \
			or oracle.get("world",-1) != frame.world_generation or oracle.get("completed_usec",-1) != physical.get("completed_usec",-2):
		return false
	for slot in MEMBER_COUNT:
		var member: Dictionary = bridge._members[slot]
		var rid: RID = bridge._body_rids[slot]
		if not oracle.poses.has(rid.get_id()): return false
		var real_pose: Transform2D = oracle.poses[rid.get_id()]
		var entry: Dictionary = physical.get("instances", {}).get(member.instance_id, {})
		if frame.get("selected_steps", {}).get(slot, -1) != frame.rapier_step \
				or not frame.get("poses", {}).get(slot) is Transform2D or not Transform2D(frame.poses[slot]).is_equal_approx(real_pose) \
				or entry.get("rid") != rid.get_id() or entry.get("generation") != member.generation \
				or entry.get("instance_id") != member.instance_id or entry.get("pose") != frame.poses[slot]:
			return false
	return true

func owner_controls() -> void:
	var frame: Dictionary = host.workbench_presentation_frame
	var retired: Dictionary = frame
	var body := 23 # the Workshop's isolated passive barrel
	var point: Vector2 = Transform2D(frame.poses[body]).origin
	var member: Dictionary = host.rapier_bridge._members[body]
	var hit: Dictionary = ui.presented_part_at(point)
	if not check(hit.get("member_id") == member.instance_id and hit.get("member_generation") == member.generation, "pick_exact_accepted_member"): return
	var current_owner: Dictionary = frame.physical_frame
	var foreign: Dictionary = current_owner.duplicate(true)
	foreign.world_generation += 1
	foreign.make_read_only()
	check(host.workbench_physical_frame_owned(current_owner) and not host.workbench_physical_frame_owned(foreign),
		"foreign_physical_owner_refused")
	host._present_physical_actor_overlay({})
	var no_mask: Dictionary = host.workbench_presentation_frame
	check(no_mask.get("valid",false) and no_mask.mask_frame.is_empty() and no_mask.poses == frame.poses
		and no_mask.parts.size() == frame.parts.size() and ui.presented_part_at(point).get("member_id") == member.instance_id,
		"absent_material_mask_preserves_completed_cast_and_pick")
	frame = no_mask
	var corrupt: Dictionary = frame.duplicate(true)
	corrupt.world_generation += 1
	host.workbench_presentation_frame = corrupt
	check(ui.presented_part_at(point).is_empty(), "foreign_world_rejects_pick")
	host.workbench_presentation_frame = frame
	var previous_step: int = host.physical_actor_session.tick
	if not check(ui.step_once(), "manual_step_admitted"): return
	var limit := Time.get_ticks_msec() + Watchdogs.milliseconds("operation_seconds")
	while Time.get_ticks_msec() < limit and int(host.workbench_presentation_frame.get("rapier_step",-1)) <= previous_step:
		await process_frame
	check(host.physical_actor_session.tick == previous_step+1 and host.paused, "manual_single_completed_step")
	if not check(await until_ready(ACTOR_COUNT), "manual_step_owner_acknowledged"): return
	if not check(ui.restore_start(), "fresh_world_requested"): return
	check(ui.busy() and ui.presented_part_at(point).is_empty(), "staging_rejects_interaction")
	if not check(await until_ready(ACTOR_COUNT), "fresh_world_adopted"): return
	limit = Time.get_ticks_msec() + Watchdogs.milliseconds("operation_seconds")
	while Time.get_ticks_msec() < limit and host.workbench_presentation_frame.get("world_generation",-1) <= retired.world_generation:
		await process_frame
	var fresh: Dictionary = host.workbench_presentation_frame
	if not check(fresh.get("world_generation",-1) > retired.world_generation and fresh.get("session",-1) != retired.session, "fresh_world_has_distinct_owner"): return
	host.workbench_presentation_frame = retired
	check(not host.workbench_physical_frame_owned(retired.physical_frame) and ui.presented_part_at(point).is_empty(), "retired_frame_rejects_pick")
	host.workbench_presentation_frame = fresh
	await observe("restored",1300)

# Construct a separate native owner with the repository's existing one-core
# diagnostic capacity. The original healthy session is never faulted by hand.
func failed_owner_control() -> void:
	host.queue_free()
	await process_frame
	await process_frame
	var setting := "cybersand/native_active_core_capacity"
	var saved: Variant = ProjectSettings.get_setting(setting, null)
	ProjectSettings.set_setting(setting, 1)
	host = load("res://main.tscn").instantiate()
	host.set_script(ObservedHost)
	root.add_child(host)
	var mounted := await until_ready(0)
	if mounted and ui.load_mixed_actor_workshop():
		mounted = await until_ready(ACTOR_COUNT)
	else:
		mounted = false
	ProjectSettings.set_setting(setting, saved)
	if not check(mounted, "capacity_control_has_healthy_owner"): return
	var deadline := Time.get_ticks_msec() + Watchdogs.milliseconds("operation_seconds")
	while Time.get_ticks_msec() < deadline and not host.workbench_presentation_frame.get("poses",{}).has(23):
		await process_frame
	var frame: Dictionary = host.workbench_presentation_frame
	if not check(frame.get("poses",{}).has(23), "capacity_control_starts_visible"): return
	var point: Vector2 = Transform2D(frame.poses[23]).origin
	if not check(ui.toggle_pause(), "capacity_control_play_admitted"): return
	while Time.get_ticks_msec() < deadline and not host.simulation_worker.has_failed():
		await process_frame
	var snapshot: Variant = host.simulation_worker.take_latest_snapshot(0)
	if not check(host.simulation_worker.has_failed() and snapshot != null and snapshot.simulation_failed \
			and "capacity" in str(snapshot.last_tick_error).to_lower(), "real_native_capacity_failure"): return
	check(not host.workbench_physical_frame_owned(frame.physical_frame) and ui.presented_part_at(point).is_empty(),
		"failed_owner_rejects_previous_frame_and_pick")
	var suppressed: Dictionary = host._resolve_workbench_presentation_frame(host.workbench_display_frame())
	check(not suppressed.get("valid",false) and suppressed.get("parts",[]).is_empty(), "failed_owner_refuses_submission")

func on_frame() -> void:
	if phase.is_empty(): return
	var frame: Dictionary = host.workbench_presentation_frame
	var timestamp := int(frame.get("draw_usec", -1))
	var tally: Dictionary = counts[phase]
	if DisplayServer.get_name() == "headless":
		if timestamp <= last_draw_usec: return
	else:
		var serial := Engine.get_frames_drawn()
		if tally.last_draw_serial >= 0 and serial != tally.last_draw_serial + 1: tally.draw_gaps += 1
		tally.last_draw_serial = serial
	last_draw_usec = timestamp
	tally.observations += 1
	tally.final_step = int(frame.get("rapier_step", -1))
	if int(frame.get("rapier_step", -1)) > 0:
		tally.completed_draws += 1
		if not current_observations_match(frame): tally.wrong_authority += 1
	if not frame.get("valid", false) or frame.get("session", -1) != host.rapier_bridge._session \
			or frame.get("epoch", -1) != host.rapier_bridge._epoch \
			or frame.get("world_generation", -1) != host.last_uploaded_world_generation:
		tally.invalid_frames += 1
	var members := {}
	var actors := {}
	for part: Dictionary in frame.get("parts", []):
		var body := int(part.get("physical_body_index", part.get("water_body_index", -1)))
		var actor := int(part.get("actor_id", -1))
		if body < 0 or body >= MEMBER_COUNT or actor < 0 or actor >= ACTOR_COUNT \
				or host.rapier_bridge._members[body].actor_slot != actor or not frame.poses.has(body):
			tally.invalid_parts += 1
			continue
		members[body] = true
		phase_members[body] = true
		actors[actor] = true
	if members.size() == MEMBER_COUNT:
		tally.complete_frames += 1
		tally.last_complete_usec = Time.get_ticks_usec()
		if tally.first_complete_usec < 0: tally.first_complete_usec = tally.last_complete_usec
	elif tally.first_complete_usec >= 0:
		tally.incomplete_after_first_complete += 1
	tally.member_omissions += MEMBER_COUNT - members.size()
	for body in MEMBER_COUNT:
		if members.has(body): continue
		var reason := str(frame.get("reasons", {}).get(body, frame.get("reason", "unknown")))
		tally.missing_reasons[reason] = int(tally.missing_reasons.get(reason, 0)) + 1
		if reason.contains("budget"): tally.budget_omissions += 1
		if prior_members.has(body):
			tally.member_disappearances += 1
			if reason.contains("budget"):
				tally.budget_disappearances += 1
	for actor in ACTOR_COUNT:
		if prior_actors.has(actor) and not actors.has(actor):
			tally.actor_disappearances += 1
			var actor_reasons := {}
			var budget_refusal := false
			for body in MEMBER_COUNT:
				if host.rapier_bridge._members[body].actor_slot != actor: continue
				var reason := str(frame.get("reasons", {}).get(body, frame.get("reason", "unknown")))
				actor_reasons[body] = reason
				budget_refusal = budget_refusal or reason.contains("budget")
			if not budget_refusal: unresolved_actor_losses += 1
			if examples.size() < MAX_EXAMPLES:
				examples.append({"phase":phase, "actor_id":ui.applied.actors[actor].id,
					"physical_step":tally.final_step, "draw_usec":timestamp,
					"member_reasons":actor_reasons, "budget_refusal":budget_refusal})
	prior_members = members
	prior_actors = actors


func observe(label: String, msec: int) -> void:
	prior_members.clear()
	prior_actors.clear()
	phase_members.clear()
	var phase_start_step: int = host.physical_actor_session.tick
	last_draw_usec = -1
	counts[label] = {"observations":0, "complete_frames":0, "member_disappearances":0,
		"member_omissions":0, "budget_omissions":0, "budget_disappearances":0, "actor_disappearances":0, "invalid_frames":0,
		"completed_draws":0, "wrong_authority":0, "invalid_parts":0, "first_complete_usec":-1, "last_complete_usec":-1, "incomplete_after_first_complete":0,
		"last_draw_serial":-1, "draw_gaps":0, "missing_reasons":{}, "first_step":phase_start_step, "final_step":-1}
	phase = label
	var deadline := Time.get_ticks_msec() + msec
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if DisplayServer.get_name() == "headless": on_frame()
	phase = ""
	var tally: Dictionary = counts[label]
	if tally.observations < 2 or tally.invalid_frames > 0 or tally.invalid_parts > 0 \
			or phase_members.size() != MEMBER_COUNT or tally.draw_gaps > 0 or tally.wrong_authority > 0:
		failures.append(label + ": incomplete or foreign presentation evidence")
	if label == "running":
		if tally.final_step <= tally.first_step: failures.append("Workshop play made no physical progress")
		if tally.complete_frames != tally.observations or tally.completed_draws <= 0:
			failures.append("Workshop play omitted physical members or lacked completed draws")
	elif tally.final_step != phase_start_step or tally.first_complete_usec < 0 \
			or tally.last_complete_usec - tally.first_complete_usec < 500000 or tally.incomplete_after_first_complete > 0:
		failures.append(label + ": failed to stabilize all paused members")


func pause_guard_observation() -> Dictionary:
	# Read existing guard values at the original single Pause attempt. No extra
	# frame, retry, source mutation or changed watchdog is introduced. Worker
	# state can advance between observations; a passing replay is not a fix.
	var persistent_refusal := ""
	if host.has_method("persistent_operation_allowed"):
		persistent_refusal = str(host.call("persistent_operation_allowed","authoring",{}))
	return {"elapsed_usec":Time.get_ticks_usec(),"process_frame":Engine.get_process_frames(),
		"paused":host.paused,"message":ui.message,"applied_empty":ui.applied.is_empty(),
		"persistent_authoring_refusal":persistent_refusal,
		"native_failed":host.simulation_worker.has_failed(),"step_pending":ui.step_pending,
		"pending_install":not host.pending_microscenario_apply.is_empty(),
		"mechanical_retired":ui._mechanical_owner_retired(),"flatten_pending":ui.is_flatten_pending(),
		"paint_busy":ui.paint_editor!=null and ui.paint_editor.busy(),
		"reciprocal_busy":ui.reciprocal_panel!=null and ui.reciprocal_panel.busy(),
		"frame_error":host._workbench_frame_error,"physical_tick":host.physical_actor_session.tick,
		"physical_error":host.physical_actor_session.last_error,
		"terrain_ready":host._physical_terrain_ready,"pending_physical":host._pending_physical_candidate!=null,
		"published_native_tick":host.latest_snapshot.tick_index if host.latest_snapshot!=null else -1,
		"published_native_error":host.latest_snapshot.last_tick_error if host.latest_snapshot!=null else ""}


func run() -> void:
	host = load("res://main.tscn").instantiate()
	host.set_script(ObservedHost)
	root.add_child(host)
	if not await until_ready(0) or not ui.load_mixed_actor_workshop() or not await until_ready(ACTOR_COUNT):
		failures.append("Ordinary Workbench failed to adopt the supplied Workshop")
	elif host.rapier_bridge._members.size() != MEMBER_COUNT or not host.paused:
		failures.append("Expected six paused actors with 24 actual body members")
	elif OS.get_environment("CYBERSAND_DIAG_ACTOR_AUTHORITY") == "material_history" \
			or not host._flight_pacing or not host.simulation_worker.get("_independent_coupling"):
		failures.append("The shipped Workbench presentation and owner policies are required")
	else:
		if DisplayServer.get_name() != "headless": RenderingServer.frame_post_draw.connect(on_frame)
		await observe("paused", 1300)
		if ui.toggle_pause() and not host.paused:
			await observe("running", OBSERVATION_MSEC)
			var pause_before := pause_guard_observation()
			var pause_admitted: bool = ui.toggle_pause()
			pause_transition = {"before":pause_before,"admitted":pause_admitted,"after":pause_guard_observation()}
			print("WORKBENCH_PAUSE_TRANSITION ",JSON.stringify(pause_transition))
			if pause_admitted and host.paused: await observe("repaused", 1300)
			else: failures.append("Ordinary Pause failed")
			if failures.is_empty(): await owner_controls()
			if failures.is_empty(): await failed_owner_control()
		else: failures.append("Ordinary Play failed")
	var report := {"passed":failures.is_empty(), "schema":"pubpres-workshop-physical-visibility-v1", "controls":controls, "checks":controls.size(), "failures":failures, "phases":counts,
		"pause_transition":pause_transition,
		"actor_loss_examples":examples, "actor_losses_requiring_occlusion_review":unresolved_actor_losses,
		"scope":"Submitted geometry population. A missing part or material refusal alone does not prove pixel occlusion.", "main_sha256":FileAccess.get_sha256("res://scripts/main.gd"),
		"selected_owner_readback":{"flight_pacing":host._flight_pacing, "coupling_clock":host.simulation_worker._independent_coupling, "empty_effects":host._check_ambient_sources},
		"input_hashes":{"res://tests/test_workbench_running_workshop.gd":FileAccess.get_sha256("res://tests/test_workbench_running_workshop.gd"), "res://scripts/main.gd":FileAccess.get_sha256("res://scripts/main.gd")},
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"), "engine":Engine.get_version_info().string,
		"engine_sha256":FileAccess.get_sha256(OS.get_executable_path()),
		"display":DisplayServer.get_name(), "adapter":RenderingServer.get_video_adapter_name(),
		"observation":"headless CPU presentation" if DisplayServer.get_name() == "headless" else "frame_post_draw"}
	var output := OS.get_environment("CYBERSAND_WORKSHOP_VISIBILITY_OUTPUT")
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file == null:
			failures.append("Unable to write Workshop visibility receipt")
			report.passed = false
		else: file.store_line(JSON.stringify(report, "  "))
	print("WORKBENCH_WORKSHOP_VISIBILITY_RESULT ", JSON.stringify(report))
	host.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)
