extends SceneTree

# Observe the ordinary Workshop scheduler and actual rendered application.
# The only preparatory simulation is a recorded 360-turn drive into Water.
# No body pose, velocity, solver or timestep is rewritten for the measurement.
const Settings = preload("res://scripts/pixeltanks/pixeltanks_water_settings.gd")
var checks := 0
var failures: Array[String] = []
var output := OS.get_environment("CYBERSAND_OWNER_WATER_OUTPUT")

func _initialize() -> void: run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)

func tap(code: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func button(node: Node, caption: String) -> Button:
	if node is Button and node.text == caption: return node
	for child: Node in node.get_children():
		var found := button(child,caption)
		if found != null: return found
	return null

func run() -> void:
	var profile := 4
	var workers := 1
	var slow := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--profile="): profile = int(argument.trim_prefix("--profile="))
		if argument.begins_with("--workers="): workers = int(argument.trim_prefix("--workers="))
		if argument == "--slow": slow = true
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","pixeltanks")
	check(DisplayServer.get_name() != "headless","actual graphical display is available")
	check(change_scene_to_file("res://pixeltanks.tscn") == OK,"ordinary Workshop opens")
	await process_frame
	await process_frame
	var workshop: Node = current_scene
	var runtime: Node = workshop.runtime
	check(runtime.active() and not runtime.failed,"original mechanical owner is active")
	if not runtime.active(): finish({}); return
	workshop._native_workers.value = workers
	workshop._water_panel.stage_profile(profile)
	workshop._water_panel._gas.button_pressed = false
	workshop._open()
	check(runtime.active() and not runtime.failed,"ordinary selected environment rebuilds")
	check(runtime.config.vehicle == "amphibian" and runtime.config.environment == "amphibious" and runtime.config.extent == Vector2i(1024,512),"original Amphibious Transition Laboratory and vehicle are selected")
	check(int(runtime.world.get_worker_threads()) == workers,"actual native worker count matches")
	var initial_water: Dictionary = Settings.applied(runtime.world)
	for turn: int in 360:
		runtime.step({"drive":0.0 if turn < 180 else 1.0},true)
		if runtime.failed: break
	check(runtime.tick == 360 and not runtime.failed,"recorded preparatory input completes360 actual coupled turns")
	var prepared: Dictionary = runtime.observation()
	check(float(prepared.vehicle.get("water",{}).get("wet_area",0.0)) > 0.01,"measurement begins with actual Water contact")
	tap(KEY_F3)
	var slow_button := button(workshop,"Slow ¼")
	check(slow_button != null and slow_button.is_visible_in_tree(),"ordinary Engineering view exposes Slow quarter control")
	if slow and slow_button != null: slow_button.pressed.emit()
	check(bool(workshop._slow) == slow,"actual requested cadence control is selected")
	var tick_before: int = runtime.tick
	var native_before: int = runtime.world.get_tick_index()
	var physics_before: int = runtime.bridge.manual_step_count()
	var frames_before: int = Engine.get_frames_drawn()
	var physics_frames_before: int = Engine.get_physics_frames()
	var started := Time.get_ticks_usec()
	var samples: Array[Dictionary] = []
	var previous_tick := tick_before
	var previous_frame_usec := started
	tap(KEY_P)
	check(not runtime.paused,"ordinary P starts the Workshop scheduler")
	while Time.get_ticks_usec() - started < 6000000 and not runtime.failed:
		await process_frame
		var now := Time.get_ticks_usec()
		var state: Dictionary = runtime.observation(false)
		if runtime.tick != previous_tick:
			samples.append({"tick":runtime.tick,"wall_usec":now-started,"frame_ms":(now-previous_frame_usec)/1000.0,
				"native_ms":state.native_ms,"rapier_ms":state.physics_ms,"coupled_ms":state.step_ms,
				"last_completed_crop_ms":state.crop_ms,"position":state.position,"velocity":state.velocity})
			previous_tick = runtime.tick
		previous_frame_usec = now
	var seconds := (Time.get_ticks_usec()-started)/1000000.0
	tap(KEY_P)
	check(runtime.paused and not runtime.failed,"ordinary P pauses without an interval failure")
	var completed: int = runtime.tick-tick_before
	var native_completed: int = int(runtime.world.get_tick_index())-native_before
	var physics_completed: int = runtime.bridge.manual_step_count()-physics_before
	check(completed > 0 and completed == native_completed and completed == physics_completed,"actual semantic, native and Rapier counts agree")
	check(is_equal_approx(runtime.bridge.fixed_delta(),1.0/60.0),"Slow quarter changes execution cadence while actual physical timestep remains1/60")
	var state: Dictionary = runtime.observation()
	check(Vector2(state.position).is_finite() and Vector2(state.velocity).is_finite(),"actual final physical state is finite")
	var final_water: Dictionary = Settings.applied(runtime.world)
	check(str(initial_water.wave.water_quantity) == str(final_water.wave.water_quantity),"native Water remains conserved")
	var drawn: int = Engine.get_frames_drawn()-frames_before
	check(drawn > 0,"actual draw counter advances")
	await process_frame
	await RenderingServer.frame_post_draw
	if output.is_empty(): output = ProjectSettings.globalize_path("user://owner-cadence")
	DirAccess.make_dir_recursive_absolute(output)
	var screenshot := output.path_join("workshop-cadence.png")
	var picture := root.get_texture().get_image()
	check(not picture.is_empty() and picture.save_png(screenshot) == OK,"actual completed Workshop framebuffer is retained")
	var result := {"profile":profile,"profile_name":Settings.Shared.WATER_PROFILES[profile][0],"workers":workers,"slow_quarter":slow,
		"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),
		"observer_sha256":FileAccess.get_sha256("res://tests/pixeltanks/observe_owner_workshop_cadence.gd"),
		"actual_initial":initial_water,"actual_final":final_water,"prepared_state":prepared,"final_state":state,
		"preparation":"180 neutral then180 drive1.0 actual coupled turns; measurement neutral for6 wall seconds",
		"elapsed_seconds":seconds,"coupled_completed":completed,"native_completed":native_completed,"rapier_completed":physics_completed,
		"achieved_coupled_hz":completed/seconds,"actual_fixed_delta":runtime.bridge.fixed_delta(),
		"actual_draws":drawn,"achieved_draws_per_second":drawn/seconds,"physics_frames":Engine.get_physics_frames()-physics_frames_before,
		"physical_seconds_advanced":completed*runtime.bridge.fixed_delta(),"sampled_frames":samples,"screenshot":screenshot,
		"measurement_scope":"Production scheduler, actual native/Rapier counts and actual frame counter. Stage times sampled once per observed changed tick; crop is last completed crop, not a per-step cost. No hardware FPS acceptance threshold.",
		"physical_acceptance":false,"pressureflow_redevelopment":false}
	workshop._canvas.texture = null
	runtime.close()
	finish(result)

func finish(result: Dictionary) -> void:
	result.merge({"ok":failures.is_empty(),"checks":checks,"failures":failures})
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		var file := FileAccess.open(output.path_join("workshop-cadence.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(result,"\t",true,true)); file.close()
	print("OWNER_WORKSHOP_CADENCE ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,"failures":failures,
		"coupled_hz":result.get("achieved_coupled_hz",0.0),"draws_per_second":result.get("achieved_draws_per_second",0.0),"output":output}))
	quit(0 if failures.is_empty() else 1)
