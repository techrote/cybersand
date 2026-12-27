extends SceneTree

# Drive the app's actual brush, liquid picker and Apply button through the
# shared desktop host. The worker advances native material beyond the authored
# edge before either the solver change or a same-solver physical edit.
const Watchdogs = preload("res://tests/support/ci_execution_policy.gd")
var host: Control
var panel: Control
var checks := 0
var failures: Array[String] = []
var cases: Array = []
var wait_observations: Array[Dictionary] = []
var pointer_observations: Array[Dictionary] = []
var popup_observations: Array[Dictionary] = []

func _initialize() -> void: run.call_deferred()

func require(ok: bool, why: String) -> bool:
	checks += 1
	if not ok:
		failures.append(why)
		push_error("WORKBENCH_EDGE "+why+" / "+panel.message+" / "+host.microscenario_error)
	return ok

func until(predicate: Callable, why: String, watchdog: String = "diagnostic_capture_seconds") -> bool:
	var started := Time.get_ticks_msec()
	var deadline := started + Watchdogs.milliseconds(watchdog)
	while Time.get_ticks_msec()<deadline:
		if predicate.call():
			wait_observations.append({"operation":why,"watchdog":watchdog,"elapsed_ms":Time.get_ticks_msec()-started,"completed":true})
			return true
		if host.simulation_worker.has_failed(): break
		if not host.microscenario_error.is_empty() and host.pending_microscenario_apply.is_empty(): break
		await process_frame
	wait_observations.append({"operation":why,"watchdog":watchdog,"elapsed_ms":Time.get_ticks_msec()-started,"completed":false})
	return require(false,why)

func click_at(viewport: Viewport, position: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT, atomic_release: bool = false, observation: Dictionary = {}) -> void:
	# Deliver a real pointer click. OptionButton opens on press; its tall menu
	# can cover the trigger. Do not turn an ordinary opener into a held gesture
	# by yielding a rendered frame before release (Godot has a 400 ms opening
	# release guard). Preserve the existing cadence for ordinary Buttons.
	if not observation.is_empty():
		observation["atomic_release"] = atomic_release
		observation["route_window_id"] = viewport.get_window().get_window_id()
		observation["target"] = [position.x, position.y]
		observation["dispatch"] = []
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	motion.window_id = viewport.get_window().get_window_id()
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await process_frame
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = position
		event.global_position = position
		event.window_id = viewport.get_window().get_window_id()
		event.button_index = button
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		var dispatched_at := Time.get_ticks_usec()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		if not observation.is_empty():
			observation.dispatch.append({"pressed":down,"before_usec":dispatched_at,"after_usec":Time.get_ticks_usec()})
		if not atomic_release: await process_frame
	if atomic_release: await process_frame

func click(button: Button) -> void:
	if not require(is_instance_valid(button), "requested production control exists"): return
	# The ordinary Workbench now groups these same controls into tabs. Reveal
	# the owning page through its actual tab bar before aiming at the control;
	# a hidden control's old rectangle can overlap an unrelated visible button.
	var required_tabs: Array[Dictionary] = []
	var child: Node = button
	var parent: Node = child.get_parent()
	while parent != null:
		if parent is TabContainer:
			required_tabs.push_front({"tabs": parent, "index": parent.get_tab_idx_from_control(child)})
		child = parent
		parent = parent.get_parent()
	for entry: Dictionary in required_tabs:
		var tabs: TabContainer = entry.tabs
		if tabs.current_tab == entry.index: continue
		var bar: TabBar = tabs.get_tab_bar()
		var target: Vector2 = bar.get_global_transform_with_canvas() * bar.get_tab_rect(entry.index).get_center()
		if bar.get_window() != root: target += Vector2(bar.get_window().position)
		await click_at(root, target)
		if not require(tabs.current_tab == entry.index, "actual pointer reveals the control group for " + button.text): return
	# A Water Lab page scrolls: bring the control into view before clicking it.
	var ancestor := button.get_parent()
	while ancestor != null and not ancestor is ScrollContainer: ancestor = ancestor.get_parent()
	if ancestor != null:
		ancestor.ensure_control_visible(button)
		await process_frame
	await process_frame
	if not require(button.is_visible_in_tree(), "production control is visible before pointer delivery: " + button.text): return
	var point := button.get_global_rect().get_center()
	var window := button.get_window()
	var observation := {"control":str(button.get_path()),"text":button.text,"geometry":pointer_geometry(button)}
	pointer_observations.append(observation)
	var pressed := [false]
	var observe := func() -> void:
		pressed[0] = true
		observation["pressed_signal_usec"] = Time.get_ticks_usec()
	button.pressed.connect(observe, CONNECT_ONE_SHOT)
	# Embedded windows (the Water Lab) receive real pointer events through the
	# root viewport; a direct push to the child Window does not reach its controls.
	if window != root:
		await click_at(root,point+Vector2(window.position),MOUSE_BUTTON_LEFT,button is OptionButton,observation)
	else:
		await click_at(button.get_viewport(),point,MOUSE_BUTTON_LEFT,button is OptionButton,observation)
	if button.pressed.is_connected(observe): button.pressed.disconnect(observe)
	require(pressed[0],"real pointer event reaches "+button.text+" / "+str(panel.message))

# Input.parse_input_event takes window pixels. Aim at the submitted terrain
# cell even when the toolbar has already moved the live WorldView control.
func world_click_point(pos: Vector2i) -> Vector2:
	var mapping: Transform2D = host.workbench_presentation_frame.camera_mapping
	return mapping * (Vector2(pos) + Vector2(0.5, 0.5))

func click_world_cell(pos: Vector2i, reflow_on_release: bool) -> bool:
	var view: Control = host.world_view
	var viewport := view.get_viewport()
	if not await until(func() -> bool:
		if not host.workbench_presentation_frame.has("camera_mapping"): return false
		var local: Vector2 = host._world_view_screen_transform().affine_inverse() * world_click_point(pos)
		return Rect2(Vector2.ZERO, view.size).has_point(local) and host.world_cell_from_local_point(local, true) == pos,
		"target cell visible in the presented canvas " + str(pos)): return false
	var motion := InputEventMouseMotion.new()
	motion.position = world_click_point(pos)
	motion.global_position = motion.position
	motion.window_id = viewport.get_window().get_window_id()
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await process_frame
	for down: bool in [true,false]:
		if reflow_on_release and not down:
			# Reproduce the first 2048 edit's one-line toolbar reflow between
			# presentation and input. The parent resumes normal layout next frame.
			var layout: Container = view.get_parent()
			var rect := view.get_rect()
			var row := Vector2(0, 21)
			layout.fit_child_in_rect(view, Rect2(rect.position - row, rect.size + row))
			layout.queue_sort()
			if not require(view.get_rect() != rect, "live canvas reflowed before brush release"): return false
		var point: Vector2 = world_click_point(pos)
		var delivered: Array[Vector2i] = []
		var observe := func(input: InputEvent) -> void:
			if input is InputEventMouseButton and input.button_index == MOUSE_BUTTON_LEFT and input.pressed == down:
				delivered.append(host.world_cell_from_local_point(input.position, true))
		view.gui_input.connect(observe)
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.window_id = viewport.get_window().get_window_id()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		view.gui_input.disconnect(observe)
		if not require(delivered == [pos], "%s at %s delivered to %s" % ["press" if down else "release", pos, delivered]): return false
		if down and not require(panel.paint_editor.dragging and panel.paint_editor.anchor==pos,
			"native brush press reached the exact intended world cell "+str(pos)): return false
	return true

func button_named(label: String, root: Node = null) -> Button:
	for child: Node in (panel if root == null else root).find_children("*","Button",true,false):
		if child.text == label: return child
	return null

# The liquid solver controls live on the Water Lab "Advanced policy" page.
func open_water_lab(tab: int) -> bool:
	var lab: Window = panel.water_lab.window
	if not lab.visible:
		await click(button_named("Water Lab…"))
		for frame: int in 3: await process_frame
	panel.water_lab.select_tab(tab)
	await process_frame
	return require(lab.visible,"Water Lab window opens from the toolbar")

func close_water_lab() -> bool:
	var lab: Window = panel.water_lab.window
	if lab.visible: await click(button_named("Close Water Lab",lab))
	return require(not lab.visible,"Water Lab closes")

func rect_observation(rect: Rect2) -> Dictionary:
	return {"position":[rect.position.x,rect.position.y],"size":[rect.size.x,rect.size.y]}

func transform_observation(transform: Transform2D) -> Array:
	return [[transform.x.x,transform.x.y],[transform.y.x,transform.y.y],[transform.origin.x,transform.origin.y]]

func pointer_geometry(control: Control) -> Dictionary:
	var window := control.get_window()
	var clipped := control.get_global_rect()
	var ancestor := control.get_parent()
	while ancestor != null and not ancestor is Window:
		if ancestor is Control and ancestor.clip_contents:
			clipped = clipped.intersection(ancestor.get_global_rect())
		ancestor = ancestor.get_parent()
	clipped = clipped.intersection(control.get_viewport().get_visible_rect())
	var canvas_center: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	return {"visible":control.is_visible_in_tree(),"global_rect":rect_observation(control.get_global_rect()),
		"intersected_visible_rect":rect_observation(clipped),"canvas_center":[canvas_center.x,canvas_center.y],
		"global_transform_with_canvas":transform_observation(control.get_global_transform_with_canvas()),
		"viewport_final_transform":transform_observation(control.get_viewport().get_final_transform()),
		"window_id":window.get_window_id(),"window_position":[window.position.x,window.position.y],
		"window_size":[window.size.x,window.size.y],"window_embedded":window.is_embedded(),
		"window_content_scale_factor":window.content_scale_factor,
		"window_content_scale_size":[window.content_scale_size.x,window.content_scale_size.y],
		"window_content_scale_mode":window.content_scale_mode,
		"root_window_id":root.get_window_id(),"root_size":[root.size.x,root.size.y],
		"root_content_scale_factor":root.content_scale_factor,
		"root_content_scale_size":[root.content_scale_size.x,root.content_scale_size.y]}

func popup_state(picker: OptionButton, popup: PopupMenu) -> Dictionary:
	return {"usec":Time.get_ticks_usec(),"visible":popup.visible,
		"window_id":popup.get_window_id(),"embedded":popup.is_embedded(),
		"position":[popup.position.x,popup.position.y],"size":[popup.size.x,popup.size.y],
		"content_scale_factor":popup.content_scale_factor,
		"selected_index":picker.selected,"selected_id":picker.get_selected_id(),
		"button_geometry":pointer_geometry(picker)}

func finish_popup_observation(picker: OptionButton, popup: PopupMenu, observation: Dictionary, connections: Array[Dictionary]) -> void:
	observation["after"] = popup_state(picker,popup)
	for connection: Dictionary in connections:
		var signal_value: Signal = connection.signal_value
		var callback: Callable = connection.callback
		if signal_value.is_connected(callback): signal_value.disconnect(callback)

func pick(picker: OptionButton, index: int) -> bool:
	var popup := picker.get_popup()
	var selected_before := picker.selected
	var observation := {"control":str(picker.get_path()),"requested_index":index,"requested_id":picker.get_item_id(index),
		"requested_text":picker.get_item_text(index),"before":popup_state(picker,popup),
		"events":[],"button_down_count":0,"gui_press_count":0,"about_to_popup_count":0,
		"activation_indices":[],"selection_indices":[]}
	popup_observations.append(observation)
	var connections: Array[Dictionary] = []
	var on_down := func() -> void:
		observation.button_down_count += 1
		observation.events.append({"event":"button_down","state":popup_state(picker,popup)})
	var on_up := func() -> void:
		observation.events.append({"event":"button_up","state":popup_state(picker,popup)})
	var on_gui := func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT and event.pressed: observation.gui_press_count += 1
			observation.events.append({"event":"gui_input","pressed":event.pressed,"button":event.button_index,
				"position":[event.position.x,event.position.y],"window_id":event.window_id,"state":popup_state(picker,popup)})
	var on_open := func() -> void:
		observation.about_to_popup_count += 1
		observation.events.append({"event":"about_to_popup","state":popup_state(picker,popup)})
	var on_hide := func() -> void:
		observation.events.append({"event":"popup_hide","state":popup_state(picker,popup)})
	var on_activate := func(activated: int) -> void:
		observation.activation_indices.append(activated)
		observation.events.append({"event":"index_pressed","index":activated,"state":popup_state(picker,popup)})
	var on_select := func(selected: int) -> void:
		observation.selection_indices.append(selected)
		observation.events.append({"event":"item_selected","index":selected,"state":popup_state(picker,popup)})
	for pair: Array in [[picker.button_down,on_down],[picker.button_up,on_up],[picker.gui_input,on_gui],
		[popup.about_to_popup,on_open],[popup.popup_hide,on_hide],[popup.index_pressed,on_activate],[picker.item_selected,on_select]]:
		pair[0].connect(pair[1])
		connections.append({"signal_value":pair[0],"callback":pair[1]})
	if not require(not popup.visible,"picker begins with its popup closed"):
		finish_popup_observation(picker,popup,observation,connections)
		return false
	await click(picker)
	observation["after_opening_click"] = popup_state(picker,popup)
	if not require(observation.button_down_count == 1 and observation.gui_press_count == 1 and observation.about_to_popup_count == 1,
		"actual OptionButton press opens its popup once"):
		finish_popup_observation(picker,popup,observation,connections)
		return false
	if not require(popup.visible,"real toolbar popup open: "+str(picker.get_path())+" lab="+str(panel.water_lab.window.visible)):
		finish_popup_observation(picker,popup,observation,connections)
		return false
	if not require(picker.selected == selected_before and observation.activation_indices.is_empty() and observation.selection_indices.is_empty(),
		"opening the material or policy menu does not accidentally select an item"):
		finish_popup_observation(picker,popup,observation,connections)
		return false
	popup.set_item_accelerator(index,KEY_F19)
	var key := InputEventKey.new()
	key.keycode = KEY_F19
	key.pressed = true
	var ok := require(popup.activate_item_by_event(key),"menu item activated")
	popup.set_item_accelerator(index,KEY_NONE)
	popup.hide()
	await process_frame
	# OptionButton intentionally omits item_selected for an unchanged choice.
	# PopupMenu index_pressed still witnesses the actual requested activation.
	# Action selectors such as the actor roster may reset their visible choice
	# inside the production callback; native effects are asserted by each caller.
	var expected_selections: Array = [index] if selected_before != index or picker.allow_reselect else []
	observation["expected_selection_indices"] = expected_selections
	ok = require(observation.activation_indices == [index] and observation.selection_indices == expected_selections,
		"requested menu item reaches the production picker callback") and ok
	finish_popup_observation(picker,popup,observation,connections)
	return ok

func capture(region: Rect2i) -> PackedInt32Array:
	var worker: RefCounted = host.simulation_worker
	var state: Dictionary = worker.paint_state()
	var admission: Dictionary = worker.paint_queue({"kind":"capture","region":region,
		"expected_generation":int(state.generation),"expected_revision":int(state.revision),"expected_tick":int(state.tick)})
	if not require(admission.status=="queued","native brush sample admitted"): return PackedInt32Array()
	if not await until(func()->bool: return worker.paint_state().receipt_ready,"native brush sample receipt"): return PackedInt32Array()
	var result: Dictionary = worker.paint_take_result()
	if not require(result.status=="completed","native brush sample completed"): return PackedInt32Array()
	return result.get("materials",PackedInt32Array())

func paint(pos: Vector2i, material: int, reflow_on_release: bool = false) -> bool:
	if not await pick(panel._material,panel._material.get_item_index(material)): return false
	if not require(panel.paint_editor.material_id==material,"native material picker selection"): return false
	panel._set_view(Vector2(pos)-Vector2(host.current_view_size)*0.5,host.current_view_size)
	await process_frame
	var radius: int = panel.paint_editor.radius()
	var region := Rect2i(pos-Vector2i(radius,radius),Vector2i(2*radius+1,2*radius+1))
	var expected := await capture(region)
	if not require(expected.size()==region.size.x*region.size.y,"complete pre-brush native sample"): return false
	var before_edits: Array = panel.applied.edits.duplicate(true)
	var count: int = panel.paint_editor.completed_actions
	if not await click_world_cell(pos, reflow_on_release): return false
	if not await until(func()->bool: return not panel.paint_editor.busy() and not host.simulation_worker.paint_state().busy,
		"real canvas brush acknowledged"): return false
	var completed: Dictionary = panel.paint_editor.last_receipt
	if not require(panel.paint_editor.completed_actions==count+1 and completed.get("status")=="completed"
		and panel.applied.edits!=before_edits and not panel.paint_editor.recovery_required(),
		"real canvas brush recorded at "+str(pos)): return false
	var cells := 0
	for y: int in region.size.y:
		for x: int in region.size.x:
			if (x-radius)*(x-radius)+(y-radius)*(y-radius)<=radius*radius:
				expected[y*region.size.x+x] = material
				cells += 1
	var actual: PackedInt32Array = await capture(region)
	var exact: bool = int(completed.get("applied",0))==cells and actual==expected
	if not exact:
		var examples: Array[Dictionary] = []
		var mismatches := 0
		for i: int in mini(expected.size(),actual.size()):
			if expected[i] != actual[i]:
				mismatches += 1
				if examples.size() < 12:
					examples.append({"cell":pos+Vector2i(i%region.size.x-radius,int(i/region.size.x)-radius),
						"expected":expected[i],"actual":actual[i]})
		print("WORKBENCH_EDGE_BRUSH_DIAGNOSTIC ",JSON.stringify({"side":panel.applied.get("extent",[]),
			"target":pos,"view_origin":host.camera_origin,"view_size":host.current_view_size,
			"content_rect":host.view_content_rect(),"world_view_size":host.world_view.size,
			"expected_cells":cells,"reported_applied":completed.get("applied",0),
			"expected_samples":expected.size(),"actual_samples":actual.size(),
			"mismatch_count":mismatches,"examples":examples}))
	return require(exact,"exact stored native brush disc at "+str(pos))

func active_water() -> String:
	for entry: Dictionary in host.tower_context.get("liquid_solver_policy",{}).get("assignments",[]):
		if entry.material==3: return entry.applied_family
	return ""

func receipt() -> Dictionary:
	return host.tower_context.get("liquid_construction_receipt",{}).get("workbench_conversion",{}).duplicate(true)

func uploaded_after(old_generation: int) -> bool:
	var snap: CyberSimulationSnapshot = host.latest_snapshot
	return host.last_uploaded_world_generation>old_generation and host.last_uploaded_world_generation==snap.render_world_generation \
		and host.last_uploaded_revision==snap.world_revision and snap.world_revision==snap.simulation_world_revision

func edge_case(side: int, negative: bool) -> void:
	panel._extent[0].value=side; panel._extent[1].value=side
	await click(button_named("New blank"))
	# World replacement needs the existing native-owner acknowledgement allowance,
	# not the short diagnostic-sample allowance. Elapsed waits remain in evidence.
	if not await until(func() -> bool: return host.pending_microscenario_apply.is_empty() and panel.applied.extent==[side,side],"fresh extent","main_ack_seconds"): return
	if panel._details.visible: await click(button_named("Details"))
	panel._brush.value=12
	# Every complete brush disc fits in the authored extent. Positive halo
	# inventory therefore witnesses transport, never a direct out-of-bounds write.
	var rim := Vector2i(12,96) if negative else Vector2i(side-24,side-13)
	var rock := Vector2i(64,60)
	if not await paint(rock,58,side==2048) or not await paint(rim,3): return
	# Left-edge Water spreads left from the top of a shelf, bottom-edge Water
	# falls through the last visible row. The production worker moves each.
	if negative:
		if not await paint(Vector2i(12,112),58): return
	else:
		if not await paint(Vector2i(side-64,side-13),14): return
	await click(button_named("Details"))
	await click(button_named("Play / Pause [P]"))
	if not await until(func() -> bool:
		return host.latest_snapshot.tick_index>=22 and not host.latest_snapshot.native_worker_participation.is_empty(),
		"22 real native ticks and optional worker sample"): return
	var participation: Dictionary = host.latest_snapshot.native_worker_participation.duplicate(true)
	require(participation.worker_capacity>=1 and participation.workers_observed>=1 and participation.phase_jobs.size()==4 and participation.native_tick_ms>=0,"sampled worker capacity, claimants, phase jobs and duration")
	require("logical CPUs" in panel._detail_label.text and "task claimants" in panel._detail_label.text,"Details displays scoped CPU metrics")
	await click(button_named("Details"))
	if not await until(func() -> bool: return host.latest_snapshot.native_worker_participation.is_empty(),"Details closed sampling off"): return
	await click(button_named("Play / Pause [P]"))
	if not await until(func() -> bool: return host.latest_snapshot.paused,"pause acknowledgement"): return
	await click(button_named("Details"))
	if not require(panel._liquids.preset_picker.selected==0 and active_water()=="freemass_v1","new canvas resets previous visual preset to native defaults"): return
	if not await open_water_lab(4): return
	if not await pick(panel._liquids.preset_picker,2): return # Water: pressure reference
	if not require(panel._liquids._validation.receipt.assignments.any(func(a: Dictionary)->bool:
		return a.material==3 and a.applied_family=="pressure_flow_v1"),"native menu stages selected Water solver"): return
	var generation: int = host.last_uploaded_world_generation
	await click(button_named("Apply liquid selection",panel.water_lab.window))
	if not await close_water_lab(): return
	if not await until(func() -> bool: return host.pending_microscenario_apply.is_empty() and active_water()=="pressure_flow_v1" and uploaded_after(generation),"Water switch after edge transport"): return
	var first := receipt()
	if not require(first.get("preserved_halo_visible_water",0)>0,"actually migrated native Water outside the canvas"): return
	require(first.water_before==first.water_after+first.get("clipped_visible_water",0),"visible Water transfer balance")
	if not negative:
		require(int(first.preserved_halo_materials.get(14,0))>0,"falling native Dust also retained beyond bottom edge")
	require(not host.microscenario_error and host.image.get_pixelv(rock).r8==58,"interior authored terrain retained")
	require(panel.message.contains("outside") or panel.message.contains("halo"),"reported out-of-canvas material")
	await click(button_named("Details"))
	generation = host.last_uploaded_world_generation
	# The standard roster now selects installed bodies. Place the model
	# through the production toolbar before choosing its authored instance.
	if not await pick(panel._model,panel._model_ids.find("midge")): return
	await click(button_named("Place at X/Y"))
	if not await until(func() -> bool: return host.pending_microscenario_apply.is_empty() and panel.selected_id()>0 and uploaded_after(generation),"same-solver actor edit after edge transport"): return
	var placed: int = panel.selected_id()
	if not await pick(panel._roster,panel._roster.get_item_index(placed)): return
	if not require(panel.pilot_id()==placed and panel.pilot_slot>=0,"installed roster pilots the exact placed aircraft"): return
	var second := receipt()
	require(active_water()=="pressure_flow_v1" and second.get("preserved_halo_visible_water",0)==first.preserved_halo_visible_water,"healthy actor edit retains native policy and halo")
	require(panel.applied.edits.size()>0 and host.image.get_pixelv(rock).r8==58,"starting recipe and live painted terrain survived")
	if not await until(func()->bool:
		return "active Water pressure_flow/reference" in panel._status.text and panel.message in panel._status.text,
		"acknowledged edit, quantity and active family visible in toolbar"): return
	cases.append({"side":side,"edge":"left" if negative else "bottom","switch":first,"edit":second,"workers":participation,"status":panel.message})
	var capture_dir := OS.get_environment("CYBERSAND_WORKBENCH_EDGE_CAPTURE")
	if not capture_dir.is_empty() and DisplayServer.get_name()!="headless":
		panel._set_view(Vector2(rim)-Vector2(host.current_view_size)*0.5,host.current_view_size)
		await process_frame
		await RenderingServer.frame_post_draw
		require(root.get_texture().get_image().save_png(capture_dir.path_join("water-edge-%d.png"%side))==OK,"saved rendered edge edit")
	await switch_out_of_pressure(cases.back(),rock,capture_dir)


func switch_out_of_pressure(record: Dictionary, rock: Vector2i, capture_dir: String) -> void:
	# Exercise the installed pressure solver. Recapture the resulting
	# inventory with an unchanged-policy edit immediately before leaving PF.
	var tick: int = host.latest_snapshot.tick_index
	await click(button_named("Step [.]"))
	if not await until(func()->bool: return not panel.step_pending and host.latest_snapshot.tick_index==tick+1 and active_water()=="pressure_flow_v1","PressureFlow stepped before switching away"): return
	var generation: int = host.last_uploaded_world_generation
	await click(button_named("Apply settings"))
	if not await until(func()->bool: return host.pending_microscenario_apply.is_empty() and uploaded_after(generation),"capture post-step pressure inventory"): return
	var baseline := receipt()
	if not require(not baseline.requested and baseline.water_after==record.edit.water_after and baseline.preserved_halo_visible_water>0,"PressureFlow retained whole-domain Water during the measured tick"): return

	await click(button_named("Details"))
	var editor = panel._liquids
	if not await open_water_lab(4): return
	if not await pick(editor.material_picker,editor.material_picker.get_item_index(3)): return
	var target := -1
	for i: int in range(editor._choices.size()):
		var choice: Dictionary = editor._choices[i]
		if choice.accepted and choice.family=="freemass_v1" and choice.variant=="reference":
			target = i
			break
	if not require(target>=0,"FreeMass/reference is admitted for Water"): return
	if not await pick(editor.family_picker,target): return
	if not require(active_water()=="pressure_flow_v1" and editor._validation.receipt.assignments.any(func(a: Dictionary)->bool:
		return a.material==3 and a.applied_family=="freemass_v1"),"FreeMass staged while PressureFlow still runs"): return
	generation = host.last_uploaded_world_generation
	await click(button_named("Apply liquid selection",panel.water_lab.window))
	if not await close_water_lab(): return
	if not await until(func()->bool: return host.pending_microscenario_apply.is_empty() and active_water()=="freemass_v1" and uploaded_after(generation),"native FreeMass installed after PressureFlow"): return
	var outgoing := receipt()
	require(outgoing.requested and outgoing.source_policy_sha256==baseline.target_policy_sha256 and outgoing.source_policy_sha256!=outgoing.target_policy_sha256,"conversion receipt identifies the actual outgoing pressure owner")
	require(outgoing.water_before==baseline.water_after and outgoing.water_before+outgoing.normalization_produced==outgoing.water_after+outgoing.normalization_consumed+outgoing.discarded_water_overfill+outgoing.clipped_visible_water,"whole-domain PF to FreeMass Water balance")
	require(outgoing.preserved_halo_materials==baseline.preserved_halo_materials and outgoing.preserved_halo_visible_water==baseline.preserved_halo_visible_water and outgoing.clipped_material_cells==0,"FreeMass retains the complete pressure halo")
	require(host.image.get_pixelv(rock).r8==58 and panel.applied.edits.size()>0 and panel.pilot_slot>=0,"rendered terrain, authored edits and flyer remain usable")
	if not await until(func()->bool: return "active Water freemass/reference" in panel._status.text and panel.message in panel._status.text,"FreeMass receipt visible in toolbar"): return
	record["outgoing_source"] = baseline
	record["outgoing"] = outgoing
	record["outgoing_status"] = panel.message
	if not capture_dir.is_empty() and DisplayServer.get_name()!="headless":
		await click(button_named("Details"))
		await RenderingServer.frame_post_draw
		require(root.get_texture().get_image().save_png(capture_dir.path_join("water-edge-%d-freemass.png"%record.side))==OK,"saved rendered outgoing Water solver")

func run() -> void:
	root.size=Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	host=load("res://main.tscn").instantiate()
	# This retained-edge conversion compares the original narrow FreeMass
	# law with PressureFlow, including its exact pre-switch cell inventory.
	host.workbench_water_options = {"workbench_wave_flow":false}
	root.add_child(host)
	panel=host.shared_workbench
	if await until(func()->bool: return not panel.applied.is_empty(),"blank workbench","main_ack_seconds"):
		var sidecars: String = panel._inventory_report({"water_before":0,"water_after":0,"clipped_thermal_cells":9,
			"clipped_gas_labels":3,"discarded_gas_amount":400,"clipped_gas_amount":400,
			"discarded_inertial_cells":5,"clipped_inertial_cells":3,"clipped_pressure_flow_cells":1},false)
		require("thermal state in 9 cells" in sidecars and "3 gas labels" in sidecars and "400 gas units (400 beyond storage)" in sidecars
			and "inertial state in 5 cells (3 beyond storage)" in sidecars and "pressure flow in 1 cells beyond storage" in sidecars,"formatter reports clipped state without any material cells")
		await edge_case(512,true)
		if failures.is_empty(): await edge_case(2048,false)
	host.queue_free()
	await process_frame
	await process_frame
	print("WORKBENCH_EDGE ",JSON.stringify({"checks":checks,"failures":failures,"cases":cases,
		"wait_observations":wait_observations,"pointer_observations":pointer_observations,"popup_observations":popup_observations,
		"execution_watchdogs":Watchdogs.identity()}))
	quit(int(not failures.is_empty()))
