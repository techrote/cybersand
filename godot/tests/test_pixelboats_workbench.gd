extends SceneTree

# Executes the ordinary Workbench, native worker, real Rapier space, keyboard
# command path, prepared replacements and painting. Only OS focus is supplied
# in headless mode; no body state, Water sample or force response is fabricated.
const Config = preload("res://scripts/pixelboats_config.gd")
const Boat = preload("res://scripts/pixelboat_profile.gd")
const Scenes = preload("res://scripts/pixelboats_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")

class FocusHost extends "res://scripts/main.gd":
	var test_focus := true
	func _actor_window_has_focus() -> bool:
		return test_focus and (DisplayServer.get_name() == "headless" or super._actor_window_has_focus())

var host: Control
var ui: Control
var checks := 0
var failures: Array[String] = []
var phases: Array[Dictionary] = []
var screenshots: Array[Dictionary] = []
var samples: Array[Dictionary] = []
var start_usec := 0
var _sample_tick := -1
var _sampling := false
var _paint_events := 0
var output := ""
var saved_name := ""
var saved_path := ""
var max_frame_gap_usec := 0
var _previous_frame_usec := 0
var _native_sha256 := ""

func _initialize() -> void:
	start_usec = Time.get_ticks_usec()
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	_native_sha256 = FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary)
	output = OS.get_environment("CYBERSAND_PIXELBOATS_OUTPUT")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	run.call_deferred()

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if _previous_frame_usec > 0: max_frame_gap_usec = maxi(max_frame_gap_usec,now-_previous_frame_usec)
	_previous_frame_usec = now
	if _sampling and host != null and host.physical_actor_session != null and physical_tick() != _sample_tick:
		_sample_tick = physical_tick()
		var state: Dictionary = ui.body_state(1)
		var observed: Dictionary = ui.actor_observation(1)
		var hydro: Dictionary = observed.get("hydromechanics",{})
		var boat: Dictionary = observed.get("boat",{})
		samples.append({"native_tick":native_tick(),"physical_tick":physical_tick(),"elapsed_usec":now-start_usec,
			"position":state.get("position",Vector2.ZERO),"velocity":state.get("linear_velocity",Vector2.ZERO),
			"angle":state.get("rotation",0.0),"angular_velocity":state.get("angular_velocity",0.0),
			"wet_area":hydro.get("wet_area",0.0),"buoyancy":hydro.get("buoyancy_impulse",Vector2.ZERO),
			"resistance":hydro.get("resistance_impulse",Vector2.ZERO),"propulsor_wetness":boat.get("wetness",0.0),
			"throttle":boat.get("throttle",0.0),"force":boat.get("force",Vector2.ZERO),
			"driver_ticks":host.tower_context.get("water_driver",{}).get("ticks",0)})
	return false

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("PIXELBOATS: "+label)
	return ok

func native_tick() -> int:
	return int(host.latest_snapshot.tick_index) if host != null and host.latest_snapshot != null else -1

func physical_tick() -> int:
	return host.physical_actor_session.tick if host != null and host.physical_actor_session != null else -1

func installed() -> bool:
	return ui != null and not ui.applied.is_empty() and not ui.busy() \
		and host.pending_microscenario_apply.is_empty() and not ui.pixelboats.pending()

func until(predicate: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	var next_report := Time.get_ticks_msec()+10000
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		if host != null and host.simulation_worker != null and host.simulation_worker.has_failed(): break
		if Time.get_ticks_msec() >= next_report:
			print("PIXELBOATS_WAIT ",label," ",JSON.stringify({"native_tick":native_tick(),"physical_tick":physical_tick(),
				"status":ui.message if ui != null else "opening","error":host.microscenario_error if host != null else "",
				"driver":host.tower_context.get("water_driver",{}) if host != null else {}}))
			next_report += 10000
		await process_frame
	return check(false,label+" / "+str(ui.message if ui != null else "no Workbench")+" / "+str(host.microscenario_error if host != null else "no host"))

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func release_keys() -> void:
	for code: Key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_Q,KEY_E,KEY_SHIFT,KEY_CTRL,KEY_X,KEY_B,KEY_F,KEY_G,KEY_C,KEY_V]: key(code,false)

func phase(label: String, ticks: int) -> bool:
	var native_begin := native_tick()
	var physical_begin := physical_tick()
	var begun := Time.get_ticks_usec()
	var sample_begin := samples.size()
	var begin: Dictionary = ui.body_state(1)
	var passed := await until(func() -> bool: return native_tick() >= native_begin+maxi(1,ticks-1) \
		and physical_tick() >= physical_begin+ticks,label)
	var elapsed := Time.get_ticks_usec()-begun
	var end: Dictionary = ui.body_state(1)
	var observed: Dictionary = ui.actor_observation(1)
	var row := {"label":label,"passed":passed,"elapsed_usec":elapsed,"native_steps":native_tick()-native_begin,
		"physical_steps":physical_tick()-physical_begin,"semantic_steps_per_second":float(native_tick()-native_begin)*1000000.0/maxf(1.0,float(elapsed)),
		"render_fps":Engine.get_frames_per_second(),"frame_ms":host.frame_time_ms,"upload_ms":host.upload_time_ms,
		"memory_static_bytes":OS.get_static_memory_usage(),"begin":begin,"end":end,"observation":observed,
		"sample_begin":sample_begin,"sample_end":samples.size(),"driver":host.tower_context.get("water_driver",{}).duplicate(true)}
	phases.append(row)
	if not passed: return false
	check(Vector2(end.get("position",Vector2.INF)).is_finite() and Vector2(end.get("linear_velocity",Vector2.INF)).is_finite(),label+": finite authoritative body state")
	check(str(observed.get("fault","")).is_empty(),label+": no actor fault")
	check(str(host.tower_context.get("workbench_refusal","")).is_empty(),label+": no native coupling refusal")
	return true

func capture(label: String, surface: Viewport = null) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	var viewport: Viewport = root if surface == null else surface
	await RenderingServer.frame_post_draw
	var captured: Image = viewport.get_texture().get_image()
	if not check(not captured.is_empty() and captured.get_width()>0 and captured.get_height()>0,"rendered viewport "+label): return
	var path := output.path_join(label+".png")
	if check(captured.save_png(path)==OK,"graphical framebuffer "+label):
		screenshots.append({"path":path,"native_tick":native_tick(),"physical_tick":physical_tick(),
			"surface":"main" if surface==null else "Physics Lab window","width":captured.get_width(),"height":captured.get_height()})

func _static_contracts() -> void:
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	check(Config.MODEL in Catalog.ids() and Catalog.supports(Config.MODEL,"human"),"boat is an ordinary piloted catalogue model")
	check(Catalog.proxy_count(Config.MODEL)==10 and Catalog.part_count(Config.MODEL)==5,"compound hull and four physical equipment bodies reserve ten stable masks")
	for spec: Dictionary in Config.SCENES:
		var candidate := Scenes.create(str(spec.id),policy)
		check(Setup.validate(candidate).is_empty(),"authored scene validates: "+str(spec.id))
		check(StringName(str(candidate.actors[0].model)) in Boat.IDS and candidate.selected==1,"scene selects its real boat: "+str(spec.id))
		var recipe := Setup.rectangles(candidate)
		check(not recipe.has("error") and recipe.runs.size()/5 <= Setup.MAX_RUNS,"bounded material recipe: "+str(spec.id))
		check(Config.validate(JSON.parse_string(JSON.stringify(candidate.pixelboats))).is_empty(),"saved boating configuration round trip: "+str(spec.id))
	for spec: Dictionary in Config.SEAS:
		var profile := Config.with_sea(Config.defaults(),str(spec.id))
		check(Config.validate(profile).is_empty(),"bounded sea profile: "+str(spec.id))
	var invalid := Config.defaults()
	invalid.amplitude = 60.0
	invalid.current = -10.0
	check(not Config.validate(invalid).is_empty(),"oversized combined wave/current forcing refused")
	var invalid_actor := Scenes.create("flotation",policy)
	invalid_actor.actors[0].options["hydromechanics"] = {"density":0.02,"drag":NAN,"slam":1.0}
	check(not Setup.validate(invalid_actor).is_empty(),"non-finite hydromechanics refused before owner replacement")

func _load(scene: String, settings: Dictionary = {}) -> bool:
	release_keys()
	_sampling = false
	if not check(ui.pixelboats.load_scene(scene,settings),"request ordinary boating scene: "+scene): return false
	if not await until(installed,"prepared boat and native driver acknowledged: "+scene): return false
	check(host.paused,"authored scene starts paused: "+scene)
	check(bool(host.tower_context.get("water_spray",{}).get("settings",{}).get("enabled",false)),"boating start acknowledges physical impact spray: "+scene)
	check(ui.pilot_id()==1 and ui.pilot_slot>=0,"boat owns explicit human pilot: "+scene)
	check(host.physical_actor_session.bridge.get_script()==preload("res://scripts/workbench_physics_bridge.gd"),"ordinary shared Rapier bridge: "+scene)
	_sample_tick = -1
	_sampling = true
	await process_frame
	return true

func _flotation_and_drive() -> bool:
	if not await _load("flotation"): return false
	if not check(ui.toggle_pause(),"play calm Water"): return false
	if not await phase("calm-water settling",180): return false
	var rest: Dictionary = ui.body_state(1)
	var hydro: Dictionary = ui.actor_observation(1).get("hydromechanics",{})
	check(float(hydro.get("wet_area",0.0))>0.0 and Vector2(hydro.get("buoyancy_impulse",Vector2.ZERO)).y<0.0,"native distributed buoyancy acts on wet hull")
	check(Vector2(rest.position).y>280.0 and Vector2(rest.position).y<350.0,"boat floats in the surface region instead of falling to the floor")
	await capture("01-calm-flotation")
	var first_x := float(rest.position.x)
	key(KEY_W,true)
	if not await phase("forward throttle",72): return false
	var ordinary: Dictionary = ui.actor_observation(1).get("boat",{})
	check(float(ordinary.get("throttle",0.0))>0.5 and absf(float(ordinary.get("gravity_multiplier",0.0))-1.0)<0.02,"W supplies ordinary body-axis throttle")
	key(KEY_SPACE,true)
	key(KEY_SHIFT,true)
	if not await phase("thrust with Unweight and Brace",72): return false
	var boosted: Dictionary = ui.actor_observation(1).get("boat",{})
	check(float(boosted.get("throttle",0.0))>0.5 and float(boosted.get("gravity_multiplier",1.0))<0.5 and bool(boosted.get("brace",false)),
		"Space lowers effective weight and Shift braces while W supplies thrust")
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	key(KEY_SPACE,false)
	var forward: Dictionary = ui.body_state(1)
	check(float(forward.position.x)>first_x+1.0 and float(forward.linear_velocity.x)>0.5,"keyboard forward throttle accelerates and translates the real hull")
	if not await phase("neutral coasting",60): return false
	var coast: Dictionary = ui.body_state(1)
	check(absf(float(ui.actor_observation(1).get("boat",{}).get("throttle",99.0)))<0.01,"neutral releases the physical propulsor")
	check(float(coast.position.x)>float(forward.position.x),"neutral retains momentum while Water resists the hull")
	check(absf(float(coast.linear_velocity.x))<absf(float(forward.linear_velocity.x))+1.0,"coasting does not add forward speed")
	key(KEY_S,true)
	if not await phase("reverse and braking",180): return false
	key(KEY_S,false)
	check(float(ui.body_state(1).linear_velocity.x)<0.0,"reverse thrust overcomes coast and drives astern")
	key(KEY_W,true)
	key(KEY_CTRL,true)
	key(KEY_SHIFT,true)
	if not await phase("held thrust Pump and Brace before focus loss",24): return false
	check(bool(ui.actor_observation(1).get("boat",{}).get("pump",false)),"Pump is active before focus cancellation")
	host.test_focus = false
	if not await phase("focus-loss neutral coasting",18): return false
	var cancelled: Dictionary = ui.actor_observation(1)
	var neutral: Dictionary = cancelled.get("boat",{})
	check(cancelled.get("action",{}).is_empty() and Vector2(cancelled.get("applied_impulse",Vector2.INF)).is_zero_approx() \
		and absf(float(neutral.get("throttle",0.0)))<0.0001 and is_equal_approx(float(neutral.get("gravity_multiplier",1.0)),1.0) \
		and not bool(neutral.get("pump",false)) and not bool(neutral.get("unweight",false)) and not bool(neutral.get("brace",false)),
		"loss of window focus cancels physical propulsion and held manoeuvres while passive telemetry remains")
	key(KEY_W,false)
	key(KEY_CTRL,false)
	key(KEY_SHIFT,false)
	host.test_focus = true
	# Physical tuning goes through the same retained prepared-owner route used
	# by ordinary actor configuration. No body mass is set by this witness.
	check(ui.toggle_pause(),"pause before loading comparison")
	var mass_before := float(ui.body_state(1).mass)
	if not check(ui.pixelboats.change_feel("loaded"),"request loaded physical profile"): return false
	if not await until(installed,"loaded physical preparation acknowledged"): return false
	check(float(ui.body_state(1).mass)>mass_before*1.5,"loading reaches the real rigid body")
	check(ui.applied.pixelboats.feel=="loaded","accepted physical profile stored with authored start")
	check(ui.toggle_pause(),"resume loaded boat")
	if not await phase("loaded flotation",120): return false
	check(float(ui.body_state(1).position.y)<370.0,"loaded boat remains bounded in Water")
	await capture("02-loaded-boat")
	key(KEY_A,true)
	if not await phase("independent anticlockwise torque",18): return false
	var left: Dictionary = ui.actor_observation(1).get("boat",{})
	check(float(left.get("steering_torque",0.0))<0.0 and absf(float(left.get("throttle",99.0)))<0.01,"A rotates without commanding thrust")
	key(KEY_A,false)
	key(KEY_D,true)
	if not await phase("independent clockwise torque",18): return false
	var right: Dictionary = ui.actor_observation(1).get("boat",{})
	check(float(right.get("steering_torque",0.0))>0.0 and absf(float(right.get("throttle",99.0)))<0.01,"D rotates without commanding thrust")
	key(KEY_D,false)
	return true

func _physics_lab() -> bool:
	if not await _load("mechanical_basin"): return false
	var water_button: Button = ui.pixelboats._water_button
	var generation := int(host.last_uploaded_world_generation)
	var before_tick := native_tick()
	check(ui.pixelboats._pilot_view and water_button.is_visible_in_tree(),"Water Lab entry stays visible in the default boating view")
	check(ui.workspace_layout.collapsed and not ui.workspace_layout.shelf.visible,
		"boating view collapses the cumulative authoring shelf through its ordinary layout")
	check(ui.workspace_layout.quick_actions.is_visible_in_tree() and ui._status.is_visible_in_tree() and ui._performance.is_visible_in_tree(),
		"persistent Water controls, status and performance remain visible while piloting")
	water_button.pressed.emit()
	await process_frame
	check(ui.water_lab.window.visible and ui.water_lab.tabs.current_tab==0,"boating Water Lab button opens solver and tuning controls directly")
	check(host.paused and native_tick()==before_tick and int(host.last_uploaded_world_generation)==generation,"opening Water Lab neither advances a paused World nor replaces the owner")
	ui.water_lab.window.hide()
	var lab: RefCounted = ui.pixelboats.laboratory
	var rig: Variant = ui.pixelboats.selected_rig()
	var untouched: Dictionary = rig.pixelboat_state().parameters.duplicate(true)
	untouched.merge(rig.pixelboat_state().flood_settings,true)
	lab.open()
	await process_frame
	check(is_instance_valid(lab.window) and lab.window.visible and lab.fields.size()>=20,
		"Physics Lab exposes real vessel, constraint and flooding controls")
	var display_differences: Array[String] = []
	for key: String in lab.fields:
		if not untouched.has(key) or not is_equal_approx(float(lab.fields[key].value),float(untouched.get(key,0))):
			display_differences.append(key)
	check(display_differences.is_empty(),
		"opening Lab represents every untouched runtime default: "+str(display_differences))
	lab.apply_fields()
	check(lab._message=="Parameters applied to the selected vessel.",
		"the actual runtime accepts applying untouched Lab defaults")
	var reapplied_defaults: Dictionary = rig.pixelboat_state().parameters.duplicate(true)
	reapplied_defaults.merge(rig.pixelboat_state().flood_settings,true)
	var apply_differences: Array[String] = []
	for key: String in untouched:
		var expected: Variant = untouched[key]
		var actual: Variant = reapplied_defaults.get(key)
		var same: bool = is_equal_approx(float(actual),float(expected)) if (expected is int or expected is float) and (actual is int or actual is float) else actual==expected
		if not same: apply_differences.append(key)
	check(apply_differences.is_empty(),
		"applying untouched Lab defaults preserves every vessel and flooding setting: "+str(apply_differences))
	check(lab.preset.item_count==11,"eleven ordinary-runtime experiments are selectable")
	lab.preset.select(8)
	lab.preset.item_selected.emit(8)
	check(lab.preset_help.text.contains("Flooding Test Vessel") and lab.preset_help.text.contains("0.5"),
		"selected experiment displays its vessel and ballast preconditions")
	check(ui.pixelboats._pilot_view,"new boating world opens the compact piloting view")
	ui.pixelboats.set_pilot_view(false)
	var original_collapsed: bool = ui.workspace_layout.collapsed
	for collapsed: bool in [false,true]:
		ui.workspace_layout.set_collapsed(collapsed)
		ui.pixelboats.set_pilot_view(true)
		check(ui.workspace_layout.collapsed and ui.workspace_layout.quick_actions.is_visible_in_tree(),
			"piloting keeps ordinary actions accessible from either prior shelf state")
		ui.pixelboats.set_pilot_view(false)
		check(ui.workspace_layout.collapsed == collapsed,
			"leaving boating view restores the owner's prior shelf state")
	ui.workspace_layout.set_collapsed(false)
	check(not ui.pixelboats._pilot_view and ui._tool.is_visible_in_tree(),"authoring tools remain accessible in the same live world")
	ui.workspace_layout.set_collapsed(original_collapsed)
	ui.pixelboats.set_pilot_view(true)
	var callback_hz := Engine.physics_ticks_per_second
	var fixed_delta := float(host.physical_actor_session.bridge.fixed_delta())
	lab.set_speed(1)
	check(Engine.physics_ticks_per_second==30 and is_equal_approx(float(host.physical_actor_session.bridge.fixed_delta()),fixed_delta),
		"half speed changes callback cadence while preserving the physical integration delta")
	lab.set_speed(2)
	check(Engine.physics_ticks_per_second==15,"quarter speed uses the ordinary engine callback control")
	lab._restore_speed()
	check(Engine.physics_ticks_per_second==callback_hz,"Lab restores the pre-existing callback cadence")
	lab.fields.pump_multiplier.value = 2.8
	lab.apply_fields()
	check(is_equal_approx(float(rig.pixelboat_state().parameters.pump_multiplier),2.8),"Lab parameter editing reaches the selected runtime")
	var mass_before := float(rig.pixelboat_state().hull_mass)
	lab.preset.select(1)
	lab.start_experiment()
	check(lab.experiment_active and not host.paused,"Pump Oscillation starts the normal physical session")
	if not await phase("Lab scheduled Pump hold",150): return false
	var pumped: Dictionary = rig.pixelboat_state()
	check(bool(rig._boat_state.get("pump",false)) and float(pumped.get("gravity_multiplier",1.0))>2.5,
		"completed physical ticks deliver the scheduled Pump input and configured strength")
	check(is_equal_approx(float(pumped.hull_mass),mass_before),"scheduled Pump preserves inertial mass")
	check(ui.toggle_pause(),"pause scheduled excitation")
	await process_frame
	var held_tick := physical_tick()
	for frame: int in range(12): await process_frame
	check(physical_tick()==held_tick,"pause stops the experiment's physical clock")
	check(is_equal_approx(float(rig.pixelboat_state().gravity_multiplier),1.0),"pause releases held effective-weight force")
	check(ui.step_once(),"Lab single-step admits the ordinary Workbench step")
	if not await until(func() -> bool: return physical_tick()>held_tick and not ui.step_pending,"single physical step acknowledged"): return false
	check(physical_tick()==held_tick+1 and host.paused,"single-step completes once and leaves simulation paused")
	check(ui.toggle_pause(),"resume experiment after manual step")
	if not await phase("Lab scheduled Pump resumes",6): return false
	lab.close()
	host.test_focus = false
	if not await phase("Lab focus-loss cancellation",6): return false
	check(not lab.experiment_active and not lab.laboratory.is_running(),"application focus loss stops scheduled experiment input")
	check(is_equal_approx(float(rig.pixelboat_state().gravity_multiplier),1.0),"focus-loss experiment cancellation neutralizes effective weight")
	host.test_focus = true
	lab.open()
	lab.preset.select(5)
	var original_kick := float(rig.pixelboat_state().parameters.kick_impulse)
	lab.fields.kick_impulse.value = original_kick+7.0
	lab.start_experiment()
	if not await phase("Lab ballast redistribution",280): return false
	var redistributed: Dictionary = rig.pixelboat_state()
	check(float(redistributed.hull_mass)>mass_before+1.0 and float(redistributed.parameters.trim)<-0.8,
		"Lab ballast schedule changes actual inertial mass and longitudinal mass distribution")
	lab.refresh(host.tower_context)
	check(is_equal_approx(float(lab.fields.ballast.value),float(redistributed.parameters.ballast))
		and is_equal_approx(float(lab.fields.trim.value),float(redistributed.parameters.trim)),
		"accepted experiment ballast and trim appear in untouched parameter editors")
	check(is_equal_approx(float(lab.fields.kick_impulse.value),original_kick+7.0)
		and is_equal_approx(float(rig.pixelboat_state().parameters.kick_impulse),original_kick),
		"passive parameter refresh preserves an unapplied numeric draft without applying it")
	var pump_editor: LineEdit = lab.fields.pump_multiplier.get_line_edit()
	pump_editor.grab_focus()
	pump_editor.text = "3."
	lab.refresh(host.tower_context)
	check(pump_editor.text=="3." and is_equal_approx(float(rig.pixelboat_state().parameters.pump_multiplier),2.8),
		"focused incomplete parameter text is neither overwritten nor applied")
	pump_editor.release_focus()
	lab.fields.pump_multiplier.set_value_no_signal(float(redistributed.parameters.pump_multiplier))
	lab.stop_experiment()
	lab.refresh(host.tower_context)
	check(not lab.experiment_active and not lab.laboratory.is_running()
		and lab.status.text.to_lower().contains("stopped"),
		"Stop reports the actual stopped experiment state")
	check(is_equal_approx(float(lab.fields.ballast.value),float(redistributed.parameters.ballast))
		and is_equal_approx(float(lab.fields.trim.value),float(redistributed.parameters.trim))
		and is_equal_approx(float(lab.fields.kick_impulse.value),original_kick+7.0),
		"stopping retains current accepted settings and the unapplied draft")
	lab.apply_fields()
	if not await phase("Lab visible settings reapply",2): return false
	var reapplied: Dictionary = rig.pixelboat_state()
	check(is_equal_approx(float(reapplied.hull_mass),float(redistributed.hull_mass))
		and is_equal_approx(float(reapplied.parameters.ballast),float(redistributed.parameters.ballast))
		and is_equal_approx(float(reapplied.parameters.trim),float(redistributed.parameters.trim)),
		"applying displayed settings after an experiment cannot revert its loading")
	check(is_equal_approx(float(reapplied.parameters.kick_impulse),original_kick+7.0),
		"only explicit Apply commits the preserved draft")
	lab.refresh(host.tower_context)
	var report: Dictionary = lab._last_report
	check(int(report.get("body_count",0))==5 and int(report.get("collision_shapes",0))>=10 and int(report.get("joint_count",0))==8,
		"Lab instruments the actual five bodies, collision shapes and eight carrying joints")
	check(int(report.get("native_tick",-1))==native_tick() and int(report.get("tick",-1))==physical_tick(),
		"Lab reports independently observed native and physical clocks")
	var history: Array = lab.laboratory.snapshot().history
	check(not history.is_empty() and history.size()<=900 and history.back().has("vx") and history.back().has("mass"),
		"bounded Lab history contains actual velocity and mass samples")
	var export_path := output.path_join("physics-lab.csv") if not output.is_empty() else "user://pixelboats-lab-runtime-test.csv"
	check(lab.laboratory.export_csv(export_path),"actual Lab experiment samples export as CSV")
	var exported := FileAccess.get_file_as_string(export_path)
	check(exported.begins_with("physics_tick,native_tick,") and exported.count("\n")>=2,"CSV contains schema and measured rows")
	if output.is_empty(): DirAccess.remove_absolute(export_path)
	await capture("02b-physics-lab",lab.window)
	lab.close()
	return await _physics_lab_selection()

func _physics_lab_selection() -> bool:
	# Two real rigs exercise the independent authoring selection and pilot.
	var candidate: Dictionary = ui.applied.duplicate(true)
	var second_actor := Setup.instance(str(Boat.ID),2,Vector2(360,Scenes.waterline(Setup.extent_of(candidate))-10))
	second_actor.options["boat"] = Boat.boat_defaults()
	second_actor.options.boat.merge({"ballast":0.4,"trim":0.2,"pump_multiplier":3.1},true)
	candidate.actors.append(second_actor)
	candidate.next_id = 3
	candidate.selected = 1
	if not check(ui.apply(candidate),"prepare two actual boats for Lab ownership witness"): return false
	if not await until(installed,"two-vessel native and Rapier owners acknowledged"): return false
	if not check(ui.pilot_instance(1) and ui.select_instance(1),"first hull is selected and piloted"): return false
	if not check(ui.toggle_pause(),"settle initial loading on both real rigs"): return false
	if not await phase("Lab two-vessel initial loading",6): return false
	if not check(ui.toggle_pause(),"pause settled loading before experiment target change"): return false
	if not await until(func() -> bool: return host.latest_snapshot!=null and host.latest_snapshot.paused,"two-vessel native pause acknowledged"): return false
	var lab: RefCounted = ui.pixelboats.laboratory
	var session: Variant = host.physical_actor_session
	var first: Variant = session._rigs[session.slot_for_instance(1)]
	var second: Variant = session._rigs[session.slot_for_instance(2)]
	var first_before: Dictionary = first.pixelboat_state()
	var second_before: Dictionary = second.pixelboat_state()
	lab.open()
	lab.preset.select(0) # Real ballast scheduled at tick zero.
	lab.start_experiment()
	check(lab.experiment_active,"two-vessel experiment admitted before its first physical step")
	if not check(ui.select_instance(2) and ui.pilot_id()==1,"select second hull while first remains pilot"): return false
	lab.refresh(host.tower_context)
	check(is_equal_approx(float(lab.fields.ballast.value),0.4) and is_equal_approx(float(lab.fields.trim.value),0.2)
		and is_equal_approx(float(lab.fields.pump_multiplier.value),3.1),"open Lab editors follow the newly selected hull without applying old values")
	if not await phase("Lab selection revokes scheduled parameter target",6): return false
	check(not lab.experiment_active and not lab.laboratory.is_running(),"selection stops experiment before dispatch")
	check(first.pixelboat_state().parameters==first_before.parameters and second.pixelboat_state().parameters==second_before.parameters,
		"scheduled ballast cannot migrate to the selected second hull")
	check(is_equal_approx(float(first.pixelboat_state().hull_mass),float(first_before.hull_mass)) \
		and is_equal_approx(float(second.pixelboat_state().hull_mass),float(second_before.hull_mass)),"both actual masses unchanged after target revocation")
	check(lab._message.contains("selection changed"),"Lab explains experiment target revocation")
	lab.close()
	return true

func _waves_edit_and_save() -> bool:
	if not await _load("inlet"): return false
	ui._camera.select(2)
	ui.set_camera(2)
	await capture("03-authored-inlet")
	check(ui.toggle_pause(),"play inlet")
	if not await phase("inlet wave propagation",180): return false
	var driver: Dictionary = host.tower_context.get("water_driver",{})
	check(int(driver.get("ticks",0))>=170 and int(driver.get("changed_faces",0))>0,"wave actuator advances actual native Water faces")
	if not check(ui.pixelboats.change_sea("rough_inlet"),"request rough water while running"): return false
	if not await until(func() -> bool: return not ui.pixelboats.pending(),"live wave profile acknowledgement"): return false
	check(ui.applied.pixelboats.sea=="rough_inlet","sea profile authored only after native acknowledgement")
	check(ui.toggle_pause(),"pause native wave driver")
	var pause_serial: int = host.simulation_worker.workbench_pause_request_serial()
	# Held body samples can publish paused=true during Play. The exclusive
	# worker receipt for this request, plus Rapier suspension, is the pause gate.
	if not await until(func() -> bool: return host.latest_snapshot.paused \
		and int(host.latest_snapshot.lab_context.get("workbench_pause_ack_serial",-1))>=pause_serial \
		and host.physical_actor_session._suspended,"native and Rapier acknowledge this pause request"): return false
	var paused_tick := native_tick()
	var paused_physics := physical_tick()
	var driver_tick := int(host.tower_context.get("water_driver",{}).get("ticks",-1))
	for i: int in 12: await process_frame
	check(int(host.tower_context.get("water_driver",{}).get("ticks",-2))==driver_tick,"display frames do not advance paused forcing")
	check(native_tick()==paused_tick and physical_tick()==paused_physics,"acknowledged Pause stops both semantic owners")
	check(ui.toggle_pause(),"resume inlet for live authoring")
	ui.paint_editor.select_material(Setup.WALL)
	ui._tool.select(0)
	var edits_before: int = ui.applied.edits.size()
	if await _click_canvas(Vector2i(470,240)):
		await until(func() -> bool: return ui.applied.edits.size()>edits_before,"ordinary live brush recorded")
		check(not host.paused,"live painting keeps boat and Water playing")
	if not await phase("wave play after live edit",90): return false
	await capture("04-rough-inlet-edited")
	check(ui.toggle_pause(),"pause for authored Save")
	if not await until(func() -> bool: return ui._save_block_reason().is_empty(),"all native edit receipts settled before Save"): return false
	saved_name = "pixelboats-qualification-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	ui._name.text = saved_name
	if not check(ui.save_setup(),"save ordinary authored boat / terrain / sea settings"): return false
	saved_path = Setup._path(saved_name)
	var saved := Setup.read_named(saved_name)
	check(not saved.has("error"),"saved authored boat reads through ordinary storage")
	var before: Dictionary = ui.applied.duplicate(true)
	if not check(ui.load_setup(),"reopen ordinary authored boating start"): return false
	if not await until(installed,"reopened boat and driver acknowledged"): return false
	check(ui.applied.pixelboats==before.pixelboats and ui.applied.actors==before.actors and ui.applied.edits==before.edits,"reopen preserves authored scene, actor settings and live paint history")
	if not check(ui.pixelboats.reset_boat(),"reset boat through ordinary retained owner"): return false
	if not await until(installed,"repeated boat reset acknowledged"): return false
	check(ui.pilot_id()==1 and ui.applied.actors.size()==1,"reset preserves one human boat without duplicate owners")
	return true

func _click_canvas(cell: Vector2i) -> bool:
	var content: Rect2 = host.view_content_rect()
	var local: Vector2 = content.position+(Vector2(cell)+Vector2(0.5,0.5)-host.camera_origin.floor())*content.size/Vector2(host.current_view_size)
	if not check(content.has_point(local),"live-paint target is in the actual overview viewport"): return false
	var position: Vector2 = host.world_view.get_global_transform_with_canvas()*local
	var before := _paint_events
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.global_position = position
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		host.world_view.get_viewport().push_input(event,true)
		await process_frame
	return check(_paint_events>=before+2,"real viewport receives live brush press/release")

func _impact_and_comparison() -> bool:
	if not await _load("impacts"): return false
	var sample_begin := samples.size()
	check(ui.toggle_pause(),"play water-entry chamber")
	if not await phase("angled entry and barrel comparison",180): return false
	var peak_fall := 0.0
	var peak_resistance := 0.0
	var peak_wet := 0.0
	var first_angle := float(samples[sample_begin].angle) if samples.size()>sample_begin else 0.0
	var angle_travel := 0.0
	for row: Dictionary in samples.slice(sample_begin):
		peak_fall = maxf(peak_fall,float(row.velocity.y))
		peak_resistance = maxf(peak_resistance,-float(row.resistance.y))
		peak_wet = maxf(peak_wet,float(row.wet_area))
		angle_travel = maxf(angle_travel,absf(wrapf(float(row.angle)-first_angle,-PI,PI)))
	check(peak_fall>20.0 and peak_wet>0.0,"real airborne hull enters native Water at speed")
	check(peak_resistance>0.0,"water entry produces upward surface resistance")
	check(angle_travel>0.01,"angled entry produces free angular response")
	check(not ui.body_state(2).is_empty(),"existing reference barrel shares the Water workload")
	await capture("05-water-entry")
	for solver_id: String in ["current","inertial"]:
		var settings := Config.defaults("flotation")
		settings.solver = solver_id
		if not await _load("flotation",settings): return false
		check(not bool(host.tower_context.get("water_driver",{}).get("settings",{}).get("enabled",true)),"Wave driver stays off for "+solver_id+" comparison")
		check(ui.toggle_pause(),"run "+solver_id+" Water comparison")
		if not await phase(solver_id+" Water flotation comparison",120): return false
		check(float(ui.body_state(1).position.y)<390.0,solver_id+": boat remains in the pool")
	return true

func run() -> void:
	root.size = Vector2i(1920,1080)
	_static_contracts()
	if not failures.is_empty(): finish(); return
	set_meta("cybersand_feature","shared_workbench")
	set_meta("cybersand_pixelboats_start","inlet")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench opens"):
		ui = host.shared_workbench
		host.world_view.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton: _paint_events+=1)
		if await until(installed,"initial inlet owner and driver acknowledged"):
			check(ui._model_ids.has(Config.MODEL) and ui._roster_models.has(Config.MODEL),"boat is discoverable in ordinary Place and Pilot menus")
			check(ui._actor_panel==null and ui.art_batches==null,"boating startup leaves unrelated authoring panels lazy")
			if DisplayServer.get_name() != "headless":
				ui.pixelboats.open()
				await process_frame
				await capture("00-boating-settings")
				ui.pixelboats.close()
			if await _flotation_and_drive() and await _physics_lab() and await _waves_edit_and_save():
				await _impact_and_comparison()
	finish()

func finish() -> void:
	release_keys()
	_sampling = false
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name()=="Windows" else "libcybersand_native.linux.x86_64.so"
	var record := {"case":"PIXELBOATS-001 ordinary shared Workbench","checks":checks,"failures":failures,
		"passed":failures.is_empty(),"headless":DisplayServer.get_name()=="headless","platform":OS.get_name(),
		"godot":Engine.get_version_info(),"native_sha256":_native_sha256,
		"native_file_sha256_at_exit":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary),
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"elapsed_usec":Time.get_ticks_usec()-start_usec,
		"maximum_frame_gap_usec":max_frame_gap_usec,"phases":phases,"samples":samples,"screenshots":screenshots,
		"paint_pointer_events":_paint_events,"owner_physical_acceptance":"pending","physical_flooding":"separately qualified by native transfer, Workbench flooding and fresh-process voyage witnesses"}
	var serializable: Dictionary = Catalog._json_value(record)
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("pixelboats-workbench.json"),FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(serializable,"\t")); file.close()
	# Keep the console summary bounded; detailed per-step evidence stays in file.
	serializable.erase("samples")
	print("PIXELBOATS_WORKBENCH_RESULT ",JSON.stringify(serializable))
	if not saved_path.is_empty() and FileAccess.file_exists(saved_path): DirAccess.remove_absolute(saved_path)
	if host != null:
		host.queue_free()
		await process_frame
		await process_frame
	quit(0 if failures.is_empty() else 1)
