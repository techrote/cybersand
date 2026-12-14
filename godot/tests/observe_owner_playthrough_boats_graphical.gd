extends "res://tests/test_pixelboats_workbench.gd"

# Ordinary authored scene, shared Workbench, real keyboard controls and actual
# post-draw framebuffer. This is an observation route, not a replacement for
# the original maritime correctness populations or physical owner acceptance.
const Maritime = preload("res://scripts/pixelboat_maritime_profile.gd")

# Observe the existing production completion seam after Rapier and the session
# have committed a real step. Keep the base callback intact; this hook reads
# authoritative state and never supplies a pose, force, Water value or control.
class OwnerObservedHost extends FocusHost:
	var completed_interval_observer: Callable
	func _record_completed_playable_course_step() -> void:
		super._record_completed_playable_course_step()
		if completed_interval_observer.is_valid(): completed_interval_observer.call()

var neutral_intervals: Array[Dictionary] = []
var neutral_evaluation: Dictionary = {}
var _collect_neutral_intervals := false
var _require_neutral := false

var timing_rows: Array[Dictionary] = []
var _last_timing_tick := -1
var _last_timing_usec := 0
var _last_timing_frame := 0
var _selected_case := {}

func _native_completion(snapshot: CyberSimulationSnapshot) -> Dictionary:
	return {"snapshot_serial":snapshot.serial,"published_usec":snapshot.published_usec,
		"worker_handoff_usec":snapshot.worker_handoff_usec,
		"last_native_tick_started_usec":snapshot.last_native_tick_started_usec,
		"last_native_tick_completed_usec":snapshot.last_native_tick_completed_usec,
		"last_native_tick_world_generation":snapshot.last_native_tick_world_generation,
		"last_native_tick_body_sample":snapshot.last_native_tick_body_sample,
		"last_native_tick_body_publication":snapshot.last_native_tick_body_publication,
		"last_native_tick_lateness_usec":snapshot.last_native_tick_lateness_usec,
		"consumed_rigid_body_publication":snapshot.consumed_rigid_body_publication,
		"offered_body_sample":snapshot.offered_body_sample,"offered_body_publication":snapshot.offered_body_publication,
		"physics_world_generation":snapshot.physics_world_generation,
		"physics_handoff_usec":snapshot.physics_handoff_usec,"first_physics_handoff_usec":snapshot.first_physics_handoff_usec}

func _process(delta: float) -> bool:
	super._process(delta)
	if not _sampling or host == null or host.latest_snapshot == null or host.physical_actor_session == null:
		return false
	var tick := physical_tick()
	if tick == _last_timing_tick: return false
	var now := Time.get_ticks_usec()
	var frame := Engine.get_frames_drawn()
	var snapshot: CyberSimulationSnapshot = host.latest_snapshot
	var rig: Variant = ui.pixelboats.selected_rig()
	var loading: Dictionary = rig.pixelboat_state() if rig != null else {}
	var hydro: Dictionary = ui.actor_observation(1).get("hydromechanics",{})
	var physics: Variant = host.physical_actor_session.bridge
	timing_rows.append({"physical_tick":tick,"native_tick":native_tick(),"observed_usec":now,
		"physical_steps_since_observation":tick-_last_timing_tick if _last_timing_tick >= 0 else 0,
		"wall_ms_since_observation":float(now-_last_timing_usec)/1000.0 if _last_timing_usec > 0 else 0.0,
		"drawn_frames_since_observation":frame-_last_timing_frame if _last_timing_usec > 0 else 0,
		"native_tick_ms":snapshot.simulation_time_ms,"worker_step_ms":snapshot.worker_step_time_ms,
		"native_completion":_native_completion(snapshot),
		"render_publication":{"serial":snapshot.render_snapshot_serial,"tick":snapshot.render_tick_index,
			"world_generation":snapshot.render_world_generation,"generated_usec":snapshot.render_generated_usec,
			"native_tick_ms":snapshot.render_simulation_time_ms,"worker_step_ms":snapshot.render_worker_step_time_ms},
		"hydro_received_step":rig._hydro_received_step if rig != null else -1,
		"hydro_age_steps":rig._tick-rig._hydro_received_step if rig != null else -1,
		"snapshot_copy_ms":snapshot.snapshot_copy_time_ms,"render_exchange_ms":snapshot.render_exchange_time_ms,
		"publication_ms":snapshot.snapshot_publication_time_ms,"hard_surface_packet_ms":snapshot.hard_surface_packet_time_ms,
		"coupled_dt":physics.fixed_delta(),"completed_physical_seconds":float(ui.actor_observation(1).get("simulation_time_seconds",0.0)),
		"rapier_step_ms":physics.last_step_time_ms(),"rapier_flush_ms":physics.last_flush_time_ms(),
		"frame_ms":host.frame_time_ms,"upload_ms":host.upload_time_ms,"render_fps":Engine.get_frames_per_second(),
		"workers_requested":host.microscenario_liquid_setup.get("workbench_worker_threads",1),
		"workers_observed":snapshot.lab_context.get("wave_flow",{}).get("workers_observed",null),
		"worker_participation":snapshot.native_worker_participation,
		"body":ui.body_state(1),"loading":loading,"hydromechanics":hydro,
		"water":snapshot.lab_context.get("wave_flow",{}),"spray":snapshot.lab_context.get("water_spray",{}),"published_render_tick":snapshot.render_tick_index})
	_last_timing_tick = tick
	_last_timing_usec = now
	_last_timing_frame = frame
	return false

func _observe_completed_interval() -> void:
	if not _collect_neutral_intervals or host == null or host.physical_actor_session == null or ui == null: return
	var session: Variant = host.physical_actor_session
	var rig: Variant = ui.pixelboats.selected_rig()
	if rig == null or rig._parts.is_empty() or neutral_intervals.size() >= 1200: return
	var body: RigidBody2D = rig._parts[0]
	var pose: Transform2D = PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM)
	var loading: Dictionary = rig.pixelboat_state()
	var controls: Dictionary = rig._boat_state
	var contacts := 0
	for part: RigidBody2D in rig._parts: contacts += part.get_contact_count()
	neutral_intervals.append({"tick":session.tick,"native_tick":native_tick(),"manual_steps":session.bridge.manual_step_count(),
		"observed_usec":Time.get_ticks_usec(),"native_completion":_native_completion(host.latest_snapshot),
		"hydro_received_step":rig._hydro_received_step,"hydro_age_steps":rig._tick-rig._hydro_received_step,
		"position":pose.origin,"rotation":wrapf(pose.get_rotation(),-PI,PI),
		"velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY),
		"angular_velocity":PhysicsServer2D.body_get_state(body.get_rid(),PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY),
		"coupled_delta":session.bridge.fixed_delta(),"attached_mass":loading.get("attached_mass",0.0),
		"gravity_multiplier":loading.get("gravity_multiplier",0.0),"ballast":loading.get("ballast",0.0),
		"water_mass":loading.get("water_mass",0.0),"hydro":rig._hydro_observation.duplicate(true),
		"flotation":loading.get("flotation",{}).duplicate(true),"contacts":contacts,
		"pump":controls.get("pump",true),"unweight":controls.get("unweight",true),"brace":controls.get("brace",true),
		"throttle":controls.get("throttle",0.0),"propulsive_force":controls.get("force",Vector2.ZERO),
		"steering_torque":controls.get("steering_torque",0.0),
		"depth_hold":loading.get("flood_settings",{}).get("depth_hold",false),
		"level_trim":loading.get("parameters",{}).get("level_trim",false),
		"water_quantity":host.latest_snapshot.lab_context.get("wave_flow",{}).get("water_quantity","")})

func _evaluate_neutral_intervals() -> void:
	if not _require_neutral: return
	var first_check := checks
	var first_failure := failures.size()
	if not check(neutral_intervals.size() >= 720,"neutral qualification observes at least 720 actual completed Rapier intervals"): return
	var late: Array[Dictionary] = neutral_intervals.slice(neutral_intervals.size()-240)
	var initial: Dictionary = neutral_intervals[0]
	var final_interval: Dictionary = neutral_intervals.back()
	var y_low := INF
	var y_high := -INF
	var pitch_low := INF
	var pitch_high := -INF
	var peak_vy := 0.0
	var buoyancy_sum := 0.0
	var weight_sum := 0.0
	var immersed := true
	var separated := true
	var unassisted := true
	var conserved := true
	var complete := true
	var previous_tick := int(initial.tick)-1
	for row: Dictionary in neutral_intervals:
		complete = complete and int(row.tick)==previous_tick+1 and int(row.manual_steps)==int(row.tick) and absf(float(row.coupled_delta)-1.0/60.0)<1e-9
		previous_tick = int(row.tick)
		unassisted = unassisted and not bool(row.pump) and not bool(row.unweight) and not bool(row.brace) and absf(float(row.gravity_multiplier)-1.0)<1e-6 \
			and absf(float(row.throttle))<1e-6 and Vector2(row.propulsive_force).length()<1e-6 and absf(float(row.steering_torque))<1e-6 \
			and not bool(row.depth_hold) and not bool(row.level_trim)
		conserved = conserved and absf(float(row.attached_mass)-float(initial.attached_mass))<1e-5 and float(row.ballast)==0.0 and float(row.water_mass)==0.0 \
			and not str(row.water_quantity).is_empty() and str(row.water_quantity)==str(initial.water_quantity)
	var sea := float(Scenes.waterline(Vector2i(_selected_case.extent)))
	for row: Dictionary in late:
		var position: Vector2 = row.position
		y_low = minf(y_low,position.y)
		y_high = maxf(y_high,position.y)
		pitch_low = minf(pitch_low,float(row.rotation))
		pitch_high = maxf(pitch_high,float(row.rotation))
		peak_vy = maxf(peak_vy,absf(Vector2(row.velocity).y))
		var hydro: Dictionary = row.hydro
		var immersion := float(hydro.get("immersion",0.0))
		immersed = immersed and immersion>=0.1 and immersion<=0.9 and Vector2(hydro.get("buoyancy_impulse",Vector2.ZERO)).y<0.0 \
			and bool(row.flotation.get("available",false))
		separated = separated and int(row.contacts)==0 and absf(position.y-sea)<=12.0
		buoyancy_sum += -Vector2(row.flotation.get("buoyancy_force",Vector2.ZERO)).y
		weight_sum += float(row.flotation.get("effective_weight",0.0))
	var drift := absf(Vector2(final_interval.position).x-Vector2(initial.position).x)
	var lift_fraction := buoyancy_sum/weight_sum if weight_sum>0.0 else 0.0
	neutral_evaluation = {"schema":"owner-neutral-flotation-criteria-v1","complete_intervals":neutral_intervals.size(),
		"late_intervals":late.size(),"late_y_span":y_high-y_low,"late_peak_abs_vy":peak_vy,"late_pitch_span":pitch_high-pitch_low,
		"neutral_horizontal_drift":drift,"mean_native_lift_fraction":lift_fraction,"unassisted":unassisted,
		"conserved_loading_and_water":conserved,"complete_fixed_steps":complete,"partial_buoyant_support":immersed,
		"clear_of_terrain":separated,"limits":{"late_y_span":1.5,"late_peak_abs_vy":4.0,"late_pitch_span":0.08,"horizontal_drift":10.0}}
	check(complete,"neutral intervals are consecutive real Rapier completions at fixed 1/60 seconds")
	check(unassisted,"every neutral interval has no motor, steering, Pump, Unweight, Brace, Depth hold or Level trim assistance")
	check(conserved,"neutral comparison preserves actual mass, dry loading and all native Water")
	check(immersed and separated and lift_fraction>=0.5 and lift_fraction<=1.5,"late flotation has partial native displacement and supporting lift near the surface without terrain contact")
	check(y_high-y_low<=1.5,"late neutral heave stays within 1.5 cells")
	check(peak_vy<=4.0,"late neutral vertical speed stays within 4 cells per physical second")
	check(pitch_high-pitch_low<=0.08,"late neutral pitch variation stays within 0.08 radians")
	check(drift<=10.0,"neutral horizontal drift stays within 10 cells")
	neutral_evaluation["passed"] = complete and unassisted and conserved and immersed and separated and lift_fraction>=0.5 and lift_fraction<=1.5 \
		and y_high-y_low<=1.5 and peak_vy<=4.0 and pitch_high-pitch_low<=0.08 and drift<=10.0
	neutral_evaluation["ok"] = neutral_evaluation.passed
	neutral_evaluation["checks"] = checks-first_check
	neutral_evaluation["failures"] = failures.slice(first_failure)
	print("OWNER_NEUTRAL_FLOTATION ",JSON.stringify(Catalog._json_value(neutral_evaluation)))

func run() -> void:
	root.size = Vector2i(1920,1080)
	_require_neutral = OS.get_environment("CYBERSAND_OWNER_REQUIRE_NEUTRAL")=="1"
	var scene := OS.get_environment("CYBERSAND_OWNER_BOAT_SCENE")
	if scene.is_empty(): scene = "mechanical_basin"
	var vessel := OS.get_environment("CYBERSAND_OWNER_BOAT_VESSEL")
	if vessel.is_empty(): vessel = str(Boat.ID)
	var hydro_model := OS.get_environment("CYBERSAND_OWNER_BOAT_MODEL")
	var water_solver := OS.get_environment("CYBERSAND_OWNER_BOAT_SOLVER")
	var worker_text := OS.get_environment("CYBERSAND_OWNER_BOAT_WORKERS")
	var workers := 1 if worker_text.is_empty() else clampi(int(worker_text),1,12)
	var extent := Vector2i(8192,1024) if scene == "long_coast" else Vector2i(512,512)
	_selected_case = {"scene":scene,"vessel":vessel,"hydro_model_request":hydro_model,
		"water_solver_request":water_solver,"workers":workers,"extent":extent,"input":"neutral then W then released; no assistance or pose changes"}
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start",scene)
	host = load("res://main.tscn").instantiate()
	host.set_script(OwnerObservedHost)
	host.completed_interval_observer = Callable(self,"_observe_completed_interval")
	host.workbench_water_options["workbench_worker_threads"] = workers
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench != null,"ordinary Workbench opens"):
		await finish()
		return
	ui = host.shared_workbench
	if not await until(installed,"initial authored scene installed"):
		await finish()
		return
	if str(ui.actor(ui.applied,1).model) != vessel or Setup.extent_of(ui.applied) != extent or not water_solver.is_empty():
		var requested: Dictionary = Config.defaults(scene)
		if not water_solver.is_empty(): requested.solver = water_solver
		if not check(ui.pixelboats.load_scene(scene,requested,extent,StringName(vessel)),"ordinary selected-vessel route admitted") \
			or not await until(installed,"selected vessel installed"):
			await finish()
			return
	if not hydro_model.is_empty():
		var options: Dictionary = ui.actor(ui.applied,1).options.duplicate(true)
		options.hydromechanics = Maritime.hydro(StringName(vessel)) if hydro_model == "maritime-v2" else Boat.hydro_defaults(StringName(vessel))
		if not check(ui.pixelboats._apply_options(options,"balanced"),"normal prepared hull tuning admitted") \
			or not await until(installed,"selected force model installed"):
			await finish()
			return
	var spray_mode := OS.get_environment("CYBERSAND_OWNER_BOAT_SPRAY")
	if not spray_mode.is_empty():
		var spray_settings := {"enabled":spray_mode != "disabled","submerged_lift":spray_mode != "impact-only"}
		if not check(host.simulation_worker.queue_water_spray(spray_settings),"diagnostic spray settings queued") \
			or not await until(func() -> bool:
				var actual: Dictionary = host.tower_context.get("water_spray",{}).get("settings",{})
				return actual.get("enabled",null) == spray_settings.enabled and actual.get("submerged_lift",null) == spray_settings.submerged_lift,"diagnostic spray settings acknowledged"):
			await finish()
			return
	_selected_case["spray_mode"] = spray_mode
	_selected_case["actual_actor"] = ui.actor(ui.applied,1).duplicate(true)
	_selected_case["actual_native_setup"] = host.microscenario_liquid_setup.duplicate(true)
	ui.pixelboats.pilot_boat()
	ui._zoom = 3
	ui._camera.select(1)
	ui.set_camera(1)
	release_keys()
	await capture("00-authored-start")
	_sampling = true
	_collect_neutral_intervals = _require_neutral
	if not check(ui.toggle_pause(),"play ordinary neutral vessel"):
		await finish()
		return
	for stage: int in 4:
		if not await phase("neutral-%d" % stage,180):
			await finish()
			return
		await capture("neutral-%03d" % ((stage+1)*180))
	_collect_neutral_intervals = false
	_evaluate_neutral_intervals()
	var state: Dictionary = ui.actor_observation(1).get("boat",{})
	check(is_equal_approx(float(state.get("gravity_multiplier",0.0)),1.0) and not bool(state.get("pump",true)) \
		and not bool(state.get("unweight",true)) and not bool(state.get("brace",true)),"neutral comparison has no weight or Brace assistance")
	key(KEY_W,true)
	for stage: int in 3:
		if not await phase("forward-%d" % stage,30):
			await finish()
			return
		await capture("forward-%03d" % ((stage+1)*30))
	release_keys()
	for stage: int in 3:
		if not await phase("coast-%d" % stage,60):
			await finish()
			return
		await capture("coast-%03d" % ((stage+1)*60))
	await finish()

func finish() -> void:
	if not output.is_empty():
		var result := {"schema":"cybersand.owner-playthrough-boats-graphical.v1","case":_selected_case,
			"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"checks":checks,"failures":failures,
			"headless":DisplayServer.get_name() == "headless","godot":Engine.get_version_info(),
			"native_sha256":_native_sha256,"neutral_evaluation":neutral_evaluation,"neutral_intervals":neutral_intervals,"timings":timing_rows,"phases":phases,"screenshots":screenshots,
			"timing_scope":"frame-sampled last-completed native tick and last worker turn; deduplicate native_completion identities; worker/publication timings overlap and are not additive; frame_ms is frame delta, upload_ms CPU work, no GPU duration or owner hardware inference"}
		var file := FileAccess.open(output.path_join("owner-boats-graphical.json"),FileAccess.WRITE)
		if check(file != null,"owner boat timing output writable"):
			result.checks = checks
			result.failures = failures
			file.store_string(JSON.stringify(Catalog._json_value(result),"  ")+"\n")
	await super.finish()
