extends Node
## Opens Put the Kettle On as one ordinary editable start, then offers camera
## bookmarks and pilots. It owns no World state, clock or scene of its own.
const Recipe = preload("res://scripts/workbench_kettle.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Panorama = preload("res://scripts/depth/workbench_panorama.gd")
const FLAG := "--kettle"
const TITLE := "Put the Kettle On"
const LOAN := &"workbench_kettle_water_loan"

var wb: Control
var row: HFlowContainer
var menu: OptionButton
var info: Label
var confirm: ConfirmationDialog
var pending := 0
var _source: Array = []
var _current := 0
var _was_paused := true
var _change := {}
var _change_serial := 0


func mount(bench: Control) -> void:
	wb = bench
	name = "Kettle"
	wb.add_child(self)
	wb.water_spray._wave.toggled.connect(_wave_chosen)
	if not Panorama.enabled(): return
	wb.actions.register_action("kettle.open", TITLE + "…",
		"Four drivers, one errand, 8,192 × 1,024 cells of night shift. Replaces this start.", request)
	wb.actions.register_action("kettle.route", TITLE + " · Show or hide stops",
		"Eight camera stops and four pilots. The map stays in place.", toggle_route)


## Legs here run far past one screen, so a job follows its driver instead of
## framing start and finish together. False on every other map.
func frame_driver() -> bool:
	if not _ours(): return false
	var id: int = wb.pilot_id()
	var record: Dictionary = wb.actor(wb.applied, id)
	if record.is_empty(): return false
	var at: Variant = wb.goal.accepted_root(id)
	if not at is Vector2: at = Vector2(record.spawn[0], record.spawn[1])
	var span := Vector2i(836, 470)
	wb.camera_navigation.remember_view()
	wb.set_camera(0)
	wb._set_view(at - Vector2(span) * 0.5, span)
	wb.set_camera(1)
	sync_position(int(at.x))
	return true


func _ours() -> bool:
	return not wb.applied.is_empty() and Setup.extent_of(wb.applied) == Recipe.EXTENT and wb.applied.has(Setup.ROUTE_EVENTS)


## A survey leaves the camera on its subject. Pressing P for the next drive
## should not leave the driver off screen.
func _process(_delta: float) -> void:
	var paused: bool = wb.host.paused
	var resumed := _was_paused and not paused
	_was_paused = paused
	if not resumed or not _ours() or not wb.fieldwork._phase.is_empty(): return
	var course: Control = wb.route
	if course.progress >= course._rows.size() or int(course._rows[course.progress].actor) == 0: return
	if wb.pilot_id() != int(course._rows[course.progress].actor): return
	var at: Variant = wb.goal.accepted_root(wb.pilot_id())
	if at is Vector2 and not Rect2(wb.host.camera_origin, Vector2(wb.host.current_view_size)).has_point(at): frame_driver()


func _key() -> Array:
	return [wb.host.last_uploaded_world_generation, wb.host._microscenario_request_serial,
		wb.host._physical_epoch, wb.paint_editor.art_context_state().source]


func request() -> bool:
	if not wb._editable_authored_world(): return false
	if wb.host.workbench_mechanical_active(): return wb.refuse("End Structures before replacing the map.")
	if not wb.host.paused: return wb.refuse("Pause before replacing the map.")
	if not is_instance_valid(confirm):
		confirm = ConfirmationDialog.new()
		confirm.title = TITLE
		confirm.ok_button_text = "Replace map"
		confirm.dialog_text = "Replace this map and its actors?\nUnsaved edits and live progress will be lost. Save your start first."
		add_child(confirm)
		confirm.confirmed.connect(func() -> void:
			if _source == _key() and wb.host.paused and wb._editable_authored_world() and not wb.host.workbench_mechanical_active(): create()
			else: wb.refuse("The map changed. Pause and request it again."))
	_source = _key()
	confirm.popup_centered()
	return true


func create() -> bool:
	if not Panorama.enabled(): return wb.refuse(TITLE + " needs the Windows Panorama launcher.")
	if wb.host.has_method(&"persistent_operation_allowed") and not str(wb.host.call(&"persistent_operation_allowed", "strata", {})).is_empty():
		return wb.refuse("Leave the persistent profile before loading a new map.")
	var made := Recipe.make(wb._liquids.bridge.default_liquid_policy())
	if not made.errors.is_empty(): return wb.refuse(str(made.errors[0]))
	if not wb.ensure_strata().load_document({"setup":made.setup, "document":made.document}): return false
	pending = wb._pending_request_serial
	wb.message = "Building the city…"
	return true


## The canal, the lift at the weir and the pour were built on Wave Flow. A session on another
## water lends it to this map only, and the next map gets the session's own choice back.
## Asked for every fresh map. The answer goes with the request and counts once it is installed.
func tend_water(candidate: Dictionary, restoring: bool, selection: Dictionary) -> Dictionary:
	var loan: Dictionary = get_tree().get_meta(LOAN,{})
	var chosen := bool(wb.host.workbench_water_options.get("workbench_wave_flow",false))
	var built: bool = chosen if wb.applied.is_empty() else bool(wb.host.microscenario_liquid_setup.get("workbench_wave_flow",false))
	if Recipe.known(candidate):
		if restoring or (chosen and built) or not loan.is_empty() or Recipe.known(wb.applied) or not _on_freemass(candidate): return {}
		return {"options":{"workbench_wave_flow":true},"chosen":true,"selection":{},
			"loan":{"chosen":chosen,"built":built,"selection":selection.duplicate(true)}}
	if loan.is_empty(): return {}
	# A boating start brings its own water, and a choice made in the Water Lab stands.
	if loan.get("declined",false) or candidate.get("pixelboats") is Dictionary: return {"options":{},"selection":selection,"loan":{}}
	return {"options":{"workbench_wave_flow":loan.built},"chosen":loan.chosen,"selection":loan.selection,"loan":{}}


func water_asked(change: Dictionary, serial: int) -> void:
	_change = change
	_change_serial = serial


func _water_installed(serial: int) -> void:
	if _change.is_empty() or serial != _change_serial: return
	if _change.loan.is_empty(): get_tree().remove_meta(LOAN)
	else: get_tree().set_meta(LOAN,_change.loan)
	if _change.has("chosen"):
		wb.host.workbench_water_options["workbench_wave_flow"] = _change.chosen
		wb.water_spray._wave.set_pressed_no_signal(_change.chosen)
		wb.water_spray._update_wave_controls()
		wb.water_spray._sync_studio_solver()
	_change = {}


func _wave_chosen(_on: bool) -> void: # A person used the Water Lab's own switch.
	if get_tree().has_meta(LOAN): get_tree().get_meta(LOAN).declined = true


func _on_freemass(candidate: Dictionary) -> bool:
	var checked: Dictionary = wb._liquids.bridge.validate_liquid_policy(PackedInt32Array(candidate.liquid_policy))
	return checked.get("receipt",{}).get("assignments",[]).any(func(row: Dictionary) -> bool:
		return int(row.material) == CyberCellWorld.WATER and str(row.applied_family) == "freemass_v1")


func installed(serial: int, retained: bool) -> void:
	var fresh := pending > 0 and pending == serial
	pending = 0
	_water_installed(serial)
	if retained: return
	var ours: bool = Setup.extent_of(wb.applied) == Recipe.EXTENT
	if not ours:
		if is_instance_valid(row): row.hide()
		return
	if wb.applied.has(Setup.ROUTE_EVENTS) and not wb.test_play.child: wb.route.radio.focus_job.call_deferred()
	if not fresh: return
	wb._name.text = "kettle-" + str(int(Time.get_unix_time_from_system()))
	wb.workspace_layout.apply_preset("Studio")
	if "--desk" in OS.get_cmdline_user_args(): wb.workspace_layout.studio.show_tools(false)
	wb.message = "P plays. The radio at the top has the next job. Save a start before you change anything you like."
	print("KETTLE_READY ", JSON.stringify({"serial":serial, "actors":wb.applied.actors.size(), "extent":wb.applied.extent}))


func _build_bar() -> void:
	if is_instance_valid(row): return
	row = wb._row(wb)
	row.name = "KettleTour"
	wb._button(row, "‹", func() -> void: visit(posmod(_current - 1, Recipe.STOPS.size()))).tooltip_text = "Previous stop"
	menu = OptionButton.new()
	menu.focus_mode = Control.FOCUS_NONE
	row.add_child(menu)
	for stop: Array in Recipe.STOPS: menu.add_item(stop[0])
	menu.item_selected.connect(visit)
	wb._button(row, "›", func() -> void: visit((_current + 1) % Recipe.STOPS.size())).tooltip_text = "Next stop"
	for i: int in Recipe.CREW.size():
		var button: Button = wb._button(row, Recipe.CREW[i][0], pilot.bind(i))
		button.tooltip_text = Recipe.CREW[i][3]
		button.focus_mode = Control.FOCUS_NONE
	wb._button(row, "Area…", wb.workspace_layout.show_simulation_area).tooltip_text = "Choose how much of the city keeps running."
	wb._button(row, "Hide", row.hide).tooltip_text = "Ctrl+K → " + TITLE + " → Show or hide stops"
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = 320
	info.add_theme_color_override("font_color", Color("ffda92"))
	row.add_child(info)


func toggle_route() -> bool:
	if wb.applied.is_empty() or Setup.extent_of(wb.applied) != Recipe.EXTENT:
		return wb.refuse("Open " + TITLE + " first.")
	_build_bar()
	row.visible = not row.visible or info.text.is_empty()
	return visit(_current) if row.visible else true


func visit(index: int) -> bool:
	if index < 0 or index >= Recipe.STOPS.size(): return false
	_build_bar()
	var reason: String = wb.camera_navigation.unavailable()
	if not reason.is_empty():
		menu.select(_current)
		return wb.refuse(reason)
	_current = index
	menu.select(index)
	wb.camera_navigation.remember_view()
	var span := Vector2i(1024, 576)
	wb.camera_navigation._restore({"origin":Vector2(Recipe.STOPS[index][1]) - Vector2(span) * 0.5, "size":span})
	info.text = Recipe.STOPS[index][2]
	return true


func pilot(index: int) -> bool:
	var reason: String = wb.camera_navigation.unavailable()
	if not reason.is_empty(): return wb.refuse(reason)
	if not wb.pilot_instance(index + 1): return false
	wb.set_camera(1)
	info.text = str(Recipe.CREW[index][3]) + " · P play/pause"
	return true


func sync_position(world_x: int) -> void:
	if not is_instance_valid(row) or not row.visible: return
	var best := INF
	for i: int in Recipe.STOPS.size():
		var away := absf(Recipe.STOPS[i][1].x - world_x)
		if away < best:
			best = away
			_current = i
	menu.select(_current)
	info.text = Recipe.STOPS[_current][2]
