extends "res://tests/test_object_shard_m5_compact_ui.gd"

const RecutGallery = preload("res://scripts/object_shard_m5_scene_gallery.gd")
var recut_gallery: Dictionary = {}
var recut_captures: Array[Dictionary] = []


func select_recut_neck(atoms: int) -> Dictionary:
	workshop._present()
	for compact: Dictionary in workshop._owner.m5_status().get("microfragments",[]):
		if not compact.get("active",false) or compact.inventory.size()!=atoms:
			continue
		var width: int = int(compact.bounds[2])
		var low := Vector2i(65535,65535)
		var high := Vector2i.ZERO
		for atom: Dictionary in compact.inventory:
			var at := Vector2i(int(atom.local_index)%width,int(atom.local_index)/width)
			low = Vector2i(mini(low.x,at.x),mini(low.y,at.y))
			high = Vector2i(maxi(high.x,at.x),maxi(high.y,at.y))
		var index: int = ((low.y+high.y)/2)*width+(low.x+high.x)/2
		var local := Vector2(float(index%width)+0.5,float(index/width)+0.5)
		var pose: Array = compact.observation.pose
		var world_point: Vector2 = Transform2D(float(pose[2]),Vector2(pose[0],pose[1]))*local
		var screen: Vector2 = workshop._origin+world_point*workshop._scale
		var inspected: Dictionary = workshop._inspect_renaissance_cell(screen)
		return {"source":compact.duplicate(true),"atom_index":index,"inspection":inspected,
			"target":workshop._compact_cut_target.duplicate(true),"screen":[screen.x,screen.y]}
	return {}


func recut_until_clear(atoms: int, attempts: int) -> Dictionary:
	var record: Dictionary = {"attempts":[],"accepted":false,"atoms":atoms}
	for attempt: int in range(attempts):
		if not tool_intervals(12):
			return record
		workshop._set_renaissance_view(1)
		var selected: Dictionary = select_recut_neck(atoms)
		if selected.is_empty():
			check(false,"requested gallery compact remains present")
			return record
		var before: Dictionary = ui_state()
		workshop._split_selected()
		var after: Dictionary = ui_state()
		var receipt: Dictionary = workshop._last_compact_cut_receipt.duplicate(true)
		record.attempts.append({"selected":selected,"before":before,"after":after,"receipt":receipt,
			"interval_block":tool_evidence.interval_blocks[-1].duplicate(true)})
		if receipt.get("accepted",false):
			record.accepted = true
			await recut_capture("first-generation" if atoms==39 else "second-generation")
			return record
		check(before==after,"clearance refusal preserves exact gallery material and resources")
	return record


func exercise_recut_gallery() -> void:
	tool_evidence = {"interval_blocks":[]}
	workshop = Workshop.instantiate()
	root.add_child(workshop)
	workshop.set_process(false)
	workshop._scenario = RecutGallery.scenario_for_key("recut-workshop")
	workshop._replace_world()
	workshop._segments = 4
	recut_gallery = {"startup_notice":workshop._notice.text,"startup_receipt":workshop._gallery_authored_receipt.duplicate(true),
		"startup_stopped":workshop._stopped,"startup_recipe":workshop._gallery_recipe.duplicate(true)}
	if not check(not workshop._stopped and workshop._owner.has_method("request_m5_micro_split"),"actual recut gallery source/backend available"):
		return
	recut_gallery = {"key":"recut-workshop","scenario":workshop._active_scenario,
		"recipe":workshop._gallery_recipe.duplicate(true),"authored":workshop._gallery_authored_receipt.duplicate(true),
		"initial":ui_state(),"body_properties":[],"original_gallery_keys":[],
		"project_gravity":float(ProjectSettings.get_setting("physics/2d/default_gravity")),
		"bounded_search":{"maximum_attempts_per_generation":12,"intervals_before_each_attempt":12,"segments":4,
			"policy":"Retain every refusal; only the unchanged authoritative owner predicate can admit a cut"}}
	for index: int in range(9):
		recut_gallery.original_gallery_keys.append(str(RecutGallery.ENTRIES[index].key))
	for row: Dictionary in workshop._owner._material_bodies.values():
		recut_gallery.body_properties.append({"gravity_scale":row.node.gravity_scale,"freeze":row.node.freeze,
			"linear_damp":row.node.linear_damp,"angular_damp":row.node.angular_damp})
	check(int(recut_gallery.initial.counts[43])==79 and recut_gallery.initial.full_count==1,
		"authored gallery has one real 79-cell eight-block coherent beam")
	await recut_capture("authored-beam")
	workshop._impulse_direction = 4
	workshop._impulse_speed = 60.0
	workshop._pulse_selected()
	recut_gallery["after_impulse"] = ui_state()
	recut_gallery["impulse_event"] = workshop._diagnostic_events[-1].duplicate(true)
	workshop._split_selected()
	recut_gallery["after_full_cut"] = ui_state()
	check(int(recut_gallery.after_full_cut.counts[43])==78,"ordinary full-column cut removes one centre neck")
	recut_gallery["transfer"] = workshop._transfer_compact()
	if not check(recut_gallery.transfer.get("accepted",false),"39-cell half uses ordinary explicit compact release"):
		return
	recut_gallery["after_transfer"] = ui_state()
	await recut_capture("released-compact")
	workshop._set_renaissance_view(1)
	var initial_selection: Dictionary = select_recut_neck(39)
	var initial_before: Dictionary = ui_state()
	workshop._compact_cut_target.atom.incarnation += 1
	workshop._split_selected()
	var initial_after: Dictionary = ui_state()
	recut_gallery["initial_identity_refusal"] = {"selected":initial_selection,"before":initial_before,"after":initial_after,
		"fault":"stale selected atom incarnation",
		"receipt":workshop._last_compact_cut_receipt.duplicate(true)}
	check(recut_gallery.initial_identity_refusal.receipt.get("reason","")=="micro_split_stale_selection" and initial_before==initial_after,
		"newly released compact refuses an unwitnessed atom without changing custody")
	await recut_capture("identity-refusal")
	recut_gallery["first_recut"] = await recut_until_clear(39,12)
	if not check(recut_gallery.first_recut.accepted,"first generation 39→19+19 succeeds after actual clearance"):
		return
	recut_gallery["second_recut"] = await recut_until_clear(19,12)
	if not check(recut_gallery.second_recut.accepted,"second generation 19→9+9 succeeds after actual clearance"):
		return
	recut_gallery["final"] = ui_state()
	check(int(recut_gallery.final.counts[43])==76 and recut_gallery.final.physical.size()==3,
		"three exact cuts leave 39 full plus 19+9+9 compact material in three ordinary slots")
	workshop._set_renaissance_view(1)
	recut_gallery["capacity_selection"] = select_recut_neck(19)
	recut_gallery["before_capacity"] = ui_state()
	workshop._split_selected()
	recut_gallery["capacity_receipt"] = workshop._last_compact_cut_receipt.duplicate(true)
	recut_gallery["after_capacity"] = ui_state()
	check(recut_gallery.capacity_receipt.reason=="Capacity" and recut_gallery.before_capacity==recut_gallery.after_capacity,
		"three active fragments visibly refuse a recut requiring two free slots")
	recut_gallery["notice"] = workshop._notice.text
	await recut_capture("capacity-refusal")


func recut_capture(label: String) -> void:
	var directory: String = OS.get_environment("CYBERSAND_M5_RECUT_GALLERY_CAPTURE")
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		return
	var before: Dictionary = ui_state()
	var notice: String = workshop._notice.text
	workshop._set_renaissance_view(4)
	workshop._notice.text = notice
	await process_frame
	await process_frame
	workshop._present()
	await RenderingServer.frame_post_draw
	var rendered: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String = directory.path_join("m5-recut-gallery-"+label+".png")
	var saved: bool = rendered!=null and rendered.save_png(path)==OK
	var after: Dictionary = ui_state()
	var controls: Array[Dictionary] = []
	recut_button_rects(workshop._control_column,controls)
	for control: Dictionary in controls:
		var rect: Array = control.rectangle
		check(rect[0]>=0 and rect[1]>=0 and rect[2]>0 and rect[3]>0 and rect[0]+rect[2]<=1920 and rect[1]+rect[3]<=1080,
			"recut gallery control stays within actual logical viewport: "+str(control.label))
	check(saved and before==after and workshop._paused and not workshop.is_processing(),
		"actual recut gallery capture preserves the paused native/physical boundary: "+label)
	recut_captures.append({"case":label,"path":path,"saved":saved,
		"width":rendered.get_width(),"height":rendered.get_height(),"display":workshop._display_observation(true),
		"before":before,"after":after,"zoom":workshop._view_zoom,"notice":workshop._notice.text,
		"cut_label":workshop._cut_action.text,"cut_disabled":workshop._cut_action.disabled,
		"selection_heading":workshop._selection_heading.text,"inspector":workshop._detail.text,"controls":controls,
		"clip":[workshop._world_view_rect.position.x,workshop._world_view_rect.position.y,workshop._world_view_rect.size.x,workshop._world_view_rect.size.y]})


func recut_button_rects(node: Node, values: Array[Dictionary]) -> void:
	if node is BaseButton and node.is_visible_in_tree():
		var rectangle: Rect2 = node.get_global_rect()
		values.append({"label":node.text,"disabled":node.disabled,
			"rectangle":[rectangle.position.x,rectangle.position.y,rectangle.size.x,rectangle.size.y]})
	for child: Node in node.get_children():
		recut_button_rects(child,values)


func run() -> void:
	await exercise_recut_gallery()
	var retired: bool = workshop._retire_world() if is_instance_valid(workshop) else false
	check(retired,"recut gallery actual owner retires")
	if is_instance_valid(workshop):
		workshop.queue_free()
	check((get_meta(&"_cybersand_physics_space_leases_v1",{}) as Dictionary).is_empty(),"recut gallery closes actual selected-space leases")
	print("M5_RENAISSANCE_RECUT_GALLERY_RESULT ",JSON.stringify({"schema":"cybersand.m5.recut-gallery.actual-engine.v1",
		"ok":failures.is_empty(),"checks":checks,"failures":failures,"record":recut_gallery,"retired":retired,
		"engine":Engine.get_version_info().string,"platform":OS.get_name(),"display":DisplayServer.get_name(),
		"engine_version_info":Engine.get_version_info(),"executable_path":OS.get_executable_path(),
		"project_path":ProjectSettings.globalize_path("res://"),"captures":recut_captures,
		"scope":"Appended tenth scene; original nine gallery inputs and timing populations unchanged"},"",true,true))
	quit(0 if failures.is_empty() else 1)
