extends Node
# One ordinary authored start. The tour is a set of camera bookmarks and
# existing pilot actions. No per-district scenes, clocks or material authority.
const Recipe = preload("res://scripts/workbench_wideworld.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const CREW := [
	["Scout","pixeltank_scout",Vector2(244,294),"A/D drive · S brake"],
	["Wisp","pxf_wisp",Vector2(410,64),"W lift · A/D turn"],
	["Runner","pixelboat_motor",Vector2(3560,316),"W/S throttle · A/D pitch"],
]
var wb: Control
var pending := 0
var _buffered := false
var area: Button
var row: HFlowContainer
var menu: OptionButton
var info: Label
var confirm: ConfirmationDialog
var _source: Array
var _current := 0
var _visited := false


func mount(bench: Control) -> void:
	wb = bench
	name = "Wideworld"
	wb.add_child(self)
	wb.actions.register_action("wideworld.open","Wideworld · Create showcase…",
		"Replace this start with an editable 8,192 × 512 native canvas and three vehicles.",request)
	wb.actions.register_action("wideworld.route","Wideworld · Show or hide stops",
		"Tour eight camera locations on an 8,192 × 512 canvas. The map stays in place.",toggle_route)

func _key() -> Array:
	return [wb.host.last_uploaded_world_generation,wb.host._microscenario_request_serial,
		wb.host._physical_epoch,wb.paint_editor.art_context_state().source]

func request() -> bool:
	if not wb._editable_authored_world(): return false
	if wb.host.workbench_mechanical_active(): return wb.refuse("End Structures before creating Wideworld.")
	if not wb.host.paused: return wb.refuse("Pause before replacing the map.")
	if not is_instance_valid(confirm):
		confirm = ConfirmationDialog.new()
		confirm.title = "Create Wideworld"
		confirm.dialog_text = "Replace this map and its actors with eight connected districts?\nUnsaved edits and live progress will be lost. Save your start first."
		confirm.ok_button_text = "Create Wideworld"
		add_child(confirm)
		confirm.confirmed.connect(_confirmed)
	_source = _key()
	confirm.popup_centered()
	return true

func _confirmed() -> void:
	if _source != _key() or not wb.host.paused or not wb._editable_authored_world() or wb.host.workbench_mechanical_active():
		wb.refuse("The map changed. Pause and request Wideworld again.")
		return
	create()

func create(buffered: bool = false) -> bool:
	if wb.host.has_method(&"persistent_operation_allowed") and not str(wb.host.call(&"persistent_operation_allowed","strata",{})).is_empty():
		return wb.refuse("Leave the persistent profile before loading Wideworld.")
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy()
	var data := Recipe.make(policy)
	for model: Array in CREW:
		data.actors.append(Setup.instance(model[1],data.next_id,model[2]))
		data.next_id += 1
	data.selected = 1
	data[Setup.FINISH_REGION] = [342,268,32,52]
	if not wb.apply(data,false,0,false,false,{},{},false): return false
	pending = wb._pending_request_serial
	_buffered = buffered
	wb.message = "Building eight districts on one 8,192 × 512 canvas…"
	return true

func installed(serial: int, retained: bool) -> void:
	var fresh := pending > 0 and pending == serial
	pending = 0
	if Setup.extent_of(wb.applied) != Recipe.EXTENT:
		if is_instance_valid(row): row.hide()
		return
	if not fresh:
		if retained: return
		if is_instance_valid(row):
			row.hide()
			_visited = false
		return
	wb._name.text = "wideworld-"+str(int(Time.get_unix_time_from_system()))+"-"+str(Time.get_ticks_msec())
	wb.workspace_layout.apply_preset("Studio")
	_build_bar()
	row.show()
	visit(0)
	wb.message = "Wideworld · P to play. Choose a vehicle to pilot or a district to inspect. Edit the same World with PAINT."
	var generation := int(wb.host.latest_snapshot.physics_world_generation)
	if _buffered: _select_buffer.call_deferred(generation)
	print("WIDEWORLD_READY ",JSON.stringify({"serial":serial,"actors":wb.applied.actors.size(),"extent":wb.applied.extent,
		"generation":generation,"pilot":wb.pilot_id(),"preset":wb.workspace_layout.preset}))

func _select_buffer(generation: int) -> void:
	# Wait until the install callback releases the authoring fence.
	if wb.host.latest_snapshot == null or wb.host.latest_snapshot.physics_world_generation != generation: return
	if wb.set_simulation_scope("tiles",Vector2i(256,128)):
		wb.message = "Buffered tiles · distant rules can pause. P to play. Area shows the live bounds."

func _area_hint() -> void:
	area.tooltip_text = wb.simulation_scope.describe(wb)+"\nPause to change the border. The camera and all actors share one active rectangle."



func _build_bar() -> void:
	if is_instance_valid(row): return
	row = wb._row(wb)
	row.name = "WideworldTour"
	var tag := Label.new()
	tag.text = "WIDEWORLD"
	tag.add_theme_color_override("font_color",Color("79e5d0"))
	row.add_child(tag)
	wb._button(row,"‹",func() -> void: visit(posmod(_current-1,Recipe.STOPS.size()))).tooltip_text = "Previous district"
	menu = OptionButton.new()
	menu.focus_mode = Control.FOCUS_NONE
	row.add_child(menu)
	for i: int in Recipe.STOPS.size():
		menu.add_item("%d  %s" % [i+1,Recipe.STOPS[i][0]])
		menu.set_item_tooltip(i,Recipe.STOPS[i][2])
	menu.item_selected.connect(visit)
	wb._button(row,"›",func() -> void: visit((_current+1)%Recipe.STOPS.size())).tooltip_text = "Next district"
	for i: int in CREW.size():
		var button: Button = wb._button(row,CREW[i][0],pilot.bind(i))
		button.tooltip_text = CREW[i][3]
		button.focus_mode = Control.FOCUS_NONE
	area = wb._button(row,"Area…",wb.workspace_layout.show_simulation_area)
	area.mouse_entered.connect(_area_hint)
	_area_hint()
	wb._button(row,"Hide",row.hide).tooltip_text = "Ctrl+K → Wideworld → Show or hide stops"
	info = Label.new()
	info.clip_text = true
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = 200
	info.add_theme_color_override("font_color",Color("ffda92"))
	row.add_child(info)

func toggle_route() -> bool:
	if wb.applied.is_empty() or Setup.extent_of(wb.applied) != Recipe.EXTENT:
		return wb.refuse("Tour stops use an 8,192 × 512 canvas. Choose Create showcase for a new map.")
	_build_bar()
	if not _visited or not row.visible:
		row.show()
		return visit(_current)
	row.hide()
	return true

func visit(index: int) -> bool:
	if index < 0 or index >= Recipe.STOPS.size(): return false
	var reason: String = wb.camera_navigation.unavailable()
	if not reason.is_empty():
		menu.select(_current)
		return wb.refuse(reason)
	_current = index
	var stop: Array = Recipe.STOPS[index]
	menu.select(index)
	_visited = true
	wb.camera_navigation.remember_view()
	var span := Vector2i(1024,512)
	wb.camera_navigation._restore({"origin":Vector2(stop[1])-Vector2(span)*0.5,"size":span})
	_hint(stop[2])
	wb.message = "Camera · "+str(stop[0])+" · Alt+Left to return"
	return true

func pilot(index: int) -> bool:
	if index < 0 or index >= CREW.size(): return false
	var spec: Array = CREW[index]
	var reason: String = wb.camera_navigation.unavailable()
	if not reason.is_empty(): return wb.refuse(reason)
	for actor: Dictionary in wb.applied.actors:
		if actor.model != spec[1]: continue
		if not wb.pilot_instance(actor.id): return false
		wb.set_camera(1)
		var pose: Dictionary = wb.body_state(actor.id)
		if not pose.is_empty():
			var distance := INF
			for i: int in Recipe.STOPS.size():
				var d := absf(float(Recipe.STOPS[i][1].x)-pose.position.x)
				if d < distance:
					distance = d
					_current = i
			menu.select(_current)

		_hint(spec[3]+" · P play/pause")
		return true
	return wb.refuse("No %s on this map. Use Actors to place one." % spec[0])

func _hint(text: String) -> void:
	info.text = text
	info.tooltip_text = text
