extends Window

signal interaction_mode_requested(mode: String)
signal manipulation_settings_requested(settings: Dictionary)
signal capacity_requested(config: Dictionary)
signal demo_requested(kind: String, count: int)
signal placement_requested(instance_id: int, position: Vector2, rotation_degrees: float)
signal tuning_requested(instance_id: int, options: Dictionary)

# A lazy inspector over the ordinary Workbench's existing actor/session owner.
# Visibility has no effect on controller scheduling or physics lifetime.
const CableNpc = preload("res://scripts/cableworks_npc_policy.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Usables = preload("res://scripts/usable_catalog.gd")
const AmbientExamples = preload("res://scripts/ambient/ambient_examples.gd")
const SOURCE_LABELS := {"human":"Human / Pilot", "scripted":"Scripted NPC",
	"policy":"External Policy", "passive":"Passive / Uncontrolled"}
var wb: Control
var family := OptionButton.new()
var model := OptionButton.new()
var instances := OptionButton.new()
var source := OptionButton.new()
var enabled := CheckButton.new()
var cadence := SpinBox.new()
var policy := OptionButton.new()
var usable := OptionButton.new()
var catalogue_info := Label.new()
var pilot_info := Label.new()
var status := Label.new()
var observation := TextEdit.new()
var command := TextEdit.new()
var details := VBoxContainer.new()
var tabs := TabContainer.new()
var pages: Dictionary = {}
var interaction_mode := OptionButton.new()
var operation_info := Label.new()
var apply_info := Label.new()
var demo := OptionButton.new()
var demo_count := SpinBox.new()
var stiffness := SpinBox.new()
var damping := SpinBox.new()
var max_force := SpinBox.new()
var snap := CheckButton.new()
var grid_size := SpinBox.new()
var rotation_step := SpinBox.new()
var fine_step := SpinBox.new()
var placement_x := SpinBox.new()
var placement_y := SpinBox.new()
var placement_angle := SpinBox.new()
var logical_limit := SpinBox.new()
var body_limit := SpinBox.new()
var proxy_limit := SpinBox.new()
var capacity_info := Label.new()
var capacity_limit_info := Label.new()
var diagnostics := TextEdit.new()
var tuning: Dictionary = {}
var track_trial := CheckButton.new()
var support_friction := SpinBox.new()
var _support_row: Control
var _copy_button: Button
var _equipment_apply: Button
var _inspected_controls: Label
var _equipment_note: Label
var _tuning_note: Label
var _shown_model := ""
var _shown_owner := ""
var _copied_position := {}
const TrackCourse = preload("res://scripts/pixeltanks/workbench_track_course.gd")
var _tracks: Control
var _courses := OptionButton.new()
var _kit := CheckButton.new()
var _replace_course := ConfirmationDialog.new()
var _proposal := {}


var _tuning_id := -1
var _tuning_dirty := false
var _sandbox_state: Dictionary = {}
var _settings_dirty := false
var _capacity_dirty := false
var _placement_dirty := false
var _placement_id := -1
var _models: Array[String] = []
var _last_refresh := 0
var _shown_id := -1
var _shown_control: Dictionary = {}
var _roster_key := ""
var _issued: Dictionary = {}
var _apply_requests: Dictionary = {}
var _edit_versions := {"settings":0,"capacity":0,"tuning":0,"placement":0}
var _last_apply_kind := ""
var _ambient_examples := OptionButton.new()
var _cable_goal_x := SpinBox.new()
var _cable_goal_y := SpinBox.new()
var _cable_goal_controls: Control
var _cable_goal_note: Label
var _cable_cancel_button: Button


func mount(workbench: Control) -> void:
	wb = workbench
	title = "CyberSand / Workbench Configuration"
	size = Vector2i(760,700)
	min_size = Vector2i(600,440)
	transient = true
	exclusive = false
	close_requested.connect(_close_and_focus)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left","top","right","bottom"]: margin.add_theme_constant_override("margin_"+side,12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	margin.add_child(column)
	var row: Control = wb._row(column)
	wb._label(row,"Pointer")
	for entry: Array in [["Paint","paint"],["Grab physical part","grab"],["Place whole actor (paused)","place"],["Other Workbench tool","inspect"]]:
		interaction_mode.add_item(entry[0])
		interaction_mode.set_item_metadata(interaction_mode.item_count-1,entry[1])
	interaction_mode.set_item_disabled(3,true)
	row.add_child(interaction_mode)
	interaction_mode.item_selected.connect(func(index: int) -> void:
		interaction_mode_requested.emit(str(interaction_mode.get_item_metadata(index))))
	wb._button(row,"Play / Pause",wb.toggle_pause)
	wb._button(row,"Close",_close_and_focus)
	pilot_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(pilot_info)
	operation_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(operation_info)
	apply_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(apply_info)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(tabs)
	for caption: String in ["Actors","Controllers","Equipment","Physics","Capacity","Diagnostics"]:
		_page(caption)
	_build_actors(pages.Actors)
	_build_controllers(pages.Controllers)
	_build_equipment(pages.Equipment)
	_build_physics(pages.Physics)
	_build_capacity(pages.Capacity)
	_build_diagnostics(pages.Diagnostics)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 40
	column.add_child(status)
	_fill_models()
	refresh(true)


func _retire_observation() -> void:
	_issued = {}
	for editor: TextEdit in [observation,command]:
		editor.release_focus()
		editor.text = ""
		editor.clear_undo_history()


func _release_inspector_field(include_capacity: bool) -> void:
	# A focused SpinBox can still contain unsubmitted text even if its numeric
	# value matches the incoming actor. End that edit before rebinding fields.
	var focus := gui_get_focus_owner()
	if focus is LineEdit and focus.get_parent() is SpinBox:
		var field := focus.get_parent() as SpinBox
		if field in [cadence,placement_x,placement_y,placement_angle,support_friction,_cable_goal_x,_cable_goal_y] \
				or field in tuning.values() or (include_capacity and field in [logical_limit,body_limit,proxy_limit]):
			focus.text = str(field.value)
			focus.release_focus()


func document_replaced() -> void:
	# Called before the first refresh of a new authored start. IDs, including
	# the same ID and model, are local to that start. Keep tool preferences.
	_release_inspector_field(true)
	for picker: OptionButton in find_children("*","OptionButton",true,false):
		picker.get_popup().hide()
	_proposal = {}
	_replace_course.hide()
	_replace_course.dialog_text = ""
	_copied_position.clear()
	_retire_observation()
	_apply_requests.clear()
	_sandbox_state.clear()
	_last_apply_kind = ""
	apply_info.text = ""
	_roster_key = ""
	_shown_id = -1
	_shown_model = ""
	_shown_owner = ""
	_shown_control.clear()
	_tuning_id = -1
	_placement_id = -1
	_tuning_dirty = false
	_placement_dirty = false
	_capacity_dirty = false


func _close_and_focus() -> void:
	# After closing a native Configuration window, restore keyboard focus
	# explicitly to the playable parent. Do not steal focus on app switching.
	hide()
	if wb != null and is_instance_valid(wb.host):
		wb.host.get_window().grab_focus()


func _page(caption: String) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = caption
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",8)
	scroll.add_child(column)
	pages[caption] = column


func _note(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _build_actors(column: Control) -> void:
	_note(column,"Explore a prepared playground, or compose your own. Loading a playground replaces the current authored start; save your work first.")
	var row: Control = wb._row(column)
	for entry: Array in [["Living Mixed Workshop","mixed"],["Barrel Crowd","barrels"],["Mechanical Chaos","mechanical"]]:
		demo.add_item(entry[0])
		demo.set_item_metadata(demo.item_count-1,entry[1])
	row.add_child(demo)
	wb._spin(row,"Crowd count",demo_count,1,256,1,64)
	demo_count.tooltip_text = "Barrel Crowd population. Other examples use their authored cast. Higher counts are experiments, not frame-rate promises."
	wb._button(row,"Load playground",func() -> void:
		demo_requested.emit(str(demo.get_item_metadata(demo.selected)),int(demo_count.value)))
	wb._button(row,"Mixed Actor Workshop",func() -> void: wb.load_mixed_actor_workshop())
	row = wb._row(column)
	wb._label(row,"Mixed yard")
	var routes := OptionButton.new()
	for id: String in preload("res://scripts/workbench_mixed_yard.gd").Maps:
		var spec: Array = preload("res://scripts/workbench_mixed_yard.gd").Maps[id]
		routes.add_item(spec[0])
		routes.set_item_tooltip(routes.item_count-1,spec[1])
		routes.set_item_metadata(routes.item_count-1,id)
	row.add_child(routes)
	wb._button(row,"Open route…",func() -> void:
		hide()
		wb.yard.request(str(routes.get_item_metadata(routes.selected))))

	row = wb._row(column)
	wb._label(row, "Ambient examples")
	for example: Dictionary in AmbientExamples.entries():
		_ambient_examples.add_item(str(example.name))
		_ambient_examples.set_item_metadata(_ambient_examples.item_count - 1, example.id)
	row.add_child(_ambient_examples)
	wb._button(row, "Load scene", func() -> void:
		if _ambient_examples.selected >= 0: wb.load_ambient_example(str(_ambient_examples.get_item_metadata(_ambient_examples.selected))))
	row = wb._row(column)
	wb._label(row,"Family")
	family.add_item("All physical actors")
	for id: String in Catalog.ids(true):
		var label: String = Catalog.entry(id).get("family","")
		var found := false
		for i: int in family.item_count:
			if family.get_item_text(i) == label: found = true
		if not found: family.add_item(label)
	row.add_child(family)
	family.item_selected.connect(func(_index: int) -> void: _fill_models())
	row = wb._row(column)
	row.add_child(model)
	model.fit_to_longest_item = false
	model.clip_text = true
	model.get_popup().max_size = Vector2i(700,450)
	model.custom_minimum_size.x = 280
	model.item_selected.connect(func(_index: int) -> void: _model_info())
	wb._button(row,"Place at Workbench X/Y",_place)
	wb._button(row,"Replace inspected",_replace)
	catalogue_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(catalogue_info)
	_tracks = wb._row(column)
	for id: String in TrackCourse.COURSES:
		_courses.add_item(TrackCourse.COURSES[id])
		_courses.set_item_metadata(_courses.item_count-1,id)
	_tracks.add_child(_courses)
	_kit.text = "Travel kit"
	_tracks.add_child(_kit)
	wb._button(_tracks,"Load course…",_propose_course)
	add_child(_replace_course)
	_replace_course.title = "Replace Workbench start?"
	_replace_course.ok_button_text = "Load course"
	_replace_course.confirmed.connect(_load_course)
	_replace_course.canceled.connect(func() -> void: _proposal.clear())
	_tracks.hide()

	row = wb._row(column)
	wb._label(row,"Inspect")
	instances.custom_minimum_size.x = 280
	instances.fit_to_longest_item = false
	instances.clip_text = true
	instances.get_popup().max_size = Vector2i(700,450)
	row.add_child(instances)
	instances.item_selected.connect(func(index: int) -> void:
		wb.select_instance(instances.get_item_id(index))
		refresh(true))
	wb._button(row,"Focus",func() -> void:
		if _inspection_current(): wb.focus_selected())
	wb._button(row,"Reset",func() -> void:
		if _inspection_current(): wb.reset_selected())
	wb._button(row,"Remove",func() -> void:
		if _inspection_current(): wb.remove_selected())
	_inspected_controls = _note(column,"")
	row = wb._row(column)
	wb._spin(row,"Spawn X",placement_x,0,16384,0.25,0)
	wb._spin(row,"Y",placement_y,0,16384,0.25,0)
	wb._spin(row,"Angle °",placement_angle,-180,180,0.25,0)
	for field: SpinBox in [placement_x,placement_y,placement_angle]:
		field.value_changed.connect(func(_value: float) -> void: _mark_dirty("placement"))
	row = wb._row(column)
	wb._button(row,"Apply authored placement (paused)",_apply_placement)
	wb._button(row,"Read current pose",_read_current_pose)
	_copy_button = wb._button(row,"Duplicate at X/Y",_duplicate)
	_copy_button.tooltip_text = "Pause and edit Spawn X and Y. Duplicate uses the inspected actor’s saved angle, applied tuning, controller and starting equipment. Live motion and cargo stay with their owners."
	_note(column,"Pause and choose Place whole actor to drag on the canvas. Q/E rotate, Shift uses fine steps, Escape cancels. Release commits once. Save start stores authored position and orientation, not live momentum or ragdoll deformation.")


func _build_controllers(column: Control) -> void:
	_note(column,"Inspect and pilot are separate. Pilot while paused also sets the starting driver for Save and Test. Opening this window releases held human inputs while unrelated NPCs continue.")
	var row: Control = wb._row(column)
	wb._button(row,"Pilot inspected",func() -> void:
		if _inspection_current(): wb.choose_start_pilot(wb.selected_id())
		refresh(true))
	wb._button(row,"Hand back",func() -> void:
		wb.hand_back_pilot()
		refresh(true))
	wb._button(row,"Release pilot",func() -> void:
		wb.release_pilot()
		refresh(true))
	row = wb._row(column)
	wb._label(row,"Controller")
	row.add_child(source)
	source.item_selected.connect(func(_index: int) -> void: _apply_control())
	enabled.text = "Decisions enabled"
	row.add_child(enabled)
	enabled.toggled.connect(func(_value: bool) -> void: _apply_control())
	row = wb._row(column)
	wb._spin(row,"Decision interval (physics ticks)",cadence,1,12,1,6)
	wb._button(row,"Apply interval",_apply_control)
	row = wb._row(column)
	policy.add_item("Deterministic test producer")
	policy.add_item("External submissions")
	row.add_child(policy)
	policy.item_selected.connect(func(_index: int) -> void: _apply_control())
	_note(column,"Live source changes preserve bodies and equipment. A grabbed actor temporarily stops its drive; release resumes its compatible source. External Policy is an adapter, not a running model or network service.")
	wb._button(row, "Behaviour profile…", func() -> void:
		if _inspection_current(): wb.open_ambient_profile(wb.selected_id()))
	_cable_goal_controls = wb._row(column)
	wb._spin(_cable_goal_controls,"Goal X",_cable_goal_x,0,65535,1,150)
	wb._spin(_cable_goal_controls,"Goal Y",_cable_goal_y,0,65535,1,216)
	wb._button(_cable_goal_controls,"Send Cable NPC",_send_cable_goal)
	_cable_cancel_button = wb._button(_cable_goal_controls,"Cancel Cable goal",_clear_cable_goal)
	_cable_goal_note = _note(column,"Active run only. Pilot inspected takes over.")
	row = wb._row(column)
	wb._button(row,"Advanced observations and policy…",func() -> void: details.visible = not details.visible)
	column.add_child(details)
	details.hide()
	_note(details,"Copied physical observations only. Issue a fresh observation, edit its command values, then submit while running. Late, foreign and retired replies are refused by the session.")
	row = wb._row(details)
	wb._button(row,"Issue observation",_issue)
	wb._button(row,"Submit command",_submit)
	wb._button(row,"Send fresh test action",_fresh_test_action)
	observation.editable = false
	observation.custom_minimum_size.y = 180
	details.add_child(observation)
	command.custom_minimum_size.y = 170
	command.placeholder_text = "Issue observation to prepare an authorized command."
	details.add_child(command)


func _build_equipment(column: Control) -> void:
	_note(column,"Starting loadout belongs to the saved composition. Applying it prepares a replacement session and restarts controller/resource state; live source handoff preserves the current item.")
	var row: Control = wb._row(column)
	wb._label(row,"Mounted equipment")
	# OptionButton assigns an automatic ID to -1. Keep the None row distinct
	# from usable zero and map the selected position back to a catalogue index.
	usable.add_item("None")
	for index: int in Usables.count(): usable.add_item(Usables.name_for(index))
	row.add_child(usable)
	_equipment_apply = wb._button(row,"Apply equipment / restart",_apply_equipment)
	_equipment_note = _note(column,"")


func _build_physics(column: Control) -> void:
	_note(column,"Live Grab pulls the clicked physical part with a bounded damped force. Joints and collisions remain active. A temporary grab is never saved as authored placement.")
	var row: Control = wb._row(column)
	wb._spin(row,"Stiffness",stiffness,5,2400,5,160)
	wb._spin(row,"Damping",damping,0,160,1,24)
	row = wb._row(column)
	wb._spin(row,"Maximum force",max_force,10,1000000,10,24000)
	stiffness.tooltip_text = "Mass-normalized spring response, in s⁻². Higher values pull more strongly."
	damping.tooltip_text = "Velocity damping, in s⁻¹. Reduces oscillation while retaining physical motion."
	max_force.tooltip_text = "Absolute force cap in mass × cell/s². Unsafe or nonfinite settings are refused."
	_note(column,"Paused Place transforms the whole assembly. The preview does no native preparation until commit. Bounds or preparation refusal leaves the applied world intact.")
	row = wb._row(column)
	snap.text = "Snap to grid"
	row.add_child(snap)
	wb._spin(row,"Grid cells",grid_size,0.25,256,0.25,8)
	row = wb._row(column)
	wb._spin(row,"Rotate step °",rotation_step,0.25,180,0.25,15)
	wb._spin(row,"Fine move cells",fine_step,0.01,16,0.01,1)
	for field: SpinBox in [stiffness,damping,max_force,grid_size,rotation_step,fine_step]:
		field.value_changed.connect(func(_value: float) -> void: _mark_dirty("settings"))
	snap.toggled.connect(func(_pressed: bool) -> void: _mark_dirty("settings"))
	row = wb._row(column)
	wb._button(row,"Apply manipulation settings",_apply_settings)
	_tuning_note = _note(column,"")
	row = wb._row(column)
	for key: String in Setup.DEFAULT_OPTIONS:
		var low := 5.0 if key == "budget" else (1.0 if key == "boost_multiplier" else (0.01 if key in ["mass_multiplier","inertia_multiplier"] else 0.0))
		var high := 80.0 if key == "budget" else (8.0 if key == "boost_multiplier" else 64.0)
		var field := SpinBox.new()
		tuning[key] = field
		wb._spin(row,key.replace("_multiplier"," ×").capitalize(),field,low,high,1.0 if key == "budget" else 0.01,Setup.DEFAULT_OPTIONS[key])
		field.value_changed.connect(func(_value: float) -> void: _mark_dirty("tuning"))
	row = wb._row(column)
	track_trial.text = "Travel kit · experimental"
	track_trial.tooltip_text = "Virtual tracks only. Changes approach, slip control and model-specific track geometry on restart."
	track_trial.toggled.connect(func(_pressed: bool) -> void: _mark_dirty("tuning"))
	track_trial.visible = false
	row.add_child(track_trial)
	wb._button(row,"Apply actor tuning / restart",_apply_tuning)
	_support_row = wb._row(column)
	wb._spin(_support_row,"Support friction",support_friction,0.0,1.0,0.01,0.85)
	support_friction.tooltip_text = "Friction of deployed outrigger feet. Apply actor tuning to restart with the new value."
	support_friction.value_changed.connect(func(_value: float) -> void: _mark_dirty("tuning"))
	wb._label(_support_row,"G · extend or retract feet")
	_support_row.hide()
	_note(column,"Live Paint retains the existing Brush, Eraser and right-button erasing. Pause for Line, Rectangle, Fill, selection, Paste and Undo/Redo. Grab and Place own the pointer exclusively; close this window to interact with the canvas.")


func _build_capacity(column: Control) -> void:
	_note(column,"Choose the population ceiling independently from physical-body and native-mask budgets. A barrel consumes one real body; multipart machines and compound flyers use their actual allocations.")
	var row: Control = wb._row(column)
	wb._spin(row,"Logical actors",logical_limit,1,4096,1,8)
	row = wb._row(column)
	wb._spin(row,"Response bodies",body_limit,1,4096,1,64)
	wb._spin(row,"Native masks",proxy_limit,1,4096,1,64)
	for field: SpinBox in [logical_limit,body_limit,proxy_limit]:
		field.value_changed.connect(func(_value: float) -> void: _mark_dirty("capacity"))
	row = wb._row(column)
	wb._label(row,"Stage preset")
	for count: int in [16,32,64,128,256]:
		wb._button(row,str(count),func() -> void: stage_capacity_preset(count))
	row = wb._row(column)
	wb._button(row,"Apply capacity",_apply_capacity)
	capacity_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(capacity_info)
	capacity_limit_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(capacity_limit_info)
	_note(column,"Large populations can be extremely slow. Actors, controllers, joints and equipment are not automatically removed to recover FPS. Only real allocation, identity and native-structure limits refuse. The saved composition retains the capacity required to reopen it.")


func _build_diagnostics(column: Control) -> void:
	_note(column,"Current source, physical part and capacity receipts. Prepared-owner operations are asynchronous; a pending request is not a completed placement. Native publication stalls and actor/controller costs are separate measurements.")
	diagnostics.editable = false
	diagnostics.custom_minimum_size = Vector2(0,300)
	diagnostics.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(diagnostics)


func stage_capacity_preset(count: int) -> void:
	logical_limit.value = count
	body_limit.value = mini(int(body_limit.max_value),maxi(int(body_limit.value),count * Catalog.MAX_PARTS))
	proxy_limit.value = mini(int(proxy_limit.max_value),maxi(int(proxy_limit.value),count * Catalog.MAX_PARTS))
	_mark_dirty("capacity")


func _apply_settings() -> void:
	var values := _staged_values("settings")
	_begin_apply("settings",values)
	manipulation_settings_requested.emit(values.duplicate(true))
	_poll_apply("settings")


func _apply_capacity() -> void:
	var values := _staged_values("capacity")
	_begin_apply("capacity",values)
	capacity_requested.emit(values.duplicate(true))
	_poll_apply("capacity")


func _apply_tuning() -> void:
	if not _inspection_current(): return
	var id: int = wb.selected_id()
	var values := _staged_values("tuning")
	_begin_apply("tuning",values,id)
	tuning_requested.emit(id,values.duplicate(true))
	_poll_apply("tuning")


func _apply_placement() -> void:
	if not _inspection_current(): return
	var id: int = wb.selected_id()
	var values := _staged_values("placement")
	_begin_apply("placement",values,id)
	placement_requested.emit(id,Vector2(values.x,values.y),float(values.angle))
	_poll_apply("placement")


func _read_current_pose() -> void:
	if not _inspection_current(): return
	var state: Dictionary = wb.actor_placement_pose(wb.selected_id())
	if state.is_empty():
		wb.refuse("Select an installed actor before reading its current pose.")
		return
	var position: Vector2 = state.get("position",Vector2.ZERO)
	placement_x.value = position.x
	placement_y.value = position.y
	placement_angle.value = wrapf(rad_to_deg(float(state.get("rotation",0.0))),-180.0,180.0)
	_mark_dirty("placement")


func _editing(fields: Array) -> bool:
	for field: SpinBox in fields:
		if field.get_line_edit().has_focus(): return true
	return false


func _mark_dirty(kind: String) -> void:
	_edit_versions[kind] = int(_edit_versions[kind])+1
	match kind:
		"settings": _settings_dirty = true
		"capacity": _capacity_dirty = true
		"tuning": _tuning_dirty = true
		"placement": _placement_dirty = true
	_last_apply_kind = kind
	match kind:
		"placement": apply_info.text = "Placement · Apply to move the inspected actor or Duplicate at X/Y to add a copy."
		"tuning", "capacity": apply_info.text = "%s · Staged. Apply before saving the start." % kind.capitalize()
		_: apply_info.text = "Manipulation settings · Staged. Apply to use them."


func _staged_values(kind: String) -> Dictionary:
	match kind:
		"settings":
			return {"stiffness":stiffness.value,"damping":damping.value,
				"max_force":max_force.value,"snap_enabled":snap.button_pressed,"grid_size":grid_size.value,
				"rotation_step":rotation_step.value,"fine_step":fine_step.value}
		"capacity":
			return {"version":1,"logical_limit":int(logical_limit.value),"body_limit":int(body_limit.value),
				"proxy_limit":int(proxy_limit.value)}
		"tuning":
			# Keep model-specific settings (hydro, propulsion, etc.) outside the numeric inspector.
			var options: Dictionary = wb.actor(wb.applied,wb.selected_id()).get("options",{}).duplicate(true)
			for key: String in tuning: options[key] = tuning[key].value
			if track_trial.visible: options.track_trial = track_trial.button_pressed
			if _support_row.visible: options.support_friction = support_friction.value
			return options
		"placement":
			return {"x":placement_x.value,"y":placement_y.value,"angle":placement_angle.value}
	return {}


func _accepted_values(kind: String, state: Dictionary, id: int) -> Dictionary:
	match kind:
		"settings": return state.get("settings",{})
		"capacity": return state.get("capacity",{})
		"tuning", "placement":
			var actor_data: Dictionary = wb.actor(wb.applied,id)
			if actor_data.is_empty(): return {}
			if kind == "tuning": return actor_data.get("options",Setup.DEFAULT_OPTIONS)
			if not actor_data.has("spawn"): return {}
			return {"x":float(actor_data.spawn[0]),"y":float(actor_data.spawn[1]),
				"angle":float(actor_data.get("spawn_rotation_degrees",0.0))}
	return {}


func _same_values(expected: Dictionary, actual: Dictionary) -> bool:
	if expected.is_empty(): return false
	for key: String in expected:
		if not actual.has(key): return false
		var a: Variant = expected[key]
		var b: Variant = actual[key]
		if a is bool or b is bool:
			if a != b: return false
		elif key == "angle" and expected.has("x") and expected.has("y") \
				and (a is float or a is int) and (b is float or b is int):
			# The physical commit normalizes +180° to -180°. These are the
			# same authored orientation, not a failed asynchronous Apply.
			if absf(wrapf(float(a)-float(b),-180.0,180.0)) > 0.01: return false
		elif key in ["x","y"] and expected.has("angle") \
				and (a is float or a is int) and (b is float or b is int):
			# Spawn controls offer quarter-cell precision even near the 16k
			# canvas bound; relative float equality is too loose there.
			if absf(float(a)-float(b)) > 0.01: return false
		elif (a is float or a is int) and (b is float or b is int):
			if not is_equal_approx(float(a),float(b)): return false
		elif a != b:
			return false
	return true


func _owner_run_id() -> String:
	if wb == null or wb.host == null or wb.host.physical_actor_session == null: return ""
	return str(wb.host.physical_actor_session.run_id)


func _begin_apply(kind: String, values: Dictionary, id: int = -1) -> void:
	_last_apply_kind = kind
	_apply_requests[kind] = {"values":values.duplicate(true),"actor_id":id,
		"edit_version":int(_edit_versions[kind]),"phase":"issued","saw_preparing":false,
		"run_id":_owner_run_id(),"message_before":str(wb.message)}
	apply_info.text = "%s · Requested; awaiting actual adoption acknowledgement." % kind.capitalize()


func _preparation_message_matches(kind: String, id: int, message: String) -> bool:
	match kind:
		"capacity": return message.begins_with("Preparing capacity")
		"tuning": return message.begins_with("Preparing physical tuning for #%d" % id)
		"placement": return message.begins_with("Preparing #%d placement" % id)
	return false


func _poll_apply(kind: String) -> void:
	if wb.has_method("actor_sandbox_state"):
		set_sandbox_state(wb.call("actor_sandbox_state"))
	else:
		_observe_apply(kind,_sandbox_state)


func _focused_apply(kind: String) -> bool:
	match kind:
		"settings": return _editing([stiffness,damping,max_force,grid_size,rotation_step,fine_step])
		"capacity": return _editing([logical_limit,body_limit,proxy_limit])
		"tuning": return _editing(tuning.values()) or _editing([support_friction])
		"placement": return _editing([placement_x,placement_y,placement_angle])
	return false


func _clear_adopted_stage(kind: String, request: Dictionary) -> bool:
	# An earlier acknowledgement must never erase an edit made while it was pending.
	if int(request.edit_version) != int(_edit_versions[kind]) or _focused_apply(kind):
		return false
	if not _same_values(request.values,_staged_values(kind)): return false
	match kind:
		"settings": _settings_dirty = false
		"capacity": _capacity_dirty = false
		"tuning": _tuning_dirty = false
		"placement": _placement_dirty = false
	return true


func _apply_feedback(kind: String, detail: String) -> void:
	if _last_apply_kind == kind: apply_info.text = "%s · %s" % [kind.capitalize(),detail]


func _observe_apply(kind: String, state: Dictionary) -> void:
	if not _apply_requests.has(kind): return
	var request: Dictionary = _apply_requests[kind]
	if str(request.phase) in ["accepted","rejected","failed","invalidated"]: return
	if kind in ["tuning","placement"] and int(request.actor_id) != wb.selected_id():
		_last_apply_kind = kind
		request.phase = "invalidated"
		_apply_feedback(kind,"Inspection changed; request for #%d is not an acknowledgement for #%d. New actor fields are independent." % [int(request.actor_id),wb.selected_id()])
		return
	var message := str(wb.message)
	# A second Apply can be synchronously refused while an unrelated owner
	# transaction is already pending; only a request not yet admitted can
	# receive that synchronous refusal. Later unrelated refusals cannot
	# cancel a request whose own preparation has already started.
	if not bool(request.saw_preparing) and message.begins_with("Refused") and message != str(request.message_before):
		request.phase = "rejected"
		_apply_feedback(kind,"%s · Proposed values retained." % message)
		return
	var pending := bool(state.get("preparing",false))
	if pending and kind != "settings" and (\
		bool(request.saw_preparing) or _preparation_message_matches(kind,int(request.actor_id),message)):
		request.phase = "pending"
		request.saw_preparing = true
		_apply_feedback(kind,"Pending prepared-owner transaction; nothing installed yet.")
		return
	var accepted: Dictionary = _accepted_values(kind,state,int(request.actor_id))
	var owner_changed := not str(request.run_id).is_empty() and not _owner_run_id().is_empty() and _owner_run_id() != str(request.run_id)
	# Capacity/tuning/placement are asynchronous: matching old data alone is
	# not a receipt. The corresponding owner preparation must have been observed.
	# A refused aircraft capture can leave a matching recipe on the original
	# owner. It is an adoption only after the physical owner changes.
	var adopted := kind == "settings" or (bool(request.saw_preparing) \
		and (str(request.run_id).is_empty() or owner_changed))
	if not pending and adopted and _same_values(request.values,accepted):
		request.phase = "accepted"
		var cleared := _clear_adopted_stage(kind,request)
		_apply_feedback(kind,"Accepted in applied configuration." if cleared else "Previous Apply accepted; newer/focused edits remain staged.")
		return
	if bool(request.saw_preparing):
		request.phase = "failed"
		_apply_feedback(kind,"Owner did not adopt the proposal; staged values retained. "+message)
	elif owner_changed:
		request.phase = "invalidated"
		_apply_feedback(kind,"Owner/session changed without matching adoption; staged values retained.")
	else:
		_apply_feedback(kind,"Issued; awaiting accepted configuration or a preparation receipt.")


func set_sandbox_state(state: Dictionary) -> void:
	_sandbox_state = state.duplicate(true)
	# A retained edit with aircraft waits for a native pause before the
	# ordinary preparation begins. Both stages belong to one Apply request.
	var flight: Variant = wb.get("pixel_flight")
	if flight != null and flight.pending.get("operation","") == "apply":
		_sandbox_state.preparing = true
	var mode := str(state.get("mode","paint"))
	for index: int in interaction_mode.item_count:
		if str(interaction_mode.get_item_metadata(index)) == mode: interaction_mode.select(index)
	var pending := bool(_sandbox_state.get("preparing",false))
	var paused: bool = wb.host.paused if wb != null and wb.host != null else true
	var hints := {"paint":"Brush / Eraser live; precision shapes and history require Pause.",
		"grab":"Running: drag an individual part with physics. Release or Escape ends the grab.",
		"place":"Paused: drag the complete actor; Q/E rotate, Shift fine, Escape cancel.",
		"inspect":"Other Workbench canvas tool selected; inspection does not transfer the pilot."}
	operation_info.text = "Preparing owner…" if pending else "%s · %s" % ["Paused" if paused else "Running",hints.get(mode,mode)]
	var settings: Dictionary = state.get("settings",{})
	if not _settings_dirty and not _editing([stiffness,damping,max_force,grid_size,rotation_step,fine_step]):
		for item: Array in [["stiffness",stiffness],["damping",damping],["max_force",max_force],
				["grid_size",grid_size],["rotation_step",rotation_step],["fine_step",fine_step]]:
			if settings.has(item[0]): item[1].set_value_no_signal(float(settings[item[0]]))
		if settings.has("snap_enabled"): snap.set_pressed_no_signal(bool(settings.snap_enabled))
	var capacity: Dictionary = state.get("capacity",{})
	for item: Array in [["max_logical",logical_limit],["max_bodies",body_limit],["max_proxies",proxy_limit]]:
		if capacity.has(item[0]): item[1].max_value = int(capacity[item[0]])
	if capacity.has("max_logical"): demo_count.max_value = int(capacity.max_logical)
	if not _capacity_dirty and not _editing([logical_limit,body_limit,proxy_limit]):
		for item: Array in [["logical_limit",logical_limit],["body_limit",body_limit],["proxy_limit",proxy_limit]]:
			if capacity.has(item[0]): item[1].set_value_no_signal(int(capacity[item[0]]))
	capacity_info.text = "Current: %d actors · %d bodies · %d native masks · %d authored joints\nAvailable: %d actor slots · %d bodies · %d masks" % [
		int(capacity.get("actors",0)),int(capacity.get("bodies",0)),int(capacity.get("proxies",0)),int(capacity.get("joints",0)),
		maxi(0,int(capacity.get("logical_limit",0))-int(capacity.get("actors",0))),
		maxi(0,int(capacity.get("body_limit",0))-int(capacity.get("bodies",0))),
		maxi(0,int(capacity.get("proxy_limit",0))-int(capacity.get("proxies",0)))]
	if capacity.has("track_sections"):
		capacity_info.text += " · %d/%d track sections in use" % [capacity.track_sections,capacity.max_track_sections]
	capacity_limit_info.text = str(capacity.get("limit_reason","Budgets are checked before preparation; rejected changes keep the current world."))
	diagnostics.text = JSON.stringify(_json(state),"  ")
	for kind: String in ["settings","capacity","tuning","placement"]:
		_observe_apply(kind,_sandbox_state)


func _fill_models() -> void:
	_models.clear()
	model.clear()
	for id: String in Catalog.ids(true):
		var entry := Catalog.entry(id)
		if family.selected > 0 and entry.family != family.get_item_text(family.selected): continue
		_models.append(id)
		model.add_item(entry.name)
	_model_info()


func _propose_course() -> void:
	if model.selected < 0 or wb.busy() or wb.applied.is_empty(): return
	var id: String = _courses.get_item_metadata(_courses.selected)
	var vehicle := str(_models[model.selected])
	_proposal = TrackCourse.create(id,vehicle,Array(wb.session_policy()),_kit.button_pressed)
	if _proposal.is_empty(): return
	_replace_course.dialog_text = "Load %s with %s? Unsaved changes and current motion will be lost." % [TrackCourse.COURSES[id],Catalog.entry(vehicle).name]
	_replace_course.popup_centered()


func _load_course() -> void:
	var doc := _proposal
	_proposal = {}
	if not doc.is_empty() and wb.apply(doc):
		wb._pending_track_course = "tracks-" + str(_courses.get_item_metadata(_courses.selected)).replace("_","-")
		hide()


func _model_info() -> void:
	if is_instance_valid(_tracks):
		_tracks.visible = model.selected >= 0 and Catalog.Tracked.has_model(_models[model.selected])
		_kit.visible = _tracks.visible and str(_models[model.selected]).ends_with("_virtual")
	if model.selected < 0: return
	var entry := Catalog.entry(_models[model.selected])
	catalogue_info.text = "%s · %s\n%s\n%d physical parts / %d native masks · %s" % [entry.name,entry.family,
		entry.description,entry.parts,entry.proxy_count,", ".join(entry.capabilities)]
	catalogue_info.tooltip_text = entry.controls + "\n" + "\n".join(entry.limitations)


func _place() -> void:
	if model.selected >= 0: wb.place(_models[model.selected],wb.entered_position())


func _replace() -> void:
	if model.selected >= 0 and _inspection_current(): wb._replace_actor(_models[model.selected])


func _inspection_current() -> bool:
	var actor: Dictionary = wb.actor(wb.applied,wb.selected_id())
	if actor.is_empty() or wb.selected_id() != _shown_id or actor.model != _shown_model \
			or _owner_run_id() != _shown_owner or Catalog.control_for(actor) != _shown_control:
		wb.refuse("The inspected actor or its controller changed. Check the refreshed fields and try again.")
		refresh(true)
		return false
	return true


func _duplicate() -> void:
	if not _inspection_current(): return
	if _tuning_dirty:
		wb.refuse("Apply the inspected actor’s tuning before duplicating it.")
		return
	var target := Vector2(placement_x.value,placement_y.value)
	var id := int(wb.applied.next_id)
	if wb.duplicate_selected(target):
		_copied_position = {"id":id,"target":target,"version":_edit_versions.placement}
	refresh()


func _apply_equipment() -> void:
	if not _inspection_current() or usable.disabled or usable.selected < 0: return
	wb.apply_actor_equipment(wb.selected_id(),usable.selected - 1)


func _show_inspection(actor: Dictionary) -> void:
	var empty := actor.is_empty()
	var entry := {} if empty else Catalog.entry(str(actor.model))
	usable.disabled = not bool(entry.get("equipment",false))
	_equipment_apply.disabled = usable.disabled
	source.disabled = empty
	enabled.disabled = empty
	cadence.editable = not empty
	_inspected_controls.visible = not empty
	if empty:
		_equipment_note.text = "Inspect an actor under Actors to see its equipment."
		_tuning_note.text = "Inspect an actor under Actors before editing its tuning."
		usable.select(0)
		enabled.set_pressed_no_signal(false)
		cadence.set_value_no_signal(6)
		policy.select(0)
		policy.visible = false
		return
	_tuning_note.text = "Tuning #%d · Apply restarts controllers and resources." % actor.id
	if Catalog.PixelFlyers.has_model(str(actor.model)):
		_tuning_note.text += " The airframe and cargo determine mass and inertia. Use Flight & Wind Lab for ballast, trim and thrust."
	elif StringName(actor.model) in Catalog.Boats.IDS:
		_tuning_note.text += " Open Pixelboats for hull and propulsion settings."
	_inspected_controls.text = "#%d · %s" % [actor.id,entry.controls]
	_inspected_controls.tooltip_text = "%s · %d bodies · %d masks\n%s" % [entry.name,
		entry.parts,Catalog.proxy_count(str(actor.model),actor.get("pixelflyers",{})),"\n".join(entry.limitations)]
	if Catalog.Tracked.has_model(str(actor.model)):
		_equipment_note.text = "This chassis uses its fitted equipment. " + str(entry.controls)
	elif usable.disabled:
		_equipment_note.text = "%s has no interchangeable equipment mount." % entry.name
	else:
		_equipment_note.text = "M / Alt to use, N to drop, U to attach. A released body still occupies its allocated slot."


func _send_cable_goal() -> void:
	if not _inspection_current() or wb.host.physical_actor_session == null: return
	var id: int = wb.selected_id()
	var actor: Dictionary = wb.actor(wb.applied,id)
	if str(actor.get("model","")) not in CableNpc.MODELS: return
	# Repeated goal clicks (including a deliberate new destination) are not
	# ownership edits when this exact actor already has the live goal source.
	# A redundant controller handoff cancels input and invalidates generations.
	if not wb._editable(): return
	var session: Variant = wb.host.physical_actor_session
	var live: Dictionary = session.workbench_control(id)
	if live.is_empty(): return
	var goal := Vector2(_cable_goal_x.value,_cable_goal_y.value)
	var goal_error: String = session.cable_npc_goal_error(id,goal)
	if not goal_error.is_empty():
		wb.refuse(goal_error)
		return
	var config := Catalog.control_for(actor)
	var already_external: bool = config.source == "policy" and config.policy == "external" and config.enabled \
		and live.source == "policy" and live.policy == "external" and live.enabled and live.producer == "policy"
	if not already_external:
		config.source = "policy"
		config.policy = "external"
		config.enabled = true
		if not wb.set_actor_control(id,config): return
	if session != wb.host.physical_actor_session or not session.set_cable_npc_goal(id,goal):
		wb.refuse("Cable NPC goal was refused.")
	refresh(true)


func _clear_cable_goal() -> void:
	if not _inspection_current() or not wb._editable() or wb.host.physical_actor_session==null:return
	var session:Variant=wb.host.physical_actor_session
	if not session.clear_cable_npc_goal(wb.selected_id()):
		wb.refuse("No cancellable live Cable NPC goal.")
	refresh(true)


func _apply_control() -> void:
	if not _inspection_current(): return
	var a: Dictionary = wb.actor(wb.applied,wb.selected_id())
	if a.is_empty() or source.selected < 0: return
	var config := Catalog.control_for(a)
	var choice := str(source.get_item_metadata(source.selected))
	config.source = "policy" if choice == "ambient" else choice
	config.enabled = enabled.button_pressed
	config.decision_ticks = int(cadence.value)
	config.policy = "ambient" if choice == "ambient" else ("fixture" if policy.selected == 0 else "external")
	if choice == "policy" and str(a.model) in CableNpc.MODELS: config.policy = "external"
	if choice == "ambient" and not config.has("ambient"):
		config["ambient"] = Catalog.AmbientProfile.preset("drifting_flyer" if bool(Catalog.AmbientActuator.capabilities(str(a.model)).vertical) else "oil_moth")
	wb.set_actor_control(int(a.id),config)
	refresh(true)


func refresh(force: bool = false) -> void:
	if wb == null: return
	var inspected: int = wb.selected_id()
	var key := ""
	for a: Dictionary in wb.applied.get("actors",[]): key += "%s:%s;" % [a.id,a.model]
	if force or key != _roster_key:
		_roster_key = key
		instances.clear()
		instances.add_item("No inspected actor",0)
		for a: Dictionary in wb.applied.get("actors",[]):
			instances.add_item("#%d · %s" % [a.id,Catalog.entry(a.model).get("name",a.model)],a.id)
	instances.select(maxi(0,instances.get_item_index(inspected)))
	var a: Dictionary = wb.actor(wb.applied,inspected)
	var inspected_model := str(a.get("model",""))
	var changed := _shown_id != inspected or inspected_model != _shown_model
	var owner := _owner_run_id()
	if changed:
		_release_inspector_field(false)
		for picker: OptionButton in [source,policy,usable]: picker.get_popup().hide()
	_copy_button.disabled = a.is_empty() or not wb.host.paused
	if not _copied_position.is_empty() and inspected == _copied_position.id and not a.is_empty():
		if _edit_versions.placement == _copied_position.version and Setup.point(a.spawn) == _copied_position.target:
			_placement_dirty = false
			_apply_feedback("placement","Duplicate #%d installed at the requested X/Y." % inspected)
		_copied_position.clear()
	if _tuning_id > 0 and _tuning_id != inspected and _tuning_dirty:
		_last_apply_kind = "tuning"
		_apply_feedback("tuning","Unapplied tuning for #%d was discarded when inspecting #%d." % [_tuning_id,inspected])
	if _placement_id > 0 and _placement_id != inspected and _placement_dirty:
		_last_apply_kind = "placement"
		_apply_feedback("placement","Unapplied placement for #%d was discarded when inspecting #%d." % [_placement_id,inspected])
	if changed or (not _tuning_dirty and not _focused_apply("tuning")):
		_tuning_id = inspected
		var options: Dictionary = a.get("options",Setup.DEFAULT_OPTIONS)
		track_trial.visible = Catalog.Tracked.has_model(inspected_model) and inspected_model.ends_with("_virtual")
		track_trial.set_pressed_no_signal(bool(options.get("track_trial",false)))
		var gear: Dictionary = Catalog.Tracked.definition(inspected_model).get("tracked_equipment",{}) if track_trial.visible else {}
		_support_row.visible = bool(gear.get("outriggers",false))
		support_friction.visible = _support_row.visible
		support_friction.set_value_no_signal(float(options.get("support_friction",gear.get("support_friction",0.85))))

		var fleet_tuning := Catalog.Fleet.index_for_id(str(a.get("model",""))) >= 0
		var flight_plant := StringName(inspected_model) in Catalog.Flight.IDS or Catalog.PixelFlyers.has_model(inspected_model)
		for option_key: String in tuning:
			tuning[option_key].set_value_no_signal(float(options.get(option_key,Setup.DEFAULT_OPTIONS[option_key])))
			tuning[option_key].editable = not a.is_empty() and (fleet_tuning or option_key == "budget" or (not flight_plant and option_key in ["mass_multiplier","inertia_multiplier"]))
		_tuning_dirty = false
	if changed or (not _placement_dirty and not _editing([placement_x,placement_y,placement_angle])):
		_placement_id = inspected
		for field: SpinBox in [placement_x,placement_y,placement_angle]:
			field.editable = not a.is_empty()
			if a.is_empty(): field.set_value_no_signal(0)
		if not a.is_empty():
			placement_x.set_value_no_signal(float(a.spawn[0]))
			placement_y.set_value_no_signal(float(a.spawn[1]))
			placement_angle.set_value_no_signal(float(a.get("spawn_rotation_degrees",0.0)))
		_placement_dirty = false
	if wb.has_method("actor_sandbox_state"):
		set_sandbox_state(wb.call("actor_sandbox_state"))
	else:
		_observe_apply("tuning",_sandbox_state)
		_observe_apply("placement",_sandbox_state)
	var config: Dictionary = {} if a.is_empty() else Catalog.control_for(a)
	if changed or owner != _shown_owner or config != _shown_control:
		_retire_observation()
		if a.is_empty(): observation.text = "No inspected actor."
	if force or changed or owner != _shown_owner or config != _shown_control:
		# A retained replacement for a different actor invalidates issued
		# policy packets, but the inspector's local drafts still belong here.
		var keep_drafts := not changed and owner != _shown_owner and config == _shown_control
		_shown_id = inspected
		_shown_model = inspected_model
		_shown_owner = owner
		_shown_control = config.duplicate(true)
		_show_inspection(a)
		source.clear()
		if not a.is_empty():
			for mode: String in Catalog.entry(a.model).controllers:
				source.add_item(SOURCE_LABELS[mode])
				source.set_item_metadata(source.item_count-1,mode)
				if mode == config.source: source.select(source.item_count-1)
			if Catalog.AmbientActuator.supports(str(a.model)):
				source.add_item("Procedural NPC / Ambient")
				source.set_item_metadata(source.item_count - 1, "ambient")
				if config.source == "policy" and config.policy == "ambient": source.select(source.item_count - 1)
			enabled.set_pressed_no_signal(config.enabled)
			policy.select(0 if config.policy == "fixture" else 1)
			policy.visible = config.source == "policy" and config.policy != "ambient" and str(a.model) not in CableNpc.MODELS
			if not keep_drafts:
				cadence.set_value_no_signal(config.decision_ticks)
				usable.select(int(config.usable_index)+1)
	pilot_info.text = "Pilot: %s · Inspecting: %s" % [wb.pilot_description(),"none" if a.is_empty() else "#%d %s" % [inspected,a.model]]
	status.text = wb.message
	var cable_capable := not a.is_empty() and str(a.get("model","")) in CableNpc.MODELS
	_cable_goal_controls.visible = cable_capable
	_cable_goal_note.visible = cable_capable
	if cable_capable:
		if changed:
			_cable_goal_x.set_value_no_signal(float(a.spawn[0]))
			_cable_goal_y.set_value_no_signal(float(a.spawn[1]))
		var cable_session: Variant = wb.host.physical_actor_session
		var goal_state: Dictionary = cable_session.cable_npc_goal_state(inspected) if cable_session!=null else {}
		_cable_cancel_button.disabled = goal_state.is_empty()
		var decision: Dictionary = cable_session.get_cable_npc_decision(inspected) if cable_session != null else {}
		if not goal_state.is_empty() and not bool(goal_state.enabled):
			_cable_goal_note.text = "Controller stopped | retained goal: %s. Re-enable to resume or Cancel Cable goal to discard." % str(goal_state.goal)
		elif decision.is_empty():
			_cable_goal_note.text = "No live goal receipt. Send a destination; Pilot inspected takes over."
		else:
			var requested: Vector2 = decision.get("requested_goal",decision.target)
			var target_note := str(decision.target) if requested==decision.target else "%s | goal: %s" % [str(decision.target),str(requested)]
			_cable_goal_note.text = "%s | target: %s | anchor: %s" % [decision.reason,target_note,str(decision.anchor) if decision.anchor.is_finite() else "none"]
	if not a.is_empty() and wb.host.physical_actor_session != null:
		var control: Dictionary = wb.host.physical_actor_session.workbench_control(inspected)
		status.text = "#%d %s · %s · decisions %d ticks · lease %d ticks\nAccepted %d / refused %d · %s\n%s" % [inspected,a.model,
			str(control.get("status","waiting")),int(control.get("decision_ticks",6)),int(control.get("lease_remaining",0)),
			int(control.get("accepted",0)),int(control.get("rejected",0)),str(control.get("error","")),wb.message]
		if details.visible and _issued.is_empty(): observation.text = JSON.stringify(_json(wb.actor_observation(inspected,false)),"  ")


func _issue() -> void:
	if not _inspection_current(): return
	_issued = wb.actor_observation(wb.selected_id(),true)
	if _issued.is_empty():
		observation.text = "Select an External Policy actor with external submissions enabled, then Play."
		return
	observation.text = JSON.stringify(_json(_issued),"  ")
	var action := {"move":Vector2(0.5,0)}
	var packet: Dictionary = wb.host.physical_actor_session.make_command(_issued,int(_issued.get("last_sequence",-1))+1,action,12)
	command.text = JSON.stringify(_json(packet),"  ")


func _submit() -> void:
	if not _inspection_current(): return
	var packet: Variant = JSON.parse_string(command.text)
	if not packet is Dictionary:
		wb.refuse("Policy command must be a JSON object.")
		return
	if packet.get("action") is Dictionary:
		for key: String in ["move","aim"]:
			var value: Variant = packet.action.get(key)
			if value is Array and value.size() == 2 and (value[0] is int or value[0] is float) and (value[1] is int or value[1] is float):
				packet.action[key] = Vector2(value[0],value[1])
	wb.submit_actor_policy(wb.selected_id(),packet)
	refresh()


func _fresh_test_action() -> void:
	# This is explicitly a local test producer, not a way to rebind a delayed
	# external reply. The remote-command button above preserves its issued ID.
	if not _inspection_current(): return
	var packet: Variant = JSON.parse_string(command.text)
	if not packet is Dictionary or not packet.get("action") is Dictionary:
		wb.refuse("Issue an observation first, then enter the test action values.")
		return
	var view: Dictionary = wb.actor_observation(wb.selected_id(),true)
	if view.is_empty():
		wb.refuse("Play an enabled External Policy actor before a local test action.")
		return
	var fresh: Dictionary = wb.host.physical_actor_session.make_command(view,int(view.last_sequence)+1,packet.action,12)
	wb.submit_actor_policy(wb.selected_id(),fresh)
	_issued = view
	observation.text = JSON.stringify(_json(view),"  ")
	command.text = JSON.stringify(_json(fresh),"  ")
	refresh()


func _json(value: Variant) -> Variant:
	if value is Vector2 or value is Vector2i: return [value.x,value.y]
	if value is Dictionary:
		var result := {}
		for key: Variant in value: result[str(key)] = _json(value[key])
		return result
	if value is Array:
		var result: Array = []
		for item: Variant in value: result.append(_json(item))
		return result
	return value


func _process(_delta: float) -> void:
	if visible and Time.get_ticks_msec() - _last_refresh >= 200:
		_last_refresh = Time.get_ticks_msec()
		refresh()
