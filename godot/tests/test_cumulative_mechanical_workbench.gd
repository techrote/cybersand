extends SceneTree

# Actual ordinary Main, worker thread, native World and selected Rapier owner.
const Setup = preload("res://scripts/workbench_setup.gd")
const DistrictCatalogue = preload("res://tests/district_catalogue.gd")
const Scenarios = preload("res://scripts/workbench_mechanical_scenarios.gd")
const Main = preload("res://scripts/main.gd")
# What the engine itself says may break loose: anything hard that stays put, but for what grows and what copies.
var COHERENT_STRUCTURAL_MATERIALS: Array = Array(CyberNativeCellWorld.structural_materials())
var checks: int = 0
var failures: Array[String] = []
var host: Control
var bench: Control
var controller: Node
var records: Array[Dictionary] = []
var captures: Array[Dictionary] = []

func _initialize() -> void:
	ProjectSettings.set_setting("cybersand/native_worker_threads",1)
	run.call_deferred()

func gallery_requested() -> bool:
	return "--cumulative-scenes" in OS.get_cmdline_user_args()

func check(value: bool, label: String) -> bool:
	checks += 1
	if not value:
		failures.append(label)
		push_error("CUMULATIVE_MECHANICAL_WORKBENCH " + label)
	return value

func until(predicate: Callable, label: String, timeout_ms: int = 60000) -> bool:
	var started: int = Time.get_ticks_msec()
	var deadline: int = started+timeout_ms
	# A graphical frame already in flight can both install the start and cross
	# the deadline. Observe its result before deciding whether to wait again.
	var frames := 0
	while true:
		if predicate.call(): return true
		if Time.get_ticks_msec() >= deadline: break
		await process_frame
		frames += 1
	if host != null and is_instance_valid(host):
		print("CMR_TIMEOUT ",JSON.stringify({"label":label,"message":bench.message if bench != null else "",
			"elapsed_msec":Time.get_ticks_msec()-started,"awaited_frames":frames,
			"applied":bench != null and not bench.applied.is_empty(),"busy":bench != null and bench.busy(),
			"pending_apply":not host.pending_microscenario_apply.is_empty(),
			"tick":host.latest_snapshot.tick_index if host.latest_snapshot != null else -1,
			"paint_state":host.simulation_worker.paint_state(),"step_pending":bench.step_pending if bench != null else false,
			"step_requested":bench.step_requested if bench != null else false,
			"controller_pending":controller._enable_pending if controller != null else false,
			"last_action":controller.last_action if controller != null else {},"native_owner":host.simulation_worker.workbench_mechanical_status()}))
	else:
		var children: Array[String] = []
		for child: Node in root.get_children(): children.append(str(child.name))
		print("CMR_STARTUP_TIMEOUT ",JSON.stringify({"label":label,"elapsed_msec":Time.get_ticks_msec()-started,
			"process_frames":Engine.get_process_frames(),"feature":get_meta("cybersand_feature",""),
			"scene_path":current_scene.scene_file_path if current_scene != null else "",
			"scene_ready":current_scene.is_node_ready() if current_scene != null else false,"root_children":children}))
	return check(false,label)

func installed() -> bool:
	return host != null and is_instance_valid(host) and host.shared_workbench != null \
		and not host.shared_workbench.applied.is_empty() and host.pending_microscenario_apply.is_empty() \
		and not host.shared_workbench.busy()

func actual_count(frame: Dictionary, material_id: int) -> int:
	var result: int = int(frame.world_material_counts[material_id])
	for shard: Dictionary in frame.get("shards",[]):
		if shard.get("owns_inventory",false):
			for value: int in shard.get("materials",PackedByteArray()):
				if value == material_id: result += 1
	return result

func capture(label: String, viewport: Viewport = null) -> void:
	var directory: String = OS.get_environment("CYBERSAND_CUMULATIVE_CAPTURE")
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(directory)
	var rendered: Image = (root if viewport == null else viewport).get_texture().get_image()
	var path: String = directory.path_join(label+".png")
	var ok: bool = rendered != null and rendered.save_png(path) == OK
	check(ok,"actual graphical Workbench capture " + label)
	captures.append({"path":path,"width":rendered.get_width() if rendered != null else 0,
		"height":rendered.get_height() if rendered != null else 0,"saved":ok,"specimen":label})

func capture_controls() -> void:
	controller.open_panel()
	controller.select_first()
	controller._diagnostics.button_pressed = true
	controller._refresh_controls()
	for _frame: int in 3: await process_frame
	await capture("cumulative-mechanical-controls",controller._panel)
	var scroll: ScrollContainer = controller._panel.get_child(0).get_child(0)
	scroll.ensure_control_visible(controller._inspector)
	for _frame: int in 3: await process_frame
	await capture("cumulative-mechanical-inspector",controller._panel)
	controller._panel.hide()

func paint_point(cell: Vector2i, material: int) -> bool:
	# Admission may finish before the joined worker has acknowledged the new
	# material revision in its authoring context. Observe the real frontier;
	# a frame delay would neither prove it nor protect slower platforms.
	if not await until(func() -> bool:
		var state: Dictionary = host.simulation_worker.paint_state()
		var world: Object = host.simulation_worker._world
		return host.latest_snapshot != null and bool(state.get("paused",false)) \
			and int(state.get("generation",-1)) == int(host.latest_snapshot.physics_world_generation) \
			and int(state.get("revision",-1)) == int(world.revision) \
			and int(state.get("revision",-1)) == int(host.latest_snapshot.simulation_world_revision) \
			and int(state.get("tick",-1)) == int(host.latest_snapshot.tick_index) \
			and not bool(state.get("busy",true)) and not bool(state.get("legacy_busy",true)),
		"ordinary paint observes the acknowledged native source frontier"): return false
	var editor: Control = bench.paint_editor
	var before: int = editor.completed_actions
	editor.select_tool("Brush")
	editor.select_material(material)
	bench._brush.value = 0
	var area: Rect2 = host.view_content_rect()
	var local: Vector2 = area.position+(Vector2(cell)+Vector2(0.5,0.5)-host.presentation_camera_origin())*area.size/Vector2(host.current_view_size)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = local
	bench._world_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = local
	bench._world_input(release)
	if not await until(func() -> bool: return not editor.busy() and editor.completed_actions > before,
		"ordinary PAINT receipt completes during mechanical custody"): return false
	return check(editor.last_receipt.get("status") == "completed","ordinary paint uses completed native receipt")

func run() -> void:
	root.size = Vector2i(1920,1080)
	var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
	var policy: PackedInt32Array = bridge.default_liquid_policy()
	for row: Dictionary in Scenarios.SCENES:
		var recipe: Dictionary = Scenarios.create(row.id,policy)
		check(Setup.validate(recipe).is_empty(),"ordinary scenario validates " + row.id)
		check(recipe.actors.is_empty() and recipe.edits.size() < Setup.MAX_RUNS,"scenario preserves actor-free and rectangle limits " + row.id)
	set_meta("cybersand_feature","shared_workbench")
	set_meta(Main.PLAYABLE_RECOVERY_META,{"workbench":Scenarios.create("authoring",policy),
		"workbench_water_options":{"workbench_worker_threads":1,"workbench_wave_flow":false}})
	if not check(change_scene_to_file("res://main.tscn") == OK,"actual ordinary scene opens"): finish();return
	if not await until(func() -> bool: return current_scene != null and current_scene.get("shared_workbench") != null,
		"actual Main initializes"): finish();return
	host = current_scene
	bench = host.shared_workbench
	if not await until(installed,"ordinary authored start installs"): finish();return
	check(host.scene_file_path == "res://main.tscn" and not host.workbench_mechanical_active(),"ordinary application keeps Structures off by default")
	var palette: PackedInt32Array = host.simulation_worker.paint_materials()
	var displayed := PackedInt32Array()
	for index: int in bench._material.item_count:
		if not bench._material.is_item_separator(index): displayed.append(bench._material.get_item_id(index))
	check(palette == DistrictCatalogue.expected_paint_palette(),"native palette is 0–317 except reserved ID 10")
	check(displayed == palette,"ordinary picker shows every native ID in order")
	host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	check(controller != null,"ordinary Workbench exposes mechanics control")
	check(bench.workspace_layout._buttons["Structures / Mechanics…"].get_parent() == bench.workspace_layout.quick_actions,
		"mechanical entry stays visible in ordinary quick controls")
	for _frame: int in 3: await process_frame
	check(controller._segments.size.y <= 48 and controller._workers.size.y <= 48,
		"mechanical settings retain ordinary single-row height")
	check(controller._segments.get_global_rect().end.y <= controller._panel.size.y \
		and controller._workers.get_global_rect().end.y <= controller._panel.size.y,
		"first-open panel exposes segment and native-worker settings without collapsed labels")
	controller._panel.hide()
	var native_identity: int = host.simulation_worker._world.get_instance_id()
	var before_tick: int = int(host.latest_snapshot.tick_index)
	var enabled: Dictionary = controller.enable()
	check(enabled.get("accepted",false) or enabled.get("pending",false),"enable admits or requests explicit native frontier preparation")
	if not await until(func() -> bool: return controller.active() or not controller.fault.is_empty() or (not controller._enable_pending and not controller.last_action.is_empty()),"mechanical owner admission completes"): finish();return
	if not check(controller.active(),"actual material owner active in ordinary application: " + controller.fault + " " + JSON.stringify(controller.last_action)): finish();return
	check(bench.workspace_layout._buttons["Structures / Mechanics…"].text == "Structures ON / Mechanics…",
		"healthy acquired owner stays visibly ON despite its eventual native replacement fence")
	check(host.simulation_worker._world.get_instance_id() == native_identity,"enable retains exactly the same native World")
	check(not host.simulation_worker._thread.is_started() and host.simulation_worker._running,"worker joins before exclusive main-thread native custody")
	check(host.simulation_worker.queue_water_driver({"enabled":false},int(host.latest_snapshot.physics_world_generation)) == 0,
		"maritime forcing cannot queue a second native command owner during the mechanical lease")
	check(int(host.simulation_worker._world.tick_index) == maxi(before_tick,1),"admission performs at most its explicit initial native interval")
	var frame: Dictionary = controller.material.frame()
	var wood: int = actual_count(frame,7)
	check(wood == 4*48*12,"ordinary authored Wood quantity survives admission")
	check(frame.shards.size() == 4,"four authored blocks become actual coherent bodies")
	records.append({"phase":"admitted","scenario":"authoring","native_instance_id":native_identity,"native_tick":frame.tick,
		"wood":wood,"body_count":frame.shards.size()})
	var history_before: int = bench.applied.edits.size()
	check(bench.toggle_pause(),"live overlap control starts ordinary Play")
	check(not bench.paint(Vector2i(68,214),0),"running Eraser explicitly refuses owned material footprint")
	check(bench.applied.edits.size() == history_before and bench.message.contains("coherent"),
		"refused live brush does not append an inaccurate authored stamp")
	check(bench.toggle_pause(),"live overlap control returns to ordinary Pause")
	await process_frame
	bench._set_view(Vector2.ZERO,Vector2i(512,512))
	await process_frame
	if not await paint_point(Vector2i(32,32),12): finish();return
	var inspected: Dictionary = controller.material.inspect(Vector2i(32,32))
	check(inspected.get("domain") == "native" and int(inspected.get("material",-1)) == 12,
		"ordinary Acid stroke reached same native World")
	check(controller._segments.item_count == 16,"ordinary control exposes every admitted segment count 1–16")
	for segments: int in range(1,17):
		controller._segments.select(segments-1)
		controller._segments.item_selected.emit(segments-1)
		check(controller.segment_count == segments,"ordinary segment selection binds exact count " + str(segments))
		var tick: int = int(host.simulation_worker._world.tick_index)
		var solver_steps: int = controller.completed_segments
		check(bench.step_once(),"ordinary single-step accepts segment count " + str(segments))
		if not await until(func() -> bool: return not bench.step_pending,"single native interval acknowledgement " + str(segments)): finish();return
		check(int(host.simulation_worker._world.tick_index) == tick+1,"segmentation advances native exactly once " + str(segments))
		check(controller.completed_segments == solver_steps+segments,"mechanical segment count remains distinct " + str(segments))
	check(actual_count(controller.material.frame(),7) == wood,"movement preserves Wood accounting")
	controller.select_first()
	check(controller.selected_id > 0,"ordinary body inspection selects admitted identity")
	var split: Dictionary = controller.action("split")
	check(split.get("accepted",false),"ordinary structural split runs actual material owner")
	check(actual_count(controller.material.frame(),7) < wood,"split records actual authored material removal")
	check(controller.material.frame().shards.size() >= 5,"detached fragments remain in admitted roster")
	check(not controller.capture().get("accepted",false),"unsupported native-material capture refuses explicitly")
	check(not bench.request_flatten().get("ok",false),"Flatten cannot silently discard coherent inventory")
	bench._name.text = "cumulative-mechanical-app-witness"
	check(bench.save_setup(),"supported authored start remains saveable")
	check(bench.message.contains("Authored start only"),"Save explains unsupported evolved mechanical continuation")
	var saved: Dictionary = Setup.read_named(bench._name.text)
	check(saved.get("setup",{}).get("extent",[]) == [512,512],"saved ordinary start remains reopenable")
	await capture("cumulative-mechanical-authoring")
	var step_before: int = int(host.simulation_worker._world.tick_index)
	check(bench.toggle_pause(),"ordinary Play resumes integrated timeline")
	if not await until(func() -> bool: return int(host.simulation_worker._world.tick_index) >= step_before+12,
		"ordinary running native-mechanical intervals complete"): finish();return
	check(bench.toggle_pause(),"ordinary Pause stops integrated timeline")
	var held_tick: int = int(host.simulation_worker._world.tick_index)
	for _index: int in range(4): await physics_frame
	check(int(host.simulation_worker._world.tick_index) == held_tick,"paused callback does not duplicate native time")
	await capture("cumulative-mechanical-fragments")
	if "--cumulative-controls" in OS.get_cmdline_user_args(): await capture_controls()
	var old_host: WeakRef = weakref(host)
	var old_world: WeakRef = weakref(host.simulation_worker._world)
	var retired_controller: WeakRef = weakref(controller)
	check(bench.restore_start(),"ordinary Restore start requests explicit replacement")
	host = null;bench = null;controller = null
	if not await until(func() -> bool: return old_host.get_ref() == null and current_scene != null,
		"old ordinary scene retires after replacement"): finish();return
	host = current_scene;bench = host.shared_workbench
	if not await until(installed,"fresh authored World installs after mechanical retirement"): finish();return
	check(old_world.get_ref() == null and retired_controller.get_ref() == null,"old native World and material controller release")
	check(not host.workbench_mechanical_active(),"replacement restores Structures-off default")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"mechanical owner lease retires before fresh ordinary session")
	check(host.simulation_worker._thread.is_started(),"replacement restores ordinary native worker")
	check(host.workbench_water_options.get("workbench_wave_flow",true) == false,"replacement retains accepted Water construction context")
	host.open_workbench_mechanics()
	controller = host.workbench_mechanics
	controller._panel.hide()
	var again: Dictionary = controller.enable()
	check(again.get("accepted",false) or again.get("pending",false),"replacement World supports a second mechanical admission")
	if not await until(func() -> bool: return controller.active() or not controller.fault.is_empty(),
		"second ordinary mechanical owner becomes active"): finish();return
	check(controller.active(),"second actual material owner is active")
	if gallery_requested():
		if not await gallery_campaign(): finish();return
	var menu_world: WeakRef = weakref(host.simulation_worker._world)
	var navigation: Node = root.get_node("FeatureNavigation")
	navigation.return_to_launcher()
	check(bench.workspace_layout.exit_dialog.visible,"ordinary active-mechanics exit requires existing confirmation")
	bench.workspace_layout.exit_dialog.hide()
	bench.workspace_layout._confirm_launcher_exit()
	host = null;bench = null;controller = null
	if not await until(func() -> bool: return current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn",
		"confirmed ordinary active-mechanics exit completes"): finish();return
	for _index: int in range(6): await process_frame
	check(menu_world.get_ref() == null,"confirmed active-mechanics exit releases native World")
	check(current_scene != null and current_scene.scene_file_path == "res://feature_launcher.tscn","actual launcher receives control")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"menu retains no mechanical owner")
	finish()

func gallery_campaign() -> bool:
	var expected: Dictionary = {"timber-acid":1,"fire-water":2,"granular":8,"living-edge":2,"mixed-large":12}
	for row: Dictionary in Scenarios.SCENES:
		if row.id == "authoring": continue
		var retired: WeakRef = weakref(host)
		if not check(controller.load_scene(row.id),"ordinary gallery loads " + row.id): return false
		host = null;bench = null;controller = null
		if not await until(func() -> bool: return retired.get_ref() == null and current_scene != null,
			"gallery replaces prior owner " + row.id): return false
		host = current_scene;bench = host.shared_workbench
		if not await until(installed,"gallery native start installs " + row.id): return false
		host.open_workbench_mechanics()
		controller = host.workbench_mechanics
		controller._panel.hide()
		var admission: Dictionary = controller.enable()
		if not check(admission.get("accepted",false) or admission.get("pending",false),"gallery requests admission " + row.id): return false
		if not await until(func() -> bool: return controller.active() or not controller.fault.is_empty() \
				or (not controller._enable_pending and not controller.last_action.is_empty()),
			"gallery ownership handoff completes " + row.id): return false
		if not check(controller.active(),"gallery actual owner active " + row.id + ": " + controller.fault): return false
		var initial: Dictionary = controller.material.frame()
		var first_tick: int = int(host.simulation_worker._world.tick_index)
		var samples: Array[int] = []
		var start_usec: int = Time.get_ticks_usec()
		controller.segment_count = 4
		for index: int in range(120):
			if not check(bench.step_once(),"gallery ordinary step " + row.id + ":" + str(index)): return false
			if not await until(func() -> bool: return not bench.step_pending or not controller.active(),
				"gallery completed interval " + row.id): return false
			if not check(controller.active(),"gallery continued ownership " + row.id + ": " + controller.fault): return false
			samples.append(int(controller.last_interval.get("public_turn_usec",0)))
		var elapsed: int = Time.get_ticks_usec()-start_usec
		var frame: Dictionary = controller.material.frame()
		check(int(frame.tick) == first_tick+120,"gallery native time exact " + row.id)
		check(controller.completed_segments == 480,"gallery mechanical segment count exact " + row.id)
		var ledger: Dictionary = frame.accounting
		var expected_wood: int = actual_count(initial,7)+int(ledger.world_tick_delta[7]) \
			+int(ledger.created[7])-int(ledger.destroyed[7])-int(ledger.expired[7]) \
			+int(ledger.authored_created[7])-int(ledger.authored_destroyed[7])
		check(actual_count(frame,7) == expected_wood,"gallery native/coherent Wood ledger reconciles " + row.id)
		if row.id == "timber-acid":
			check(frame.shards.size() > initial.shards.size() and int(ledger.destroyed[7]) > 0 \
				and int(ledger.world_tick_delta[7]) < 0,"Acid severs rooted timber and continues corrosion after admission")
		elif row.id == "fire-water":
			check(int(ledger.external_ignitions) > 0,"actual native Lava ignites detached Wood in ordinary scene")
		elif row.id == "granular":
			check(actual_count(frame,2) == actual_count(initial,2),"granular contact preserves Sand inventory")
		elif row.id == "living-edge":
			check(actual_count(frame,167) > actual_count(initial,167) and actual_count(frame,190) > actual_count(initial,190),
				"native Oak and Fern grow beside moving coherent matter")
		var structural_valid: bool = true
		var living_owned: int = 0
		var new_wood_state_255: int = 0
		var initial_ids: Array = []
		for shard: Dictionary in initial.shards: initial_ids.append(int(shard.id))
		for shard: Dictionary in frame.shards:
			for cell: int in range(shard.materials.size()):
				var identity: int = int(shard.materials[cell])
				if identity >= 167 and identity <= 197: living_owned += 1
				if int(shard.roles[cell]) != 1: continue
				structural_valid = structural_valid and identity in COHERENT_STRUCTURAL_MATERIALS
				if int(shard.id) not in initial_ids and identity == 7 and int(shard.states_a[cell]) == 255:
					new_wood_state_255 += 1
		check(structural_valid and living_owned == 0,"coherent catalogue refuses living biological identities " + row.id)
		var peak_bodies: int = maxi(initial.get("shards",[]).size(),frame.get("shards",[]).size())
		check(peak_bodies >= int(expected[row.id]),"gallery admits intended structural population " + row.id)
		samples.sort()
		records.append({"phase":"ordinary_gallery","scenario":row.id,"native_intervals":120,"mechanical_segments":480,
			"elapsed_usec":elapsed,"initial_bodies":initial.get("shards",[]).size(),"final_bodies":frame.get("shards",[]).size(),
			"initial_wood":actual_count(initial,7),"final_wood":actual_count(frame,7),
			"coherent_structural_catalogue_valid":structural_valid,"living_ids_owned":living_owned,
			"new_coherent_wood_state_a_255":new_wood_state_255,
			"public_turn_usec":{"p50":samples[59],"p95":samples[113],"p99":samples[118],"worst":samples[119]},
			"accounting":frame.get("accounting",{})})
		bench.set_camera(2)
		await process_frame
		await capture("cumulative-"+row.id)
		if row.id == "timber-acid":
			await capture_controls()
	return true

func finish() -> void:
	if host != null and is_instance_valid(host):
		host.queue_free()
		host = null
	for _index: int in range(4): await process_frame
	print("CUMULATIVE_MECHANICAL_WORKBENCH ",JSON.stringify({"ok":failures.is_empty(),"checks":checks,
		"failures":failures,"records":records,"captures":captures,"display":DisplayServer.get_name(),
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+
		("cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"))}))
	quit(0 if failures.is_empty() else 1)
