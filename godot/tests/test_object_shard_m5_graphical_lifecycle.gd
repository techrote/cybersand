extends "res://tests/test_object_shard_m5_recut_continuing_stress.gd"

## Separate real Destruction Laboratory control/render witness. The original
## ten-scene population is unchanged. Only its ordinary UI authors or advances
## this fixture; no compact pose, velocity, sleep state or tolerance is forced.
const LifecycleLab = preload("res://object_shard_m5_destruction.tscn")
const LIFECYCLE_REST_LIMIT: int = 60
var lifecycle_lab: Node2D
var lifecycle_record: Dictionary = {"case_id":"M5-R3-actual-lab-natural-recut-reuse-001",
	"extent":[512,256],"floor":[0,224,512,4],"origins":[[30,208],[140,208]],
	"segments":4,"workers_configured":2,"rest_interval_limit":LIFECYCLE_REST_LIMIT,
	"authoring":[],"cuts":[],"transfers":[],"separation":[],"recuts":[],
	"rest_attempts":[],"natural_intervals":[],"retirements":[],"continuing":[],"continued_painting":[]}
var lifecycle_captures: Array[Dictionary] = []
var lifecycle_inputs: Array[Dictionary] = []


func lifecycle_button(node: Node, label: String) -> BaseButton:
	if node is BaseButton and node.text==label:
		return node
	for child: Node in node.get_children():
		var found: BaseButton = lifecycle_button(child,label)
		if found!=null:
			return found
	return null


func lifecycle_press(label: String) -> bool:
	var button: BaseButton = lifecycle_button(lifecycle_lab._control_column,label)
	if not check(button!=null and not button.disabled,"actual enabled Lab control: "+label):
		return false
	lifecycle_inputs.append({"kind":"button","label":label,"process_frame":Engine.get_process_frames(),
		"tick":lifecycle_lab._world.get_tick_index()})
	button.pressed.emit()
	return true


func lifecycle_option(picker: OptionButton, index: int) -> void:
	picker.select(index)
	picker.item_selected.emit(index)


func lifecycle_tool(index: int) -> void:
	lifecycle_option(lifecycle_lab._tool_picker,index)


func lifecycle_mouse(world_point: Vector2, pressed: bool) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = lifecycle_lab._world_sprite.to_global(world_point)
	if not check(lifecycle_lab._world_view_rect.has_point(event.position),"authored input stays inside actual canvas"):
		return false
	lifecycle_inputs.append({"kind":"mouse","tool":lifecycle_lab._tool,"world_point":[world_point.x,world_point.y],
		"screen":[event.position.x,event.position.y],"pressed":pressed,"process_frame":Engine.get_process_frames(),
		"tick":lifecycle_lab._world.get_tick_index()})
	lifecycle_lab._unhandled_input(event)
	return true


func lifecycle_click(point: Vector2) -> bool:
	return lifecycle_mouse(point,true) and lifecycle_mouse(point,false)


func lifecycle_value() -> Dictionary:
	return {"owner":lifecycle_lab._owner,"world":lifecycle_lab._world}


func lifecycle_state() -> Dictionary:
	return stress_snapshot(lifecycle_value())


func lifecycle_frontier() -> Dictionary:
	# Native detached records are safe at every split/retirement phase, including
	# after an actual RID has been freed but before its Registry slot is cleared.
	return {"tick":lifecycle_lab._world.get_tick_index(),"physics_step":lifecycle_lab._owner._manual_step_count,
		"m5":lifecycle_lab._owner.m5_status().duplicate(true),"paused":lifecycle_lab._paused,
		"owner_pending":lifecycle_lab._owner._m5_pending,"cut_pumping":lifecycle_lab._compact_cut_pumping,
		"retirement_pumping":lifecycle_lab._retirement_pumping,"native_edit_pumping":lifecycle_lab._native_edit_pumping,
		"queued_cells":lifecycle_lab._authoring_queue.size(),"stopped":lifecycle_lab._stopped}


func lifecycle_event(kind: String) -> Dictionary:
	for index: int in range(lifecycle_lab._diagnostic_events.size()-1,-1,-1):
		var row: Dictionary = lifecycle_lab._diagnostic_events[index]
		if row.kind==kind:
			return row.receipt.duplicate(true)
	return {}


func lifecycle_render_frame() -> void:
	await process_frame
	lifecycle_lab._present()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw


func lifecycle_pump(limit: int = 64) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for index: int in range(limit):
		if not lifecycle_lab._renaissance_busy():
			break
		await process_frame
		var before: Dictionary = lifecycle_frontier()
		lifecycle_lab._pump_renaissance_work()
		lifecycle_lab._present()
		var after: Dictionary = lifecycle_frontier()
		rows.append({"process_frame":Engine.get_process_frames(),"before":before,"after":after})
		check(before.tick==after.tick and before.physics_step==after.physics_step,"UI transaction does not advance physical time")
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
	check(not lifecycle_lab._renaissance_busy() and not lifecycle_lab._owner._m5_pending,
		"bounded UI progression reaches completed material/resource frontier")
	return rows


func lifecycle_controls(node: Node, rows: Array[Dictionary]) -> void:
	if node is BaseButton and node.is_visible_in_tree():
		var rectangle: Rect2 = node.get_global_rect()
		rows.append({"label":node.text,"disabled":node.disabled,
			"rectangle":[rectangle.position.x,rectangle.position.y,rectangle.size.x,rectangle.size.y]})
	for child: Node in node.get_children():
		lifecycle_controls(child,rows)


func lifecycle_capture(label: String) -> void:
	var directory: String = OS.get_environment("CYBERSAND_M5_GRAPHICAL_LIFECYCLE_CAPTURE")
	if directory.is_empty():
		return
	var before: Dictionary = lifecycle_frontier()
	var notice: String = lifecycle_lab._notice.text
	lifecycle_option(lifecycle_lab._view_picker,0 if label in ["authored-lifecycle","continued-authoring"] else 2)
	lifecycle_lab._notice.text = notice
	var drawn_before: int = Engine.get_frames_drawn()
	await lifecycle_render_frame()
	await lifecycle_render_frame()
	var rendered: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String = directory.path_join("m5-graphical-lifecycle-"+label+".png")
	var saved: bool = rendered!=null and rendered.save_png(path)==OK
	var after: Dictionary = lifecycle_frontier()
	var controls: Array[Dictionary] = []
	lifecycle_controls(lifecycle_lab._control_column,controls)
	check(saved and before==after and after.paused and not lifecycle_lab.is_processing(),
		"actual rendered capture preserves exact held authority: "+label)
	check(Engine.get_frames_drawn()>drawn_before,"actual post_draw progression: "+label)
	lifecycle_captures.append({"case":label,"path":path,"saved":saved,
		"width":rendered.get_width() if rendered!=null else 0,"height":rendered.get_height() if rendered!=null else 0,
		"before":before,"after":after,"display":lifecycle_lab._display_observation(true),
		"process_frame":Engine.get_process_frames(),"drawn_frames_before":drawn_before,
		"drawn_frames_after":Engine.get_frames_drawn(),"frame_post_draw_received":true,
		"notice":lifecycle_lab._notice.text,"inspector":lifecycle_lab._detail.text,
		"inspection":lifecycle_lab._cell_inspection.duplicate(true),"controls":controls,
		"boundary":"RenderingServer.frame_post_draw; not GPU fence or physical display scanout"})


func lifecycle_interval(impulse_direction: int = -1) -> Dictionary:
	var before: Dictionary = lifecycle_state()
	var control: String = "Single interval"
	var commands: Array = []
	if impulse_direction>=0:
		lifecycle_option(lifecycle_lab._impulse_direction_picker,impulse_direction)
		lifecycle_option(lifecycle_lab._impulse_strength_picker,3)
		control = "Impulse selected"
		lifecycle_press(control)
		commands = lifecycle_event("owner-impulse").get("commands",[])
	else:
		lifecycle_press(control)
	await lifecycle_render_frame()
	var after: Dictionary = lifecycle_state()
	check(not lifecycle_lab._stopped and after.tick==before.tick+1 and after.physics_step==before.physics_step+4,
		"actual control advances exactly one native interval and four mechanical segments")
	return {"control":control,"commands":commands,"before":before,"after":after}


func lifecycle_select_full(id: int) -> bool:
	lifecycle_tool(0)
	lifecycle_lab._set_renaissance_view(1)
	lifecycle_lab._present()
	var source: Dictionary = lifecycle_lab._owner._find_material(id)
	for index: int in range(source.materials.size()):
		if int(source.materials[index])==43:
			var pose := Transform2D(float(source.rotation),Vector2(source.position_x,source.position_y))
			var point: Vector2 = pose*Vector2(float(index%int(source.width))+0.5,float(index/int(source.width))+0.5)
			lifecycle_click(point)
			return check(lifecycle_lab._selected==id and lifecycle_lab._compact_cut_target.is_empty(),"actual full material selection")
	return check(false,"full material source missing")


func lifecycle_transfer(id: int) -> bool:
	if not lifecycle_select_full(id):
		return false
	var row: Dictionary = {"id":str(id),"before":lifecycle_state()}
	lifecycle_record.transfers.append(row)
	lifecycle_press("Release compact")
	row["queued"] = lifecycle_event("route-queued")
	row["frames"] = await lifecycle_pump()
	var results: Array = lifecycle_lab._renaissance_queue.results()
	row["results"] = results.duplicate(true)
	row["after"] = lifecycle_state()
	if not check(results.size()==1 and results[0].accepted and results[0].receipt.microfragment_atoms==15,
		"actual Release compact control transfers fifteen exact cells"):
		return false
	var rows: Array[Dictionary] = []
	lifecycle_record.separation.append(rows)
	for index: int in range(13):
		rows.append(await lifecycle_interval(3 if index==0 else (1 if index==12 else -1)))
		if lifecycle_lab._stopped:
			return false
	return true


func lifecycle_recut(capture_source: bool) -> bool:
	lifecycle_tool(0)
	lifecycle_lab._present()
	var before: Dictionary = lifecycle_state()
	var selected: Dictionary = {}
	for compact: Dictionary in before.m5.microfragments:
		if compact.get("active",false) and compact.inventory.size()==15:
			var atom: Dictionary = compact.inventory[7]
			var width: int = int(compact.bounds[2])
			var local := Vector2(float(int(atom.local_index)%width)+0.5,float(int(atom.local_index)/width)+0.5)
			var pose: Array = compact.observation.pose
			var point: Vector2 = Transform2D(float(pose[2]),Vector2(pose[0],pose[1]))*local
			lifecycle_click(point)
			selected = lifecycle_lab._compact_cut_target.duplicate(true)
			break
	if not check(not selected.is_empty() and lifecycle_lab._cut_action.text=="Cut compact cell"
		and not lifecycle_lab._cut_action.disabled,"occupied fifteen-cell compact selected through the actual canvas"):
		return false
	var row: Dictionary = {"before":before,"selected":selected}
	lifecycle_record.recuts.append(row)
	if capture_source:
		await lifecycle_capture("compact-selected")
	lifecycle_press("Cut compact cell")
	row["prepared"] = lifecycle_frontier()
	row["frames"] = await lifecycle_pump(16)
	row["after"] = lifecycle_state()
	row["receipt"] = lifecycle_lab._owner.m5_status().get("compact_split",{}).duplicate(true)
	return check(row.receipt.get("phase","")=="Complete" and row.receipt.get("material_committed",false)
		and not row.after.m5.pending,"actual bounded Cut completes two seven-cell children and source retirement")


func lifecycle_natural_retirement() -> bool:
	var remaining: Array[int] = []
	for compact: Dictionary in lifecycle_state().m5.microfragments:
		if compact.get("active",false):
			remaining.append(int(compact.slot))
	var settled_captured: bool = false
	for interval: int in range(LIFECYCLE_REST_LIMIT+1):
		for slot: int in remaining.duplicate():
			var before: Dictionary = lifecycle_state()
			var compact: Dictionary = before.m5.microfragments[slot]
			if compact.observation.get("sleeping",false) and not settled_captured:
				await lifecycle_capture("settled-children")
				settled_captured = true
			lifecycle_option(lifecycle_lab._compact_picker,slot)
			lifecycle_press("Retire if eligible")
			var prepared: Dictionary = lifecycle_event("retirement-preparation")
			var row: Dictionary = {"slot":slot,"waited_intervals":interval,"before":before,
				"receipt":prepared,"after":lifecycle_frontier()}
			lifecycle_record.rest_attempts.append(row)
			if not prepared.get("accepted",false):
				check(not lifecycle_lab._owner._m5_pending,"unsupported natural motion refusal leaves no pending transaction")
				continue
			if lifecycle_record.retirements.is_empty():
				await lifecycle_capture("retirement-pending")
			var retirement: Dictionary = {"slot":slot,"waited_intervals":interval,"before":before,
				"prepared":prepared,"frames":await lifecycle_pump(16)}
			lifecycle_record.retirements.append(retirement)
			retirement["complete"] = lifecycle_event("retirement-complete")
			retirement["after"] = lifecycle_state()
			retirement["native_cells"] = chain_native_cells(lifecycle_value(),retirement.complete.get("retirement",{}).get("native_credit",[]))
			if not check(retirement.complete.get("accepted",false),"actual retirement control credits native material and frees backend resources"):
				return false
			remaining.erase(slot)
		if remaining.is_empty():
			break
		if interval<LIFECYCLE_REST_LIMIT:
			lifecycle_record.natural_intervals.append(await lifecycle_interval())
			if interval==5:
				await lifecycle_capture("natural-fall")
	return check(remaining.is_empty() and settled_captured,"both compact children reach unforced natural retirement inside declared bound")


func lifecycle_exercise() -> void:
	lifecycle_lab = LifecycleLab.instantiate()
	root.add_child(lifecycle_lab)
	lifecycle_lab.set_process(false)
	lifecycle_option(lifecycle_lab._scene_picker,3)
	lifecycle_option(lifecycle_lab._worker_picker,1)
	lifecycle_option(lifecycle_lab._segment_picker,2)
	lifecycle_press("Reset selected scenario")
	await lifecycle_render_frame()
	await lifecycle_render_frame()
	if not check(not lifecycle_lab._stopped and lifecycle_lab._segments==4 and lifecycle_lab._workers==2,"actual blank Lab with configured workers and segments"):
		return
	lifecycle_record["initial"] = lifecycle_state()
	var rectangles: Array[Rect2i] = [Rect2i(30,208,10,8),Rect2i(40,208,30,1),Rect2i(140,208,10,8),Rect2i(150,208,30,1)]
	for index: int in range(14):
		rectangles.append(Rect2i(100+24*index,180,3,3))
	for rectangle: Rect2i in rectangles:
		lifecycle_tool(6)
		lifecycle_mouse(Vector2(rectangle.position)+Vector2(0.5,0.5),true)
		lifecycle_mouse(Vector2(rectangle.end)-Vector2(0.5,0.5),false)
		var row: Dictionary = {"rectangle":[rectangle.position.x,rectangle.position.y,rectangle.size.x,rectangle.size.y],
			"queued":lifecycle_lab._authoring_queue.duplicate(true)}
		lifecycle_record.authoring.append(row)
		row["frames"] = await lifecycle_pump()
	lifecycle_press("Promote painted structures")
	lifecycle_record["authored"] = lifecycle_state()
	if not check(lifecycle_record.authored.full_count==16 and lifecycle_record.authored.inventory.complete_material_counts[43]==346,
		"actual native rectangle painting promotes exact sixteen-source population"):
		return
	await lifecycle_capture("authored-lifecycle")
	var parents: Array[int] = []
	for origin: Vector2i in [Vector2i(30,208),Vector2i(140,208)]:
		var before: Dictionary = lifecycle_state()
		lifecycle_tool(1)
		lifecycle_click(Vector2(origin+Vector2i(24,0))+Vector2(0.5,0.5))
		parents.append(lifecycle_lab._selected)
		lifecycle_record.cuts.append({"origin":[origin.x,origin.y],"source_id":str(lifecycle_lab._selected),
			"event":lifecycle_event("coherent-cell-cut"),"before":before,"after":lifecycle_state()})
	if not check(lifecycle_record.cuts[1].after.inventory.complete_material_counts[43]==344,"two exact authored full bridge sinks"):
		return
	if not await lifecycle_transfer(parents[0]) or not await lifecycle_recut(true):
		return
	await lifecycle_capture("recut-children")
	var advanced: BaseButton = lifecycle_button(lifecycle_lab._control_column,"Representation policies and compact retirement")
	advanced.button_pressed = true
	await lifecycle_render_frame()
	if not await lifecycle_natural_retirement():
		return
	lifecycle_record["deposited"] = lifecycle_state()
	lifecycle_option(lifecycle_lab._view_picker,0)
	lifecycle_tool(0)
	var deposited_cell: Dictionary = lifecycle_record.retirements[0].complete.retirement.native_credit[0]
	lifecycle_click(Vector2(deposited_cell.x,deposited_cell.y)+Vector2(0.5,0.5))
	await lifecycle_capture("native-deposition")
	if not await lifecycle_transfer(parents[1]) or not await lifecycle_recut(false):
		return
	lifecycle_record["reused"] = lifecycle_state()
	await lifecycle_capture("reused-compact-children")
	for interval: int in range(24):
		lifecycle_record.continuing.append(await lifecycle_interval())
	lifecycle_option(lifecycle_lab._view_picker,0)
	lifecycle_tool(3)
	for point: Vector2i in [Vector2i(430,40),Vector2i(431,40),Vector2i(432,40)]:
		var paint: Dictionary = {"point":[point.x,point.y],"before":lifecycle_state()}
		lifecycle_record.continued_painting.append(paint)
		lifecycle_click(Vector2(point)+Vector2(0.5,0.5))
		paint["queued"] = lifecycle_lab._authoring_queue.duplicate(true)
		paint["frames"] = await lifecycle_pump()
		paint["native_receipt"] = lifecycle_event("native-authoring-terrain")
		paint["after"] = lifecycle_state()
	lifecycle_record["final"] = lifecycle_state()
	var credits: Array = []
	for retirement: Dictionary in lifecycle_record.retirements:
		credits.append_array(retirement.complete.retirement.native_credit)
	lifecycle_record["final_prior_deposits"] = chain_native_cells(lifecycle_value(),credits)
	lifecycle_record["painted_native"] = chain_native_cells(lifecycle_value(),[{"x":430,"y":40},{"x":431,"y":40},{"x":432,"y":40}])
	check(lifecycle_record.final.inventory.complete_material_counts[43]==345 and lifecycle_record.final.m5.microfragment_count==2,
		"continued actual native painting retains full cohort and reused compact children")
	lifecycle_tool(0)
	lifecycle_click(Vector2(432.5,40.5))
	await lifecycle_capture("continued-authoring")


func run() -> void:
	await lifecycle_exercise()
	var retired: bool = false
	if is_instance_valid(lifecycle_lab):
		lifecycle_record["last_frontier"] = lifecycle_frontier()
		if not lifecycle_lab._owner._m5_pending:
			var owner: RefCounted = lifecycle_lab._owner
			var helper: RefCounted = owner._m5_micro_destination
			retired = lifecycle_lab._retire_world()
			lifecycle_record["whole_owner_retirement"] = owner._native_retirement_receipt.duplicate(true)
			lifecycle_record["helper_empty"] = helper==null or (helper._slots.is_empty() and helper._shapes.is_empty())
			lifecycle_lab.queue_free()
	check(retired,"actual Lab owner and physical resource custody close after witness")
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"actual Lab releases selected-space leases")
	print("M5_RENAISSANCE_GRAPHICAL_LIFECYCLE_RESULT ",JSON.stringify({
		"schema":"cybersand.m5.graphical-lifecycle.actual-engine.v1","ok":failures.is_empty(),"checks":checks,"failures":failures,
		"record":lifecycle_record,"inputs":lifecycle_inputs,"captures":lifecycle_captures,"retired":retired,
		"engine":Engine.get_version_info().string,"engine_version_info":Engine.get_version_info(),"platform":OS.get_name(),
		"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"rendering_driver":RenderingServer.get_current_rendering_driver_name(),"executable_path":OS.get_executable_path(),
		"project_path":ProjectSettings.globalize_path("res://"),
		"rendering_requested":not OS.get_environment("CYBERSAND_M5_GRAPHICAL_LIFECYCLE_CAPTURE").is_empty(),
		"scope":"Actual Lab callbacks, input coordinates and rendered natural lifecycle; no forced compact state, owner-machine acceptance or universal physical equivalence"},"",true,true))
	quit(0 if failures.is_empty() else 1)
