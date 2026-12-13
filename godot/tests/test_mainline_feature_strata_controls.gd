extends "res://tools/qualify_workbench_strata.gd"

# Actual cumulative Main/Workbench, native owners and viewport GUI dispatch.
# This bounded interaction witness supplements, and never replaces, all 17
# original install/reopen populations. It is not physical owner input evidence.
const Gallery = preload("res://scripts/depth/strata_worldgen_scenes.gd")
const Districts = preload("res://scripts/depth/strata_native_districts.gd")

func event_target(viewport: Viewport) -> Viewport:
	return root if viewport is Window and viewport != root and viewport.is_embedded() else viewport


func event_position(viewport: Viewport, point: Vector2) -> Vector2:
	if event_target(viewport) == root and viewport != root:
		return root.get_screen_transform().affine_inverse()*viewport.get_screen_transform()*point
	return point


func click_control(control: Control) -> bool:
	if not check(is_instance_valid(control),"requested GUI control exists"): return false
	var ancestor: Node = control.get_parent()
	while ancestor != null and not ancestor is Window:
		if ancestor is ScrollContainer: ancestor.ensure_control_visible(control)
		ancestor = ancestor.get_parent()
	await process_frame
	await process_frame
	if not check(control.is_visible_in_tree(),"GUI control is visible: "+str(control.name)): return false
	var point := control.get_global_transform_with_canvas()*(control.size*0.5)
	var viewport: Viewport = control.get_viewport()
	if not check(viewport.get_visible_rect().has_point(point),"GUI control fits its viewport: "+str(control.name)): return false
	if not record.has("gui_clicks"): record.gui_clicks = []
	record.gui_clicks.append({"control":str(control.name),"text":str(control.text) if control is BaseButton else "",
		"point":[point.x,point.y],"viewport":str(viewport.get_path()),"viewport_size":viewport.get_visible_rect().size,
		"embedded":viewport is Window and viewport.is_embedded()})
	var target := event_target(viewport)
	point = event_position(viewport,point)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	target.push_input(motion,true)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		target.push_input(event,true)
		await process_frame
	return true


func key_event(viewport: Viewport, key: Key) -> void:
	if viewport is Window: viewport.grab_focus()
	var target := event_target(viewport)
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		target.push_input(event,true)
		await process_frame


func choose(control: OptionButton, index: int) -> bool:
	if not await click_control(control): return false
	var popup: PopupMenu = control.get_popup()
	if not check(popup.visible,"actual option menu opened"): return false
	for _step: int in popup.item_count+1:
		if popup.get_focused_item() == index: break
		await key_event(popup,KEY_DOWN)
	if not check(popup.get_focused_item() == index,"keyboard navigation reaches selected option"): return false
	await key_event(popup,KEY_ENTER)
	return check(control.selected == index,"actual keyboard choice applied: "+control.get_item_text(index))


func choose_tab(tabs: TabContainer, title: String) -> bool:
	var selected := -1
	for index: int in tabs.get_tab_count():
		if tabs.get_tab_title(index) == title: selected = index
	if not check(selected >= 0,"tab remains discoverable: "+title): return false
	var bar: TabBar = tabs.get_tab_bar()
	var point := bar.get_global_transform_with_canvas()*bar.get_tab_rect(selected).get_center()
	var viewport: Viewport = bar.get_viewport()
	point = event_position(viewport,point)
	var target := event_target(viewport)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		target.push_input(event,true)
		await process_frame
	return check(tabs.current_tab == selected,"actual tab click selects "+title)


func named_button(parent: Node, caption: String) -> Button:
	for node: Node in parent.find_children("*","Button",true,false):
		if not node is OptionButton and node.text == caption: return node
	return null


func same_config_owner_replacement() -> bool:
	var prior: Dictionary = wb.applied.duplicate(true)
	var generation: int = host.latest_snapshot.render_world_generation
	var layer_generation: int = strata.layer_owner.generation()
	if not check(wb.apply(prior,true,0,false,false,{},{},false),"existing retained Apply accepts identical setup"): return false
	if not await until(idle,"same-configuration owner replacement",180000): return false
	check(wb.applied == prior,"retained Apply preserves exact authored setup")
	check(strata.layer_owner.generation() == layer_generation,"retained Apply preserves decorative generation")
	return check(host.latest_snapshot.render_world_generation != generation,"retained Apply actually replaces Play owner")


func run() -> void:
	scene_id = "mainline-feature-strata-controls"
	phase = "interaction"
	output = OS.get_environment("STRATA_EVIDENCE")
	record = {"schema":"mainline-feature-strata-controls-v1","scene":scene_id,"phase":phase,
		"source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"completed":false,
		"display_server":DisplayServer.get_name(),"rendering_method":RenderingServer.get_current_rendering_method(),
		"rendering_adapter":RenderingServer.get_video_adapter_name(),"process_id":OS.get_process_id(),
		"input_scope":"Actual Godot viewport mouse/keyboard dispatch; no physical owner input claim."}
	if not check(DisplayServer.get_name() != "headless","graphical display required"):
		finish(); return
	if output.is_empty(): output = "user://mainline-feature-strata-controls"
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	wb = host.shared_workbench
	for control: SpinBox in wb._extent: control.value = 512
	if not await until(idle,"ordinary bootstrap",180000): finish(); return
	var layout: Node = wb.workspace_layout
	if layout.collapsed: await click_control(layout.collapse_button)
	if not await choose_tab(layout.tabs,"Tools & settings"): finish(); return
	if not await click_control(layout._buttons["Strata Theatre…"]): finish(); return
	strata = wb.strata
	if not check(is_instance_valid(strata) and strata._window.visible,"ordinary toolbar opens Strata Theatre"): finish(); return
	check(not strata._window.exclusive,"ordinary Strata settings remain nonmodal")
	var panel: Control = strata._panel
	print("MAINLINE_STRATA ordinary Strata controls opened")
	var ids: Array[String] = []
	for entry: Dictionary in strata.scene_catalogue(): ids.append(str(entry.id))
	check(Gallery.ids().size() == 11 and Districts.ids().size() == 6,"selected seventeen-scene population retained")
	for id: String in Gallery.ids()+Districts.ids(): check(ids.count(id) == 1,"selected scene has one ordinary gallery route: "+id)
	record.gallery_ids = ids
	if not await choose_tab(panel._tabs,"Scenes"): finish(); return
	await settle()
	strata._window.get_texture().get_image().save_png(output.path_join("scenes-controls.png"))
	if not await choose(panel._demo,panel._demo_ids.find("industrial-valley")): finish(); return
	var before_setup: Dictionary = wb.applied.duplicate(true)
	var before_bytes := await play_bytes()
	var before_identity := play_identity()
	var load_button := named_button(panel,"Load selected example…")
	await click_control(load_button)
	if not check(panel._load_confirmation.visible and wb.modal_input_blocked(),"gallery replacement requires explicit modal confirmation"): finish(); return
	check(wb.applied == before_setup and host.pending_microscenario_apply.is_empty(),"opening confirmation submits no owner replacement")
	await click_control(panel._load_confirmation.get_cancel_button())
	check(not panel._load_confirmation.visible and not wb.modal_input_blocked(),"gallery Cancel restores normal input")
	check(wb.applied == before_setup and await play_bytes() == before_bytes,"gallery Cancel preserves exact authored and native state")
	stable_identity(before_identity,play_identity(),"gallery Cancel")
	await click_control(load_button)
	await click_control(panel._load_confirmation.get_ok_button())
	if not await until(func() -> bool: return idle() and strata.has_document(),"confirmed gallery native installation",180000): finish(); return
	check(Setup.extent_of(wb.applied) == Vector2i(2048,1024),"confirmed scene reaches its qualified native extent")
	check(strata.layer_owner.stats().native_world_count == 3 and not strata.layer_owner.stats().owns_play_world,"one Play owner plus exactly three static decorative owners")
	check(strata.optics_state().configuration.profile == "classic","Classic presentation default retained")
	print("MAINLINE_STRATA confirmed gallery installed")
	await capture("confirmed-gallery")
	if not await choose_tab(panel._tabs,"Native districts"): finish(); return
	var district: Node = null
	for node: Node in panel.get_children():
		if node.get_script() == load("res://scripts/depth/workbench_strata_district_panel.gd"): district = node
	if not check(district != null,"native district controls remain mounted"): finish(); return
	check(not district._native_sampler.button_pressed,"legacy GEN007 is the ordinary sampler default")
	check(district._native_sampler.text == "Use native hierarchy (experimental)","native hierarchy capability has an explicit ordinary control")
	if OS.get_environment("STRATA_EXPECT_NATIVE_UNAVAILABLE")=="1":
		check(district._native_sampler.disabled,"unavailable native module disables hierarchy selection")
		var unavailable_options := Districts.defaults("industrial-canyon-metropolis")
		unavailable_options.native_sampler = true
		before_setup = wb.applied.duplicate(true)
		before_bytes = await play_bytes()
		before_identity = play_identity()
		var unavailable: Dictionary = strata.preview_native_worldgen("industrial-canyon-metropolis",unavailable_options)
		check(unavailable.has("error") and not unavailable.has("token"),"unsupported native preview returns no install token")
		check(wb.applied==before_setup and await play_bytes()==before_bytes,"unsupported native preview preserves authored/native Play")
		stable_identity(before_identity,play_identity(),"unsupported native module")
	elif OS.get_environment("STRATA_NATIVE_HIERARCHY")=="1":
		if not check(not district._native_sampler.disabled,"source-built hierarchy is available to ordinary authoring"): finish(); return
		if not await click_control(district._native_sampler): finish(); return
		if not check(district._native_sampler.button_pressed,"actual viewport click selects native hierarchy"): finish(); return
	record.native_hierarchy = district._native_sampler.button_pressed
	if not await choose(district._extent,0) or not await choose(district._density,0): finish(); return
	for control: Control in [district._seed,district._extent,district._density,district._spacing,district._palette,district._variation,district._depth]:
		check(control.is_visible_in_tree(),"district configuration control remains reachable: "+str(control.name))
	var generate := named_button(panel,"Generate read-only material schematic")
	before_setup = wb.applied.duplicate(true)
	before_bytes = await play_bytes()
	await click_control(generate)
	if not check(not str(district._token).is_empty() and not district._commit.disabled,"actual Generate control produces reviewed preview"): finish(); return
	check(wb.applied == before_setup and await play_bytes() == before_bytes,"generation remains read-only on actual native Play")
	if not await choose(district._palette,1): finish(); return
	check(str(district._token).is_empty() and district._commit.disabled,"changing actual controls invalidates prior preview")
	await click_control(generate)
	var token: String = district._token
	await click_control(district._commit)
	if not check(district._install_confirmation.visible and wb.modal_input_blocked(),"native Install requires explicit confirmation"): finish(); return
	await click_control(district._install_confirmation.get_cancel_button())
	check(str(district._token) == token and not district._commit.disabled,"native Cancel preserves the reviewed preview")
	check(wb.applied == before_setup and await play_bytes() == before_bytes,"native Cancel preserves actual authored and native state")
	print("MAINLINE_STRATA preview and cancellation exercised")
	var fence_before: String = strata.replacement_fence()
	if not await same_config_owner_replacement(): finish(); return
	check(strata.replacement_fence() != fence_before,"same-config owner replacement invalidates copied preview fence")
	before_setup = wb.applied.duplicate(true)
	if not check(not strata.commit_native_worldgen(token),"old preview cannot replace a new Play owner"): finish(); return
	check(wb.applied == before_setup and host.pending_microscenario_apply.is_empty(),"stale-preview refusal leaves new owner intact")
	check("changed after preview" in strata.status_text(),"stale-preview refusal explains recovery")
	if not await choose_tab(panel._tabs,"Scenes"): finish(); return
	await click_control(load_button)
	if not await same_config_owner_replacement(): finish(); return
	before_identity = play_identity()
	await click_control(panel._load_confirmation.get_ok_button())
	check(host.pending_microscenario_apply.is_empty(),"stale gallery confirmation cannot replace a newer owner")
	stable_identity(before_identity,play_identity(),"stale gallery confirmation")
	check("changed while confirmation" in strata.status_text(),"stale gallery confirmation explains recovery")
	print("MAINLINE_STRATA stale preview and confirmation refused")
	if not await choose_tab(panel._tabs,"Native districts"): finish(); return
	await click_control(generate)
	await click_control(district._commit)
	await click_control(district._install_confirmation.get_ok_button())
	if not await until(idle,"fresh confirmed district installation",180000): finish(); return
	check(Setup.extent_of(wb.applied) == Vector2i(1536,1024),"selected compact extent is actually installed")
	check("industrial-canyon-metropolis" in wb._name.text,"selected native family is actually installed")
	check(not wb.modal_input_blocked(),"successful confirmation releases modal input")
	record.final_plane_hashes = await all_native_hashes()
	record.final_diagnostics = strata.diagnostics()
	strata._window.hide()
	await capture("confirmed-native-district")
	check(root.size == Vector2i(1920,1080),"review uses the owner-intended 1920×1080 window")
	finish()
