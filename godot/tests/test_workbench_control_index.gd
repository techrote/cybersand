extends "res://tests/test_workbench_session_lifetime.gd"

# Use the actual Workbench and keyboard routing. This is a GUI regression,
# not physical keyboard qualification. Set CYBERSAND_PIXELBOATS_OUTPUT for PNGs.
func _press(window: Window, code: Key, ctrl: bool = false) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = ctrl
	window.push_input(event,true)
	event.pressed = false
	window.push_input(event,true)


func _first() -> Dictionary:
	var actions: Node = ui.actions
	if actions._visible_ids.is_empty(): return {}
	return actions.control_index.rows.get(actions._visible_ids[0],{})


func _submit() -> void:
	var actions: Node = ui.actions
	_press(actions.palette,KEY_ENTER)
	for i: int in 4: await process_frame


func exercise() -> bool:
	if not await until(paused_publication,"inlet ready to inspect"): return false
	root.size = Vector2i(1280,720)
	var actions: Node = ui.actions
	var layout: Node = ui.workspace_layout
	var before: Dictionary = ui.applied.duplicate(true)
	var cast := identity()
	var ticks := [native_tick(),physical_tick()]
	var active: String = ui.simulation_scope.mode
	var push: SpinBox = ui.water_spray._wave_fields.workbench_wave_body_push
	var push_before := push.value
	layout.set_text_scale(150)
	layout.set_collapsed(true)
	await process_frame
	_press(root,KEY_K,true)
	await process_frame
	if not check(actions.palette.visible and actions.search.has_focus() and actions.control_tabs.current_tab == 0,
			"Ctrl+K still opens Commands with focus"): return false
	actions.search.text = "fit world"
	actions._refresh_results()
	check(actions._visible_ids == ["camera.fit_world"],"ordinary command ranking preserved")
	check(actions.control_index.rows.is_empty(),"commands alone do not scan panels")
	var begin := Time.get_ticks_usec()
	actions.search.text = "?simulation area"
	actions._refresh_results()
	var elapsed := Time.get_ticks_usec()-begin
	await process_frame
	await process_frame
	check(actions.control_tabs.current_tab == 1 and _first().get("field") == ui.simulation_scope.picker.get_instance_id(),
		"? selects the real area picker")
	check("Active" in actions.detail.text and "Apply area" in actions.detail.text,"requested vs active and apply instructions")
	var scope: RefCounted = ui.simulation_scope
	var original: int = scope.picker.selected
	scope.picker.select(scope.MODES.find("buffered"))
	scope._stage()
	var report: String = actions.control_index.describe(_first())
	check("Staged · Visible + border" in report and "Requested · Whole canvas" in report and "Active · " in report and scope.mode == active,
		"read current staging independently from requested and acknowledged work")
	scope.picker.select(original)
	scope._stage()
	check(layout.collapsed and not ui._details.visible,"search alone keeps shelf folded")
	check(actions.results.size.y > 65 and actions.detail.size.x <= actions.palette.size.x,
		"readable scroll owner and result area at 150%")
	var count: int = actions.control_index.rows.size()
	evidence.append({"fields_and_routes":count,"first_lookup_us":elapsed,"text_percent":layout.text_scale,
		"window":str(actions.palette.size),"results":str(actions.results.size)})
	for route: String in actions.control_index.EDITORS:
		check(actions.control_index.rows.has(route),"available editor route "+route)
	for mode: String in actions.control_index.DESTINATIONS:
		check(actions.control_index.rows.has("nav."+mode),"available workspace destination "+mode)
	for phrase: String in ["PixelTanks","support friction","Course","body push","Native Pixel","Damp","WideWorld","ObjectShard","weather","travel kit","transfer quay","strata","architecture","generator"]:
		check(not actions.control_index.matching(phrase.to_lower().split(" ",false)).is_empty(),"discoverable "+phrase)
	check(not is_instance_valid(ui._actor_panel) and not ui.water_lab.window.visible,
		"search does not construct lazy labs or open mounted ones")
	await capture("01-simulation-area",actions.palette)
	await _submit()
	check(not actions.palette.visible and actions.control_index.rows.is_empty(),"closing discards the field index")
	check(ui.simulation_scope.picker.is_visible_in_tree() and ui._details.visible and not layout.collapsed,
		"Enter reveals the original field behind the collapsed shelf")
	check(layout.shelf.get_global_rect().intersects(ui.simulation_scope.picker.get_global_rect()),"area picker scrolled into view")
	await capture("02-shelf")
	layout.set_text_scale(100)
	layout.toggle_group("camera")
	ui.navigator.set_compact(true)
	if not check(actions.open_controls("camera mode"),"find hidden camera group"): return false
	check(not ui._camera.is_visible_in_tree(),"typing a query leaves camera controls hidden")
	await _submit()
	check(ui._camera.is_visible_in_tree() and layout.group_visible("camera"),"Enter restores the field from compact view")
	if not check(actions.open_controls("support friction"),"open lazy actor search"): return false
	await _submit()
	if not check(is_instance_valid(ui._actor_panel) and ui._actor_panel.visible,"opens Configuration only on explicit entry"): return false
	check(ui._actor_panel.tabs.get_tab_title(ui._actor_panel.tabs.current_tab) == "Physics","selects appropriate actor tab")
	ui._actor_panel.hide()
	await process_frame
	if not check(actions.open_controls("support friction"),"return to mounted actor fields"): return false
	check(_first().get("field") == ui._actor_panel.support_friction.get_instance_id() and "outriggers" in actions.detail.text,
		"mounted contextual field precedes launch hint and explains eligibility")
	_press(actions.palette,KEY_ESCAPE)
	await process_frame
	check(not actions.palette.visible and not ui._actor_panel.visible,"Escape dismisses without reopening")
	if not check(actions.open_controls("support friction"),"inspect old actor target"): return false
	# A selection change can race the palette's deferred reveal within one World.
	var stale := _first()
	stale.inspect_id = -1
	await _submit()
	check(not ui._actor_panel.visible and "Inspected actor changed" in ui.message,"stale actor does not reopen tuning for someone else")
	if not check(actions.open_controls("body push"),"inspect Water"): return false
	check(_first().get("field") == push.get_instance_id() and "1024" in actions.detail.text and "16" in actions.detail.text,
		"indexed the same mounted Wave control with its actual range and step")
	await capture("03-water-search",actions.palette)
	await _submit()
	check(ui.water_lab.window.visible and push.is_visible_in_tree() and push.value == push_before,
		"Water Lab opens to Wave tuning without editing or applying")
	ui.water_lab.window.hide()
	await process_frame
	if not check(actions.open_controls("course.edit"),"inspect course command"): return false
	# A stale source must fail before construction of a new editor.
	actions.search.text = "checkpoints"
	actions._refresh_results()
	check(_first().get("opener","") == "course.edit","course route available")
	actions._opened_identity.world = -1
	await _submit()
	check(not is_instance_valid(ui.route.editor) and "World changed" in ui.message,"stale selection rejected before editor opens")
	if not check(actions.open_controls("yard."),"inspect world-changing command"): return false
	check(_first().has("command"),"replacement cannot be an automatic opener")
	await _submit()
	check(actions.palette.visible and actions.control_tabs.current_tab == 0,"Enter only previews replacement in Commands")
	actions.palette.hide()
	await process_frame
	if not check(actions.open_controls("brake latch"),"find a gameplay operation"): return false
	check(_first().get("mode") == "drive" and "H toggle latch" in actions.detail.text and "Boat lab #" in actions.detail.text,
		"Drive help shows bindings and current boating target")
	await _submit()
	if not check(ui.scene_composer != null and ui.scene_composer.driving,"Drive opens without taking control"): return false
	layout.toggle_canvas()
	if not check(actions.open_controls("kit anchor"),"find a hidden Kits control"): return false
	check(layout.canvas_only and _first().get("endpoint") == "anchor","query does not restore hidden workspace")
	await _submit()
	check(not layout.canvas_only and ui.scene_composer.packing and ui.scene_composer.kits.anchor.is_visible_in_tree(),
		"restore Kits and reveal anchor without packing")
	if not check(actions.open_controls("course action"),"find the on-canvas editor"): return false
	await _submit()
	check(ui.scene_composer.designing and ui.scene_composer.designer.action.is_visible_in_tree(),"course action opens under Studio")
	if not check(actions.open_controls("run duration"),"find a Runs control"): return false
	await _submit()
	check(ui.run_desk._span.is_visible_in_tree() and not ui.run_desk.recorder.active,"show timer without arming a run")
	check(identity()==cast and before==ui.applied and [native_tick(),physical_tick()]==ticks and host.paused and active==ui.simulation_scope.mode,
		"inspection preserved scene, runtime, clock and applied setup")
	return true
