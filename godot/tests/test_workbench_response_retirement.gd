extends SceneTree

# Deterministic application-owner regression. The native World, current RIDs,
# sample packer, mailbox publisher, admission queues and lifecycle methods are
# real. Worker scheduling is controlled: its Thread is never started.
# This constructs a reachable ordering, not a reproduction of a hosted schedule.
const Worker = preload("res://scripts/simulation_worker.gd")
const Session = preload("res://scripts/physical_actor_session.gd")
const Registry = preload("res://scripts/workbench_actor_catalog.gd")
const Contract = preload("res://scripts/microscenario_contract.gd")
const Shared = preload("res://scripts/shared_workbench.gd")
const EPOCH := 23
const EXTENT := Vector2i(256,256)
const DT := 1.0 / 60.0
const DAM := "res://tests/fixtures/lcb/lcb.dam.water.freemass.reference.v1.json"

class ObservedMain extends "res://scripts/main.gd":
	var observed_samples: Array[Dictionary] = []
	func _record_workbench_presentation_sample(sample: Dictionary) -> void:
		# Detached controller: retain the actual packet without unrelated drawing.
		observed_samples.append(sample.duplicate(true))

var checks := 0
var failures: Array[String] = []
var observations: Dictionary = {"constructed_ordering":true,"threaded_reproduction":false}
var host
var ui
var stage: Node2D
var session
var owner: CyberSimulationWorker
var first_sample: Dictionary = {}
var retained_snapshot: CyberSimulationSnapshot
var normal_cleanup := false

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("WB_RESPONSE_RETIREMENT_CHECK " + label)
	return value

func offer() -> Dictionary:
	host._publish_physical_body_state()
	return owner._workbench_sample.duplicate(true)

func prepare(sample: Dictionary) -> bool:
	return owner._world.prepare_workbench_coupling(sample.states,sample.geometry,
		sample.bodies,sample.session,sample.epoch,true)

func publish() -> CyberSimulationSnapshot:
	owner._publish_snapshot(0.0,false,Worker.DEFAULT_RENDER_SNAPSHOT_INTERVAL_USEC,
		true,session.bridge.pack_body_states(),EPOCH)
	var snapshot: CyberSimulationSnapshot = owner.take_latest_snapshot(0)
	host.latest_snapshot = snapshot
	return snapshot

func observe(label: String) -> Dictionary:
	var sample: Dictionary = owner._workbench_sample
	var value := {"label":label,"native_tick":int(owner._world.tick_index),
		"revision":int(owner._world.revision),"world_generation":owner._world_generation,
		"physical_tick":session.tick,"manual_steps":session.bridge.manual_step_count(),
		"session":session.bridge._session,"epoch":session.bridge._epoch,
		"offered_sample":int(sample.states[10]) if sample.has("states") and sample.states.size()>10 else -1,
		"bridge_sample":session.bridge._serial,"waiting_sample":host._workbench_wait_sample,
		"prepared_sample":owner._workbench_prepared_sample,
		"completed_sample":owner._workbench_completed_sample,
		"result_valid":owner._workbench_result.get("valid",false),
		"pending_equipment":owner._pending_physical_usables.size(),
		"pending_effects":owner._pending_physical_effects.size(),
		"native_failed":owner._world.has_failed(),"worker_thread_started":owner._thread.is_started()}
	observations[label] = value
	return value

func establish() -> bool:
	if not check(ClassDB.class_exists("CyberDemoBridge") and ClassDB.class_exists("RapierPhysicsServer2D"),
			"real_native_and_rapier_extensions"): return false
	var parsed: Dictionary = Contract.parse(FileAccess.get_file_as_string(DAM))
	if not check(parsed.get("ok",false),"native_policy_fixture_validates"): return false
	stage = Node2D.new()
	root.add_child(stage)
	session = Session.new()
	stage.add_child(session)
	var control: Dictionary = Registry.default_control("runner")
	control.source = "human"
	control.usable_index = 0
	var roster: Array = [{"model":"runner","instance_id":42,"position":Vector2(65,65),
		"producer":"human","usable_index":0,"canvas_extent":EXTENT,"workbench_control":control,
		"workbench_options":{"response":"LA-SELECTIVE","budget":20.0,
			"mass_multiplier":1.0,"inertia_multiplier":1.0,"thrust_multiplier":1.0,
			"torque_multiplier":1.0,"boost_multiplier":2.0}}]
	if not check(session.configure(roster,stage.get_world_2d().space,EPOCH),
			"actual_workbench_physical_owner_configures"): return false
	var expected_owned: bool = OS.get_cmdline_user_args().has("--rapier-production-owned")
	check(session.bridge.production_owner_active()==expected_owned,
		"actual_mechanical_owner_matches_requested_route")
	observations["production_owned"] = session.bridge.production_owner_active()
	first_sample = session.pack_workbench_sample()
	if not check(not first_sample.is_empty() and first_sample.states.size()>10
			and first_sample.bodies.size()==session.bodies().size(),"actual_rid_sample_has_complete_owner_map"): return false
	host = ObservedMain.new()
	owner = host.simulation_worker
	owner.set_physical_actor_epoch(EPOCH)
	owner._workbench_extent = EXTENT
	owner._workbench_sample = first_sample.duplicate(true)
	owner._rigid_body_epoch = EPOCH
	# Existing exclusive-worker fixture pattern. No background owner is started.
	owner._running = true
	owner._paused = false
	ui = Shared.new()
	ui.host = host
	ui.applied = {"fixture":"response-retirement"}
	host.shared_workbench = ui
	host.physical_actor_session = session
	host.rapier_bridge = session.bridge
	host._physical_epoch = EPOCH
	host._physical_terrain_ready = true
	host.worker_start_error = OK
	host.world_extent = EXTENT
	host.paused = false
	host.microscenario_definition = {"id":Contract.WORKBENCH_ID}
	var bridge: Variant = ClassDB.instantiate(&"CyberDemoBridge")
	var token: int = bridge.prepare_liquid_world(owner._world,
		PackedInt32Array([0,220,256,8,1]),parsed.transport.packed,
		PackedInt32Array(parsed.definition.water_semantics),PackedInt32Array(),
		bridge.default_liquid_policy(),{"workbench_extent":EXTENT,
			"workbench_response":"LA-SELECTIVE","workbench_sample":first_sample,
			"region":PackedInt32Array([0,0,256,256]),"intent":"exploratory",
			"definition_hash":parsed.hash,"initial_bodies":session.bridge.pack_body_states(),
			"workbench_worker_threads":1})
	if not check(token>0 and bridge.commit_liquid_world(owner._world,token),
			"real_native_prepared_world_commits"): return false
	check(not owner._thread.is_started(),"exclusive_fixture_has_no_worker_thread")
	if not check(prepare(first_sample),"first_actual_sample_prepares"): return false
	owner._workbench_prepared_sample = int(first_sample.states[10])
	owner._workbench_consumed_sample = first_sample
	owner._last_native_tick_started_usec = Time.get_ticks_usec()
	if not check(owner._world.simulation_tick(),"real_native_material_tick_completes"): return false
	owner._last_native_tick_completed_usec = Time.get_ticks_usec()
	owner._last_native_tick_world_generation = owner._world_generation
	owner._last_native_tick_body_sample = int(first_sample.states[10])
	owner._workbench_completed_sample = int(first_sample.states[10])
	owner._capture_workbench_result()
	if not check(owner._workbench_result.get("valid",false)
			and not owner._workbench_display.is_empty(),"native_tick_owns_actual_response"): return false
	var snapshot: CyberSimulationSnapshot = publish()
	check(snapshot != null and snapshot.rigid_body_epoch==EPOCH
		and snapshot.last_native_tick_body_sample==int(first_sample.states[10]),
		"first_publication_retains_native_provenance")
	return true

func retire_next(label: String, cell: Vector2i) -> CyberSimulationSnapshot:
	var sample: Dictionary = offer()
	check(not sample.is_empty() and int(sample.states[10])==session.bridge._serial
		and host._workbench_wait_sample==session.bridge._serial,
		label+"_main_publishes_actual_current_sample")
	if not check(prepare(sample),label+"_fresh_native_preparation"): return null
	owner._workbench_prepared_sample = int(sample.states[10])
	owner._workbench_consumed_sample = sample
	owner._capture_workbench_result()
	if not check(owner._interstitial_workbench_response(int(sample.states[10])),
			label+"_real_interstitial_response_is_eligible"): return null
	owner._workbench_completed_sample = int(sample.states[10])
	var response_usec := Time.get_ticks_usec()
	# Scheduling metadata from the existing successful interstitial branch.
	# Forces, rows, pose, revision and World come from the real native calls.
	owner._workbench_display.merge({"coupling_only":true,"coupling_response_usec":response_usec,
		"coupling_body_sample":int(sample.states[10]),
		"material_tick_body_sample":owner._last_native_tick_body_sample,
		"material_tick_completed_usec":owner._last_native_tick_completed_usec,
		"native_completed_usec":-1},true)
	var before: CyberSimulationSnapshot = publish()
	check(owner._workbench_prepared_sample==int(sample.states[10])
		and owner._workbench_completed_sample==int(sample.states[10])
		and before.lab_context.get("coupling_response_usec",-1)==response_usec,
		label+"_unchanged_publication_retains_response")
	var old_revision: int = owner._world.revision
	var old_tick: int = owner._world.tick_index
	owner._apply_emissions([Vector4i(cell.x,cell.y,0,58)],[])
	check(int(owner._world.revision)>old_revision,label+"_ordinary_edit_changes_revision")
	check(int(owner._world.tick_index)==old_tick and session.tick==session.bridge.manual_step_count(),
		label+"_edit_adds_no_native_or_mechanical_tick")
	retained_snapshot = before
	var retired: CyberSimulationSnapshot = publish()
	observe(label)
	observations[label]["previous_revision"] = old_revision
	observations[label]["response_usec"] = response_usec
	return retired

func fresh(snapshot: CyberSimulationSnapshot) -> bool:
	return bool(host.call("_refresh_retired_workbench_sample",snapshot))

func current_body_state() -> Array[Dictionary]:
	# pack_body_states is a publication operation: it advances its legacy
	# sample serial on every call. Read the actual RID state without issuing
	# another observation, while checking Workbench serial/ticks separately.
	var result: Array[Dictionary] = []
	for body: RigidBody2D in session.bodies():
		var rid: RID = body.get_rid()
		result.append({"rid":rid,
			"transform":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_TRANSFORM),
			"linear_velocity":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
			"angular_velocity":PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)})
	return result

func unchanged_rejection(snapshot: CyberSimulationSnapshot, label: String) -> void:
	var serial: int = session.bridge._serial
	var tick: int = session.tick
	var pose: Array[Dictionary] = current_body_state()
	var equipment: Array = owner._pending_physical_usables.duplicate(true)
	var effects: Array = owner._pending_physical_effects.duplicate(true)
	var source_effects: Array = session._effects.duplicate(true)
	var source_requests: Array = session._equipment[0]._requests.duplicate(true)
	check(not fresh(snapshot),label+"_refuses")
	check(session.bridge._serial==serial and session.tick==tick
		and current_body_state()==pose
		and owner._pending_physical_usables==equipment and owner._pending_physical_effects==effects
		and session._effects==source_effects and session._equipment[0]._requests==source_requests,
		label+"_preserves_pose_and_queued_work")

func guards(snapshot: CyberSimulationSnapshot, receipt: Dictionary) -> void:
	check(bool(owner.call("workbench_retired_sample_current",receipt)),"current_receipt_passes_worker_gate")
	for key: String in ["session","epoch","world_generation","sample","prepared_revision","retired_revision"]:
		var wrong: Dictionary = receipt.duplicate()
		wrong[key] = int(wrong[key])+1
		check(not bool(owner.call("workbench_retired_sample_current",wrong)),"wrong_"+key+"_receipt_refuses")
	host.paused = true
	unchanged_rejection(snapshot,"paused_host")
	host.paused = false
	session._suspended = true
	unchanged_rejection(snapshot,"suspended_session")
	session._suspended = false
	var waiting: int = host._workbench_wait_sample
	host._workbench_wait_sample = -1
	unchanged_rejection(snapshot,"no_outstanding_wait")
	host._workbench_wait_sample = waiting
	host._actor_reset_receipt = 7
	unchanged_rejection(snapshot,"pending_actor_reset")
	host._actor_reset_receipt = 0
	host.pending_microscenario_apply = {"serial":7}
	unchanged_rejection(snapshot,"pending_world_replacement")
	host.pending_microscenario_apply = {}
	host._workbench_frame_error = "fixture refusal"
	unchanged_rejection(snapshot,"frame_refusal")
	host._workbench_frame_error = ""
	for key: String in ["_paused","_persistent_lease","_reset_requested","_world_change_inflight","_simulation_failed"]:
		owner.set(key,true)
		unchanged_rejection(snapshot,"worker"+key)
		owner.set(key,false)
	owner._running = false
	unchanged_rejection(snapshot,"stopped_worker")
	owner._running = true
	owner._prepared_physical_frame_hold = {"epoch":EPOCH}
	unchanged_rejection(snapshot,"prepared_owner_hold")
	owner._prepared_physical_frame_hold = {}
	owner._lab_request = {"step":true}
	unchanged_rejection(snapshot,"pending_lab_operation")
	owner._lab_request = {}
	var current: CyberSimulationSnapshot = host.latest_snapshot
	var wrong_world: CyberSimulationSnapshot = CyberSimulationSnapshot.new()
	wrong_world.physics_world_generation = current.physics_world_generation+1
	host.latest_snapshot = wrong_world
	unchanged_rejection(snapshot,"wrong_current_world")
	host.latest_snapshot = current
	check(bool(owner.call("_workbench_response_retired_for",owner._workbench_sample)),
		"only_exact_native_prepared_identity_is_suppressed")
	var other: Dictionary = owner._workbench_sample.duplicate(true)
	other.states[10] += 1
	check(not bool(owner.call("_workbench_response_retired_for",other)),
		"a_genuinely_new_sample_is_not_suppressed")

func pending_actions() -> bool:
	if not check(session.submit_workbench_action(42,{"move":Vector2.ZERO},
			{"q":false,"e":false,"s":false,"boost":false},false),"real_human_control_lease_admitted"): return false
	var item = session._equipment[0]
	item.advance({},DT,session.tick,session._generations[0],session._deadlines[0],true)
	item._request("use",1.0)
	if not check(item._requests.size()==1 and not item._pending.is_empty(),
			"actual_equipment_owner_has_one_pending_request"): return false
	var body: RigidBody2D = session.bodies()[0]
	var actual: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	# One bounded pending actuator request, anchored to the real current body.
	# Its final schema, mask, material write and sequence are checked by the
	# unchanged production native-owner consumer.
	session._effects.append({"actor_slot":0,"epoch":EPOCH,"sequence":1,"kind":"deposit",
		"source":actual.origin,"origin":actual.origin+Vector2(-20,0),
		"source_body_id":session.bridge.proxy_for_body(0),"source_part":0,
		"radius":1,"strength":1.0,"material":2})
	check(session._effects.size()==1,"one_pending_physical_effect_is_bounded")
	return true

func consume_once(sample: Dictionary) -> void:
	check(owner._pending_physical_usables.size()==1 and owner._physical_usable_inflight.size()==1
		and owner._pending_physical_effects.size()==1,"fresh_observation_queues_each_action_once")
	check(session._effects.is_empty() and session._equipment[0]._requests.is_empty(),
		"fresh_observation_drains_source_actions_once")
	var equipment: Array = owner._pending_physical_usables.duplicate(true)
	var effects: Array = owner._pending_physical_effects.duplicate(true)
	# A second ordinary observation of unchanged bodies has no new effects.
	var next: Dictionary = offer()
	check(owner._pending_physical_usables==equipment and owner._pending_physical_effects==effects
		and owner._physical_usable_inflight.size()==1,"ordinary_reobservation_preserves_one_queue_entry")
	check(not owner._workbench_sample.has("equipment_requests")
		and not owner._workbench_sample.has("physical_effects"),"reused_mask_slot_has_no_replayable_actions")
	check(prepare(next),"newer_real_observation_passes_native_freshness_after_reobservation")
	owner._pending_physical_usables.clear()
	owner._pending_physical_effects.clear()
	owner._consume_physical_usables(equipment,EPOCH,true,next.equipment_frame)
	var result: Dictionary = owner._physical_usables.snapshot()
	check(result.receipts.size()==1 and result.receipts[0].accepted
		and result.receipts[0].changed_cells>0 and owner._physical_usable_inflight.is_empty(),
		"one_actual_equipment_request_has_verified_native_writes")
	owner._consume_physical_effects(effects,EPOCH)
	var receipts: Array = owner._physical_effect_receipts.duplicate(true)
	check(receipts.size()==1 and receipts[0].consumed and receipts[0].changed_cells>0,
		"one_actual_physical_effect_has_verified_native_writes")
	var revision: int = owner._world.revision
	owner._consume_physical_usables(equipment,EPOCH,true,next.equipment_frame)
	owner._consume_physical_effects(effects,EPOCH)
	check(int(owner._world.revision)==revision and owner._physical_usables.snapshot().write_count_last==0
		and owner._physical_effect_receipts.size()==1 and not owner._physical_effect_receipts[0].consumed,
		"already_consumed_action_packets_cannot_write_twice")
	observations["actions"] = {"equipment":result.receipts,"effects":receipts,
		"duplicate_revision":int(owner._world.revision),"original_revision":revision,
		"sample_before":int(sample.states[10]),"sample_after":int(next.states[10])}
	session.accept_equipment_feedback(result)

func positive(snapshot: CyberSimulationSnapshot) -> void:
	var serial: int = session.bridge._serial
	var native_tick: int = owner._world.tick_index
	var mechanical_tick: int = session.tick
	var poses: Array[Dictionary] = current_body_state()
	var accepted: PackedInt64Array = session.bridge._accepted_samples.duplicate()
	var result_count: int = host.observed_samples.size()
	check(fresh(snapshot),"matching_retirement_requests_fresh_main_observation")
	var sample: Dictionary = owner._workbench_sample.duplicate(true)
	check(session.bridge._serial==serial+1 and host._workbench_wait_sample==serial+1
		and int(sample.states[10])==serial+1 and host.observed_samples.size()==result_count+1,
		"refresh_advances_only_actual_sample_identity_once")
	check(int(owner._world.tick_index)==native_tick and session.tick==mechanical_tick
		and session.bridge.manual_step_count()==mechanical_tick
		and current_body_state()==poses and session.bridge._accepted_samples==accepted,
		"refresh_adds_no_step_pose_change_or_force_application")
	check(owner._workbench_result.is_empty() and owner._workbench_display.is_empty(),
		"fresh_observation_does_not_relabel_retired_forces")
	check(not fresh(snapshot) and session.bridge._serial==serial+1
		and host.observed_samples.size()==result_count+1,"same_retirement_cannot_pack_twice")
	check(prepare(sample),"genuinely_new_rid_sample_passes_unchanged_native_parser")
	var result: Dictionary = owner._world.workbench_coupling_results()
	check(result.get("valid",false) and result.rows.size()==sample.bodies.size()
		and result.rows.all(func(row: Dictionary) -> bool: return int(row.sample)==int(sample.states[10])),
		"new_native_response_has_only_new_sample_rows")
	observe("fresh_observation")
	consume_once(sample)

func install_terrain(snapshot: CyberSimulationSnapshot) -> bool:
	host.sync_hard_surface_colliders(snapshot)
	session.bridge.process_hard_surface_collider_budget(256,0)
	return host._workbench_terrain_installed(snapshot)

func lifecycle() -> void:
	var snapshot: CyberSimulationSnapshot = retire_next("pause_retirement",Vector2i(201,200))
	if snapshot==null: return
	check(install_terrain(snapshot),"real_native_terrain_installs_for_lifecycle")
	var tick: int = session.tick
	var serial: int = session.bridge._serial
	var pose: Array[Dictionary] = current_body_state()
	check(ui.toggle_pause() and host.paused and session._suspended,"ordinary_pause_retires_control_lease")
	host._physics_process(DT)
	check(host._workbench_wait_sample==-1 and session.tick==tick
		and session.bridge._serial==serial,"actual_paused_callback_clears_wait_without_progress")
	check(not fresh(snapshot) and session.bridge._serial==serial,
		"paused_retirement_never_silently_resumes")
	check(ui.toggle_pause() and not host.paused and not session._suspended,
		"ordinary_resume_requires_explicit_user_action")
	var resumed: Dictionary = owner._workbench_sample.duplicate(true)
	check(session.bridge._serial==serial+1 and host._workbench_wait_sample==serial+1
		and int(resumed.states[10])==serial+1,"ordinary_resume_publishes_new_current_rid_observation")
	check(session.tick==tick and session.bridge.manual_step_count()==tick
		and current_body_state()==pose,"resume_observation_has_no_hidden_mechanical_step")
	check(session._commands[0].is_empty() and owner._pending_physical_usables.is_empty()
		and owner._pending_physical_effects.is_empty(),"cancelled_actions_are_not_revived_on_resume")
	check(prepare(resumed),"ordinary_resume_sample_passes_unchanged_native_freshness")
	check(not fresh(snapshot) and session.bridge._serial==serial+1,
		"pre_pause_retirement_cannot_republish_after_resume")
	observe("resumed")

	# The actual Pause and Resume routes enqueue stop commands. This exclusive
	# fixture has no worker Thread to consume them between its controlled
	# owner turns. Use the ordinary paused/coupling-only command consumer;
	# do not clear a queue or bypass the subsequent interstitial gate.
	var commands: Array = owner._workbench_source_commands.duplicate(true)
	var native_tick: int = owner._world.tick_index
	var revision: int = owner._world.revision
	check(not commands.is_empty() and commands.all(func(command: Dictionary) -> bool:
		return str(command.get("command",""))=="stop")
		and owner._workbench_emitters.is_empty() and owner._workbench_equipment_commands.is_empty()
		and owner._water_spray_requests.is_empty(),"lifecycle_has_only_real_cancellation_commands")
	owner._consume_workbench_emissions(true,resumed)
	check(owner._workbench_source_commands.is_empty() and int(owner._world.tick_index)==native_tick
		and int(owner._world.revision)==revision and session.tick==tick
		and session.bridge.manual_step_count()==tick and current_body_state()==pose,
		"ordinary_cancellation_consumer_adds_no_write_or_step")
	observations["cancellation_consumption"] = {"commands":commands,
		"remaining":owner._workbench_source_commands.duplicate(true),
		"native_tick":int(owner._world.tick_index),"revision":int(owner._world.revision),
		"physical_tick":session.tick,"sample":session.bridge._serial}

	snapshot = retire_next("step_retirement",Vector2i(202,200))
	if snapshot==null: return
	check(install_terrain(snapshot),"real_native_terrain_installs_before_explicit_step")
	check(ui.toggle_pause() and host.paused,"ordinary_pause_before_single_step")
	host._physics_process(DT)
	check(host._workbench_wait_sample==-1,"single_step_begins_after_real_paused_wait_clear")
	tick = session.tick
	serial = session.bridge._serial
	var accepted: PackedInt64Array = session.bridge._accepted_samples.duplicate()
	check(ui.step_once() and ui.step_requested and ui.step_pending,
		"ordinary_explicit_single_step_is_admitted")
	host._physics_process(DT)
	check(session.tick==tick+1 and session.bridge.manual_step_count()==tick+1,
		"single_step_executes_exactly_one_requested_mechanical_step")
	check(session.bridge._accepted_samples==accepted
		and not session.bridge.last_application.get("accepted",false),
		"single_step_refuses_retired_empty_force_packet")
	check(session.bridge._serial==serial+1 and host._workbench_wait_sample==serial+1,
		"single_step_publishes_actual_post_step_rid_observation")
	check(host.paused and session._suspended and not ui.step_requested and ui.step_pending
		and bool(owner._lab_request.get("step",false))
		and int(owner._lab_request.get("workbench_step_serial",-1))==ui.step_serial,
		"single_step_preserves_explicit_native_command_and_paused_state")
	check(prepare(owner._workbench_sample),
		"actual_post_step_sample_passes_unchanged_native_freshness")
	check(not fresh(snapshot),"retirement_cannot_repeat_after_single_step")
	observe("single_step")

func run() -> void:
	if not establish():
		await finish()
		return
	var snapshot: CyberSimulationSnapshot = retire_next("retired",Vector2i(200,200))
	if snapshot==null:
		await finish()
		return
	var serial: int = session.bridge._serial
	check(owner._workbench_result.is_empty() and owner._workbench_display.is_empty()
		and snapshot.lab_context.get("workbench_gcr",{}).is_empty(),"obsolete_forces_are_retired")
	check(owner._workbench_completed_sample==-1
		and snapshot.lab_context.get("workbench_completed_sample",-2)==-1,
		"obsolete_completion_is_not_physical_authority")
	check(owner._workbench_prepared_sample==serial,"retirement_preserves_native_prepared_identity")
	var receipt: Dictionary = snapshot.lab_context.get("workbench_retired_response",{})
	check(not receipt.is_empty(),"retirement_publishes_explicit_fresh_observation_receipt")
	var same_refused: bool = not prepare(owner._workbench_sample)
	check(same_refused,"same_native_sample_is_still_refused")
	check(not owner._world.has_failed(),"repeat_refusal_does_not_fail_native_world")
	observations["same_native_sample_refused"] = same_refused
	if receipt.is_empty() or not host.has_method("_refresh_retired_workbench_sample"):
		await finish()
		return
	check(receipt.get("session",-1)==session.bridge._session and receipt.get("epoch",-1)==EPOCH
		and receipt.get("world_generation",-1)==owner._world_generation and receipt.get("sample",-1)==serial
		and receipt.get("prepared_revision",-1)==observations.retired.previous_revision
		and receipt.get("retired_revision",-1)==int(owner._world.revision),
		"receipt_matches_exact_native_owner_sample_and_revisions")
	check(owner.take_latest_physics_snapshot().lab_context.get("workbench_retired_response",{})==receipt,
		"early_physics_and_full_mailboxes_agree")
	check(retained_snapshot.lab_context.get("workbench_completed_sample",-1)==serial
		and retained_snapshot.lab_context.get("coupling_response_usec",-1)==observations.retired.response_usec
		and not retained_snapshot.lab_context.has("workbench_retired_response"),
		"retirement_does_not_mutate_previous_publication")
	observations["receipt"] = receipt.duplicate()
	if pending_actions():
		guards(snapshot,receipt)
		positive(snapshot)
		lifecycle()
	await finish()

# Detached Main/Shared controllers allocate controls as script members. Retire
# those ordinary owned nodes too; no background engine process is abandoned.
func free_member_nodes(object: Object, excluded: Array, seen: Dictionary) -> void:
	if not is_instance_valid(object) or seen.has(object.get_instance_id()): return
	seen[object.get_instance_id()] = true
	var nodes: Array[Node] = []
	for property: Dictionary in object.get_property_list():
		if (int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE)==0: continue
		var value: Variant = object.get(property.name)
		if not value is Object or not is_instance_valid(value) or value in excluded: continue
		if value is Node and value.get_parent()==null:
			free_member_nodes(value,excluded,seen)
			if value not in nodes: nodes.append(value)
		elif value is RefCounted and value.get_script()!=null:
			# Detached RefCounted panels also construct unparented Controls.
			free_member_nodes(value,excluded,seen)
	if object is Node:
		for child: Node in object.get_children():
			if child not in excluded: free_member_nodes(child,excluded,seen)
	for node: Node in nodes:
		if is_instance_valid(node) and node.get_parent()==null: node.free()

func finish() -> void:
	var stopped := true
	if owner!=null:
		owner.stop_worker()
		stopped = not owner._thread.is_started() and not owner._running
	var closed := true
	if session!=null and is_instance_valid(session):
		session.close()
		closed = not session.active() and not session.bridge.is_initialized()
	var seen: Dictionary = {}
	if ui!=null and is_instance_valid(ui):
		free_member_nodes(ui,[host,session,stage,owner],seen)
	if host!=null and is_instance_valid(host):
		host.shared_workbench = null
		host.physical_actor_session = null
		free_member_nodes(host,[ui,session,stage,owner],seen)
	if ui!=null and is_instance_valid(ui): ui.free()
	if host!=null and is_instance_valid(host): host.free()
	if stage!=null and is_instance_valid(stage): stage.free()
	await process_frame
	await process_frame
	normal_cleanup = stopped and closed and not is_instance_valid(host) and not is_instance_valid(session)
	check(normal_cleanup,"ordinary_native_and_physical_cleanup_completes")
	var record := {"schema":"workbench-response-retirement-v1","ok":failures.is_empty() and normal_cleanup,
		"checks":checks,"failures":failures,
		"headless":DisplayServer.get_name()=="headless","observations":observations,
		"normal_cleanup":normal_cleanup}
	print("WB_RESPONSE_RETIREMENT ",JSON.stringify(Registry._json_value(record)))
	quit(0 if failures.is_empty() else 1)
