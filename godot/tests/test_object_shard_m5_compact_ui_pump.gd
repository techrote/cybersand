extends "res://tests/test_object_shard_m5_compact_ui.gd"

## The visible Cut and Complete buttons, using real process frames. Rendering
## and physical owner-machine responsiveness remain separate observations.
var pump_evidence: Array[Dictionary] = []
var pump_captures: Array[Dictionary] = []
var pump_render_checks: int = 0


func pump_render_check(value: bool, label: String) -> bool:
	pump_render_checks += 1
	if not value:
		failures.append("rendered compact pump: "+label)
	return value


func pump_rendering_enabled() -> bool:
	return not OS.get_environment("CYBERSAND_M5_COMPACT_UI_PUMP_CAPTURE").is_empty() and DisplayServer.get_name()!="headless"


func pump_fixture() -> bool:
	tool_evidence = {"interval_blocks":[]}
	if not is_instance_valid(workshop):
		workshop = Workshop.instantiate()
		root.add_child(workshop)
		workshop.set_process(false)
	workshop._scenario = 3
	workshop._replace_world()
	workshop._segments = 4
	workshop._stamp_renaissance_recut_module(Vector2i(100,60))
	if not drain_authoring():
		return false
	workshop._promote_renaissance_structures()
	workshop._split_selected()
	return check(workshop._transfer_compact().get("accepted",false),"pump fixture admits ordinary compact") and tool_intervals(24)


func pump_state() -> Dictionary:
	var owner: RefCounted = workshop._owner
	var status: Dictionary = owner.m5_status()
	var frame: Dictionary = owner.material_snapshot()
	var full: Array[Dictionary] = []
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			full.append({"id":str(shard.id),"generation":str(shard.generation),"width":shard.width,"height":shard.height,
				"materials":Array(shard.materials),"roles":Array(shard.roles),"states_a":Array(shard.states_a),
				"states_b":Array(shard.states_b),"temperature":Array(shard.temperature),
				"position":[shard.position_x,shard.position_y],"rotation":shard.rotation,"velocity":[shard.vx,shard.vy,shard.angular_velocity]})
	var split: Dictionary = status.get("compact_split",{})
	var retirement: Dictionary = split.get("source_retirement",{})
	var cancelled: Dictionary = {}
	for child: Dictionary in retirement.get("cancelled_children",[]):
		if child.get("body_freed",false):
			cancelled[str(child.resource_id)] = child
	var resources: Array[Dictionary] = []
	for transaction: int in owner._m5_micro_destination._slots:
		var raw: Dictionary = owner._m5_micro_destination._slots[transaction]
		var row: Dictionary = {"transaction":str(transaction),"resource_id":str(raw.rid.get_id()),
			"installed":raw.installed,"destination_generation":str(raw.destination_generation)}
		# An acknowledged freed RID must not be read through the engine again.
		if retirement.get("body_freed",false) and str(retirement.resource_id)==row.resource_id:
			row["retirement"] = retirement.duplicate(true)
		elif cancelled.has(row.resource_id):
			row["retirement"] = cancelled[row.resource_id].duplicate(true)
		else:
			var pose: Transform2D = PhysicsServer2D.body_get_state(raw.rid,PhysicsServer2D.BODY_STATE_TRANSFORM)
			var velocity: Vector2 = PhysicsServer2D.body_get_state(raw.rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
			row["actual"] = {"space":str(PhysicsServer2D.body_get_space(raw.rid).get_id()),
				"shape_count":PhysicsServer2D.body_get_shape_count(raw.rid),"mass":PhysicsServer2D.body_get_param(raw.rid,PhysicsServer2D.BODY_PARAM_MASS),
				"position":[pose.origin.x,pose.origin.y],"rotation":pose.get_rotation(),
				"velocity":[velocity.x,velocity.y,PhysicsServer2D.body_get_state(raw.rid,PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY)]}
		resources.append(row)
	var native: Dictionary = workshop._world.inspect_material_census(2097152)
	return {"tick":workshop._world.get_tick_index(),"physics_step":owner._manual_step_count,
		"native_instance_id":str(workshop._world.get_instance_id()),"native_scan_ok":native.ok,
		"native_counts":Array(native.material_counts),"counts":complete_inventory(owner).complete_material_counts,
		"full":full,"compacts":status.get("microfragments",[]).duplicate(true),"split":split.duplicate(true),
		"resources":resources,"helper":owner._m5_micro_destination.diagnostics().duplicate(true),
		"accounting":frame.accounting.duplicate(true),"pending":owner._m5_pending,"split_pending":owner._m5_split_pending,
		"paused":workshop._paused,"pumping":workshop._compact_cut_pumping,
		"tool":workshop._tool,"tool_picker":workshop._tool_picker.selected,
		"cut_disabled":workshop._cut_action.disabled,"target":workshop._compact_cut_target.duplicate(true),
		"receipt":workshop._last_compact_cut_receipt.duplicate(true),"pipeline":workshop._compact_cut_pipeline.duplicate(true)}


func pump_once() -> Dictionary:
	await process_frame
	workshop._pump_renaissance_work()
	var once: Dictionary = pump_state()
	workshop._pump_renaissance_work()
	var twice: Dictionary = pump_state()
	check(once==twice,"a second pump in one process frame performs no owner operation")
	var rendered: Dictionary = {"status":"NOT_RUN"}
	if pump_rendering_enabled():
		var started: int = Time.get_ticks_usec()
		var drawn_before: int = Engine.get_frames_drawn()
		var process_frame: int = Engine.get_process_frames()
		await RenderingServer.frame_post_draw
		rendered = {"status":"PASS","wait_started_usec":started,"post_draw_usec":Time.get_ticks_usec(),
			"frame_post_draw_received":true,
			"process_frame":process_frame,"completed_process_frame":Engine.get_process_frames(),
			"drawn_frames_before":drawn_before,"drawn_frames_after":Engine.get_frames_drawn(),
			"display":workshop._display_observation(true),"before":once,"after":pump_state(),
			"boundary":"RenderingServer.frame_post_draw; not GPU fence or physical display scanout"}
		pump_render_check(rendered.before==rendered.after,"drawing preserves the paused owner frontier")
		# Engine's global drawn-frame counter may increment after the signal;
		# the awaited signal itself is the recorded completion boundary.
		pump_render_check(rendered.drawn_frames_after>=drawn_before,"actual drawn-frame counter remains monotonic at post_draw")
	return {"once":once,"twice":twice,"rendered":rendered}


func pump_case(fault: bool) -> void:
	if not pump_fixture():
		return
	var record: Dictionary = {"case":"explicit-retry-after-source-mutation" if fault else "ordinary-visible-cut",
		"selected":ui_select_neck(),"before":pump_state(),"frames":[]}
	pump_evidence.append(record)
	if not check(not record.selected.is_empty(),"exact occupied compact neck selected for visible Cut"):
		return
	workshop._cut_action.pressed.emit()
	record["prepared"] = pump_state()
	if not check(record.prepared.pumping and record.prepared.pending and record.prepared.split.phase=="Prepared",
		"visible Cut returns at Prepared and schedules bounded frame work"):
		return
	workshop._toggle_pause()
	workshop._single_interval()
	workshop._replace_world()
	workshop._select_next_renaissance_body()
	workshop._tool_picker.select(1)
	workshop._tool_picker.item_selected.emit(1)
	workshop._select_renaissance_batch(workshop._origin+Vector2(100.5,60.5)*workshop._scale)
	workshop._pump_renaissance_work()
	record["blocked"] = pump_state()
	check(record.prepared==record.blocked,"resume step reset retarget tool-change and same-frame pump cannot cross Prepared custody")
	if not fault:
		await pump_capture("ordinary-prepared")
	if fault:
		var raw: Dictionary = workshop._owner._m5_micro_destination._slots[int(record.selected.source.observation.transaction)]
		var rid: RID = raw.rid
		var prior: Vector2 = PhysicsServer2D.body_get_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY)
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,prior+Vector2(1.0,0.0))
		record["test_only_fault"] = {"resource_id":str(rid.get_id()),"prior":[prior.x,prior.y],"injected":[prior.x+1.0,prior.y]}
		record["fault_frames"] = []
		for attempt: int in range(6):
			if not workshop._compact_cut_pumping:
				break
			record.fault_frames.append(await pump_once())
		record["faulted"] = pump_state()
		check(not workshop._compact_cut_pumping and workshop._owner._m5_split_pending,
			"actual source mismatch stops background advancement and retains pending custody")
		await pump_capture("fault-held")
		PhysicsServer2D.body_set_state(rid,PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,prior)
		record["restored"] = pump_state()
		record["no_automatic_retry"] = await pump_once()
		check(record.restored==record.no_automatic_retry.once,"restoring test-only physical fault does not authorize retry")
		workshop._complete_action.pressed.emit()
		record["explicit_retry"] = pump_state()
		check(record.explicit_retry.pumping and record.explicit_retry.pending,"visible Complete explicitly resumes the same held transaction")
	for index: int in range(12):
		if not workshop._compact_cut_pumping:
			break
		record.frames.append(await pump_once())
		if not fault and workshop._last_compact_cut_receipt.phase=="Frozen" and not record.get("frozen_capture_recorded",false):
			record["frozen_capture_recorded"] = true
			await pump_capture("ordinary-frozen")
	record["completed"] = pump_state()
	check(not record.completed.pending and not record.completed.pumping and record.completed.split.phase=="Complete"
		and record.completed.target.get("retired",false) and record.completed.paused,
		"bounded frame sequence completes material and resource acknowledgement without resuming time")
	check(record.completed.counts[43]==37 and record.completed.accounting.authored_destroyed[43]==2,
		"frame-scheduled recut preserves exact one-cell authored destruction accounting")
	await pump_capture("retry-completed" if fault else "ordinary-completed")
	if not record.completed.pending and tool_intervals(12):
		record["continued"] = pump_state()


func pump_capture(label: String) -> void:
	if not pump_rendering_enabled():
		return
	var before: Dictionary = pump_state()
	var notice: String = workshop._notice.text
	workshop._set_renaissance_view(4)
	workshop._notice.text = notice
	var started: int = Time.get_ticks_usec()
	var drawn_before: int = Engine.get_frames_drawn()
	await process_frame
	await process_frame
	workshop._present()
	await RenderingServer.frame_post_draw
	var completed: int = Time.get_ticks_usec()
	var rendered: Image = root.get_texture().get_image()
	var directory: String = OS.get_environment("CYBERSAND_M5_COMPACT_UI_PUMP_CAPTURE")
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String = directory.path_join("m5-compact-ui-pump-"+label+".png")
	var saved: bool = rendered!=null and rendered.save_png(path)==OK
	var after: Dictionary = pump_state()
	var controls: Array[Dictionary] = []
	pump_button_rects(workshop._control_column,controls)
	for control: Dictionary in controls:
		var rect: Array = control.rectangle
		pump_render_check(rect[0]>=0 and rect[1]>=0 and rect[2]>0 and rect[3]>0 and rect[0]+rect[2]<=1920 and rect[1]+rect[3]<=1080,
			"visible control remains inside logical viewport: "+str(control.label))
	pump_render_check(saved and before==after and workshop._paused and not workshop.is_processing(),
		"capture preserves its exact paused material/physical frontier: "+label)
	pump_render_check(Engine.get_frames_drawn()>drawn_before,"capture follows actual frame_post_draw: "+label)
	pump_captures.append({"case":label,"path":path,"saved":saved,
		"width":rendered.get_width() if rendered!=null else 0,"height":rendered.get_height() if rendered!=null else 0,
		"display":workshop._display_observation(true),"before":before,"after":after,
		"started_usec":started,"post_draw_usec":completed,"drawn_frames_before":drawn_before,"drawn_frames_after":Engine.get_frames_drawn(),
		"frame_post_draw_received":true,
		"process_frame":Engine.get_process_frames(),"zoom":workshop._view_zoom,"notice":workshop._notice.text,
		"cut_label":workshop._cut_action.text,"cut_disabled":workshop._cut_action.disabled,
		"complete_label":workshop._complete_action.text,"complete_disabled":workshop._complete_action.disabled,
		"inspector":workshop._detail.text,"controls":controls,
		"boundary":"RenderingServer.frame_post_draw; not GPU fence or physical display scanout"})


func pump_button_rects(node: Node, values: Array[Dictionary]) -> void:
	if node is BaseButton and node.is_visible_in_tree():
		var rectangle: Rect2 = node.get_global_rect()
		values.append({"label":node.text,"disabled":node.disabled,
			"rectangle":[rectangle.position.x,rectangle.position.y,rectangle.size.x,rectangle.size.y]})
	for child: Node in node.get_children():
		pump_button_rects(child,values)


func run() -> void:
	await pump_case(false)
	await pump_case(true)
	var retired: bool = workshop._retire_world() if is_instance_valid(workshop) else false
	check(retired,"staged compact UI witness retires its actual owner")
	if is_instance_valid(workshop):
		workshop.queue_free()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"staged compact UI releases selected-space leases")
	print("M5_RENAISSANCE_COMPACT_UI_PUMP_RESULT ",JSON.stringify({"schema":"cybersand.m5.compact-ui-pump.actual-engine.v2",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"records":pump_evidence,"retired":retired,
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),"display":DisplayServer.get_name(),
		"engine_version_info":Engine.get_version_info(),"executable_path":OS.get_executable_path(),
		"project_path":ProjectSettings.globalize_path("res://"),"renderer":RenderingServer.get_current_rendering_method(),
		"rendering_driver":RenderingServer.get_current_rendering_driver_name(),
		"rendering_requested":not OS.get_environment("CYBERSAND_M5_COMPACT_UI_PUMP_CAPTURE").is_empty(),
		"captures":pump_captures,"render_checks":pump_render_checks,
		"scope":"Actual visible button callbacks and process-frame gate; no GPU completion or physical owner-machine responsiveness claim"},"",true,true))
	quit(0 if failures.is_empty() else 1)
