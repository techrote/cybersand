extends "res://tests/test_object_shard_m5_destruction_tools.gd"

## Actual laboratory authoring and selection handlers. The authoritative recut
## has its own mechanical witness; this test binds the UI click to that owner.
var ui_evidence: Dictionary = {}


func ui_state() -> Dictionary:
	var status: Dictionary = workshop._owner.m5_status()
	var frame: Dictionary = workshop._owner.material_snapshot()
	var full: Array[Dictionary] = []
	for shard: Dictionary in frame.shards:
		if shard.owns_inventory:
			full.append({"id":str(shard.id),"generation":str(shard.generation),"width":shard.width,"height":shard.height,
				"materials":Array(shard.materials),"roles":Array(shard.roles),"states_a":Array(shard.states_a),
				"states_b":Array(shard.states_b),"temperature":Array(shard.temperature),"geometry":Array(shard.rectangles) if shard.has("rectangles") else [],
				"position":[shard.position_x,shard.position_y],"rotation":shard.rotation,"velocity":[shard.vx,shard.vy,shard.angular_velocity]})
	var native: Dictionary = workshop._world.inspect_material_census(2097152)
	return {"tick":workshop._world.get_tick_index(),"physics_step":workshop._owner._manual_step_count,
		"native_instance_id":str(workshop._world.get_instance_id()),
		"counts":complete_inventory(workshop._owner).complete_material_counts,
		"accounting":frame.accounting.duplicate(true),"full_count":workshop._owner._material_bodies.size(),
		"full":full,"native_counts":Array(native.material_counts),"native_scan_ok":native.ok,
		"compacts":status.get("microfragments",[]).duplicate(true),"physical":actual_roster(workshop._owner),
		"pending":workshop._owner._m5_pending,"authoring_queue":workshop._authoring_queue.size()}


func ui_select_neck() -> Dictionary:
	workshop._present()
	var status: Dictionary = workshop._owner.m5_status()
	for compact: Dictionary in status.get("microfragments",[]):
		if not compact.get("active",false) or compact.inventory.size()!=19:
			continue
		var width: int = int(compact.bounds[2])
		var height: int = int(compact.bounds[3])
		var index: int = (height/2)*width+width/2
		var local := Vector2(float(index%width)+0.5,float(index/width)+0.5)
		var pose: Array = compact.observation.pose
		var world_point: Vector2 = Transform2D(float(pose[2]),Vector2(pose[0],pose[1]))*local
		var screen: Vector2 = workshop._origin+world_point*workshop._scale
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		event.position = screen
		workshop._tool = 0
		workshop._unhandled_input(event)
		return {"slot":compact.slot,"index":index,"source":compact.duplicate(true),
			"screen":[screen.x,screen.y],"inspection":workshop._cell_inspection.duplicate(true),
			"target":workshop._compact_cut_target.duplicate(true),"cut_label":workshop._cut_action.text,
			"cut_disabled":workshop._cut_action.disabled,"release_disabled":workshop._compact_release.disabled,
			"native_release_disabled":workshop._moving_release.disabled,"impulse_disabled":workshop._impulse_action.disabled,
			"component_disabled":workshop._component_action.disabled,"paused":workshop._paused,
			"inspector":workshop._detail.text,"heading":workshop._selection_heading.text}
	return {}


func exercise_ui() -> void:
	tool_evidence = {"interval_blocks":[]}
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = 3
	workshop._replace_world()
	workshop._segments = 4
	if not check(not workshop._stopped,"actual blank laboratory owner available"):
		return
	ui_evidence["before"] = ui_state()
	workshop._tool = 14
	tool_click(Vector2i(100,60),true)
	ui_evidence["queued"] = workshop._authoring_queue.duplicate(true)
	check(workshop._authoring_queue.size()==39,"one stamp gesture queues the exact bounded recut module")
	if not drain_authoring():
		return
	ui_evidence["authored"] = ui_state()
	check(int(ui_evidence.authored.counts[43])==39,"native authoring creates all 39 ambient RedBrick cells")
	ui_evidence["occupied_refusal"] = workshop._stamp_renaissance_recut_module(Vector2i(100,60))
	ui_evidence["edge_refusal"] = workshop._stamp_renaissance_recut_module(Vector2i(510,60))
	ui_evidence["after_refusals"] = ui_state()
	check(not ui_evidence.occupied_refusal.get("accepted",true) and not ui_evidence.edge_refusal.get("accepted",true)
		and ui_evidence.authored==ui_evidence.after_refusals,"stamp refuses occupied and out-of-World destinations without writes")
	workshop._promote_renaissance_structures()
	ui_evidence["promoted"] = ui_state()
	check(ui_evidence.promoted.full_count==1 and int(ui_evidence.promoted.counts[43])==39,"ordinary promotion discovers one exact authored module")
	workshop._split_selected()
	ui_evidence["cut_full"] = ui_state()
	check(int(ui_evidence.cut_full.counts[43])==38,"full-parent column action removes only the central connecting cell")
	ui_evidence["transfer"] = workshop._transfer_compact()
	if not check(ui_evidence.transfer.get("accepted",false),"authored disconnected half transfers through the existing compact route"):
		return
	if not tool_intervals(24):
		return
	ui_evidence["selected"] = ui_select_neck()
	if not check(not ui_evidence.selected.is_empty(),"a moving 19-cell compact remains available for exact occupied-neck selection"):
		return
	var selected: Dictionary = ui_evidence.selected
	check(selected.paused and selected.cut_label=="Cut compact cell" and not selected.cut_disabled
		and selected.release_disabled and selected.native_release_disabled and selected.impulse_disabled and selected.component_disabled,
		"compact selection visibly separates its cell-cut action from all full-parent actions")
	check(selected.target.observation==selected.source.observation and selected.target.atom.local_index==selected.index
		and selected.inspection.representation=="compact" and selected.inspection.local_index==selected.index,
		"compact selection binds the exact completed source and exact selected atom")
	ui_evidence["before_full_action_refusals"] = ui_state()
	ui_evidence["route_refusal"] = workshop._queue_renaissance_route(true)
	ui_evidence["inspect_refusal"] = workshop._inspect_renaissance_component()
	workshop._pulse_selected()
	ui_evidence["after_full_action_refusals"] = ui_state()
	check(ui_evidence.before_full_action_refusals==ui_evidence.after_full_action_refusals
		and ui_evidence.route_refusal.reason=="selected_target_is_compact"
		and ui_evidence.inspect_refusal.reason=="selected_target_is_compact","programmatic full-parent controls cannot act behind a compact target")
	if not workshop._owner.has_method("request_m5_micro_split"):
		ui_evidence["recut_status"] = "UNSUPPORTED"
		ui_evidence["unavailable_receipt"] = workshop._cut_compact_selection()
		check(ui_evidence.unavailable_receipt.reason=="compact_recut_backend_unavailable","older runtime refuses missing recut backend explicitly")
		return
	ui_execute_recut()


func ui_execute_recut() -> void:
	workshop._single_interval()
	ui_evidence["before_stale"] = ui_state()
	workshop._split_selected()
	ui_evidence["stale_receipt"] = workshop._last_compact_cut_receipt.duplicate(true)
	ui_evidence["after_stale"] = ui_state()
	check(ui_evidence.stale_receipt.reason=="micro_split_stale_selection"
		and ui_evidence.before_stale==ui_evidence.after_stale,"a later completed step makes the old compact click refuse without mutation")
	ui_evidence["reselected"] = ui_select_neck()
	ui_evidence["before_recut"] = ui_state()
	workshop._split_selected()
	ui_evidence["cut_receipt"] = workshop._last_compact_cut_receipt.duplicate(true)
	ui_evidence["after_recut"] = ui_state()
	ui_evidence["retired_selection"] = {"target":workshop._compact_cut_target.duplicate(true),
		"cut_disabled":workshop._cut_action.disabled,"cut_label":workshop._cut_action.text,
		"notice":workshop._notice.text,"heading":workshop._selection_heading.text}
	if not check(ui_evidence.cut_receipt.accepted and ui_evidence.cut_receipt.phase=="Complete"
		and not ui_evidence.after_recut.pending,"actual occupied-cell Cut control completes the selected compact recut"):
		return
	check(int(ui_evidence.after_recut.counts[43])==37 and ui_evidence.after_recut.physical.size()==2
		and ui_evidence.after_recut.full_count==1,"one exact authored sink leaves two compact children and the unaffected full half")
	check(ui_evidence.retired_selection.target.get("retired",false) and ui_evidence.retired_selection.cut_disabled,
		"completed source remains visibly retired instead of silently targeting another owner")
	if not tool_intervals(12):
		return
	ui_evidence["continued"] = ui_state()
	check(int(ui_evidence.continued.counts[43])==37,"both compact children continue with all remaining material")
	workshop._select_next_renaissance_body()
	ui_evidence["full_selection_restored"] = {"target":workshop._compact_cut_target.duplicate(true),
		"cut_label":workshop._cut_action.text,"cut_disabled":workshop._cut_action.disabled,
		"release_disabled":workshop._compact_release.disabled,"impulse_disabled":workshop._impulse_action.disabled}
	check(ui_evidence.full_selection_restored.target.is_empty() and ui_evidence.full_selection_restored.cut_label=="Cut selected"
		and not ui_evidence.full_selection_restored.cut_disabled and not ui_evidence.full_selection_restored.release_disabled
		and not ui_evidence.full_selection_restored.impulse_disabled,"explicit full-body selection restores full-parent controls")
	ui_evidence["recut_status"] = "PASS"
	ui_evidence["pending_control"] = ui_pending_control()


func ui_pending_control() -> Dictionary:
	workshop._scenario = 3
	workshop._replace_world()
	var record: Dictionary = {"before":ui_state()}
	workshop._stamp_renaissance_recut_module(Vector2i(100,60))
	if not drain_authoring():
		return record
	workshop._promote_renaissance_structures()
	workshop._split_selected()
	var transfer: Dictionary = workshop._transfer_compact()
	if not check(transfer.get("accepted",false),"pending-control fixture admits the ordinary authored compact") or not tool_intervals(24):
		return record
	record["selected"] = ui_select_neck()
	var target: Dictionary = workshop._compact_cut_target
	var prepared: Dictionary = workshop._owner.request_m5_micro_split(int(target.slot),int(target.atom.local_index),"Prepared",target.observation,target.atom)
	workshop._publish_compact_cut_receipt(prepared,"compact-cell-cut-explicit-prepared-witness")
	record["prepared_receipt"] = workshop._last_compact_cut_receipt.duplicate(true)
	record["held"] = ui_state()
	record["held_ui"] = {"paused":workshop._paused,"cut_disabled":workshop._cut_action.disabled,"notice":workshop._notice.text}
	if not check(prepared.get("accepted",false) and prepared.compact_split.pending
		and prepared.compact_split.phase=="Prepared" and workshop._cut_action.disabled,"explicit Prepared frontier visibly retains compact custody"):
		return record
	workshop._toggle_pause()
	workshop._single_interval()
	workshop._replace_world()
	workshop._pump_renaissance_work()
	record["after_blocked_controls"] = ui_state()
	check(record.held==record.after_blocked_controls and workshop._paused,
		"pending compact cut refuses resume, step and reset and is not implicitly pumped")
	workshop._complete_pending()
	record["completed_receipt"] = workshop._last_compact_cut_receipt.duplicate(true)
	record["completed"] = ui_state()
	record["completed_ui"] = {"target":workshop._compact_cut_target.duplicate(true),
		"cut_disabled":workshop._cut_action.disabled,"paused":workshop._paused,"notice":workshop._notice.text}
	check(record.completed_receipt.accepted and record.completed_receipt.phase=="Complete" and not record.completed.pending
		and int(record.completed.counts[43])==37 and workshop._paused,
		"Complete pending transfer explicitly finishes the same compact transaction without resuming time")
	return record


func run() -> void:
	exercise_ui()
	var retired: bool = workshop._retire_world() if is_instance_valid(workshop) else false
	check(retired,"compact UI witness retires its actual owner")
	if is_instance_valid(workshop):
		workshop.queue_free()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"compact UI witness releases all selected-space leases")
	print("M5_RENAISSANCE_COMPACT_UI_RESULT ",JSON.stringify({"schema":"cybersand.m5.compact-ui.actual-engine.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"record":ui_evidence,"retired":retired,
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),"display":DisplayServer.get_name(),
		"recut_status":ui_evidence.get("recut_status","FAIL"),"scope":"Actual scene control/input handlers; no OS gesture or owner-machine acceptance"},"",true,true))
	quit(0 if failures.is_empty() else 1)
