extends "res://tests/test_workbench_workspace_layout.gd"

func find_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix): return node
	for child: Node in node.get_children():
		var found: Button = find_button(child,prefix)
		if found != null: return found
	return null

func lab_pointer(control: Control) -> void:
	var viewport: Viewport = control.get_viewport()
	var point: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	viewport.push_input(motion,true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = true
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	viewport.push_input(event,true)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	event.button_mask = 0
	viewport.push_input(event,true)
	await frames(3)

func exercise_layout() -> void:
	var layout: Node = bench.workspace_layout
	var retained: Dictionary = bench.applied.duplicate(true)
	var native_before: Dictionary = host.simulation_worker.paint_state()
	layout.tabs.current_tab = 2
	await frames(5)
	var open_button: Button = find_button(bench,"Engine Lab")
	if not check(open_button != null and open_button.is_visible_in_tree(),"Engine Lab command remains available on ordinary shelf"): return
	await pointer(open_button)
	var lab: Window = bench.engine_lab
	if not check(lab.visible,"actual Engine Lab button opens production window"): return
	var start: Button = find_button(lab,"Observe current World")
	if not check(start != null and start.is_visible_in_tree(),"passive observation has an accessible production button"): return
	await lab_pointer(start)
	if not check(lab._observation.active,"actual pointer starts passive observation"): return
	check(await until(func() -> bool: return not lab._observation.active,"ten-second observation finishes",20000),"observation lifecycle completes")
	var report: Dictionary = lab._observation_last
	check(report.get("status") == "completed","paused current-World capture completes without silently unpausing")
	check(report.get("frame_distribution",{}).get("count",0) > 2,"real callback interval distribution populated")
	check(report.get("counts",{}).get("native_ticks",-1) == 0,"paused native throughput remains zero")
	check(report.get("counts",{}).get("rapier_steps",-1) == 0,"paused Rapier throughput remains zero")
	check(report.get("no_input_observed",false),"untouched capture records no input")
	check(not lab.is_processing() and not lab.is_processing_input(),"completed capture disables its process and input callbacks")
	var export: Button = find_button(lab,"Export last capture")
	await lab_pointer(export)
	check(lab._observation_status.text.begins_with("Exported "),"explicit export closes and verifies a local report")
	if lab._observation_status.text.begins_with("Exported "):
		var exported: Variant = JSON.parse_string(FileAccess.get_file_as_string(lab._observation_status.text.trim_prefix("Exported ")))
		check(exported is Dictionary and exported.schema == "wb-passive-observation-v1" and exported.frame_intervals_ms.size() == report.frame_intervals_ms.size(),"export preserves raw intervals and source identity")
	await lab_pointer(start)
	check(lab._observation.active,"second passive observation starts")
	# Change through the existing live SpinBox callback. This is test setup for
	# invalidation, never an operation dispatched by the passive observer.
	var fps: int = Engine.max_fps
	lab._widgets.fps.value = fps + 1
	await frames(4)
	check(not lab._observation.active and lab._observation_last.status == "invalid_source_or_configuration_changed","live configuration change invalidates the active report immediately")
	lab._widgets.fps.value = fps
	await lab_pointer(start)
	var input_count: int = lab._observation.input_events
	var controller := InputEventJoypadMotion.new()
	controller.axis = JOY_AXIS_RIGHT_X
	controller.axis_value = 0.25
	lab.push_input(controller,true)
	check(lab._observation.input_events == input_count + 1,"controller notifications are included in input disclosure")
	await lab_pointer(find_button(lab,"Cancel capture"))
	check(not lab._observation.active and lab._observation_last.status == "cancelled_by_user","actual Cancel is immediate and retains an honest incomplete result")
	check(not bench.netgraph.enabled and not bench.netgraph.is_processing(),"passive capture never enables a disabled Netgraph")
	check(bench.applied == retained,"capture and export do not mutate authored data")
	var native_after: Dictionary = host.simulation_worker.paint_state()
	for field: String in ["generation","revision","tick"]:
		check(native_before.get(field) == native_after.get(field),"passive lab preserves native " + field)
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		check(lab.get_texture().get_image().save_png(output.path_join("observation-lab.png")) == OK,"actual passive lab screenshot retained")
	lab.hide()
	var hidden_status: String = lab._status.text
	await create_timer(0.6).timeout
	check(lab._status.text == hidden_status and not lab.is_processing(),"hidden idle Lab does not rebuild status or process frames")
	layout.tabs.current_tab = 0
	await safe_navigation(layout)
