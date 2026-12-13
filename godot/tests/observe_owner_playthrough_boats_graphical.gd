extends "res://tests/test_pixelboats_workbench.gd"

# Ordinary authored scene, shared Workbench, real keyboard controls and actual
# post-draw framebuffer. This is an observation route, not a replacement for
# the original maritime correctness populations or physical owner acceptance.
const Maritime = preload("res://scripts/pixelboat_maritime_profile.gd")
var timing_rows: Array[Dictionary] = []
var _last_timing_tick := -1
var _last_timing_usec := 0
var _last_timing_frame := 0
var _selected_case := {}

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

func run() -> void:
	root.size = Vector2i(1920,1080)
	var scene := OS.get_environment("CYBERSAND_OWNER_BOAT_SCENE")
	if scene.is_empty(): scene = "mechanical_basin"
	var vessel := OS.get_environment("CYBERSAND_OWNER_BOAT_VESSEL")
	if vessel.is_empty(): vessel = str(Boat.ID)
	var hydro_model := OS.get_environment("CYBERSAND_OWNER_BOAT_MODEL")
	var worker_text := OS.get_environment("CYBERSAND_OWNER_BOAT_WORKERS")
	var workers := 1 if worker_text.is_empty() else clampi(int(worker_text),1,12)
	var extent := Vector2i(8192,1024) if scene == "long_coast" else Vector2i(512,512)
	_selected_case = {"scene":scene,"vessel":vessel,"hydro_model_request":hydro_model,
		"workers":workers,"extent":extent,"input":"neutral then W then released; no assistance or pose changes"}
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start",scene)
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	host.workbench_water_options["workbench_worker_threads"] = workers
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench != null,"ordinary Workbench opens"):
		await finish()
		return
	ui = host.shared_workbench
	if not await until(installed,"initial authored scene installed"):
		await finish()
		return
	if str(ui.actor(ui.applied,1).model) != vessel or Setup.extent_of(ui.applied) != extent:
		if not check(ui.pixelboats.load_scene(scene,{},extent,StringName(vessel)),"ordinary selected-vessel route admitted") \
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
	if not check(ui.toggle_pause(),"play ordinary neutral vessel"):
		await finish()
		return
	for stage: int in 4:
		if not await phase("neutral-%d" % stage,180):
			await finish()
			return
		await capture("neutral-%03d" % ((stage+1)*180))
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
			"native_sha256":_native_sha256,"timings":timing_rows,"phases":phases,"screenshots":screenshots,
			"timing_scope":"observed production native, physics and presentation calls; host contention retained; no owner GPU inference"}
		var file := FileAccess.open(output.path_join("owner-boats-graphical.json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(Catalog._json_value(result),"  ")+"\n")
	await super.finish()
