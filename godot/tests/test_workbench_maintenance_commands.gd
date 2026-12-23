extends "res://tests/test_workbench_maintenance_input.gd"

# Successor interactions run on the actual native Workbench and production GUI
# routes. Viewport events are not physical keyboard/mouse qualification.
var command_receipts: Array[Dictionary] = []
const CommandLibrary = preload("res://scripts/workbench_action_library.gd")


func chord(code: Key, ctrl: bool = false, alt: bool = false, shift: bool = false, target: Viewport = root) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = ctrl
	event.alt_pressed = alt
	event.shift_pressed = shift
	event.pressed = true
	target.push_input(event,true)
	event.pressed = false
	target.push_input(event,true)


func type_query(target: Window, query: String) -> void:
	for character: String in query:
		var event := InputEventKey.new()
		event.unicode = character.unicode_at(0)
		event.keycode = character.to_upper().unicode_at(0)
		event.pressed = true
		target.push_input(event,true)
		event.pressed = false
		target.push_input(event,true)


func numeric_main() -> void:
	await super.numeric_main()
	var line: LineEdit = ui._name
	line.grab_focus()
	var view := {"origin":host.camera_origin,"size":host.current_view_size}
	chord(KEY_K,true)
	chord(KEY_HOME)
	chord(KEY_1,false,true)
	check(not ui.actions.palette.visible and host.camera_origin==view.origin and host.current_view_size==view.size,
		"text entry owns Ctrl+K, Home and modified digit keys without camera/command leakage")
	line.release_focus()
	var text := TextEdit.new()
	text.custom_minimum_size = Vector2(200,50)
	ui.add_child(text)
	text.grab_focus()
	var paused_before: bool = host.paused
	chord(KEY_P)
	chord(KEY_F)
	chord(KEY_K,true)
	check(host.paused==paused_before and host.camera_origin==view.origin and not ui.actions.palette.visible,
		"multiline text entry owns ordinary letters and command chord without fallback pause/camera leakage")
	text.release_focus()
	text.queue_free()
	await process_frame
	check(ui._camera.focus_mode==Control.FOCUS_ALL,"core camera picker is keyboard focusable")
	check(ui.workspace_layout._buttons["Save start [Ctrl+S]"].focus_mode==Control.FOCUS_ALL,"authored Save remains keyboard focusable")


func camera_modes() -> void:
	await super.camera_modes()
	var navigation: Node = ui.camera_navigation
	var actions: Node = ui.actions
	var initial: Dictionary = host.simulation_worker.paint_state()
	var actors_before: Array = ui.applied.actors.duplicate(true)
	reset_view()
	chord(KEY_1,true,true)
	check(navigation.bookmarks.has(1),"Ctrl+Alt+1 stores a current-World view through actual input")
	var original := {"origin":host.camera_origin,"size":host.current_view_size}
	ui.paint_editor.selection = Rect2i(320,320,36,22)
	chord(KEY_HOME,false,false,true)
	var fitted := Rect2(host.camera_origin,Vector2(host.current_view_size))
	check(fitted.encloses(Rect2(ui.paint_editor.selection)) and host.current_view_size.x<480,"Shift+Home frames full selection with margin")
	chord(KEY_1,false,true)
	check(host.camera_origin==original.origin and host.current_view_size==original.size and ui._camera.selected==0,
		"Alt+1 restores exact bookmark and selects Free camera")
	chord(KEY_HOME)
	check(host.current_view_size==Vector2i(1024,1024),"Home fits installed native World")
	chord(KEY_LEFT,false,true)
	check(host.camera_origin==original.origin and host.current_view_size==original.size,"Alt+Left returns to precise previous view")
	ui.update_camera(host.workbench_presentation_frame)
	check(host.camera_origin==original.origin,"later actor presentation cannot override manual returned view")
	var anchor_local := local_point(Vector2(0.7,0.6))
	var anchor: Vector2 = host.PixelCamera.local_to_world(anchor_local,host.camera_origin,host.current_view_size,host.view_content_rect())
	var wheel_event := InputEventMouseButton.new()
	wheel_event.position = root_point(anchor_local)
	wheel_event.global_position = wheel_event.position
	wheel_event.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_event.shift_pressed = true
	wheel_event.pressed = true
	root.push_input(wheel_event,true)
	wheel_event.pressed = false
	root.push_input(wheel_event,true)
	var after_anchor: Vector2 = host.PixelCamera.local_to_world(anchor_local,host.camera_origin,host.current_view_size,host.view_content_rect())
	check(host.current_view_size==Vector2i(384,216) and anchor.distance_to(after_anchor)<0.005,"Shift+wheel fine step preserves exact requested cursor anchor")
	check(not navigation.fine_zoom,"one-off fine zoom does not change saved/default discrete preference")
	var fine_view: Vector2i = host.current_view_size
	ui.set_camera(1)
	check(host.current_view_size==fine_view,"explicit Follow preserves the chosen fine magnification")
	ui.set_camera(0)
	ui.actor_interaction.set_mode("place")
	check(ui.actor_interaction.begin_placement(1,Vector2(180,180)),"camera-mode refusal uses a real paused actor preview")
	var preview_origin: Vector2 = host.camera_origin
	chord(KEY_F)
	check(ui._camera.selected==0 and host.camera_origin==preview_origin and ui.actor_interaction.actively_manipulating(),
		"camera cycle during actor gesture refuses without preselecting Follow")
	ui._camera.select(1)
	ui._camera.item_selected.emit(1)
	check(ui._camera.selected==0 and host.camera_origin==preview_origin,"refused camera picker restores previously admitted mode")
	chord(KEY_ESCAPE)
	ui.actor_interaction.set_mode("paint")
	navigation.configure({"pan_sensitivity":2.0})
	reset_view()
	var before: Vector2 = host.camera_origin
	var delta := Vector2(-20,-10)
	var area: Rect2 = host.view_content_rect()
	var pointer := root_point(local_point())
	event_motion(root,pointer,Vector2.ZERO,0)
	event_mouse(root,pointer,MOUSE_BUTTON_MIDDLE,true)
	event_motion(root,pointer+delta,delta,MOUSE_BUTTON_MASK_MIDDLE)
	event_mouse(root,pointer+delta,MOUSE_BUTTON_MIDDLE,false)
	var expected := before-delta*Vector2(host.current_view_size)/area.size*2.0
	check(host.camera_origin.distance_to(expected)<0.005,"configured pan sensitivity applies only presentation displacement")
	navigation.configure({"pan_sensitivity":1.0})
	var state_before := {"pause":host.paused,"view":host.camera_origin,"mode":ui._camera.selected,
		"tool":ui.paint_editor.tool_name(),"actors":ui.applied.actors.duplicate(true)}
	for code: Key in [KEY_F,KEY_1,KEY_P,KEY_R,KEY_B,KEY_G,KEY_PERIOD]: chord(code,true)
	for code: Key in [KEY_F,KEY_8,KEY_P,KEY_R,KEY_B,KEY_E,KEY_G]: chord(code,false,true)
	check(host.paused==state_before.pause and host.camera_origin==state_before.view and ui._camera.selected==state_before.mode \
		and ui.paint_editor.tool_name()==state_before.tool and ui.applied.actors==state_before.actors,
		"modified ordinary chords do not pause, pilot, reset, edit, change tools or cycle camera")
	# Public command palette path: real Ctrl+K, text key events and Enter.
	var ordinary: RefCounted = actions.library
	var profile := "user://test-command-stars-%d-%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	actions.library = CommandLibrary.new(profile)
	chord(KEY_K,true)
	await process_frame
	check(actions.palette.visible and actions.search.has_focus(),"Ctrl+K opens focused searchable production Commands")
	await command_palette_framebuffers()
	var camera_area := -1
	for i: int in actions.area.item_count:
		if actions.area.get_item_text(i) == "Camera": camera_area = i
	if check(camera_area>0,"camera area discoverable"):
		actions.area.select(camera_area)
		actions.area.item_selected.emit(camera_area)
		check(actions._visible_ids.size()>4 and actions._visible_ids.all(func(id: String) -> bool: return id.begins_with("camera.")),
			"area filter excludes unrelated results")
		chord(KEY_PAGEDOWN,false,false,false,actions.palette)
		check(actions.results.get_selected_items()[0]>0 and actions.search.has_focus(),"page through results without losing search focus")
		actions.area.select(0)
		actions.area.item_selected.emit(0)
	type_query(actions.palette,"fit world")
	await process_frame
	check(actions.search.text=="fit world" and actions._visible_ids==["camera.fit_world"],"typed query filters authoritative action catalogue: " + actions.search.text + " / " + str(actions._visible_ids))
	chord(KEY_D,true,false,false,actions.palette)
	var restored := CommandLibrary.new(profile)
	restored.load_profile(actions.entries)
	check(restored.favorites==["camera.fit_world"] and restored.recent.is_empty(),"Ctrl+D writes only a favorite ID to a fresh profile")
	if FileAccess.file_exists(profile): DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	chord(KEY_ENTER,false,false,false,actions.palette)
	await process_frame
	await process_frame
	check(not actions.palette.visible and host.current_view_size==Vector2i(1024,1024),"Enter closes discovery then invokes guarded Fit World")
	chord(KEY_K,true)
	await process_frame
	for code: Key in [KEY_1,KEY_2]:
		chord(code,true,false,false,actions.palette)
		check(actions._visible_ids==["camera.fit_world"] and actions.search.text.is_empty(),"favorites and session history resolve the dispatched command without restoring search text")
		chord(code,true,false,false,actions.palette)
	actions.library = ordinary
	type_query(actions.palette,"materials lab")
	check(actions.search.text=="materials lab","second typed query enters search: " + actions.search.text)
	chord(KEY_ENTER,false,false,false,actions.palette)
	await process_frame
	await process_frame
	check(is_instance_valid(ui._materials_lab_window) and ui._materials_lab_window.visible,"command discovery opens the existing Materials Lab owner")
	if is_instance_valid(ui._materials_lab_window): ui._materials_lab_window.hide()
	root.grab_focus()
	await process_frame
	chord(KEY_K,true)
	await process_frame
	chord(KEY_ESCAPE,false,false,false,actions.palette)
	check(not actions.palette.visible and host.paused==state_before.pause,"Escape closes Commands without pausing or resuming simulation")
	await camera_preference_menu()
	var modal := ConfirmationDialog.new()
	ui.add_child(modal)
	modal.popup_centered(Vector2i(280,130))
	await process_frame
	check(not actions.open_palette() and not actions.invoke("camera.fit_world"),"protected modal blocks palette and registry direct entry")
	modal.hide()
	modal.queue_free()
	root.grab_focus()
	await process_frame
	# Stale invocation recheck is independent of operation availability.
	var wrong: Dictionary = actions._identity()
	wrong.request = int(wrong.request)-1
	check(not actions.invoke("simulation.pause",wrong) and host.paused==state_before.pause,"stale palette source identity cannot dispatch native action")
	var final_native: Dictionary = host.simulation_worker.paint_state()
	check(final_native.revision==initial.revision and final_native.tick==initial.tick and ui.applied.actors==actors_before,
		"entire navigation/commands/modified-shortcut campaign leaves authoritative cells, tick and actors unchanged")
	command_receipts.append({"native_revision":final_native.revision,"native_tick":final_native.tick,
		"fine_anchor_error_cells":anchor.distance_to(after_anchor),"action_count":actions.entries.size(),"history_size":navigation.history.size()})
	reset_view()
	for index: int in range(40):
		navigation.remember_view()
		ui._set_view(Vector2(100+index,100),Vector2i(480,270))
	check(navigation.history.size()==navigation.HISTORY_LIMIT,"camera history is bounded after repeated distinct views")
	reset_view()


func command_palette_framebuffers() -> void:
	if DisplayServer.get_name() == "headless": return
	var folder := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wb-evidence="): folder = argument.trim_prefix("--wb-evidence=")
	if folder.is_empty(): return
	DirAccess.make_dir_recursive_absolute(folder)
	await RenderingServer.frame_post_draw
	# Native popup windows have their own framebuffer; retain it separately
	# from the ordinary Workbench instead of claiming a composed desktop image.
	for item: Dictionary in [
			{"viewport":root,"file":"command-palette-workbench.png","caption":"Ordinary Workbench while Commands is open"},
			{"viewport":ui.actions.palette,"file":"command-palette.png","caption":"Actual focused Workbench Commands window"}]:
		var viewport: Viewport = item.viewport
		if check(viewport.get_texture().get_image().save_png(folder.path_join(item.file)) == OK,
				"actual command discovery framebuffer: " + item.file):
			screenshots.append({"path":item.file,"caption":item.caption,
				"native_tick":native_tick(),"rapier_tick":physical_tick()})


func camera_preference_menu() -> void:
	# Palette commands change the shared navigation preferences. Opening the
	# actual Workspace menu must present those values, without another setter
	# or an explicit Save/Reload repairing stale checkmarks first.
	var actions: Node = ui.actions
	var navigation: Node = ui.camera_navigation
	var layout: Node = ui.workspace_layout
	var menu: PopupMenu = layout.workspace_menu.get_popup()
	var camera_menu: PopupMenu = menu.get_node("Navigation")
	for fixture: Dictionary in [
			{"query":"camera.zoom_fine", "fine":true, "pan":1.0},
			{"query":"pan sensitivity 2.0", "fine":true, "pan":2.0},
			{"query":"camera.zoom_discrete", "fine":false, "pan":2.0},
			{"query":"pan sensitivity 1.0", "fine":false, "pan":1.0}]:
		root.grab_focus()
		await process_frame
		chord(KEY_K,true)
		await process_frame
		if not check(actions.palette.visible and actions.search.has_focus(), "camera preference command opens focused palette"): return
		type_query(actions.palette,fixture.query)
		await process_frame
		if not check(actions._visible_ids.size()==1,"camera preference query resolves one command: " + fixture.query):
			actions.palette.hide()
			return
		chord(KEY_ENTER,false,false,false,actions.palette)
		await process_frame
		await process_frame
		check(not actions.palette.visible and navigation.fine_zoom==fixture.fine \
			and is_equal_approx(navigation.pan_sensitivity,fixture.pan),"selected palette command updates navigation: " + fixture.query)
		var point: Vector2 = layout.workspace_menu.get_global_rect().get_center()
		event_motion(root,point,Vector2.ZERO,0)
		event_mouse(root,point,MOUSE_BUTTON_LEFT,true)
		event_mouse(root,point,MOUSE_BUTTON_LEFT,false)
		await process_frame
		await process_frame
		check(menu.visible,"actual Workspace pointer opens menu after navigation command")
		var fine_checked: bool = camera_menu.is_item_checked(camera_menu.get_item_index(layout.MENU_FINE_ZOOM))
		var pan_checks: Array[bool] = []
		for index: int in 3:
			var marked: bool = camera_menu.is_item_checked(camera_menu.get_item_index(layout.MENU_PAN + index))
			pan_checks.append(marked)
			check(marked==is_equal_approx(fixture.pan,[0.5,1.0,2.0][index]),"camera menu pan checkmark reflects command: " + fixture.query)
		check(fine_checked==fixture.fine,"camera menu fine-zoom checkmark reflects command: " + fixture.query)
		command_receipts.append({"case":"camera-preference-menu", "query":fixture.query,
			"fine_zoom":navigation.fine_zoom,"fine_checked":fine_checked,
			"pan_sensitivity":navigation.pan_sensitivity,"pan_checks":pan_checks})
		menu.hide()
		root.grab_focus()
		await process_frame


func finish() -> void:
	var record := {"case":"WB-ERGONOMICS-NETGRAPH-002 commands/camera","checks":checks,"failures":failures,
		"headless":DisplayServer.get_name()=="headless","windows":window_receipts,"navigation":navigation_receipts,"commands":command_receipts,
		"screenshots":screenshots,
		"canvas_pointer_events":canvas_pointer_events,"canvas_motion_events":canvas_motion_events}
	var path := OS.get_environment("CYBERSAND_WB_COMMANDS_REPORT")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(Catalog._json_value(record),"\t")); file.close()
	print("WB_COMMANDS ",JSON.stringify(Catalog._json_value(record)))
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	quit(0 if failures.is_empty() else 1)
