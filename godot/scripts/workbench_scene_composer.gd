extends RefCounted

# Studio is a view of the same cast. Only select_instance, prepared Apply and
# the ordinary pilot/controller paths can change the underlying document.
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const Library = preload("res://scripts/workbench_scene_library.gd")
const Stamp = preload("res://scripts/workbench_scene_stamp.gd")
const MINT := Color("79e5d0")
const DIM := Color("a0b8c5")
const GOLD := Color("ffcb86")
var studio: Control
var wb: Control
var inspector := VBoxContainer.new()
var library := Library.new()
var packing := false
var driving := false
var designing := false
var designer: Control

var live := preload("res://scripts/workbench_load_console.gd").new()

var kits := preload("res://scripts/workbench_scene_kits.gd").new()
var _single := Stamp.new()
var _group := preload("res://scripts/workbench_kit_stamp.gd").new()
var stamp: RefCounted = _single
var cast := ItemList.new()
var snap := OptionButton.new()
var active := false
var actions := {}
var _count: Label
var _pilot: Label
var _details: Label
var _readout: Label
var _caption: Label
var _usage: Label
var _start := LineEdit.new()
var _tuning := HBoxContainer.new()
var _placement := HBoxContainer.new()
var _xyz: Array[LineEdit] = []
var _spawn_key := []
var _mass := SpinBox.new()
var _inertia := SpinBox.new()
var _remove_id := 0
var _target := 0
var _old_mass := 1.0
var _old_inertia := 1.0

var _cache := {}
var _last_list := ""
var _cursor := Vector2.INF
var _return_tool := 0
var _stamp_tools := HBoxContainer.new()
var _library_hint: Label

func _note(parent: Control, lines: int = 2) -> Label:
	var line: Label = studio._label(parent)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.max_lines_visible = lines
	line.custom_minimum_size.y = 21 * lines

	line.add_theme_color_override("font_color",DIM)
	return line

func _button(parent: Control, caption: String, callback: Callable, tip: String = "") -> Button:
	var b: Button = studio._button(parent,caption,callback)
	actions[caption] = b
	b.tooltip_text = tip
	return b

func mount(frame: Control) -> void:
	studio = frame
	wb = studio.wb
	stamp.mount(wb)
	_group.mount(wb)

	studio.left.add_child(library)
	library.mount(wb)
	var maps := Button.new()
	maps.text = "Maps & saved starts…"
	maps.focus_mode = Control.FOCUS_NONE
	maps.pressed.connect(func() -> void:
		cancel()
		wb.open_playbook())
	library.add_child(maps)
	library.move_child(maps,0)

	library.place_requested.connect(_arm)
	library.model_changed.connect(func(id: String) -> void:
		if stamp.is_armed() and id != stamp.model: cancel())
	library.add_child(_stamp_tools)
	snap.fit_to_longest_item = false
	snap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for n: int in [1,2,4,8,16,32]: snap.add_item("Grid  %d" % n,n)
	snap.item_selected.connect(func(i: int) -> void:
		stamp.snap = snap.get_item_id(i)
		_preview())
	_stamp_tools.add_child(snap)
	_button(_stamp_tools,"−15°",_turn.bind(-15.0),"Q · Shift for 1°")
	_button(_stamp_tools,"+15°",_turn.bind(15.0),"E · Shift for 1°")
	_stamp_tools.hide()
	_library_hint = _note(library,2)
	studio.right.add_child(inspector)
	inspector.add_theme_constant_override("separation",4)
	inspector.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_count = studio._title(inspector,"Cast")
	_usage = _note(inspector,1)
	cast.custom_minimum_size.y = 124
	cast.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cast.allow_reselect = true
	cast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cast.item_selected.connect(func(i: int) -> void: _inspect(int(cast.get_item_metadata(i))))
	cast.item_activated.connect(func(i: int) -> void:
		if _inspect(int(cast.get_item_metadata(i))): wb.focus_selected())
	inspector.add_child(cast)
	_pilot = _note(inspector,1)
	_pilot.add_theme_color_override("font_color",MINT)
	var drive: GridContainer = studio._grid(inspector)
	_button(drive,"Pilot",_pilot_selected,"Take control of this instance, leaving other controllers alone.")
	_button(drive,"Hand back",_give_back,"Restore this pilot’s previous controller.")
	_button(drive,"Focus",func() -> void: wb.focus_selected(),"Centre the camera on the inspected actor.")
	_button(drive,"Observer",_release,"Release the pilot. Autonomous actors continue.")
	_details = studio._title(inspector,"Inspector")
	_readout = _note(inspector,2)
	inspector.add_child(_placement)
	for axis: String in ["X","Y","°"]:
		var field := LineEdit.new()
		field.placeholder_text = axis
		field.max_length = 12
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.text_submitted.connect(func(_value: String) -> void: _set_spawn())
		field.tooltip_text = "Authored rotation in degrees" if axis == "°" else "Authored "+axis+" in cells"
		_xyz.append(field)
		_placement.add_child(field)
	var set_pose := _button(_placement,"Set",_set_spawn,"Move the whole assembly to this authored X, Y and angle. Clears its momentum.")
	set_pose.clip_text = false
	set_pose.size_flags_horizontal = Control.SIZE_SHRINK_END
	var tools: GridContainer = studio._grid(inspector)
	for mode: String in ["Inspect","Arrange","Live grab"]:
		var b := _button(tools,mode,_tool.bind(mode))
		b.toggle_mode = true
	_button(tools,"Duplicate",_duplicate,"Place another copy of this recipe. Fuel and live motion are not copied.")
	_button(tools,"Edit actor…",func() -> void: wb.open_actor_composition(),"Controller, equipment, movement, capacity and advanced tuning")
	_button(tools,"Remove",_remove,"Click twice to remove the inspected instance.")
	inspector.add_child(_tuning)
	for field: SpinBox in [_mass,_inertia]:
		field.min_value = 0.01
		field.max_value = 64.0
		field.step = 0.01
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.get_line_edit().expand_to_text_length = false
		field.tooltip_text = "Mass multiplier" if field == _mass else "Inertia multiplier"
		field.prefix = "M" if field == _mass else "I"
		_tuning.add_child(field)
	_button(inspector,"Apply mass / inertia",_apply,"Apply the two multipliers above. Keeps body poses and terrain, restarts controllers.")
	studio._title(inspector,"Authored start")
	_start.max_length = wb._name.max_length
	_start.text = wb._name.text
	_start.tooltip_text = "Start name · saves the authored recipe, not a running simulation."
	_start.text_changed.connect(func(s: String) -> void: wb._name.text = s)
	_start.text_submitted.connect(func(_s: String) -> void: _save())
	inspector.add_child(_start)
	var doc: GridContainer = studio._grid(inspector)
	_button(doc,"Save start",_save)
	_button(doc,"Load",_load_start)
	_button(doc,"Test play",_test,"Run the paused authored start in a disposable player. Close to return here.")
	_button(doc,"Play",_toggle,"Play or pause in this World [P]")
	_caption = _note(inspector,3)
	wb.route.stage_resolved.connect(_refresh_caption)
	_caption.custom_minimum_size.y = 61
	studio.left.add_child(kits)
	kits.mount(self)
	kits.hide()
	studio.left.add_child(live)
	live.mount(self)
	live.hide()

func set_designer(on: bool) -> void:
	if on: _tool("Inspect")
	if designer == null:
		designer = preload("res://scripts/workbench_course_designer.gd").new()
		studio.left.add_child(designer)
		designer.mount(self)
	designing = on
	designer.activate(on and active)
	refresh()


func set_driving(on: bool) -> void:
	if on: _tool("Inspect")
	driving = on
	live.enable(driving and active)
	refresh()


func set_packing(value: bool) -> void:
	cancel()
	packing = value
	var column: Control = kits if packing else library
	_stamp_tools.reparent(column,false)
	_library_hint.reparent(column,false)
	if packing: kits.populate()
	refresh()

func arm_group(title: String, kit: Dictionary) -> void:
	_tool("Inspect")
	wb._commit_field()
	stamp = _group
	stamp.snap = snap.get_selected_id()
	if stamp.arm_kit(title,kit):
		_stamp_tools.show()
		for label: String in ["−15°","+15°"]: actions[label].disabled = false
	refresh()



func activate(on: bool) -> void:
	if active == on: return
	active = on
	if driving: live.enable(on)
	if designing: designer.activate(on)


	wb._cancel()
	cancel()
	if on:
		_return_tool = wb._tool.selected
		wb._tool.select(2)
		_target = -1
		refresh()
	else:
		wb._tool.select(_return_tool)

func installed(retained: bool) -> void:
	if driving and active: live.enable(true)
	if designer != null: designer.installed()


	_last_list = ""
	_spawn_key = []
	if not retained:
		_target = -1
		if _start.has_focus(): _start.release_focus()
	elif _target > 0:
		var selected: Dictionary = wb.actor(wb.applied,_target)
		if selected.is_empty() or selected.options.mass_multiplier != _old_mass or selected.options.inertia_multiplier != _old_inertia:
			_target = -1
	if packing: kits.populate()

	cancel()

func cancel() -> void:
	if designing: designer.cancel()

	stamp.cancel()
	_cursor = Vector2.INF
	_remove_id = 0
	_stamp_tools.hide()
	wb.actor_interaction.stamp_preview = {}

func _inspect(id: int) -> bool:
	cancel()
	if not wb.select_instance(id): return false
	refresh()
	if studio._single: studio.show_palette(true)
	return true

func _set_spawn() -> void:
	if _target <= 0 or _target != wb.selected_id() or not wb.host.paused or wb.busy(): return
	if not wb._editable_authored_world(): return
	var reason: String = wb.strata_play_edit_reason()
	if not reason.is_empty():
		wb.refuse(reason)
		return
	for field: LineEdit in _xyz:
		if not field.text.is_valid_float() or not is_finite(field.text.to_float()):
			wb.refuse("Enter X, Y and an angle in degrees.")
			return
	var angle := _xyz[2].text.to_float()
	if absf(angle) > 180.0:
		wb.refuse("Use an angle between −180° and 180°.")
		return
	cancel()
	wb.actor_interaction.place_exact(_target,Vector2(_xyz[0].text.to_float(),_xyz[1].text.to_float()),angle)


func _pilot_selected() -> void:
	cancel()
	if _target == wb.selected_id(): wb.choose_start_pilot(_target)
	refresh()

func _release() -> void:
	if wb._editable(): wb.release_pilot()
	refresh()

func _give_back() -> void:
	wb.hand_back_pilot()
	refresh()

func _tool(mode: String) -> void:
	cancel()
	if mode == "Inspect":
		wb._cancel()
		wb._tool.select(2)
	else: wb.actor_interaction.set_mode("place" if mode == "Arrange" else "grab")
	refresh()

func _duplicate() -> void:
	if packing or driving or designing: studio.set_scene_mode(true)
	if _target <= 0 or _target != wb.selected_id(): return
	_arm(str(wb.actor(wb.applied,_target).model),_target)

func _arm(model: String, clone: int = 0) -> void:
	_tool("Inspect")
	stamp = _single
	stamp.snap = snap.get_selected_id()

	wb._commit_field()
	if not stamp.arm(model,clone):
		refresh()
		return
	_stamp_tools.visible = true
	for label: String in ["−15°","+15°"]: actions[label].disabled = clone != 0
	wb.message = "Choose a clear spot for %s. Right click or Esc cancels." % _name(model)
	refresh()

func _name(id: String) -> String:
	if not _cache.has(id): _cache[id] = str(Catalog.entry(id).get("name",id.capitalize()))
	return _cache[id]

func _remove() -> void:
	if _target <= 0 or _target != wb.selected_id(): return
	if _remove_id != _target:
		cancel()
		_remove_id = _target
		wb.message = "Remove #%d from this start? Click again to confirm, Esc to keep." % _target
	elif wb._editable_authored_world():
		_remove_id = 0
		wb.remove_selected()
	refresh()

func _apply() -> void:
	wb._commit_field()
	if not _tuning.visible or _target <= 0 or _target != wb.selected_id(): return
	var edited: Dictionary = wb.actor(wb.applied,_target).options.duplicate(true)
	if is_equal_approx(edited.mass_multiplier,_mass.value) and is_equal_approx(edited.inertia_multiplier,_inertia.value): return

	edited.mass_multiplier = _mass.value
	edited.inertia_multiplier = _inertia.value
	wb.set_actor_tuning(_target,edited)

func _save() -> void:
	wb._commit_field()
	wb.save_setup()

func _load_start() -> void:
	wb._commit_field()
	cancel()
	wb.load_setup()

func _test() -> void:
	cancel()
	wb.actions.invoke("play.return" if wb.test_play.child else "play.test")

func _toggle() -> void:
	cancel()
	wb.toggle_pause()

func _turn(degrees: float) -> void:
	if stamp.clone_id == 0:
		stamp.rotate(degrees)
		_preview()

func _preview() -> void:
	if not stamp.is_armed() or not _cursor.is_finite():
		wb.actor_interaction.stamp_preview = {}
		return
	wb.actor_interaction.stamp_preview = stamp.preview(_cursor)

func key_input(event: InputEvent) -> bool:
	if active and designing and designer.key_input(event): return true

	if not active or not event is InputEventKey or not event.pressed: return false
	if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return false
	if driving and event.keycode == KEY_ESCAPE and live.pick.button_pressed:
		live.pick.button_pressed = false
		return true

	var focused: Control = wb.get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit: return false
	if event.keycode == KEY_ESCAPE and (stamp.is_armed() or _remove_id > 0):
		cancel()
		wb.message = "Cancelled. Cast unchanged."
		refresh()
		return true
	if not stamp.is_armed() or event.keycode not in [KEY_Q,KEY_E]: return false
	_turn((1.0 if event.shift_pressed else 15.0) * (-1 if event.keycode == KEY_Q else 1))
	return true

func world_input(event: InputEvent) -> bool:
	if not active or not event is InputEventMouse: return false
	if event is InputEventMouseButton and event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return false
	if wb._pan: return false
	if designing and designer.world_input(event): return true

	if stamp.is_armed():
		_cursor = wb.host.world_position_from_local_point(event.position,true)
		if not _cursor.is_finite():
			_preview()
			return true
		if not event is InputEventMouseButton or not event.pressed:
			_preview()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
			wb.message = "Placement cancelled."
		else:
			wb._commit_field()
			if stamp.commit(_cursor):
				cancel()
				if studio._single: studio.show_palette(true)
			else:
				_preview()
		return true
	if driving and live.pick_input(event): return true
	if wb.actor_interaction.mode() in ["place","grab"]:
		var reason: String = wb.strata_play_edit_reason()
		if not reason.is_empty():
			if event is InputEventMouseButton and event.pressed: wb.refuse(reason)
			return true
		return wb.actor_interaction.world_input(event)
	if event is InputEventMouseButton and event.pressed and not wb.busy():
		wb._commit_field()
		var hit: Dictionary = wb.presented_part_at(wb.host.world_position_from_local_point(event.position,true),2.0)
		_inspect(int(hit.get("instance_id",0)) if event.button_index == MOUSE_BUTTON_LEFT else 0)
	return true

func _roster() -> void:
	var actors: Array = wb.applied.actors
	var limits: Dictionary = wb.applied.get("sandbox_capacity",preload("res://scripts/workbench_sandbox_capacity.gd").defaults())
	_count.text = "CAST   /   %d of %d" % [actors.size(),limits.logical_limit]
	var usage := Catalog.resource_usage(actors)
	_usage.text = "%d bodies   ·   %d joints   ·   %d masks" % [usage.bodies,usage.joints,usage.proxies]
	_usage.tooltip_text = "Budget   %d bodies / %d masks. Edit actor → Sandbox capacity." % [limits.body_limit,limits.proxy_limit]
	var scroll := cast.get_v_scroll_bar().value
	cast.clear()
	for actor: Dictionary in actors:
		var id := int(actor.id)
		var active_pilot: bool = wb.pilot_id() == id
		var driver: Dictionary = wb.live_control(actor)
		var title := _name(actor.model)
		if wb.districts.ours() and id >= 1 and id <= wb.districts.Recipe.CREW.size():
			var crew: Array = wb.districts.Recipe.CREW[id-1]
			if actor.model == crew[1]: title = str(crew[0])+" · "+title
		var tag := "◆" if active_pilot else "·"
		var i := cast.add_item("%s  #%d  %s" % [tag,id,title])
		cast.set_item_metadata(i,id)
		cast.set_item_custom_fg_color(i,MINT if active_pilot else Color("d9e6ec"))
		cast.set_item_tooltip(i,"%s   #%d\n%s · %s\nDouble-click to centre view" % [title,id,
			"Piloting" if active_pilot else str(driver.source).capitalize(),"enabled" if driver.enabled else "stopped"])
	cast.get_v_scroll_bar().value = scroll
	_mark()

func _mark() -> void:
	cast.deselect_all()
	for i: int in cast.item_count:
		if cast.get_item_metadata(i) == wb.selected_id():
			cast.select(i)
			cast.ensure_current_is_visible()
			break

func refresh() -> void:
	if not active or wb.applied.is_empty(): return
	var selected: int = wb.selected_id()
	var pilot: int = wb.pilot_id()
	var who: Dictionary = wb.actor(wb.applied,selected)
	var busy: bool = wb.busy()
	var paused: bool = wb.host.paused
	if driving: live.refresh()
	if designing: designer.refresh()


	var armed: bool = stamp.is_armed()
	if not armed and _stamp_tools.visible: cancel()
	if not armed and not wb.actor_interaction.actively_manipulating():
		if paused and wb.actor_interaction.mode() == "grab" or not paused and wb.actor_interaction.mode() == "place":
			wb._tool.select(2)
	var list_key := "%d/%d/%d" % [wb.host._physical_epoch,pilot,wb.applied.actors.size()]
	if list_key != _last_list:
		_last_list = list_key
		_roster()
	if not _start.has_focus() and _start.text != wb._name.text: _start.text = wb._name.text
	if _target != selected:
		_target = selected
		for field: SpinBox in [_mass,_inertia]:
			var edit := field.get_line_edit()
			if edit.has_focus():
				edit.text = str(field.value)
				edit.release_focus()

		_remove_id = 0
		_mark()
		if not who.is_empty():
			_mass.value = who.options.mass_multiplier
			_inertia.value = who.options.inertia_multiplier
			_old_mass = who.options.mass_multiplier
			_old_inertia = who.options.inertia_multiplier

			_mass.get_line_edit().text = "M "+str(_mass.value)
			_inertia.get_line_edit().text = "I "+str(_inertia.value)

	_pilot.text = "◆  #%d  %s" % [pilot,_name(wb.actor(wb.applied,pilot).model)] if pilot > 0 and not wb.actor(wb.applied,pilot).is_empty() else "◇  Observer"
	_pilot.tooltip_text = _pilot.text
	_details.text = "INSPECT  #%d    ·    X   Y   °" % selected if selected > 0 else "INSPECT"
	_readout.text = "Pick an actor in the World or the cast."
	if not who.is_empty():
		var state: Dictionary = wb.body_state(selected)
		var control: Dictionary = wb.live_control(who)
		var source := str(control.source).capitalize()
		if source == "Human": source = "Pilot" if pilot == selected else "Idle"
		if not state.is_empty():
			_readout.text = "%s  ·  %.1f, %.1f  ·  %.1f°\nStart  %.1f, %.1f  ·  %.1f cell/s" % [
				source,state.position.x,state.position.y,
				rad_to_deg(state.rotation),who.spawn[0],who.spawn[1],state.linear_velocity.length()]
	_readout.tooltip_text = _readout.text
	var adjustable := not who.is_empty() and not Catalog.PixelFlyers.has_model(str(who.model)) and StringName(who.model) not in Catalog.Flight.IDS
	_tuning.visible = adjustable and not driving
	actions["Apply mass / inertia"].visible = _tuning.visible
	var staged := adjustable and (not is_equal_approx(_mass.value,_old_mass) or not is_equal_approx(_inertia.value,_old_inertia))
	actions["Apply mass / inertia"].text = "Apply mass / inertia  *" if staged else "Apply mass / inertia"
	actions["Apply mass / inertia"].disabled = busy or not paused
	actions["Apply mass / inertia"].tooltip_text = "Applied ×%.2f mass, ×%.2f inertia. Pause to apply. Keeps poses and terrain, restarts controllers." % [_old_mass,_old_inertia]
	var start := int(wb.applied.get("start_pilot",0))
	_pilot.text = ("Pilot #%d" % pilot if pilot else "Observer") + ("   ·   Start #%d" % start if start else "   ·   Map start")
	_pilot.tooltip_text += " · While paused, Pilot also chooses who starts Save and Test."
	actions.Pilot.text = "Pilot + start" if paused else "Pilot"
	actions.Pilot.tooltip_text = _pilot.tooltip_text
	_placement.visible = not who.is_empty() and not driving and not designing and not packing
	actions.Set.disabled = busy or not paused or armed or wb.host.workbench_mechanical_active()
	if _placement.visible:
		var key := [wb.host._workbench_world_generation,selected,who.spawn[0],who.spawn[1],who.get("spawn_rotation_degrees",0.0)]
		if key != _spawn_key:
			_spawn_key = key
			for i: int in 3: _xyz[i].text = str(key[i+2])
	actions.Pilot.disabled = busy or who.is_empty() or (pilot == selected and (not paused or start == selected)) or not Catalog.supports(str(who.model),"human")
	actions["Hand back"].disabled = busy or pilot <= 0
	actions.Observer.disabled = busy or pilot <= 0
	actions.Remove.disabled = busy or not paused or selected <= 0
	actions.Remove.text = "Confirm #%d" % _remove_id if _remove_id else "Remove"
	actions.Focus.disabled = busy or selected == 0
	actions.Duplicate.disabled = busy or not paused or selected == 0
	actions.Arrange.disabled = not paused
	actions["Live grab"].disabled = paused
	var structural: bool = wb.host.workbench_mechanical_active()
	if structural:
		for label: String in ["Remove","Arrange","Live grab","Duplicate"]: actions[label].disabled = true
	actions["Test play"].tooltip_text = "End Structures first." if structural and not wb.test_play.breaking() else "Test a disposable copy while paused."

	actions["Test play"].text = "Return" if wb.test_play.child else "Testing…" if wb.test_play.running() else "Test play"
	actions["Test play"].disabled = not wb.test_play.child and (wb.test_play.running() or (structural and not wb.test_play.breaking()) or busy or not paused)
	actions.Play.text = "Play   [P]" if paused else "Pause   [P]"
	actions.Play.disabled = busy
	actions["Save start"].disabled = busy
	actions.Load.disabled = busy
	var mode: String = wb.actor_interaction.mode()
	actions.Inspect.set_pressed_no_signal(not armed and mode not in ["grab","place"])
	actions.Arrange.set_pressed_no_signal(mode == "place")
	actions["Live grab"].set_pressed_no_signal(mode == "grab")
	_library_hint.text = "Pause to place. Live grab moves a body during play." if not paused else "Double-click to place a model. Pan with the middle mouse button."
	if armed:
		_library_hint.text = "Click to place · Esc cancels" if stamp.clone_id else "Click to place · Q/E rotate · Shift for 1° · Esc cancels"
	elif mode == "place":
		_library_hint.text = "Drag to arrange · Q/E rotate · Shift for fine control"
	elif packing:
		_library_hint.text = "Gold marks the anchor. Kits leave terrain and live motion behind."

	_refresh_caption()

func _refresh_caption() -> void:
	if not active: return
	var armed: bool = stamp.is_armed()
	var info := str(wb.message)
	if armed: info = stamp.error if not stamp.error.is_empty() else "Place %s · %.0f°" % [stamp.title if stamp == _group else _name(stamp.model),stamp.angle]
	_caption.text = info
	_caption.tooltip_text = info
	_caption.add_theme_color_override("font_color",GOLD if info.begins_with("Refused") or armed and not stamp.error.is_empty() else DIM)
