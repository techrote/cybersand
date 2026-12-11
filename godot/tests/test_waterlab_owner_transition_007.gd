extends SceneTree

# Additive functional control: actual Main, exclusive native worker and admitted
# Rapier actor. The invalid-mode request is an explicit rejection control.
# Retained real packets are passed only to the Water request reconciler; no
# publication serial, native state, tick, pose or completed image is fabricated.
const Main = preload("res://scripts/main.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Profiles = preload("res://scripts/water_experiment_profiles.gd")
const WaterScenarios = preload("res://scripts/water_feel_scenarios.gd")
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
var host: Control
var bench: Control
var worker: CyberSimulationWorker
var checks := 0
var failures: Array[String] = []
var records: Array[Dictionary] = []
var expected_constructor_refusal := false
var finishing := false

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	expected_constructor_refusal = "--expect-constructor-refusal" in OS.get_cmdline_user_args()
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("WATERLAB_OWNER_TRANSITION " + label)
	return ok

func body_state() -> Array:
	var rows: Array = []
	if host == null or host.physical_actor_session == null: return rows
	for body: RigidBody2D in host.physical_actor_session.bodies():
		if not is_instance_valid(body) or not body.get_rid().is_valid(): continue
		var transform: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
		var velocity: Vector2 = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		rows.append([body.get_instance_id(),body.get_rid().get_id(),
			transform.x.x,transform.x.y,transform.y.x,transform.y.y,
			transform.origin.x,transform.origin.y,velocity.x,velocity.y,
			float(PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY))])
	return rows

func copied_worker_owner() -> Dictionary:
	worker._mutex.lock()
	var result := {"extent":[worker._workbench_extent.x,worker._workbench_extent.y],
		"sample_empty":worker._workbench_sample.is_empty()}
	worker._mutex.unlock()
	return result

func census() -> Dictionary:
	if host == null or not is_instance_valid(host): return {"host_present":false}
	var state: Dictionary = worker.paint_state() if worker != null else {}
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var copied := copied_worker_owner()
	return {"host_present":true,"native_paint_state":state,
		"host_paused":host.paused,"snapshot_present":snapshot != null,
		"snapshot_paused":snapshot.paused if snapshot != null else false,
		"snapshot_generation":snapshot.physics_world_generation if snapshot != null else -1,
		"snapshot_tick":snapshot.tick_index if snapshot != null else -1,
		"snapshot_serial":snapshot.serial if snapshot != null else -1,
		"pause_request_serial":worker.workbench_pause_request_serial() if worker != null else -1,
		"snapshot_pause_ack_serial":int(snapshot.lab_context.get("workbench_pause_ack_serial",-1)) if snapshot != null else -1,
		"request_serial":host.tower_context.get("scenario_request_serial",0),
		"request_applied":host.tower_context.get("scenario_request_applied",false),
		"status":host.tower_context.get("status",""),
		"water_active":host.tower_context.get("water_active",false),
		"water_policy":host.tower_context.get("water_policy",{}),
		"water_policy_hash":host.tower_context.get("water_policy_hash",""),
		"construction_options":host.tower_context.get("wave_flow",{}).get("construction_options",{}),
		"pending_water":host.pending_water_apply.duplicate(true),
		"pending_microscenario":host.pending_microscenario_apply.duplicate(true),
		"workbench_busy":bench.busy() if bench != null else true,
		"workbench_error":host._workbench_frame_error,
		"actor_session":host.physical_actor_session.get_instance_id() if host.physical_actor_session != null else 0,
		"actor_active":host.physical_actor_session.active() if host.physical_actor_session != null else false,
		"physical_tick":host.physical_actor_session.tick if host.physical_actor_session != null else -1,
		"body_state":body_state(),
		"world_extent":[host.world_extent.x,host.world_extent.y],
		"view":[host.current_view_size.x,host.current_view_size.y],
		"camera":[host.camera_origin.x,host.camera_origin.y],
		"camera_follow":host.camera_follow_enabled,
		"mode":host.world_shader.get_shader_parameter("water_presentation_mode"),
		"uploaded_generation":host.last_uploaded_world_generation,
		"uploaded_revision":host.last_uploaded_revision,
		"uploaded_serial":host.last_uploaded_render_snapshot_serial,
		"rapier_initialized":host.rapier_bridge.is_initialized(),
		"pending_hard_chunks":host.rapier_bridge.pending_hard_surface_chunks(),
		"worker_workbench_extent":copied.extent,
		"worker_workbench_sample_empty":copied.sample_empty}

func until(predicate: Callable, label: String) -> bool:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec()-began < Watchdogs.milliseconds("operation_seconds"):
		if predicate.call(): return true
		await process_frame
	var failure := {"phase":label,"elapsed_ms":Time.get_ticks_msec()-began,"actual":census()}
	records.append(failure)
	print("WATERLAB_OWNER_TRANSITION_OPERANDS ",JSON.stringify(failure))
	return check(false,label+": timeout")

func ordinary_ready() -> bool:
	if host == null or bench == null or worker == null or host.latest_snapshot == null: return false
	var state: Dictionary = worker.paint_state()
	return host.paused and bool(state.get("paused",false)) and host.latest_snapshot.paused \
		and not bench.applied.is_empty() and not bench.busy() \
		and host.pending_microscenario_apply.is_empty() and host.pending_water_apply.is_empty() \
		and host.physical_actor_session != null and host.physical_actor_session.active() \
		and host.rapier_bridge.is_initialized() and host.rapier_bridge.pending_hard_surface_chunks() == 0 \
		and int(state.get("generation",-1)) == host.latest_snapshot.physics_world_generation \
		and int(state.get("generation",-1)) == host.last_uploaded_world_generation \
		and int(state.get("revision",-1)) == host.last_uploaded_revision \
		and not worker.has_failed()

func completed_material_hash() -> String:
	# Main owns these completed image bytes. This is not a native-cell or
	# latent physical-state hash, and does not read the worker-owned World.
	var digest := HashingContext.new()
	if digest.start(HashingContext.HASH_SHA256) != OK: return ""
	digest.update(host.image.get_data())
	return digest.finish().hex_encode()

func retained_identity() -> Dictionary:
	return {"session":host.physical_actor_session.get_instance_id(),
		"bridge":host.rapier_bridge.get_instance_id(),"body_state":body_state(),
		"generation":int(worker.paint_state().get("generation",-1)),
		"native_tick":int(worker.paint_state().get("tick",-1)),
		"physical_tick":host.physical_actor_session.tick,
		"manual_steps":host.rapier_bridge.manual_step_count(),
		"completed_material_sha256":completed_material_hash(),
		"completed_material_generation":host.last_uploaded_world_generation,
		"completed_material_revision":host.last_uploaded_revision,
		"native_snapshot_tick":host.latest_snapshot.tick_index,
		"native_snapshot_generation":host.latest_snapshot.physics_world_generation,
		"authored":bench.applied.duplicate(true),"paused":host.paused}

func retained(before: Dictionary, label: String) -> bool:
	if not check(host.physical_actor_session != null and host.physical_actor_session.active(),
		label+": actual physical owner retained"): return false
	var after := retained_identity()
	records.append({"phase":label,"before":before,"after":after,"actual":census()})
	return check(after == before and host._workbench_frame_error.is_empty() and not worker.has_failed(),
		label+": completed material, native tick/generation, pose, owner, authored setup and pause unchanged")

func resolve_policy(scenario: String, mode: String) -> Dictionary:
	return Profiles.resolve({},{},{"scenario_id":scenario,"mass_bits":5,"coherence_ticks":7,
		"interface_mode":mode,"seed":441})

func submit(resolved: Dictionary) -> int:
	host.water_lab_open()
	if not check(host.water_experiment_panel.visible,"original Water panel opens"): return -1
	host.water_experiment_panel.set_draft(resolved.policy)
	if not check(host.water_experiment_panel.submit_draft(),"original validated Apply signal accepts"): return -1
	host.water_experiment_panel.hide()
	var serial: int = int(host.pending_water_apply.get("serial",-1))
	check(serial > 0 and worker.live_scenario_outcome(serial).is_empty(),
		"ordinary Water Apply retains its snapshot consumer without an unconsumed live receipt")
	return serial

func completed(serial: int) -> bool:
	return host.pending_water_apply.is_empty() and host.latest_snapshot != null \
		and int(host.tower_context.get("scenario_request_serial",-1)) == serial

func installed(serial: int, previous_generation: int, previous_upload: int,
		resolved: Dictionary, mode: int) -> bool:
	if not completed(serial): return false
	var state: Dictionary = worker.paint_state()
	var generation := int(state.get("generation",-1))
	return bool(host.tower_context.get("scenario_request_applied",false)) \
		and bool(host.tower_context.get("water_active",false)) \
		and host.tower_context.get("water_policy",{}) == resolved.policy \
		and str(host.tower_context.get("water_policy_hash","")) == str(resolved.hash) \
		and generation > previous_generation and int(state.get("tick",-1)) == 0 \
		and bool(state.get("paused",false)) and host.paused and host.latest_snapshot.paused \
		and host.latest_snapshot.physics_world_generation == generation \
		and host.last_uploaded_world_generation == generation \
		and host.last_uploaded_revision == int(state.get("revision",-1)) \
		and host.last_uploaded_render_snapshot_serial > previous_upload \
		and host.world_extent == Vector2i(1024,1024) \
		and host.current_view_size == Vector2i(480,270) \
		and int(host.world_shader.get_shader_parameter("water_presentation_mode")) == mode \
		and not worker.has_failed()

func resume_retained_owner() -> bool:
	var native_tick := int(worker.paint_state().get("tick",-1))
	var physical_tick: int = host.physical_actor_session.tick
	var identity: int = host.physical_actor_session.get_instance_id()
	if not check(bench.toggle_pause(),"retained ordinary Play accepts"): return false
	if not await until(func() -> bool: return host.physical_actor_session != null \
		and host.physical_actor_session.get_instance_id() == identity \
		and int(worker.paint_state().get("tick",-1)) >= native_tick+2 \
		and host.physical_actor_session.tick >= physical_tick+2,
		"retained native and physical owner completes real work"): return false
	if not check(bench.toggle_pause(),"retained ordinary Pause accepts"): return false
	return await until(ordinary_ready,"retained owner pause and image acknowledge")

func playing_owner_refusal(resolved: Dictionary) -> bool:
	var identity: int = host.physical_actor_session.get_instance_id()
	var generation := int(worker.paint_state().get("generation",-1))
	var native_tick := int(worker.paint_state().get("tick",-1))
	if not check(bench.toggle_pause(),"ordinary Play before refusal accepts"): return false
	if not await until(func() -> bool: return int(worker.paint_state().get("tick",-1))>=native_tick+2,
		"ordinary owner is actually playing before refusal"): return false
	var previous_mode: String = host.microscenario_mode
	host.microscenario_mode="007-explicit-invalid-mode"
	var serial := submit(resolved)
	host.microscenario_mode=previous_mode
	if not check(serial>0 and not bool(host.pending_water_apply.get("previous_paused",true)),
		"pending replacement retains the actual playing origin"): return false
	var pending_before: Dictionary = host.pending_water_apply.duplicate(true)
	host.water_lab_apply_result(resolved)
	check(host.pending_water_apply==pending_before,"repeat Apply cannot overwrite playing origin")
	if not await until(func() -> bool: return completed(serial),"playing owner's terminal refusal arrives"): return false
	if not check(not host.paused and host.physical_actor_session != null \
		and host.physical_actor_session.get_instance_id()==identity \
		and int(worker.paint_state().get("generation",-1))==generation \
		and not host.tower_context.get("scenario_request_applied",true),
		"refusal restores Play on the retained native and physical owner"): return false
	native_tick=int(worker.paint_state().get("tick",-1))
	var physical_tick: int = host.physical_actor_session.tick
	if not await until(func() -> bool: return int(worker.paint_state().get("tick",-1))>=native_tick+2 \
		and host.physical_actor_session.tick>=physical_tick+2,
		"restored Play completes native and physical work"): return false
	if not check(bench.toggle_pause(),"ordinary Pause after restored Play accepts"): return false
	if not await until(ordinary_ready,"restored owner returns to acknowledged Pause"): return false
	records.append({"phase":"playing_owner_refusal_and_resume","actual":census()})
	return true

func run() -> void:
	root.size = Vector2i(1920,1080)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	if not check(bridge != null,"genuine native bridge exists"): await finish();return
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	var pressure_found := false
	for choice: Dictionary in bridge.liquid_policy_assignment_choices(policy,Setup.WATER):
		if choice.get("family","") == "pressure_flow_v1" and choice.get("variant","") == "cached_dormant" \
			and choice.get("accepted",false):
			policy=PackedInt32Array(choice.request);pressure_found=true;break
	if not check(pressure_found,"accepted PressureFlow construction choice exists"): await finish();return
	var authored := Setup.water_evaluation(policy)
	# Keep the original 512-square admitted two-barrel recipe. The successful
	# legacy Water constructor must publish its actual 1024-square World.
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":authored,
		"workbench_water_options":{"workbench_worker_threads":1,"workbench_wave_flow":false,
			"workbench_ballistic":true,"pressure_bulk_transport":true,
			"pressure_bulk_ballistic_pour":8,"pressure_bulk_inertia":true}})
	if not check(change_scene_to_file("res://main.tscn") == OK,"actual ordinary Main opens"): await finish();return
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,
		"ordinary Main mounts Workbench"): await finish();return
	host=current_scene;bench=host.shared_workbench;worker=host.simulation_worker
	if not await until(ordinary_ready,"ordinary native and Rapier owners install paused"): await finish();return
	check(int(host.latest_snapshot.native_worker_request)==1,"actual worker count is one")
	check(host.tower_context.get("wave_flow",{}).get("construction_options",{}).get("pressure_bulk_transport",false),
		"PressureFlow-only bulk option is genuinely enabled in retained source")
	var resolved := resolve_policy("fast-dump","coverage")
	if not check(resolved.get("ok",false),"original Water policy resolves"): await finish();return
	var before := retained_identity()
	if not check(str(before.completed_material_sha256).length()==64,"completed material bytes have an actual SHA256"): await finish();return
	var invalid: Dictionary = resolved.duplicate(true)
	invalid.hash = "007-invalid-policy-hash"
	host.water_lab_apply_result(invalid)
	if not retained(before,"invalid_policy_before_queue"): await finish();return
	check(host.pending_water_apply.is_empty(),"invalid policy queues no replacement")

	var previous_mode: String = host.microscenario_mode
	host.microscenario_mode="007-explicit-invalid-mode"
	var refusal_serial := submit(resolved)
	host.microscenario_mode=previous_mode
	if not check(refusal_serial>0,"real owner rejection request has a serial"): await finish();return
	var pending_before: Dictionary = host.pending_water_apply.duplicate(true)
	host.water_lab_apply_result(resolved)
	check(host.pending_water_apply==pending_before,"second pending Apply preserves original request and pause origin")
	if not check(host.physical_actor_session != null and host.physical_actor_session.get_instance_id()==int(before.session),
		"pending native decision preserves actual graph"): await finish();return
	var before_sample := int(host.physical_actor_session.bridge._serial)
	host._physics_process(0.0)
	host._publish_physical_body_state()
	check(host.physical_actor_session.tick==int(before.physical_tick)
		and int(host.physical_actor_session.bridge._serial)==before_sample,
		"pending decision admits no old physical step or body publication")
	if not await until(func() -> bool: return completed(refusal_serial),"worker publishes terminal mode refusal"): await finish();return
	check(not host.tower_context.get("scenario_request_applied",true)
		and "Unknown MicroScenario mode" in str(host.tower_context.get("status","")),
		"real native owner reports original mode-validation refusal")
	var refused_snapshot: CyberSimulationSnapshot = host.latest_snapshot
	if not retained(before,"native_owner_refusal"): await finish();return
	if not await resume_retained_owner(): await finish();return
	if not await playing_owner_refusal(resolved): await finish();return
	refusal_serial=int(host.tower_context.get("scenario_request_serial",-1))
	refused_snapshot=host.latest_snapshot

	before=retained_identity()
	var retained_actor: WeakRef = weakref(host.physical_actor_session)
	var generation: int = int(before.generation)
	var uploaded: int = host.last_uploaded_render_snapshot_serial
	var accepted_serial := submit(resolved)
	if not check(accepted_serial>refusal_serial,"success request has a fresh serial"): await finish();return
	host._reconcile_water_apply(refused_snapshot)
	check(int(host.pending_water_apply.get("serial",-1))==accepted_serial \
		and host.physical_actor_session != null,
		"retained real refusal packet cannot terminate the new request")
	if expected_constructor_refusal:
		if not await until(func() -> bool: return completed(accepted_serial),
			"original native constructor refusal completes"): await finish();return
		check(not host.tower_context.get("scenario_request_applied",true)
			and "pressure bulk transport requires PressureFlow Water" in str(host.tower_context.get("status","")),
			"baseline runtime retains the independently observed constructor refusal")
		retained(before,"original_constructor_refusal")
		await finish();return
	if not await until(func() -> bool: return installed(accepted_serial,generation,uploaded,resolved,1),
		"accepted public Water Apply and complete image acknowledge"): await finish();return
	if not await until(func() -> bool: return retained_actor.get_ref()==null,
		"accepted replacement retires old actual actor graph"): await finish();return
	var copied := copied_worker_owner()
	check(host.physical_actor_session==null and copied.extent==[0,0] \
		and copied.sample_empty and host.microscenario_definition.get("id","") != CyberMicroScenarioContract.WORKBENCH_ID,
		"accepted Water replaces copied Workbench ownership and Main route")
	records.append({"phase":"accepted_water_apply","actual":census()})

	var accepted_snapshot: CyberSimulationSnapshot = host.latest_snapshot
	generation=int(worker.paint_state().get("generation",-1));uploaded=host.last_uploaded_render_snapshot_serial
	host.water_lab_reset()
	var reset_serial := int(host.pending_water_apply.get("serial",-1))
	check(reset_serial>accepted_serial,"same-policy Reset has a fresh request serial")
	host._reconcile_water_apply(accepted_snapshot)
	check(int(host.pending_water_apply.get("serial",-1))==reset_serial,
		"prior accepted same-policy packet cannot acknowledge Reset")
	if not await until(func() -> bool: return installed(reset_serial,generation,uploaded,resolved,1),
		"same-policy Reset creates its own new World and completed image"): await finish();return
	records.append({"phase":"same_policy_reset","actual":census()})

	var body_policy := resolve_policy("supported-body-water","oriented")
	generation=int(worker.paint_state().get("generation",-1));uploaded=host.last_uploaded_render_snapshot_serial
	var body_serial := submit(body_policy)
	if not await until(func() -> bool: return installed(body_serial,generation,uploaded,body_policy,2),
		"original reference-body Water policy installs"): await finish();return
	check(host.rigid_bodies.size()==3 and host.rapier_bridge.is_initialized(),
		"registered reference-body layout retains three genuine bodies")
	host._publish_physical_body_state()
	if not await until(func() -> bool: return host.latest_snapshot.rigid_body_results.size()==27,
		"generic native coupling observes all three reference bodies"): await finish();return
	var water_tick := int(worker.paint_state().get("tick",-1))
	if not check(bench.toggle_pause(),"Water ordinary Play accepts"): await finish();return
	if not await until(func() -> bool: return int(worker.paint_state().get("tick",-1))>=water_tick+3 \
		and host.latest_snapshot.rigid_body_results.size()==27 and not worker.has_failed(),
		"accepted Water and reference bodies complete actual native work"): await finish();return
	var before_water_pause: int = worker.workbench_pause_request_serial()
	if not check(bench.toggle_pause(),"Water ordinary Pause accepts"): await finish();return
	var water_pause_request: int = worker.workbench_pause_request_serial()
	if not check(water_pause_request>before_water_pause,"Water Pause submits a fresh existing owner ticket"): await finish();return
	if not await until(func() -> bool: return host.latest_snapshot.paused \
		and bool(worker.paint_state().get("paused",false)) \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=water_pause_request,
		"Water native pause and exact existing ticket acknowledge"): await finish();return
	records.append({"phase":"reference_body_water","actual":census(),
		"reference_body_count":host.rigid_bodies.size(),
		"native_body_result_values":host.latest_snapshot.rigid_body_results.size(),
		"native_tick_before_play":water_tick,
		"pause_request_before":before_water_pause,
		"pause_request_submitted":water_pause_request})
	await finish()

func finish() -> void:
	if finishing: return
	finishing=true
	var final_state := census()
	var retired: WeakRef
	if host != null and is_instance_valid(host):
		retired=weakref(host)
		host.queue_free()
		host=null;bench=null;worker=null
	if retired != null:
		await until(func() -> bool: return retired.get_ref()==null and not has_meta(Main.PHYSICS_RETIREMENT_META),
			"actual Main and physical custody retire naturally")
	check(not has_meta(Main.PHYSICS_RETIREMENT_META),
		"ordinary cleanup leaves no deferred physical custody")
	var source := {"main_sha256":FileAccess.get_sha256("res://scripts/main.gd"),
		"worker_sha256":FileAccess.get_sha256("res://scripts/simulation_worker.gd"),
		"control_sha256":FileAccess.get_sha256(get_script().resource_path)}
	var record := {"schema":"cybersand007.waterlab-owner-transition.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":records,
		"expected_constructor_refusal":expected_constructor_refusal,
		"source":source,"final_state":final_state,
		"retained_state_scope":"completed material publication, immutable native tick/generation, actual Rapier poses and owner identity; not a full native physical-state hash",
		"performance_measurement":false,"physical_gpu_acceptance":false,
		"original_assertions_modified":false}
	print("WATERLAB_OWNER_TRANSITION ",JSON.stringify(record))
	var path := OS.get_environment("CYBERSAND_007_WATERLAB_LIFECYCLE_OUTPUT")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(record,"\t")+"\n")
		else: check(false,"control output file opens")
	quit(0 if failures.is_empty() else 1)
