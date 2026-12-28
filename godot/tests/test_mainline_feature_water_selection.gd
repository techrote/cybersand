extends "res://tests/test_mainline_feature_water.gd"

# A native-only palette choice survives an acknowledged retained-cell Water
# Apply. Explicit fresh Restore/Load retains the authored selection contract.
const Setup = preload("res://scripts/workbench_setup.gd")
var selections: Dictionary = {}

func reveal_palette() -> bool:
	var workspace: Node = bench.workspace_layout
	if workspace.collapsed and not await click(workspace.collapse_button): return false
	for index: int in workspace.tabs.get_tab_count():
		var page: Control = workspace.tabs.get_tab_control(index)
		if not page.is_ancestor_of(bench._material): continue
		var bar: TabBar = workspace.tabs.get_tab_bar()
		var point: Vector2 = bar.get_global_position()+bar.get_tab_rect(index).get_center()
		for down: bool in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = point
			event.global_position = point
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			root.push_input(event,true)
			await process_frame
		workspace.shelf.ensure_control_visible(bench._material)
		await process_frame
		return expect(bench._material.is_visible_in_tree(),"ordinary native material picker is visible")
	return expect(false,"native material picker is in an ordinary workspace tab")

func choose_native_material(id: int) -> bool:
	if not await reveal_palette(): return false
	var picker: OptionButton = bench._material
	var index := picker.get_item_index(id)
	if not expect(index >= 0,"native material exists in the ordinary picker"): return false
	var point := picker.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion,true)
	# The popup covers its opener. Dispatch both edges through global Input
	# before a slow frame can turn a click into a hold over a menu item.
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.window_id = root.get_window_id()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await process_frame
	var popup := picker.get_popup()
	if not expect(popup.visible,"real native material popup remains open"): return false
	popup.grab_focus()
	await process_frame
	for step: int in picker.item_count+1:
		if popup.get_focused_item() == index: break
		await key_event(root,KEY_DOWN)
	if not expect(popup.get_focused_item() == index,"keyboard reaches native-only paint material"): return false
	await key_event(root,KEY_ENTER)
	return expect(not popup.visible and picker.get_selected_id() == id and bench.paint_editor.material_id == id,
		"actual native material selection reaches both editor and picker")

func selection_state() -> Dictionary:
	return {"editor":bench.paint_editor.material_id,"picker":bench._material.get_selected_id(),
		"authored":int(bench.applied.material),"generation":owner_generation(),
		"policy":Array(bench.applied.liquid_policy),"message":bench.message}

func run() -> void:
	if not expect(DisplayServer.get_name() != "headless","actual display required for retained paint selection"):
		quit(1)
		return
	output = OS.get_environment("CYBERSAND_TEST_ARTIFACT_DIR")
	if output.is_empty(): output = ProjectSettings.globalize_path("user://mainline-feature-water-selection")
	expect(DirAccess.make_dir_recursive_absolute(output) == OK,"selection evidence directory")
	root.content_scale_size = Vector2i.ZERO
	root.gui_embed_subwindows = true
	root.size = Vector2i(1920,1080)
	change_scene_to_file("res://feature_launcher.tscn")
	await scene_changed
	if "--workbench" not in OS.get_cmdline_user_args(): current_scene.launch("shared_workbench")
	await scene_changed
	host = current_scene
	bench = host.shared_workbench
	if not await until(settled_editor,"ordinary native Workbench starts"): await finish(); return
	if not expect(31 not in Setup.MATERIALS and 31 in host.simulation_worker.paint_materials(),
		"Concrete is native-admitted but absent from the legacy authored selection field"): await finish(); return
	var authored: int = int(bench.applied.material)
	if not await choose_native_material(31): await finish(); return
	expect(int(bench.applied.material) == authored,"native-only choice does not corrupt the strict authored codec")
	selections.before = selection_state()
	# Give the fresh-userdata fixture a unique authored start, then invoke the
	# actual Save/Load controls; no file or decoded setup is synthesized.
	bench._name.text = "mainline-water-selection"
	if not await click(button("Save start [Ctrl+S]")): await finish(); return
	expect(FileAccess.file_exists(Setup._path(bench._name.text)),"ordinary authored Save completed")
	if not await open_lab(0): await finish(); return
	if not await choose_menu(bench.water_spray._profile_picker,1): await finish(); return
	if not await click(button("Stage Water profile",lab())): await finish(); return
	if not await choose_menu(bench.water_spray._studio_solver,3): await finish(); return
	var before := owner_generation()
	if not await click(button("Apply solver / tuning",lab())): await finish(); return
	if not await until(func() -> bool: return settled_editor() and owner_generation() != before,
		"Water Apply acknowledges a new retained-cell native owner"): await finish(); return
	selections.retained = selection_state()
	expect(bench.paint_editor.material_id == 31 and bench._material.get_selected_id() == 31
		and int(bench.applied.material) == authored,"retained Water Apply preserves native paint choice and legacy authored field")
	if not await close_lab(): await finish(); return
	var rejected: Dictionary = bench.applied.duplicate(true)
	rejected.material = 31
	before = owner_generation()
	expect(not bench.apply(rejected,true),"invalid authored selection still refuses retained replacement")
	expect(owner_generation() == before and host.pending_microscenario_apply.is_empty()
		and bench.paint_editor.material_id == 31 and bench._material.get_selected_id() == 31,
		"refused replacement leaves current owner and native selection intact")
	selections.refused = selection_state()
	if not await click(button("Restore start")): await finish(); return
	if not await until(func() -> bool: return settled_editor() and owner_generation() != before,
		"explicit Restore installs a fresh authored owner"): await finish(); return
	expect(bench.paint_editor.material_id == authored and bench._material.get_selected_id() == authored,
		"fresh Restore retains authored selection semantics")
	selections.restored = selection_state()
	if not await choose_native_material(31): await finish(); return
	before = owner_generation()
	if not await click(button("Load start")): await finish(); return
	if not await until(func() -> bool: return settled_editor() and owner_generation() != before,
		"ordinary Load installs the saved authored owner"): await finish(); return
	expect(bench.paint_editor.material_id == authored and bench._material.get_selected_id() == authored,
		"fresh Load selects the saved authored material rather than the prior session choice")
	selections.loaded = selection_state()
	await save_capture("retained-selection-fresh-load",false)
	await finish()

func finish() -> void:
	for key: String in ["before","retained","refused","restored","loaded"]:
		expect(selections.has(key),"required selection boundary completed "+key)
	var binary := "cybersand_native.windows.x86_64.dll" if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so"
	var result := {"schema":"mainline-feature-water-selection-v1","source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"tree":OS.get_environment("CYBERSAND_SOURCE_TREE"),"godot":Engine.get_version_info().string,
		"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/"+binary),
		"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"assertions":assertions,"failures":failures,"selections":selections,"captures":captures}
	var file := FileAccess.open(output.path_join("mainline-feature-water-selection.json"),FileAccess.WRITE)
	if expect(file != null,"write source-bound paint selection evidence"):
		result.assertions = assertions
		result.failures = failures
		file.store_string(JSON.stringify(result,"\t")+"\n")
		file.close()
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	print("MAINLINE_FEATURE_WATER_SELECTION ",JSON.stringify({"assertions":assertions,"failures":failures,"selections":selections.keys()}))
	quit(int(failures != 0))
