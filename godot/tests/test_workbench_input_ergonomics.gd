extends "res://tests/test_workbench_actor_composition.gd"

# Source-matched ordinary Workbench, real native/Rapier owners and real viewport
# routing. No provider or network request. Pushed events are GUI tests, not OS
# automation or a claim of owner-machine physical input/appearance acceptance.
var window_receipts: Array = []
var navigation_receipts: Array = []

func event_mouse(viewport: Viewport, position: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = button
	event.pressed = pressed
	event.button_mask = (1 << (button-1)) if pressed else 0
	viewport.push_input(event,true)

func event_motion(viewport: Viewport, position: Vector2, relative: Vector2, buttons: int) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	event.relative = relative
	event.button_mask = buttons
	viewport.push_input(event,true)

func event_key(code: Key, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func local_point(uv: Vector2 = Vector2(0.88,0.8)) -> Vector2:
	var content: Rect2 = host.view_content_rect()
	return content.position + content.size*uv

func root_point(local: Vector2) -> Vector2:
	return host.world_view.get_global_transform_with_canvas()*local

func wheel(local: Vector2, inward: bool) -> void:
	var button := MOUSE_BUTTON_WHEEL_UP if inward else MOUSE_BUTTON_WHEEL_DOWN
	event_mouse(root,root_point(local),button,true)
	event_mouse(root,root_point(local),button,false)

func pan(local: Vector2, label: String) -> void:
	var before: Vector2 = host.camera_origin
	var point := root_point(local)
	event_motion(root,point,Vector2.ZERO,0)
	event_mouse(root,point,MOUSE_BUTTON_MIDDLE,true)
	event_motion(root,point+Vector2(-20,-15),Vector2(-20,-15),MOUSE_BUTTON_MASK_MIDDLE)
	check(ui._pan and host.camera_origin.distance_to(before)>1.0,label+": exposed middle drag moves camera")
	event_mouse(root,point+Vector2(-20,-15),MOUSE_BUTTON_MIDDLE,false)
	check(not ui._pan,label+": middle release retires drag")
	navigation_receipts.append({"case":label,"before":before,"after":host.camera_origin})

func reset_view() -> void:
	ui._camera.select(0)
	ui._zoom = 1
	ui._set_view(Vector2(260,260),Vector2i(480,270))

func numeric_main() -> void:
	var line: LineEdit = ui._position[0].get_line_edit()
	var layout: Node = ui.get("workspace_layout")
	if is_instance_valid(layout):
		layout.set_collapsed(false)
		var bar: TabBar = layout.tabs.get_tab_bar()
		var tab_point := bar.get_global_transform_with_canvas()*bar.get_tab_rect(1).get_center()
		event_mouse(root,tab_point,MOUSE_BUTTON_LEFT,true)
		event_mouse(root,tab_point,MOUSE_BUTTON_LEFT,false)
		await process_frame
		await process_frame
		layout.shelf.ensure_control_visible(line)
	await process_frame
	check(line.is_visible_in_tree(),"ordinary X field is exposed before first-focus dispatch")
	line.release_focus()
	var point: Vector2 = line.get_global_transform_with_canvas()*Vector2(12,line.size.y*0.5)
	event_mouse(root,point,MOUSE_BUTTON_LEFT,true)
	event_mouse(root,point,MOUSE_BUTTON_LEFT,false)
	check(line.has_focus() and line.get_selected_text()==line.text,"ordinary X field first mouse release retains whole value")
	var overlay: Control = ui.get("netgraph")
	if is_instance_valid(overlay):
		var enabled: bool = overlay.enabled
		event_key(KEY_F12)
		check(overlay.enabled==enabled and line.has_focus(),"F12 preserves numeric text entry without toggling telemetry")
	line.release_focus()
	if is_instance_valid(layout):
		layout.collapse_button.grab_focus()
		var selected: int = ui._instances.selected
		event_key(KEY_TAB)
		check(root.gui_get_focus_owner()!=layout.collapse_button and ui._instances.selected==selected,
			"Tab traverses focused toolbar controls without cycling actors")
		var owner: Control = root.gui_get_focus_owner()
		if owner!=null: owner.release_focus()
		layout.tabs.current_tab = 0
		await process_frame
		await process_frame
	if is_instance_valid(overlay):
		var enabled: bool = overlay.enabled
		var expanded: bool = overlay.expanded
		event_key(KEY_F12)
		check(overlay.enabled!=enabled,"unmodified F12 toggles netgraph through actual viewport routing")
		event_key(KEY_F12,true)
		check(overlay.enabled and overlay.expanded!=expanded,"Shift+F12 enables and expands diagnostics through actual viewport routing")
		overlay.set_expanded(expanded)
		overlay.set_enabled(enabled)

func window_navigation(window: Window, label: String) -> void:
	# Deliberately leave a strip of the real canvas exposed. Native windows
	# receive covered UI events in their own viewport; embedded windows are
	# dispatched through the containing root viewport.
	window.position = (root.position if not window.is_embedded() else Vector2i.ZERO)+Vector2i(12,48)
	await process_frame
	await process_frame
	check(window.visible and not window.exclusive,label+": actual nonmodal window is open")
	check(not ui.modal_input_blocked(),label+": does not take a modal camera lock")
	reset_view()
	root.grab_focus()
	await process_frame
	var before_native: Dictionary = host.simulation_worker.paint_state()
	var before_actors: Array = ui.applied.actors.duplicate(true)
	var before: Vector2 = host.camera_origin
	var covered := InputEventMouseButton.new()
	covered.position = Vector2(40,60)
	covered.global_position = covered.position
	covered.button_index = MOUSE_BUTTON_WHEEL_UP
	covered.pressed = true
	window.push_input(covered,true)
	check(host.camera_origin==before,label+": covered window receives its own wheel without camera leakage")
	pan(local_point(Vector2(0.95,0.9)),label)
	var anchor_local := local_point(Vector2(0.95,0.9))
	var anchor: Vector2 = host.PixelCamera.local_to_world(anchor_local,host.camera_origin,host.current_view_size,host.view_content_rect())
	wheel(anchor_local,true)
	var after: Vector2 = host.PixelCamera.local_to_world(anchor_local,host.camera_origin,host.current_view_size,host.view_content_rect())
	check(anchor.distance_to(after)<0.005 and host.current_view_size==Vector2i(240,135),label+": exposed wheel keeps cursor world anchor")
	var final_native: Dictionary = host.simulation_worker.paint_state()
	check(final_native.revision==before_native.revision and final_native.tick==before_native.tick \
		and ui.applied.actors==before_actors and not ui.paint_editor.dragging,label+": navigation creates no material stroke, actor edit or native semantic step")
	window_receipts.append({"window":label,"native_revision":final_native.revision,"native_tick":final_native.tick,
		"anchor_error_cells":anchor.distance_to(after),"embedded":window.is_embedded()})
	window.hide()
	root.grab_focus()
	await process_frame

func camera_modes() -> void:
	reset_view()
	var centre: Vector2 = host.camera_origin+Vector2(host.current_view_size)*0.5
	ui.zoom_by(-1)
	check((host.camera_origin+Vector2(host.current_view_size)*0.5).distance_to(centre)<0.005,"toolbar zoom retains view centre")
	ui.set_camera(2)
	var origin: Vector2 = host.camera_origin
	var size: Vector2i = host.current_view_size
	wheel(local_point(),false)
	check(host.camera_origin==origin and host.current_view_size==size and ui._camera.selected==2,"outward wheel at Overview is a no-op")
	wheel(local_point(),true)
	check(host.current_view_size==Vector2i(960,540) and ui._camera.selected==0,"inward Overview wheel selects the next smaller view and explicit Free override")
	reset_view()
	ui._set_view(Vector2(600,600),Vector2i(240,135))
	origin = host.camera_origin
	ui.select_instance(1)
	check(host.camera_origin==origin,"selecting an offscreen actor leaves deliberate Free camera in place")
	ui.focus_selected()
	await process_frame
	check(host.camera_origin.distance_to(origin)>50,"explicit Focus moves to selected actor")
	ui.set_camera(1)
	ui._focus_pending = true
	ui.set_camera(0)
	check(not ui._focus_pending,"explicit Free retires deferred Follow focus")
	origin = host.camera_origin
	size = host.current_view_size
	ui.set_camera(0)
	check(host.camera_origin==origin and host.current_view_size==size,"reselecting Free preserves camera and magnification")
	for edge: Vector2 in [Vector2.ZERO,Vector2(784,889)]:
		ui._set_view(edge,Vector2i(240,135))
		for index: int in 5: wheel(local_point(Vector2(0.05,0.05)),false)
		check(host.camera_origin.x>=0 and host.camera_origin.y>=0 \
			and host.camera_origin.x+host.current_view_size.x<=1024 \
			and host.camera_origin.y+host.current_view_size.y<=1024,"legal camera bounds win at edge "+str(edge))
	reset_view()
	var point := root_point(local_point())
	event_mouse(root,point,MOUSE_BUTTON_MIDDLE,true)
	check(ui._pan,"camera cancellation fixture begins real drag")
	event_key(KEY_ESCAPE)
	check(not ui._pan,"Escape cancels camera drag without toggling Pause")
	event_mouse(root,point,MOUSE_BUTTON_MIDDLE,false)
	event_mouse(root,point,MOUSE_BUTTON_MIDDLE,true)
	origin = host.camera_origin
	event_motion(root,point-Vector2(20,20),Vector2(-20,-20),0)
	check(not ui._pan and host.camera_origin==origin,"motion with no held middle button retires a missed release without moving camera")

func native_busy_navigation() -> void:
	reset_view()
	ui.paint_editor.selection = Rect2i(20,20,96,96)
	check(ui.paint_editor.copy_selection(),"real native read capture queued")
	check(ui.busy(),"actual read operation holds authoring lock")
	var overlay: Control = ui.get("netgraph")
	if is_instance_valid(overlay):
		var enabled: bool = overlay.enabled
		event_key(KEY_F12)
		check(overlay.enabled!=enabled,"F12 remains available during a real native read operation")
		overlay.set_enabled(enabled)
	pan(local_point(),"native capture pending")
	wheel(local_point(),true)
	check(host.current_view_size==Vector2i(240,135),"camera zoom does not need native edit ownership")
	await until(func() -> bool: return not ui.paint_editor.busy(),"original native capture completes after navigation")
	check(not ui.paint_editor.clipboard.is_empty(),"camera navigation preserves original read result")

func modal_and_active_gestures() -> void:
	ui.open_art_batches()
	ui.art_batches.position = Vector2i(12,48)
	var modal := ConfirmationDialog.new()
	modal.dialog_text = "Protected disclosure test: no external request is made."
	ui.art_batches.add_child(modal)
	modal.popup_centered(Vector2i(300,160))
	await process_frame
	await process_frame
	check(ui.modal_input_blocked(),"exclusive disclosure nested in Art blocks all camera entry points")
	var overlay: Control = ui.get("netgraph")
	if is_instance_valid(overlay):
		var enabled: bool = overlay.enabled
		event_key(KEY_F12)
		check(overlay.enabled==enabled,"protected modal disclosure prevents netgraph shortcut leakage")
	reset_view()
	var before: Vector2 = host.camera_origin
	var size: Vector2i = host.current_view_size
	wheel(local_point(),true)
	ui.zoom_by(-1)
	check(host.camera_origin==before and host.current_view_size==size,"modal protects canvas wheel and toolbar zoom")
	var point := root_point(local_point())
	event_mouse(root,point,MOUSE_BUTTON_MIDDLE,true)
	event_motion(root,point-Vector2(30,20),Vector2(-30,-20),MOUSE_BUTTON_MASK_MIDDLE)
	event_mouse(root,point,MOUSE_BUTTON_MIDDLE,false)
	check(not ui._pan and host.camera_origin==before,"modal prevents canvas panning")
	modal.hide()
	modal.queue_free()
	ui.art_batches.hide()
	root.grab_focus()
	await process_frame
	reset_view()
	ui._tool.select(0)
	ui.paint_editor.select_tool("Rectangle")
	point = root_point(local_point(Vector2(0.5,0.5)))
	event_mouse(root,point,MOUSE_BUTTON_LEFT,true)
	check(ui.paint_editor.dragging,"real paused paint preview begins")
	before = host.camera_origin
	size = host.current_view_size
	wheel(local_point(),true)
	check(ui.paint_editor.dragging and host.camera_origin==before and host.current_view_size==size,"active paint gesture keeps pointer and camera ownership")
	event_key(KEY_ESCAPE)
	event_mouse(root,point,MOUSE_BUTTON_LEFT,false)
	check(not ui.paint_editor.dragging and not ui.paint_editor.busy(),"Escape cancels preview without admitting native paint")
	ui.actor_interaction.set_mode("place")
	check(ui.actor_interaction.begin_placement(1,Vector2(180,180)),"real physical actor placement preview begins")
	before = host.camera_origin
	size = host.current_view_size
	wheel(local_point(),true)
	check(host.camera_origin==before and host.current_view_size==size \
		and ui.actor_interaction.actively_manipulating(),"active actor manipulation preserves exclusive gesture")
	event_key(KEY_ESCAPE)
	check(not ui.actor_interaction.actively_manipulating() and host.pending_microscenario_apply.is_empty(),"actor Escape cancels without committing a native replacement")
	ui.actor_interaction.set_mode("paint")

func run() -> void:
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	host.set_script(FocusHost)
	root.add_child(host)
	if not await until(func() -> bool: return host.shared_workbench!=null,"ordinary Workbench opens"):
		finish(); return
	ui = host.shared_workbench
	host.world_view.gui_input.connect(observe_canvas_input)
	if not await until(installed,"initial native owner"):
		finish(); return
	var data := Setup.fresh(PackedInt32Array(ui.applied.liquid_policy),Vector2i(1024,1024))
	data.actors = [Setup.instance(Setup.BARREL,1,Vector2(180,180))]
	data.selected = 1
	data.next_id = 2
	check(ui.apply(data),"camera and input fixture uses ordinary native actor scene")
	if not await until(installed,"native actor fixture settles"):
		finish(); return
	check(root.content_scale_size == Vector2i.ZERO,"production Workbench reflows at actual window dimensions")
	await numeric_main()
	await camera_modes()
	ui.open_art_batches()
	await window_navigation(ui.art_batches,"Art")
	ui.open_architecture_lab()
	await window_navigation(ui.architecture_lab,"Architecture")
	ui.open_materials_lab()
	await window_navigation(ui._materials_lab_window,"Materials")
	ui.open_actor_composition()
	await window_navigation(ui._actor_panel,"Configuration")
	root.size = Vector2i(1280,720)
	await process_frame
	await process_frame
	ui.open_art_batches()
	await window_navigation(ui.art_batches,"Art after production 1280x720 reflow")
	root.size = Vector2i(1920,1080)
	await process_frame
	await process_frame
	# Preserve an explicit nonunit Window transform test as the ordinary root
	# no longer shrinks a fixed1920 canvas when the owner resizes their window.
	var saved_scale_factor: float = root.content_scale_factor
	root.content_scale_factor = 1.25
	await process_frame
	await process_frame
	ui.open_art_batches()
	await window_navigation(ui.art_batches,"Art at explicit 1.25 UI scale")
	root.content_scale_factor = saved_scale_factor
	await process_frame
	await process_frame
	await native_busy_navigation()
	await modal_and_active_gestures()
	check(not host.simulation_worker.has_failed(),"native worker remains healthy after UI routing exercises")
	finish()

func finish() -> void:
	var record := {"case":"WB-ERGONOMICS-NETGRAPH-001 input/camera","checks":checks,"failures":failures,
		"headless":DisplayServer.get_name()=="headless","windows":window_receipts,"navigation":navigation_receipts,
		"canvas_pointer_events":canvas_pointer_events,"canvas_motion_events":canvas_motion_events}
	var path := OS.get_environment("CYBERSAND_WB_INPUT_REPORT")
	if not path.is_empty():
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file!=null: file.store_string(JSON.stringify(Catalog._json_value(record),"\t")); file.close()
	print("WB_INPUT_ERGONOMICS ",JSON.stringify(Catalog._json_value(record)))
	if host!=null:
		host.queue_free()
		await process_frame
		await process_frame
	quit(0 if failures.is_empty() else 1)
