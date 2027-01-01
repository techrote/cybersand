extends "res://tests/test_workbench_wave_render.gd"

# B/C/E cumulative witnesses. The ordinary Main, existing Workbench and actual
# native owner execute every mutation. Mouse/key events exercise the delivered
# controls. Graphical evidence is never replaced by headless success.
const Profiles = preload("res://scripts/workbench_water_spray_panel.gd")
const SceneInventory = preload("res://scripts/workbench_water_comparison_scenes.gd")
var witnesses: Dictionary = {}
var initial_defaults: Dictionary = {}

func owner_generation() -> int:
	return int(host.simulation_worker.paint_state().get("generation",-1))

func settled_editor() -> bool:
	return installed() and not bench.paint_editor.busy() and not host.simulation_worker.paint_state().busy

func read_materials(region: Rect2i) -> PackedInt32Array:
	if not await until(settled_editor,"settled native editor before independent read"): return PackedInt32Array()
	var worker: RefCounted = host.simulation_worker
	var state: Dictionary = worker.paint_state()
	var admitted: Dictionary = worker.paint_queue({"kind":"capture","region":region,
		"expected_generation":int(state.generation),"expected_revision":int(state.revision),
		"expected_tick":int(state.tick),"expected_authoring_generation":int(state.authoring_generation)})
	if not expect(admitted.get("status") == "queued","independent native capture admitted"): return PackedInt32Array()
	if not await until(func() -> bool: return worker.paint_state().receipt_ready,"independent native capture completed"):
		return PackedInt32Array()
	var result: Dictionary = worker.paint_take_result()
	if not expect(result.get("status") == "completed","capture is physical completion"): return PackedInt32Array()
	return result.get("materials",PackedInt32Array())

func key_event(viewport: Viewport, code: Key) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		viewport.push_input(event,true)
		await process_frame

func choose_menu(picker: OptionButton,index: int) -> bool:
	if not await click(picker): return false
	var popup: PopupMenu = picker.get_popup()
	if not expect(popup.visible,"actual Water choice menu visible"): return false
	# PopupMenu opens with no keyboard focus after a pointer click. The first
	# Down focuses item zero; traverse the observed focus using ordinary keys.
	for step: int in picker.item_count+1:
		if popup.get_focused_item() == index: break
		await key_event(root,KEY_DOWN)
	if not expect(popup.get_focused_item() == index,"keyboard reaches requested menu item"): return false
	await key_event(root,KEY_ENTER)
	return expect(not popup.visible and picker.selected == index,
		"ordinary keyboard selects menu item %d (selected %d, focused %d, visible %s)" %
		[index,picker.selected,popup.get_focused_item(),popup.visible])

func choose_tab(index: int) -> bool:
	var bar: TabBar = bench.water_lab.tabs.get_tab_bar()
	var point: Vector2 = bar.get_global_position()+bar.get_tab_rect(index).get_center()+Vector2(lab().position)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	return expect(bench.water_lab.tabs.current_tab == index,"mouse opens Water Lab tab "+str(index))

func type_workers(count: int) -> bool:
	var field: SpinBox = bench.water_spray._worker_threads
	var editor: LineEdit = field.get_line_edit()
	var point := editor.get_global_rect().get_center()+Vector2(lab().position)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	if not expect(editor.has_focus(),"worker field receives real pointer focus"): return false
	var old := field.value
	editor.select_all()
	for character: String in str(count):
		for down: bool in [true,false]:
			var event := InputEventKey.new()
			event.unicode = character.unicode_at(0)
			event.keycode = character.unicode_at(0)
			event.pressed = down
			editor.get_viewport().push_input(event,true)
			await process_frame
	return expect(editor.text == str(count) and field.value == old,
		"typed worker value remains uncommitted until the ordinary Apply action")

func reveal_wave_control(control: Control, label: String) -> bool:
	var scroll: ScrollContainer = bench.water_lab.tabs.get_tab_control(1)
	for step: int in 60:
		if scroll.get_global_rect().encloses(control.get_global_rect()):
			return expect(control.is_visible_in_tree(),"ordinary wheel scrolling reaches "+label)
		var point := scroll.get_global_rect().get_center()+Vector2(lab().position)
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		root.push_input(motion,true)
		for down: bool in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.global_position = point
			event.button_index = MOUSE_BUTTON_WHEEL_DOWN
			event.pressed = down
			root.push_input(event,true)
		await process_frame
	return expect(false,"ordinary scrolling could not reveal "+label)

func decorative_identity(strata: Node) -> Dictionary:
	var result := {}
	var stats: Dictionary = strata.layer_owner.stats()
	expect(stats.native_world_count == 3 and not stats.owns_play_world,"three static owners and borrowed Play")
	for plane: String in ["scripted","effects","background"]:
		var packet: Dictionary = strata.layer_owner.snapshot_layer(plane,true)
		var hashing := HashingContext.new()
		hashing.start(HashingContext.HASH_SHA256)
		hashing.update(packet.cells)
		result[plane] = {"sha256":hashing.finish().hex_encode(),
			"native_owner":str(stats.layers[plane].native_instance_id),
			"native_tick":int(stats.layers[plane].native_tick)}
		expect(int(stats.layers[plane].native_tick) == 0 and int(stats.layers[plane].rate_hz) == 0,
			"decorative owner remains static "+plane)
	return result

func paint_rectangle(area: Rect2i, material: int, label: String) -> bool:
	var cells := PackedInt32Array()
	for y: int in range(area.position.y,area.end.y):
		for x: int in range(area.position.x,area.end.x): cells.append_array(PackedInt32Array([x,y,material]))
	if not expect(bench.paint_editor.commit_cells(cells,label),"ordinary editor queues "+label): return false
	if not await until(settled_editor,"native authoring completes "+label): return false
	var receipt: Dictionary = bench.paint_editor.last_receipt.duplicate(true)
	if not expect(receipt.get("status") == "completed","completed native edit "+label): return false
	var expected := PackedInt32Array()
	expected.resize(area.get_area())
	expected.fill(material)
	if not expect(await read_materials(area) == expected,"independent exact stored readback "+label): return false
	var state: Dictionary = host.simulation_worker.paint_state()
	if not await until(func() -> bool: return host.last_uploaded_revision >= int(state.revision) \
		and host.last_uploaded_world_generation == int(state.generation),"actual edit reaches presentation "+label): return false
	if OS.get_environment("CYBERSAND_PAINT_NATIVE_SLICES") == "1":
		expect(int(receipt.get("native_slice_calls",0)) > 0,"accelerated native path actually executed "+label)
	witnesses[label] = {"receipt":receipt,"area":str(area),"material":material,
		"visible_generation":host.last_uploaded_world_generation,"visible_revision":host.last_uploaded_revision}
	return true

func control_inventory() -> bool:
	if not await open_lab(0): return false
	var spray: RefCounted = bench.water_spray
	# Existing starts retain their exact positions; Renaissance II's six
	# character scenes are required additions, not a reason to relax inventory.
	var expected_ids := ["interference","impacts","sparse","cascade","lip-006","gorge-006","reservoir-006",
		"spillway-006","floodplain-006","coast-006","river-006","cavern-006","oil-006","mountain-006","canal-006",
		"claude-922-original","wave-hybrid-eval","glug-007","stacked-007","flooding-007","shower-007","obstacles-007","vast-007"]
	var scene_ids: Array[String] = []
	var scene_labels: Array[String] = []
	for entry: Dictionary in SceneInventory.SCENES:
		scene_ids.append(str(entry.id))
		scene_labels.append(str(entry.label))
	var picker_labels: Array[String] = []
	for index: int in spray._scene_picker.item_count:
		picker_labels.append(spray._scene_picker.get_item_text(index))
	expect(spray._scene_picker.item_count == 23,"eleven selected, four legacy, authentic owner, Wave Hybrid and six character Water starts")
	expect(scene_ids == expected_ids and picker_labels == scene_labels,"all 23 ordered Water scene identities and actual picker labels match")
	expect(spray._profile_picker.item_count == 14,"all eleven original profiles plus appended raw Wave, Wave Hybrid and smooth-drain Hybrid controls")
	expect(spray._studio_solver.item_count == 7,"original law selector and advanced route retained")
	for index: int in 5:
		if not await choose_tab(index): return false
		expect(spray._wave_status.is_visible_in_tree() and spray._wave_notice.is_visible_in_tree(),
			"applied status and refusal feedback visible on every Water tab")
		var scope: Label = bench.water_lab.persistence_note
		expect(scope.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(lab().size)).encloses(scope.get_global_rect())
			and scope.text.contains("session-only") and scope.text.contains("applied material law"),
			"authored-save scope is visible without clipping on every Water tab")
		expect(button("Apply solver / tuning",lab()) != null,"Apply remains available on every Water tab")
		expect(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(Rect2(Vector2(lab().position),Vector2(lab().size))),
			"Water Lab fits 1920 by 1080")
	if not await choose_tab(1): return false
	for entry: Array in [[spray._wave_fields.workbench_wave_substeps,"Water rounds"],
		[spray._wave_fields.workbench_wave_sleep_after,"sleep controls"],
		[spray._spill_fields.workbench_wave_spill_coyote_ticks,"last spill parameter"]]:
		if not await reveal_wave_control(entry[0],str(entry[1])): return false
	await save_capture("E-wave-controls",false)
	if not await choose_tab(0): return false
	var before := owner_generation()
	var settings: Dictionary = host.workbench_water_options.duplicate(true)
	expect(not spray.stage_water_profile(-1),"invalid profile refuses")
	expect(owner_generation() == before and host.workbench_water_options == settings,
		"refused profile preserves authoritative and staged state")
	expect(spray._wave_notice.text.contains("available Water profile") and spray._wave_notice.is_visible_in_tree(),
		"profile refusal explains its reason on the originating tab")
	if not await close_lab(): return false
	root.size = Vector2i(1024,768)
	for frame: int in 4: await process_frame
	if not await open_lab(0): return false
	var compact_note: Label = bench.water_lab.persistence_note
	var compact_bounds := Rect2(Vector2.ZERO,Vector2(lab().size))
	expect(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(Rect2(Vector2(lab().position),Vector2(lab().size)))
		and compact_bounds.encloses(compact_note.get_global_rect())
		and compact_bounds.encloses(button("Apply solver / tuning",lab()).get_global_rect()),
		"compact desktop retains the complete persistence scope and real Apply action")
	var compact_scope := {"desktop":[1024,768],"window":str(lab().size),"notice":str(compact_note.get_global_rect())}
	if not await close_lab(): return false
	root.size = Vector2i(1920,1080)
	for frame: int in 4: await process_frame
	if not await open_lab(0): return false
	witnesses.E_inventory = {"tabs":5,"new_scenes":11,"legacy_scenes":4,"owner_scenes":1,"hybrid_scenes":1,
		"character_scenes":6,"total_scenes":23,"profiles":14,
		"wave_parameters":spray._wave_fields.size(),"spill_parameters":spray._spill_fields.size(),
		"requested_workers":spray._worker_threads.value,"native":native().duplicate(true),
		"persistence_scope":bench.water_lab.persistence_note.text,"compact_persistence_scope":compact_scope}
	await save_capture("E-solver-controls",false)
	return await close_lab()

func strata_water() -> bool:
	var strata: Node = bench.ensure_strata()
	if not expect(strata.load_demo("grand-reservoir-aqueduct",41010),"generate selected Strata reservoir"): return false
	if not await until(func() -> bool: return settled_editor() and strata.has_document() \
		and not strata.diagnostics().pending,"commit Strata native planes"): return false
	if not expect(strata.select_layer("play"),"authoritative Play is the editing target"): return false
	var decorative := decorative_identity(strata)
	var worker_id: int = host.simulation_worker.get_instance_id()
	if not await paint_rectangle(Rect2i(96,96,16,8),3,"B_native_water_paint"): return false
	var quantity := str(native().get("water_quantity",""))
	if not await open_lab(0): return false
	if not await choose_menu(bench.water_spray._profile_picker,6): return false
	var before := owner_generation()
	var applied: Dictionary = native().duplicate(true)
	if not await click(button("Stage Water profile",lab())): return false
	expect(owner_generation() == before and native().parameters == applied.parameters,
		"staging Fast Lip leaves actual native owner and parameters unchanged")
	expect(bench.water_spray._wave_notice.text.contains("staged"),"profile staging is visible")
	if not await type_workers(2): return false
	if not await click(button("Apply solver / tuning",lab())): return false
	if not await until(func() -> bool: return settled_editor() and owner_generation() != before,
		"profile Apply creates acknowledged retained-cell owner"): return false
	var actual: Dictionary = native().duplicate(true)
	expect(bool(actual.enabled) and int(actual.substeps) == 3 and int(actual.parameters.coast) == 256
		and int(actual.spill.launch_budget) == 1024 and int(actual.spill.parcels_capacity) == 32768,
		"Fast Lip applied values come from the real native World")
	expect(int(actual.workers_requested) == 2 and bench.water_spray._wave_status.text.contains("observed"),
		"actual requested pool count remains distinct from observed participants")
	expect(str(actual.water_quantity) == quantity,"retained profile Apply preserves exact Water quantity")
	expect(host.simulation_worker.get_instance_id() == worker_id and strata.has_document()
		and decorative_identity(strata) == decorative,"profile Apply retains worker and all decorative owners/materials")
	if not await close_lab(): return false
	if not await run_ticks(24): return false
	expect(str(native().water_quantity) == quantity,"inert Strata reservoir plus painted Water has no unexplained sink")
	expect(decorative_identity(strata) == decorative,"continued Water simulation does not advance decorative owners")
	await save_capture("B-strata-water")
	witnesses.B = {"scene":"grand-reservoir-aqueduct","seed":41010,"profile":6,
		"decorative":decorative,"native":native().duplicate(true),"water_quantity":quantity}
	return failures == 0

func comparison_confirmation() -> bool:
	if not await open_lab(0): return false
	if not await choose_menu(bench.water_spray._scene_picker,4): return false
	var before := owner_generation()
	var start: Dictionary = bench.applied.duplicate(true)
	if not await click(button("Load / reset scene",lab())): return false
	var confirmation: ConfirmationDialog = bench.water_spray._comparison_confirmation
	expect(confirmation.visible and owner_generation() == before and bench.applied == start,
		"destructive Water load waits without replacing Strata")
	if not await click(confirmation.get_cancel_button()): return false
	expect(owner_generation() == before and bench.applied == start and bench.strata.has_document(),
		"Cancel preserves existing authored World, Strata layers and configuration")
	if not await choose_menu(bench.water_spray._profile_picker,0): return false
	if not await click(button("Stage Water profile",lab())): return false
	if not await click(button("Load / reset scene",lab())): return false
	if not await click(confirmation.get_ok_button()): return false
	if not await until(func() -> bool: return settled_editor() and owner_generation() != before,"confirmed compact Water scene installed"):
		return false
	expect(not bench.strata.has_document() and not bool(native().enabled),"confirmed replacement installs requested FreeMass start")
	# The next real owner replacement deliberately invalidates an open review.
	# No mocked native state or forged generation is used.
	if not await click(button("Load / reset scene",lab())): return false
	before = owner_generation()
	if not expect(bench.restore_start(),"actual owner replacement while review is pending"): return false
	if not await until(func() -> bool: return settled_editor() and owner_generation() != before,"replacement has a new native generation"):
		return false
	var replaced := owner_generation()
	if not await click(confirmation.get_ok_button()): return false
	expect(owner_generation() == replaced and host.pending_microscenario_apply.is_empty(),
		"stale confirmation cannot replace the newer native owner")
	expect(bench.water_spray._wave_notice.text.contains("changed while confirmation")
		and bench.water_spray._wave_notice.is_visible_in_tree(),"stale review refusal is visible and actionable")
	witnesses.E_confirmation = {"cancel_preserved":true,"stale_refused":true,"native":native().duplicate(true)}
	return await close_lab()

func water_editing() -> bool:
	var generation := owner_generation()
	# Existing shelf is Wall. A real cut is followed by a real new support.
	if not await paint_rectangle(Rect2i(112,224,24,8),0,"C_native_erase"): return false
	if not await paint_rectangle(Rect2i(280,320,32,8),58,"C_native_terrain"): return false
	var unchanged := await read_materials(Rect2i(280,320,32,8))
	var history: Array = bench.paint_editor._undo_stack.duplicate(true)
	var accepted: bool = bench.paint_editor.commit_cells(PackedInt32Array([-1,320,58]),"out-of-bounds guard")
	if accepted:
		if not await until(settled_editor,"bounded invalid edit finishes refusal"): return false
	expect(await read_materials(Rect2i(280,320,32,8)) == unchanged and owner_generation() == generation,
		"out-of-bounds edit preserves native cells and owner")
	expect(bench.paint_editor._message.contains("must fit inside the canvas")
		and bench.paint_editor._undo_stack == history,
		"invalid edit refuses visibly before native mutation and history admission")
	var water := str(native().water_quantity)
	if not await run_ticks(24): return false
	expect(str(native().water_quantity) == water and bool(native().healthy),
		"edited inert Water environment keeps actual native simulation and exact quantity")
	await save_capture("C-water-editing")
	witnesses.C = {"scene":"lip-006","native":native().duplicate(true),"water_quantity":water,
		"native_slices":OS.get_environment("CYBERSAND_PAINT_NATIVE_SLICES"),
		"native_burst":OS.get_environment("CYBERSAND_PAINT_NATIVE_BURST")}
	return failures == 0

func run() -> void:
	if not expect(DisplayServer.get_name() != "headless","actual display required for cumulative Water controls"):
		quit(1)
		return
	output = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): output = ProjectSettings.globalize_path("user://mainline-feature-water")
	expect(DirAccess.make_dir_recursive_absolute(output) == OK,"evidence directory")
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1920,1080)
	if not await start_workspace(settled_editor): await finish(); return
	initial_defaults = {"native":native().duplicate(true),"requested":host.workbench_water_options.duplicate(true)}
	print("MAINLINE_FEATURE_WATER_PHASE controls")
	if not await control_inventory(): await finish(); return
	print("MAINLINE_FEATURE_WATER_PHASE strata")
	if not await strata_water(): await finish(); return
	print("MAINLINE_FEATURE_WATER_PHASE confirmation")
	if not await comparison_confirmation(): await finish(); return
	print("MAINLINE_FEATURE_WATER_PHASE editing")
	if not await water_editing(): await finish(); return
	await finish()

func finish() -> void:
	var expected := ["E_inventory","B","E_confirmation","C"]
	for name: String in expected: expect(witnesses.has(name),"required cumulative witness completed "+name)
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"schema":"mainline-feature-water-v1","source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"tree":OS.get_environment("CYBERSAND_SOURCE_TREE"),"godot":Engine.get_version_info().string,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary),
		"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"assertions":assertions,"failures":failures,"witnesses":witnesses,"initial_defaults":initial_defaults,
		"captures":captures,"scope":"actual hosted GUI and native interactions; no physical owner acceptance"}
	var file := FileAccess.open(output.path_join("mainline-feature-water.json"),FileAccess.WRITE)
	if expect(file != null,"write source-bound cumulative Water evidence"):
		result.assertions = assertions
		result.failures = failures
		file.store_string(JSON.stringify(result,"\t")+"\n")
		file.close()
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	print("MAINLINE_FEATURE_WATER ",JSON.stringify({"assertions":assertions,"failures":failures,"witnesses":witnesses.keys()}))
	quit(int(failures != 0))
