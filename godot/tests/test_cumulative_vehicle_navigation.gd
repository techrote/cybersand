extends SceneTree

# One ordinary application process, both recovered vehicle consumers. This is
# an application regression, not a second vehicle host or an alternate World.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
const Config = preload("res://scripts/pixelboats_config.gd")
const Voyage = preload("res://scripts/pixelboats_persistence.gd")

class RefusingLauncher extends "res://scripts/feature_launcher.gd":
	var requests := 0
	func _request_scene_change(_scene: String) -> Error:
		requests += 1
		return ERR_CANT_CREATE

var checks := 0
var failures: Array[String] = []
var phases: Array[Dictionary] = []
var captures: Array[String] = []
var output := ""
var host: Control
var bench: Control
var began_usec := 0
var native_sha256 := ""

func _initialize() -> void:
	began_usec = Time.get_ticks_usec()
	output = OS.get_environment("CYBERSAND_COUPLED_VEHICLES_OUTPUT")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"
	native_sha256 = FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary)
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		push_error("CUMULATIVE_VEHICLES: "+label)
	return ok

func until(predicate: Callable, label: String) -> bool:
	var deadline := Time.get_ticks_msec()+Watchdogs.milliseconds("operation_seconds")
	var next_report := Time.get_ticks_msec()+10000
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		if is_instance_valid(host) and host.simulation_worker.has_failed(): break
		if Time.get_ticks_msec() >= next_report:
			print("CUMULATIVE_VEHICLES_WAIT ",label," ",str(bench.message if is_instance_valid(bench) else "opening"))
			next_report += 10000
		await process_frame
	return check(false,label+" / "+str(bench.message if is_instance_valid(bench) else "no Workbench"))

func frames(count: int) -> void:
	for _i: int in range(count): await process_frame

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func button(node: Node, caption: String) -> Button:
	if node is Button and node.text.contains(caption): return node
	for child: Node in node.get_children():
		var found := button(child,caption)
		if found != null: return found
	return null

func is_launcher() -> bool:
	return current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn"

func boat_ready() -> bool:
	return is_instance_valid(bench) and not bench.applied.is_empty() \
		and host.pending_microscenario_apply.is_empty() and not bench.busy() and not bench.pixelboats.pending()

func native_tick() -> int:
	return int(host.latest_snapshot.tick_index) if is_instance_valid(host) and host.latest_snapshot != null else -1

func physical_tick() -> int:
	return int(host.physical_actor_session.tick) if is_instance_valid(host) and host.physical_actor_session != null else -1

func capture(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if not check(not image.is_empty(),label+": actual application framebuffer"): return
	var path := output.path_join(label+".png")
	if check(image.save_png(path) == OK,label+": framebuffer saved"): captures.append(path)

func refusal_controls() -> void:
	var menu := RefusingLauncher.new()
	root.add_child(menu)
	current_scene = menu
	var previous := {"cybersand_feature":"retained-selection","cybersand_pixelboats_start":"flotation", "cybersand_pixelboats_start_model":"retained-model"}
	for name: String in previous: set_meta(name,previous[name])
	check(menu.scene_for_feature("pixeltanks") == "res://pixeltanks.tscn","mature tanks have an ordinary feature route")
	check(menu.scene_for_feature("pixelboats:missing").is_empty(),"unknown expedition cannot fall through to an unrelated scene")
	for destination: String in ["pixelboats","pixeltanks","shared_workbench"]:
		check(not menu.launch(destination),destination+": failed scene admission returned")
		for name: String in previous: check(get_meta(name) == previous[name],destination+": metadata rollback "+name)
		check(not menu._launch_pending and menu._launch_status.visible,destination+": retry remains visible")
	check(menu.requests == 3,"exactly one scene-change attempt per explicit vehicle selection")
	for name: String in previous: remove_meta(name)
	current_scene = null
	menu.queue_free()
	await frames(2)

func tank_session() -> bool:
	var entry := button(current_scene,"PixelTanks —")
	if not check(entry != null and entry.is_visible_in_tree(),"ordinary launcher exposes tank entry"): return false
	entry.pressed.emit()
	if not await until(func() -> bool: return current_scene != null and current_scene.scene_file_path == "res://pixeltanks.tscn","ordinary tank scene enters"): return false
	var workshop: Control = current_scene
	var runtime: Node = workshop.runtime
	if not check(workshop._mechanogenesis and runtime.active() and not runtime.failed,"launcher selects mature Mechanogenesis native and Rapier runtime"): return false
	check(runtime.config.extent == Vector2i(8192,1024) and runtime.config.architecture == "raycast_virtual","original Expedition and virtual-track architecture retained")
	check(runtime.world != null and runtime.world.is_class("CyberNativeCellWorld"),"tank has one authoritative native World")
	var retired_world: WeakRef = weakref(runtime.world)
	for index: int in range(120):
		runtime.step({"brake":true},true)
		if index % 20 == 0: await process_frame
	if not check(not runtime.failed,"tank settles on real Expedition terrain"): return false
	var before: Dictionary = runtime.observation()
	var start := Time.get_ticks_usec()
	root.gui_release_focus()
	if not check(root.has_focus(),"actual graphical application has input focus before tank drive"): return false
	key(KEY_P,true); key(KEY_P,false)
	if not await until(func() -> bool: return not workshop._rearm,"ordinary neutral input rearms tank controls"): return false
	before = runtime.observation()
	start = Time.get_ticks_usec()
	key(KEY_D,true)
	if not await until(func() -> bool: return runtime.tick >= int(before.tick)+90 or runtime.failed,"ordinary tank drive advances simulation"): return false
	key(KEY_D,false)
	key(KEY_P,true); key(KEY_P,false)
	await frames(2)
	var after: Dictionary = runtime.observation()
	check(runtime.paused and not runtime.failed,"tank drive pauses without a native or mechanical fault")
	check(int(after.native_tick) > int(before.native_tick) and int(after.tick) == int(after.native_tick),"tank native progression is recorded separately from presentation")
	check(Vector2(after.position).x > Vector2(before.position).x+2.0,"ordinary D input translates the physical tracked vehicle")
	phases.append({"phase":"tank-expedition-drive","native_steps":int(after.native_tick)-int(before.native_tick),
		"semantic_steps":int(after.tick)-int(before.tick),"elapsed_usec":Time.get_ticks_usec()-start,
		"render_fps":Engine.get_frames_per_second(),"before":before.position,"after":after.position,
		"native_ms":after.native_ms,"physics_ms":after.physics_ms,"step_ms":after.step_ms})
	await capture("01-tank-expedition")
	key(KEY_F2,true); key(KEY_F2,false)
	if not await until(is_launcher,"tank F2 returns to ordinary launcher"): return false
	check(retired_world.get_ref() == null,"tank navigation retires its native World before boat entry")
	check(not is_instance_valid(runtime) or runtime.world == null,"tank runtime is retired")
	check(not has_meta("cybersand_feature"),"tank navigation clears its selected feature")
	return true

func water_access(label: String) -> void:
	await frames(4)
	var viewport := root.get_visible_rect()
	var water: Button = bench.workspace_layout._buttons.get("Water Lab…")
	var boating: Button = bench.workspace_layout._buttons.get("Boating…")
	check(water != null and water.is_visible_in_tree() and viewport.encloses(water.get_global_rect()),label+": Water Lab remains visible inside the viewport")
	check(boating != null and boating.is_visible_in_tree(),label+": vessel/environment selection remains reachable")
	check(bench._performance.is_visible_in_tree() and viewport.encloses(bench._performance.get_global_rect()),label+": cumulative performance HUD remains visible")
	check(bench._performance.get_visible_line_count() >= bench._performance.get_line_count(),label+": cumulative performance counters are not clipped")
	check(bench._performance.text.contains("FPS") and bench._performance.text.contains("frame") and bench._performance.text.contains("native-phased"),label+": FPS, frame time and native cost remain distinct")
	var tick := native_tick()
	var generation: int = host.last_uploaded_world_generation
	var accepted: Dictionary = host.microscenario_liquid_setup.duplicate(true)
	bench.pixelboats.open_water_lab()
	await frames(3)
	check(bench.water_lab.window.visible,label+": boating Water Lab opens the existing controls")
	check(native_tick() == tick and host.last_uploaded_world_generation == generation and host.microscenario_liquid_setup == accepted,label+": opening settings does not mutate the paused native World")
	check(bench.water_spray._profile_picker.item_count == 14,label+": all historical Water profiles plus Wave Hybrid and its smooth-drain profile remain available")
	bench.water_lab.window.hide()
	await frames(2)

func boat_phase(label: String, ticks: int) -> bool:
	var native_begin := native_tick()
	var physics_begin := physical_tick()
	var start := Time.get_ticks_usec()
	var before: Dictionary = bench.body_state(bench.pilot_id())
	var ok := await until(func() -> bool: return native_tick() >= native_begin+maxi(1,ticks-1) and physical_tick() >= physics_begin+ticks,label)
	var after: Dictionary = bench.body_state(bench.pilot_id())
	var observed: Dictionary = bench.actor_observation(bench.pilot_id())
	phases.append({"phase":label,"native_steps":native_tick()-native_begin,"physical_steps":physical_tick()-physics_begin,
		"elapsed_usec":Time.get_ticks_usec()-start,"render_fps":Engine.get_frames_per_second(),"frame_ms":host.frame_time_ms,
		"before":before,"after":after,"hydromechanics":observed.get("hydromechanics",{}),
		"boat":observed.get("boat",{}),"performance_hud":bench._performance.text})
	check(str(host.tower_context.get("workbench_refusal","")).is_empty(),label+": no native coupling refusal")
	check(str(observed.get("fault","")).is_empty(),label+": no physical actor fault")
	return ok

func boat_session() -> bool:
	var entry := button(current_scene,"Pixelboats —")
	if not check(entry != null,"same launcher exposes boats after tank retirement"): return false
	entry.pressed.emit()
	if not await until(func() -> bool: return current_scene != null and current_scene.scene_file_path == "res://main.tscn","boat enters cumulative Main"): return false
	host = current_scene
	bench = host.shared_workbench
	if not await until(boat_ready,"boat and Water driver installation acknowledged"): return false
	check(host.paused and bench.applied.has("pixelboats") and bench.pilot_id() > 0,"ordinary entry installs a paused, piloted boat")
	check(host.physical_actor_session.bridge.get_script() == preload("res://scripts/workbench_physics_bridge.gd"),"boat uses cumulative shared physical bridge")
	check(not host.workbench_mechanical_active(),"ordinary boat does not require an M5 or Structures lease")
	await water_access("ordinary boating view")
	root.size = Vector2i(960,640)
	await water_access("compact boating view")
	root.size = Vector2i(1280,720)
	if not check(bench.pixelboats.load_scene("flotation",{},Vector2i(768,512)),"original flotation basin loads"): return false
	if not await until(boat_ready,"flotation native World accepted"): return false
	var driver_generation: int = host.tower_context.get("water_driver",{}).get("world_generation",-1)
	check(host.simulation_worker.queue_water_driver({"enabled":false},driver_generation-1) == 0,"retired-generation Water driver command is refused")
	root.gui_release_focus()
	check(bench.toggle_pause(),"ordinary Play starts boating")
	if not await boat_phase("boat-flotation",180): return false
	var hydro: Dictionary = bench.actor_observation(bench.pilot_id()).get("hydromechanics",{})
	check(float(hydro.get("wet_area",0.0)) > 0.0 and Vector2(hydro.get("buoyancy_impulse",Vector2.ZERO)).y < 0.0,"native Water immersion supplies upward buoyancy")
	var before: Dictionary = bench.body_state(bench.pilot_id())
	key(KEY_W,true)
	if not await boat_phase("boat-ordinary-throttle",72): return false
	key(KEY_W,false)
	var after: Dictionary = bench.body_state(bench.pilot_id())
	check(Vector2(after.position).x > Vector2(before.position).x+1.0,"ordinary W input propels the actual hull through Water")
	check(bench.toggle_pause(),"ordinary Pause freezes boat and Water owners")
	await until(boat_ready,"paused boat owner settled")
	await capture("02-boat-water-coupling")
	var path := "user://cumulative-vehicle-navigation-"+str(OS.get_process_id())+".cyboat"
	if not check(bench.pixelboats.persistence.request_save(path),"ordinary voyage Save admitted"): return false
	if not await until(func() -> bool: return str(bench.pixelboats.persistence.last_report.get("status","")) in ["saved","failed"],"voyage capture resolves"): return false
	if not check(bench.pixelboats.persistence.last_report.get("status") == "saved","real voyage written: "+str(bench.pixelboats.persistence.last_report)): return false
	var file := FileAccess.open(path,FileAccess.READ)
	var decoded: Dictionary = Voyage.decode(file.get_buffer(file.get_length()))
	file.close()
	check(bool(decoded.get("ok",false)),"saved voyage checksum and schema validate")
	if not check(bench.pixelboats.persistence.request_open(path),"ordinary voyage Open admitted"): return false
	if not await until(boat_ready,"saved native Water and vessel restore"): return false
	check(bench.pixelboats.persistence.last_report.get("status") == "restored" and host.paused,"voyage reopens paused through existing owners")
	check(native_tick() == int(decoded.get("packet",{}).get("capsule",{}).get("completed_tick",-2)),"voyage restores actual native tick identity")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await water_access("reopened voyage")
	var worker: RefCounted = host.simulation_worker
	var layout: Node = bench.workspace_layout
	root.get_node("FeatureNavigation").return_to_launcher()
	check(layout.exit_dialog.visible,"boat F2/Menu retains cumulative deliberate-exit control")
	layout.exit_dialog.get_ok_button().pressed.emit()
	if not await until(is_launcher,"boat returns to the same launcher"): return false
	check(not worker._thread.is_started(),"boat native worker joined before returning to launcher")
	check(not has_meta("cybersand_feature") and not has_meta("cybersand_pixelboats_start"),"boat navigation leaves no stale launch metadata")
	host = null
	bench = null
	return true

func run() -> void:
	set_meta("cybersand_launch_args_consumed",true)
	root.size = Vector2i(1280,720)
	if not check(DisplayServer.get_name() != "headless","actual graphical application required for ordinary focus/input qualification"):
		finish(); return
	await refusal_controls()
	check(change_scene_to_file("res://feature_launcher.tscn") == OK,"ordinary launcher opens")
	if await until(is_launcher,"ordinary launcher ready") and await tank_session():
		await boat_session()
	for code: Key in [KEY_P,KEY_D,KEY_W,KEY_F2]: key(code,false)
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await frames(3)
	finish()

func finish() -> void:
	var result := {"checks":checks,"failures":failures,"ok":failures.is_empty(),"phases":phases,"captures":captures,
		"native_sha256":native_sha256,"wall_usec":Time.get_ticks_usec()-began_usec,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"same_ordinary_application_process":true,"owner_hardware_performance_qualified":false,
		"advanced_vehicle_operations_qualified":false}
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("cumulative-vehicle-navigation.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(result,"\t")); file.close()
	print("CUMULATIVE_VEHICLE_NAVIGATION ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
