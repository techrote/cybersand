extends "res://tools/qualify_workbench_strata.gd"

# Cumulative A / D / F witness. The retained donor campaigns still own their
# original populations; this adds the previously missing Strata/creative seam.
# Input goes through the real viewport/GUI route. It is hosted GUI execution,
# not OS automation or physical owner acceptance. No FocusHost override is used.
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")
const PixelCamera = preload("res://scripts/pixel_camera_transform.gd")
const FrameCoordinates = preload("res://tests/creative_framebuffer_coordinates.gd")
const CREATIVE_TOOLS := ["Brush","Eraser","Line","Rectangle","Outline","Select","Fill","Paste","Taper Line",
	"Curve","Mirror Line","Gradient","Texture","Pattern","Contour","Flip H","Flip V","Rotate 90",
	"Repeat Stamp","Tile","Gallery Stamp","Replace Material","GEN brush"]
const REGION := Rect2i(64,64,128,128)
var editor: Control
var arm := ""
var witness_path := ""
var edit_rows: Array[Dictionary] = []
var control_rows: Array[Dictionary] = []
var _finished := false


func _input_viewport(viewport: Viewport) -> Viewport:
	# Embedded windows receive OS events through their actual root surface.
	# Direct child-viewport dispatch bypasses that window routing in Godot.
	return root if viewport is Window and viewport != root and viewport.is_embedded() else viewport


func _input_point(viewport: Viewport, point: Vector2) -> Vector2:
	if _input_viewport(viewport) == root and viewport != root:
		return root.get_screen_transform().affine_inverse() * viewport.get_screen_transform() * point
	return point


func _mouse(viewport: Viewport, point: Vector2, pressed: bool, global_state: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.position = _input_point(viewport,point)
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	if global_state:
		# A long material popup overlaps its opener. Godot's opening-release
		# guard reads global Input state, which Viewport.push_input does not set.
		event.window_id = root.get_window_id()
		Input.parse_input_event(event)
	else:
		_input_viewport(viewport).push_input(event,true)


func _motion(viewport: Viewport, point: Vector2, relative: Vector2 = Vector2.ZERO, held: bool = false, global_state: bool = false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = _input_point(viewport,point)
	event.global_position = event.position
	event.relative = relative
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	if global_state:
		event.window_id = root.get_window_id()
		Input.parse_input_event(event)
	else:
		_input_viewport(viewport).push_input(event,true)


func _key(viewport: Viewport, code: Key, ctrl: bool = false, unicode_value: int = 0) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.unicode = unicode_value
	event.ctrl_pressed = ctrl
	event.pressed = true
	_input_viewport(viewport).push_input(event,true)
	event = event.duplicate()
	event.pressed = false
	_input_viewport(viewport).push_input(event,true)


func _button(node: Node, caption: String) -> BaseButton:
	if node is BaseButton and node.text == caption: return node
	for child: Node in node.get_children():
		var found := _button(child,caption)
		if found != null: return found
	return null


func _raw_click(control: Control, global_mouse: bool = false) -> void:
	var point: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	var pointer_route := {}
	if global_mouse:
		# parse_input_event updates Input but does not move the OS cursor. Keep
		# the real pointer, global Input motion and button stream on one route;
		# a native Windows popup must not see an unrelated outside pointer.
		_input_viewport(control.get_viewport()).warp_mouse(_input_point(control.get_viewport(),point))
		await process_frame
		pointer_route = {"control":str(control.get_path()),"window_id":root.get_window_id(),
			"requested":str(_input_point(control.get_viewport(),point)),
			"viewport_mouse":str(root.get_mouse_position()),"screen_mouse":str(DisplayServer.mouse_get_position())}
	_motion(control.get_viewport(),point,Vector2.ZERO,false,global_mouse)
	if global_mouse: Input.flush_buffered_events()
	var press_usec := Time.get_ticks_usec()
	_mouse(control.get_viewport(),point,true,global_mouse)
	if global_mouse: Input.flush_buffered_events()
	# A normal click releases before waiting for a potentially slow render.
	# Godot treats an opening hold of >=400ms as a drag-to-select gesture.
	if not global_mouse: await process_frame
	if global_mouse:
		pointer_route.press_to_release_usec = Time.get_ticks_usec() - press_usec
		pointer_route.pressed = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if control is OptionButton: pointer_route.popup_after_press = control.get_popup().visible
	_mouse(control.get_viewport(),point,false,global_mouse)
	if global_mouse: Input.flush_buffered_events()
	await process_frame
	if global_mouse:
		pointer_route.released = not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if control is OptionButton: pointer_route.popup_after_release = control.get_popup().visible
		if not record.has("global_pointer_routes"): record.global_pointer_routes = []
		record.global_pointer_routes.append(pointer_route)


func _reveal(control: Control) -> void:
	var layout: Node = wb.get("workspace_layout")
	if is_instance_valid(layout) and control.get_viewport() == wb.get_viewport() \
			and layout.shelf.is_ancestor_of(control):
		if layout.collapsed: await _raw_click(layout.collapse_button)
		for index: int in layout.tabs.get_tab_count():
			var page: Control = layout.tabs.get_tab_control(index)
			if page == control or page.is_ancestor_of(control):
				var bar: TabBar = layout.tabs.get_tab_bar()
				var point: Vector2 = bar.get_global_transform_with_canvas() * bar.get_tab_rect(index).get_center()
				_mouse(bar.get_viewport(),point,true)
				_mouse(bar.get_viewport(),point,false)
				await process_frame
				await process_frame
				layout.shelf.ensure_control_visible(control)
	await process_frame


func _click(control: Control, label: String, global_mouse: bool = false) -> bool:
	if not check(is_instance_valid(control),label+" exists"): return false
	await _reveal(control)
	if not check(control.is_visible_in_tree() and control.size.x > 0 and control.size.y > 0,
		label+" is visibly reachable"): return false
	if control is BaseButton and not check(not control.disabled,label+" is enabled"): return false
	control_rows.append({"label":label,"path":str(control.get_path()),
		"rect":str(control.get_global_rect()),"window":control.get_window().title})
	await _raw_click(control,global_mouse)
	return true


func _choose(selector: OptionButton, index: int, label: String, global_mouse: bool = false) -> bool:
	if not await _click(selector,label,global_mouse): return false
	var popup: PopupMenu = selector.get_popup()
	if not check(popup.visible,label+" actual popup opens"): return false
	popup.grab_focus()
	await process_frame
	var route := {"label":label,"wanted":index,"before":selector.selected,"focused_initial":popup.get_focused_item(),
		"mouse_route":"global_input" if global_mouse else "viewport"}
	# The real popup may initially have no focused row (-1). Home is not a
	# portable PopupMenu action; navigate the actual reported focus instead.
	for step: int in range(selector.item_count + 1):
		if popup.get_focused_item() == index: break
		_key(popup,KEY_DOWN)
		await process_frame
	route.focused_down = popup.get_focused_item()
	if not check(popup.get_focused_item() == index,label+" requested popup row reached"): return false
	_key(popup,KEY_ENTER)
	await process_frame
	route.after = selector.selected
	route.popup_visible = popup.visible
	if not record.has("option_routes"): record.option_routes = []
	record.option_routes.append(route)
	return check(selector.selected == index and not popup.visible,label+" actual keyboard selection applies")


func _name_save(value: String) -> bool:
	if not await _click(wb._name,"Authored start name"): return false
	_key(wb._name.get_viewport(),KEY_A,true)
	for character: String in value:
		_key(wb._name.get_viewport(),KEY_NONE,false,character.unicode_at(0))
	_key(wb._name.get_viewport(),KEY_ENTER)
	await process_frame
	return check(wb._name.text == value,"ordinary name field accepts keyboard input")


func _region_readback(region: Rect2i) -> PackedInt32Array:
	var worker: RefCounted = host.simulation_worker
	var state: Dictionary = worker.paint_state()
	var admitted: Dictionary = worker.paint_queue({"kind":"capture","region":region,
		"expected_generation":int(state.generation),"expected_revision":int(state.revision),
		"expected_tick":int(state.tick),"expected_authoring_generation":int(state.authoring_generation)})
	if not check(admitted.get("status") == "queued","independent region capture admitted"): return PackedInt32Array()
	if not await until(func() -> bool: return worker.paint_state().receipt_ready,"independent capture completes"):
		return PackedInt32Array()
	var receipt: Dictionary = worker.paint_take_result()
	if not check(receipt.get("status") == "completed" and receipt.get("materials") is PackedInt32Array,
		"independent capture supplies authoritative stored IDs"): return PackedInt32Array()
	return receipt.materials


func _edit_idle() -> bool:
	return idle() and not editor.busy()


func _published() -> bool:
	var state: Dictionary = host.simulation_worker.paint_state()
	return host.last_uploaded_revision == int(state.revision) \
		and host.last_uploaded_world_generation == int(state.generation)


func _pointer(cell: Vector2i) -> Vector2:
	var area: Rect2 = host.view_content_rect()
	var local: Vector2 = area.position + (Vector2(cell) + Vector2(0.5,0.5) \
		- Vector2(host.presentation_camera_origin())) * area.size / Vector2(host.current_view_size)
	return host.world_view.get_global_transform_with_canvas() * local


func _pixels() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _changed_pixels(before: Image, after: Image, changed: Dictionary,
		mapping: Transform2D, screen: Transform2D, content: Rect2) -> int:
	if before.get_size() != after.get_size(): return 0
	var low: Vector2 = mapping * Vector2(REGION.position)
	var high: Vector2 = mapping * Vector2(REGION.end)
	var bounds := Rect2i(Vector2i(low.min(high).floor()),Vector2i(low.max(high).ceil()) - Vector2i(low.min(high).floor()))
	bounds = bounds.intersection(Rect2i(Vector2i.ZERO,before.get_size()))
	var count := 0
	for y: int in range(bounds.position.y + 1,bounds.end.y,2):
		for x: int in range(bounds.position.x + 1,bounds.end.x,2):
			var point := Vector2(x,y)
			if not PixelCamera.content_contains_screen_sample(point + Vector2(0.5,0.5),content,screen): continue
			if not changed.has(PixelCamera.screen_to_cell(point,mapping)): continue
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			if absf(a.r-b.r) + absf(a.g-b.g) + absf(a.b-b.b) > 0.12: count += 1
	return count


func _gesture(tool: String, from: Vector2i, to: Vector2i, radius: int, material: int, label: String,
		use_existing_selection: bool = false) -> Dictionary:
	if use_existing_selection:
		# The first input after closing Water Lab must reach the canvas directly.
		# A tool popup or focus repair here would conceal a stranded-input defect.
		record.water_profile.canvas_selection = {"tool_index":editor.tools.selected,
			"material":editor.material_id,"picker_material":wb._material.get_selected_id(),"radius":int(wb._brush.value),
			"authored_material":int(wb.applied.material),"authored_radius":int(wb.applied.brush)}
		if not check(editor.tools.selected == CREATIVE_TOOLS.find(tool) and editor.material_id == material
			and wb._material.get_selected_id() == material and int(wb._brush.value) == radius,
			label+" retains the pre-Lab tool/material/radius without reselection"): return {}
	else:
		if not await _choose(editor.tools,CREATIVE_TOOLS.find(tool),label+" tool"): return {}
		editor.select_material(material)
		wb._brush.value = radius
	var before_ids: PackedInt32Array = await _region_readback(REGION)
	if not check(before_ids.size() == REGION.get_area(),label+" complete before-state"): return {}
	var plan: Dictionary = Shapes.rectangle(from,to,true,Setup.extent_of(wb.applied),262144) if tool == "Rectangle" \
		else Shapes.line(from,to,radius,Setup.extent_of(wb.applied),262144,tool == "Taper Line")
	if not check(plan.get("accepted",false),label+" bounded shape plan admitted: "+str(plan.get("error",""))): return {}
	var wanted: PackedInt32Array = before_ids.duplicate()
	var triples := PackedInt32Array()
	var changed := {}
	for index: int in range(0,plan.cells.size(),2):
		var point := Vector2i(plan.cells[index],plan.cells[index+1])
		if not REGION.has_point(point):
			check(false,label+" fixture crosses the readback region")
			return {}
		var slot: int = (point.y - REGION.position.y) * REGION.size.x + point.x - REGION.position.x
		if wanted[slot] != material: changed[point] = true
		wanted[slot] = material
		triples.append_array([point.x,point.y,material])
	if not check(changed.size() >= 8,label+" changes nontrivial authoritative cells"): return {}
	if not await until(_published,label+" baseline publication"): return {}
	editor._overlay.visible = false
	var before: Image = await _pixels()
	var mapping: Transform2D = host.presentation_camera_screen_transform()
	var screen: Transform2D = host._world_view_screen_transform()
	var content: Rect2 = host.view_content_rect()
	var offset: Vector2 = FrameCoordinates.viewport_texture_offset(root,before.get_size())
	if not check(offset.is_finite(),label+" supported framebuffer mapping"): return {}
	editor._overlay.visible = true
	var a := _pointer(from)
	var b := _pointer(to)
	var began := Time.get_ticks_usec()
	_motion(root,a)
	_mouse(root,a,true)
	_motion(root,b,b-a,true)
	await RenderingServer.frame_post_draw
	check(editor.dragging and editor.anchor == from and editor.cursor == to,label+" actual GUI drag reaches intended cells")
	if tool == "Taper Line":
		var preview := PackedInt32Array()
		for span: Rect2i in editor._overlay._line_spans:
			for x: int in range(span.position.x,span.end.x): preview.append_array([x,span.position.y])
		check(not editor._overlay._line_bounds_only and preview == plan.cells,
			label+" actual displayed taper preview equals exact application mask")
	_mouse(root,b,false)
	if not await until(_edit_idle,label+" actual native edit completes"): return {}
	var receipt_at := Time.get_ticks_usec()
	var receipt: Dictionary = editor.last_receipt.duplicate(true)
	check(receipt.get("status") == "completed" and receipt.get("cells") == triples,
		label+" native receipt contains the complete ordered shape")
	check(int(receipt.get("applied",-1)) == triples.size()/3,label+" no dropped shape cells")
	if arm != "scalar": check(int(receipt.get("native_slice_calls",0)) > 0,label+" actual native slice ABI executed")
	else: check(not receipt.has("native_slice_calls"),label+" retained scalar executor used")
	check(await _region_readback(REGION) == wanted,label+" full native readback including unchanged surrounding cells")
	if not await until(_published,label+" final publication"): return {}
	editor._overlay.visible = false
	var samples := 0
	var after: Image
	for frame: int in 12:
		after = await _pixels()
		if not host.presentation_camera_screen_transform().is_equal_approx(mapping) \
			or not host._world_view_screen_transform().is_equal_approx(screen) \
			or not host.view_content_rect().is_equal_approx(content) \
			or FrameCoordinates.viewport_texture_offset(root,after.get_size()) != offset:
			check(false,label+" framebuffer mapping changed during observation")
			break
		samples = _changed_pixels(before,after,changed,
			FrameCoordinates.in_texture(mapping,offset),FrameCoordinates.in_texture(screen,offset),content)
		if samples >= 8: break
	editor._overlay.visible = true
	check(samples >= 8,label+" authoritative changed cells become actual visible pixels")
	if not output.is_empty():
		before.save_png(output.path_join(label+"-before.png"))
		if after != null: after.save_png(output.path_join(label+"-after.png"))
	edit_rows.append({"label":label,"tool":tool,"arm":arm,"applied":receipt.get("applied",0),
		"native_slice_calls":receipt.get("native_slice_calls",0),"visible_samples":samples,
		"changed_cells":changed.size(),"input_to_receipt_usec":receipt_at-began,
		"input_to_observed_visible_usec":Time.get_ticks_usec()-began,
		"measurement_scope":"instrumented functionality witness, not a throughput benchmark",
		"before_sha256":digest(before_ids.to_byte_array()),"after_sha256":digest(wanted.to_byte_array())})
	return {"before":before_ids,"after":wanted}


func _history(pair: Dictionary, label: String) -> void:
	if pair.is_empty(): return
	if not await _click(editor._undo_button,label+" Undo"): return
	if not await until(_edit_idle,label+" Undo completes"): return
	check(await _region_readback(REGION) == pair.before,label+" Undo restores all relevant native cells")
	if not await _click(editor._redo_button,label+" Redo"): return
	if not await until(_edit_idle,label+" Redo completes"): return
	check(await _region_readback(REGION) == pair.after,label+" Redo restores all relevant native cells")


func _complete_hashes() -> Dictionary:
	var presentation: Dictionary = strata.document().presentation.duplicate(true)
	if presentation.solo == "play":
		for layer: String in ["scripted","effects","background"]:
			var refusal: Dictionary = strata.layer_owner.capture_region(layer,Rect2i(0,0,1,1))
			check(not refusal.get("ok",false) and str(refusal.get("error","")).contains("solo-filtered"),
				"solo-filtered "+layer+" capture remains explicitly refused")
	if not check(strata.set_presentation({"enabled":true,"mode":"stack","solo":""}),
		"all material planes visibly admitted for independent capture"): return {}
	var hashes: Dictionary = await all_native_hashes()
	check(strata.set_presentation(presentation),"independent capture restores the reviewed presentation")
	return hashes


func _inventory() -> void:
	var tools: Array[String] = []
	for index: int in editor.tools.item_count: tools.append(editor.tools.get_item_text(index))
	check(tools == Array(CREATIVE_TOOLS),"all 23 creative tools preserve names, order and accessibility")
	check(editor.MAX_CELLS == 262144 and editor.MAX_HISTORY == 32 and editor.HISTORY_CELLS == 1048576,
		"authoring operation and history capacities unchanged")
	var creative := _button(editor,"Creative…")
	if await _click(creative,"Creative settings"):
		check(editor._creative_popup.visible,"actual Creative settings popup opens")
		check(editor._secondary_select.item_count > 0 and editor._gallery_select.item_count == 8,
			"secondary material and all gallery specimens remain reachable")
		if await _click(_button(editor._creative_popup,"Done"),"Creative Done"):
			check(not editor._creative_popup.visible,"Creative popup closes through its real control")
		root.grab_focus()
		await process_frame
	var layout: Node = wb.get("workspace_layout")
	if check(is_instance_valid(layout),"ordinary cumulative workspace layout exists"):
		if await _click(layout.collapse_button,"Collapse control shelf"):
			check(layout.collapsed and layout.stop_button.is_visible_in_tree(),"compact view preserves Stop/Cancel and restore")
		if await _click(layout.collapse_button,"Restore control shelf"):
			check(not layout.collapsed,"control shelf restores without application restart")
	record.creative_tools = tools
	record.ordinary_policy = Array(wb.applied.liquid_policy)
	record.ordinary_execution = {"arm":arm,"scalar_default_process":arm == "scalar"}


func _native_water() -> Dictionary:
	return host._launcher_native_water_observation()


func _check_pressure_policy(observation: Dictionary, label: String, variant: String = "cached_dormant") -> bool:
	var policy: Dictionary = observation.get("policy",{})
	var status: Dictionary = observation.get("status",{})
	var water: Array = []
	for assignment: Dictionary in policy.get("assignments",[]):
		if int(assignment.get("material",-1)) == Setup.WATER: water.append(assignment)
	check(int(observation.get("world_generation",-1)) == int(host.simulation_worker.paint_state().generation)
		and int(observation.get("snapshot_serial",0)) > 0,label+" observed current published native owner")
	check(int(policy.get("session_generation",0)) > 0
		and int(policy.get("session_generation",0)) == int(status.get("session_generation",-1))
		and status.get("healthy",false) == true,label+" policy/configuration share one healthy native session")
	check(water.size() == 1 and water[0].get("applied_family","") == "pressure_flow_v1"
		and water[0].get("applied_variant","") == variant
		and status.get("enabled",true) == false,label+" actual PressureFlow "+variant+" with Wave off")
	check(not policy.get("envelope",[]).is_empty() and str(policy.get("policy_hash","")).length() == 64
		and int(policy.get("maximum_rule_radius",0)) == int(wb.applied.rule_radius),
		label+" actual policy envelope/hash/radius agree with the authored state")
	return failures.is_empty()


func _primary_defaults() -> bool:
	var observation := _native_water()
	record.primary_launch = {"arguments":Array(OS.get_cmdline_user_args()),"native_water":observation}
	if not check(OS.get_cmdline_user_args() == PackedStringArray(["--workbench"]),
		"authoring uses the actual primary --workbench entry policy"): return false
	if not _check_pressure_policy(observation,"Primary launch"): return false
	var options: Dictionary = observation.status.get("construction_options",{})
	check(int(observation.policy.maximum_rule_radius) == 2 and options.get("pressure_bulk_transport",false) == true
		and int(options.get("pressure_bulk_ballistic_pour",-1)) == 8 and options.get("pressure_bulk_inertia",false) == true
		and options.get("workbench_ballistic",false) == true,
		"accepted primary native PF bulk, pour 8, inertia and ballistic defaults are actually applied")
	var identity := _policy_identity(observation)
	var decoded: Dictionary = JSON.parse_string(JSON.stringify(identity))
	check(saved_policy_matches(decoded,identity),"JSON numeric representation preserves exact native policy identity")
	var fractional: Dictionary = decoded.duplicate(true)
	fractional.envelope[0] = float(fractional.envelope[0]) + 0.5
	check(not saved_policy_matches(fractional,identity),"fractional policy word is refused without truncation")
	var nonnumeric: Dictionary = decoded.duplicate(true)
	nonnumeric.envelope[0] = str(nonnumeric.envelope[0])
	check(not saved_policy_matches(nonnumeric,identity),"nonnumeric policy word is refused without coercion")
	var wrong_radius: Dictionary = decoded.duplicate(true)
	wrong_radius.rule_radius = float(wrong_radius.rule_radius) + 0.5
	check(not saved_policy_matches(wrong_radius,identity),"fractional saved radius is refused")
	var wrong_hash: Dictionary = decoded.duplicate(true)
	wrong_hash.policy_hash = "wrong"
	check(not saved_policy_matches(wrong_hash,identity),"different saved policy hash is refused")
	return failures.is_empty()


func _policy_identity(observation: Dictionary) -> Dictionary:
	var policy: Dictionary = observation.get("policy",{})
	return {"envelope":Array(policy.get("envelope",[])),"policy_hash":str(policy.get("policy_hash","")),
		"rule_radius":int(policy.get("maximum_rule_radius",0)),"normalize":bool(wb.applied.normalize)}


static func saved_policy_matches(saved: Dictionary, applied: Dictionary) -> bool:
	# Godot JSON decodes numbers as float; Array/Dictionary equality treats
	# those differently from native int32 values. Compare every exact number,
	# rejecting fractional, missing, nonnumeric or differently sized content.
	var words: Variant = saved.get("envelope")
	var expected: Variant = applied.get("envelope")
	if not words is Array or not expected is Array or words.is_empty() or words.size() != expected.size():
		return false
	for index: int in words.size():
		if typeof(words[index]) not in [TYPE_INT,TYPE_FLOAT] \
			or typeof(expected[index]) != TYPE_INT or float(words[index]) != float(expected[index]):
			return false
	var radius: Variant = saved.get("rule_radius")
	return typeof(radius) in [TYPE_INT,TYPE_FLOAT] and float(radius) == float(applied.rule_radius) \
		and typeof(saved.get("normalize")) == TYPE_BOOL and saved.normalize == applied.normalize \
		and typeof(saved.get("policy_hash")) == TYPE_STRING and saved.policy_hash == applied.policy_hash


func _apply_saved_water_profile() -> Dictionary:
	if not await _click(_button(wb,"Water Lab…"),"Open Water Lab for saved policy"): return {}
	var lab: Window = wb.water_lab.window
	if not check(lab.visible,"actual Water Lab window opens"): return {}
	var tabs: TabContainer = wb.water_lab.tabs
	if tabs.current_tab != 0:
		var bar: TabBar = tabs.get_tab_bar()
		var point: Vector2 = bar.get_global_transform_with_canvas() * bar.get_tab_rect(0).get_center()
		_mouse(bar.get_viewport(),point,true)
		_mouse(bar.get_viewport(),point,false)
		await process_frame
	if not check(tabs.current_tab == 0 and tabs.get_current_tab_control().is_visible_in_tree(),
		"Solvers & scenes is the visible native configuration page"): return {}
	var picker: OptionButton = wb.water_spray._profile_picker
	if not check(picker.get_item_text(1) == "PF standard · calm reservoirs","selected supported PF standard profile exists"): return {}
	if not await _choose(picker,1,"PF standard profile"): return {}
	var before: Dictionary = _native_water()
	if not _check_pressure_policy(before,"Pre-profile native policy"): return {}
	var generation: int = host.simulation_worker.paint_state().generation
	var worker_id: int = host.simulation_worker.get_instance_id()
	if not await _click(_button(lab,"Stage Water profile"),"Stage supported PF standard profile"): return {}
	# The primary entry already uses cached_dormant. Explicitly customize the
	# staged profile with an admitted same-family variant so persistence must
	# restore a changed policy, not merely repeat the fresh-process default.
	var solver: OptionButton = wb.water_spray._studio_solver
	if not check(solver.get_item_text(3) == "PressureFlow · cached","admitted cached variant is directly accessible"): return {}
	if not await _choose(solver,3,"Customize PF standard with cached policy"): return {}
	check(Array(wb._liquids.requested_policy) != Array(before.policy.envelope),
		"customized staged policy actually differs from the native baseline")
	var staged: Dictionary = _native_water()
	check(int(host.simulation_worker.paint_state().generation) == generation
		and staged.get("policy",{}) == before.get("policy",{})
		and staged.get("status",{}).get("construction_options",{}) == before.get("status",{}).get("construction_options",{}),
		"profile staging leaves the actual native owner, policy and construction settings unchanged")
	if not await _click(_button(lab,"Apply solver / tuning"),"Apply PF standard tuning with explicit cached variant"): return {}
	if not await until(func() -> bool: return _edit_idle() and _published() \
		and int(host.simulation_worker.paint_state().generation) != generation,
		"supported PF profile receives actual retained-cell native replacement",180000): return {}
	var applied: Dictionary = _native_water()
	if not _check_pressure_policy(applied,"Applied customized PF standard","cached"): return {}
	check(Array(applied.policy.envelope) != Array(before.policy.envelope)
		and applied.policy.policy_hash != before.policy.policy_hash,
		"applied native policy envelope and hash differ from the pre-profile baseline")
	var options: Dictionary = applied.status.get("construction_options",{})
	check(options.get("pressure_bulk_transport",true) == false
		and int(options.get("pressure_bulk_ballistic_pour",-1)) == 0
		and options.get("pressure_bulk_inertia",true) == false and options.get("workbench_ballistic",true) == false,
		"PF standard tuning with cached variant is applied natively, not merely selected or staged")
	check(host.simulation_worker.get_instance_id() == worker_id and strata.has_document(),
		"Water profile application retains the worker and layered authored document")
	var persistent := _policy_identity(applied)
	check(Array(wb.applied.liquid_policy) == persistent.envelope,
		"authored save policy matches the actual native policy envelope")
	record.water_profile = {"index":1,"label":picker.get_item_text(1),"staging_preserved_world":true,
		"policy_customization":{"family":"pressure_flow_v1","variant":"cached","selector_index":3},
		"native_before":before,"native_applied":applied,"persistent":persistent,
		"persistence_scope":"liquid policy, rule radius and normalization; session construction tuning is not serialized"}
	if not await _click(_button(lab,"Close Water Lab"),"Close Water Lab after native Apply"): return {}
	check(not lab.visible,"Water Lab closes without stranding authoring input")
	await process_frame
	return persistent if failures.is_empty() else {}


func _author() -> void:
	if not check(not FileAccess.file_exists(Setup._path(save_name)),"pristine authored save path"): return
	await _inventory()
	wb._set_view(Vector2.ZERO,Vector2i(512,288))
	await process_frame
	var ordinary := await _gesture("Rectangle",Vector2i(96,96),Vector2i(127,127),0,40,"legacy-workbench")
	await _history(ordinary,"Legacy Workbench")
	var erased := await _gesture("Eraser",Vector2i(111,111),Vector2i(111,111),3,0,"legacy-eraser")
	await _history(erased,"Legacy Eraser")
	record.witness_D = {"scope":"ordinary Workbench controls, GUI input, exact paint/history before any Strata use",
		"scalar_defaults_covered":arm == "scalar","primary_defaults_checked":true,"completed":not ordinary.is_empty()}
	strata = wb.ensure_strata()
	var before_generation: int = host.simulation_worker.paint_state().generation
	if not check(strata.load_demo("industrial-valley",41001),"selected seeded Strata environment submitted"): return
	if not await until(func() -> bool: return _edit_idle() and strata.has_document() \
		and int(host.simulation_worker.paint_state().generation) > before_generation,"Strata native owners installed",180000): return
	var owners: Dictionary = strata.layer_owner.stats()
	check(owners.native_world_count == 3 and not owners.owns_play_world,"three static decorative owners and one borrowed Play")
	check(strata.set_presentation({"enabled":true,"active":"play","solo":"play"}),"selected Play remains authorable")
	wb._set_view(Vector2.ZERO,Vector2i(512,288))
	await process_frame
	var large := await _gesture("Rectangle",REGION.position,REGION.end-Vector2i.ONE,0,40,"strata-16384")
	if large.is_empty(): return
	var taper := await _gesture("Taper Line",Vector2i(88,96),Vector2i(170,145),6,31,"strata-taper")
	if taper.is_empty(): return
	await _history(taper,"Strata taper")
	record.witness_A = {"scene":"industrial-valley","seed":41001,"large_cells":16384,
		"taper_preview_and_native_readback":true,"history":true}
	var hashes: Dictionary = await _complete_hashes()
	if not failures.is_empty(): return
	# Configure the next canvas gesture before entering Water Lab. Its first
	# post-close input must not touch a selector or change focus indirectly.
	# Native Concrete is admitted by the ordinary palette but absent from the
	# legacy authored material selector. Preserve that field honestly while
	# requiring the acknowledged retained-cell Apply to keep the paint choice.
	var legacy_material: int = int(wb.applied.material)
	if not await _choose(wb._material,wb._material.get_item_index(40),"Pre-Lab ordinary material change",true): return
	if not await _choose(wb._material,wb._material.get_item_index(31),"Pre-Lab authored paint material",true): return
	wb._brush.value = 4
	if not check(editor.material_id == 31 and wb._material.get_selected_id() == 31
		and 31 not in Setup.MATERIALS and int(wb.applied.material) == legacy_material
		and int(wb._brush.value) == 4 and int(wb.applied.brush) == 4,
		"ordinary native material/radius selection preserves the legacy authored material boundary"): return
	var pre_lab_selection := {"tool_index":editor.tools.selected,"material":editor.material_id,
		"picker_material":wb._material.get_selected_id(),"radius":int(wb._brush.value),
		"authored_material":legacy_material,"authored_radius":int(wb.applied.brush)}
	var water_policy: Dictionary = await _apply_saved_water_profile()
	if water_policy.is_empty(): return
	record.water_profile.pre_lab_selection = pre_lab_selection
	check(await _complete_hashes() == hashes,"native profile Apply preserves all four exact authored material planes")
	if not failures.is_empty(): return
	var after_lab := await _gesture("Taper Line",Vector2i(85,78),Vector2i(174,78),4,31,"post-water-lab-taper",true)
	if after_lab.is_empty(): return
	await _history(after_lab,"Post Water Lab taper")
	if not failures.is_empty(): return
	record.water_profile.canvas_input_restored = true
	record.water_profile.post_lab_input_route = "canvas_first_no_tool_reselection"
	hashes = await _complete_hashes()
	if not failures.is_empty(): return
	if not await _name_save(save_name): return
	if not await _click(_button(wb,"Save start [Ctrl+S]"),"Save complete layered authored start"): return
	check(FileAccess.file_exists(Setup._path(save_name)),"ordinary save writes the authored composition")
	var witness := {"schema":"mainline-feature-authoring-save-v1","source_revision":record.source_revision,
		"process_id":OS.get_process_id(),"arm":arm,"hashes":hashes,"water_policy":water_policy,
		"save_sha256":FileAccess.get_sha256(Setup._path(save_name))}
	var file := FileAccess.open(witness_path,FileAccess.WRITE)
	if check(file != null,"independent native persistence witness can be written"):
		file.store_string(JSON.stringify(witness,"\t")+"\n")
		file.close()
	record.authored_save = witness


func _reopen() -> void:
	var witness: Variant = JSON.parse_string(FileAccess.get_file_as_string(witness_path))
	if not check(witness is Dictionary and witness.get("schema") == "mainline-feature-authoring-save-v1",
		"previous-process native persistence witness exists"): return
	if not check(witness.source_revision == record.source_revision and witness.arm == arm \
		and int(witness.process_id) != OS.get_process_id(),"fresh process and exact cumulative source identified"): return
	if not check(FileAccess.get_sha256(Setup._path(save_name)) == witness.save_sha256,"authored save bytes unchanged"): return
	if not await _name_save(save_name): return
	if not await _click(_button(wb,"Load start"),"Load complete layered authored start"): return
	strata = wb.ensure_strata()
	if not await until(func() -> bool: return _edit_idle() and _published() and strata.has_document(),"fresh-process four-plane native admission",180000): return
	check(await _complete_hashes() == witness.hashes,"fresh process restores exact native material planes")
	var reopened_water: Dictionary = _native_water()
	if not _check_pressure_policy(reopened_water,"Fresh reopened policy","cached"): return
	var water_policy := _policy_identity(reopened_water)
	check(saved_policy_matches(witness.get("water_policy",{}),water_policy)
		and Array(wb.applied.liquid_policy) == water_policy.envelope,
		"fresh process restores exact native policy envelope/hash/radius and authored normalization")
	wb._set_view(Vector2.ZERO,Vector2i(512,288))
	await process_frame
	var continued := await _gesture("Taper Line",Vector2i(85,171),Vector2i(174,171),4,31,"reopened-taper")
	await _history(continued,"Reopened taper")
	var tick: int = host.simulation_worker.paint_state().tick
	if await _click(_button(wb,"Play / Pause [P]"),"Resume reopened native World"):
		check(await until(func() -> bool: return int(host.simulation_worker.paint_state().tick) > tick,
			"reopened native World actually advances"),"continued native simulation after fresh-process authoring")
		await _click(_button(wb,"Play / Pause [P]"),"Pause reopened native World")
		await until(func() -> bool: return bool(host.simulation_worker.paint_state().paused),"native pause acknowledged")
	record.witness_F = {"fresh_process":true,"exact_four_plane_hashes":witness.hashes,
		"continued_edit":not continued.is_empty(),"continued_native_tick":host.simulation_worker.paint_state().tick,
		"before_continuation_tick":tick,"water_policy":water_policy,"native_water":reopened_water,
		"session_construction_settings_persisted":false,
		"persistence_scope":"supported authored start and native liquid policy/radius; session construction tuning, physical continuation and Undo stack are not serialized"}


func run() -> void:
	phase = OS.get_environment("FEATURE_AUTHORING_PHASE")
	arm = OS.get_environment("FEATURE_AUTHORING_ARM")
	output = OS.get_environment("FEATURE_AUTHORING_EVIDENCE")
	scene_id = "industrial-valley"
	save_name = "mainline-feature-authoring-001-"+arm
	witness_path = "user://"+save_name+".witness.json"
	var native_path := "res://addons/cybersand_native/bin/" + ("cybersand_native.windows.x86_64.dll" \
		if OS.get_name() == "Windows" else "libcybersand_native.linux.x86_64.so")
	record = {"schema":"mainline-feature-authoring-v1","source_revision":OS.get_environment("CYBERSAND_SOURCE_REVISION"),
		"source_tree":OS.get_environment("CYBERSAND_SOURCE_TREE"),"phase":phase,"arm":arm,
		"godot":Engine.get_version_info().string,"native_path":native_path,"native_sha256":FileAccess.get_sha256(native_path),
		"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_driver_name(),
		"adapter":RenderingServer.get_video_adapter_name(),"process_id":OS.get_process_id(),"window":[1920,1080],
		"claim":"provisional combined-source development evidence until corrected foundation is accepted on main"}
	if not check(DisplayServer.get_name() != "headless","graphical execution is required") \
		or not check(phase in ["author","reopen"] and arm in ["scalar","native-single","native-burst"],"explicit bounded phase/arm") \
		or not check(str(record.source_revision).length() == 40 and str(record.source_tree).length() == 40,"exact candidate identity required"):
		finish(); return
	check((OS.get_environment("CYBERSAND_PAINT_NATIVE_SLICES") == "1") == (arm != "scalar"),"native slice opt-in matches selected arm")
	check((OS.get_environment("CYBERSAND_PAINT_NATIVE_BURST") == "1") == (arm == "native-burst"),"native burst opt-in matches selected arm")
	check(OS.get_environment("CYBERSAND_PAINT_CONTRACT_GATES") != "1" \
		and OS.get_environment("CYBERSAND_PAINT_CONTRACT_SAME_CYCLE") != "1","real GUI witness has no artificial owner timing barrier")
	if not output.is_empty(): DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1920,1080)
	set_meta("cybersand_feature","shared_workbench")
	host = load("res://main.tscn").instantiate()
	root.add_child(host)
	current_scene = host
	wb = host.shared_workbench
	editor = wb.paint_editor
	if await until(_edit_idle,"ordinary cumulative native Workbench startup",180000):
		root.grab_focus()
		await process_frame
		if await until(_published,"primary native state actually published") and _primary_defaults():
			if phase == "author": await _author()
			else: await _reopen()
	finish()


func finish() -> void:
	if _finished: return
	_finished = true
	var retained_owner: RefCounted = strata.layer_owner if is_instance_valid(strata) else null
	if is_instance_valid(host): host.queue_free()
	await process_frame
	await process_frame
	if retained_owner != null:
		var retired: Dictionary = retained_owner.stats()
		check(retired.native_world_count == 0 and retired.pending_native_world_count == 0,
			"ordinary teardown retires all three decorative native owners")
		record.teardown = retired
	record.edits = edit_rows
	record.controls = control_rows
	record.checks = checks
	record.failures = failures
	record.completed = failures.is_empty()
	record.natural_teardown_observed = true
	if not output.is_empty():
		var file := FileAccess.open(output.path_join("authoring-"+phase+".json"),FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(record,"\t")+"\n")
			file.close()
	print("MAINLINE_FEATURE_AUTHORING ",JSON.stringify(record))
	quit(0 if failures.is_empty() else 1)
