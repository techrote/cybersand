extends Node
# One ordinary authored start. The tour is a set of camera bookmarks and
# existing pilot actions. No per-district scenes, clocks or material authority.
const Recipe = preload("res://scripts/workbench_wideworld.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Meridian = preload("res://scripts/workbench_meridian.gd")
var _meridian := false
var _offer_overdue := false
var _overdue := false
var _offer_sky := false

const CREW := [
	["Scout","pixeltank_scout",Vector2(244,294),"A/D drive · S brake"],
	["Wisp","pxf_wisp",Vector2(410,64),"W lift · A/D turn"],
	["Runner","pixelboat_motor",Vector2(3560,316),"W/S throttle · A/D pitch"],
]
var wb: Control
var pending := 0
var _buffered := false
var _signal_start := false
var basin_button: Button
var coverage: Control
var _ack := {}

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
	if preload("res://scripts/depth/workbench_panorama.gd").enabled():
		wb.actions.register_action("wideworld.meridian","Meridian · Wideworld with Fieldwork…",
			"Create an editable eight-district panorama with three pilots and eight experiments.",request.bind(true))
		wb.actions.register_action("wideworld.overdue","The Moon Is Overdue · Expedition…",
			"Drive, fly and deliver the night post on a single editable Wideworld.",request.bind(true,true))


func _key() -> Array:
	return [wb.host.last_uploaded_world_generation,wb.host._microscenario_request_serial,
		wb.host._physical_epoch,wb.paint_editor.art_context_state().source]

func request(panorama: bool = false, overdue: bool = false) -> bool:
	if not wb._editable_authored_world(): return false
	if wb.host.workbench_mechanical_active(): return wb.refuse("End Structures before creating Wideworld.")
	if not wb.host.paused: return wb.refuse("Pause before replacing the map.")
	if not is_instance_valid(confirm):
		confirm = ConfirmationDialog.new()
		confirm.dialog_text = "Replace this map and its actors with eight connected districts?\nUnsaved edits and live progress will be lost. Save your start first."
		add_child(confirm)
		confirm.confirmed.connect(_confirmed)
	_source = _key()
	_offer_sky = panorama
	_offer_overdue = overdue
	confirm.title = "The Moon Is Overdue" if overdue else "Create Meridian" if panorama else "Create Wideworld"
	confirm.ok_button_text = confirm.title

	confirm.popup_centered()
	return true

func _confirmed() -> void:
	if _source != _key() or not wb.host.paused or not wb._editable_authored_world() or wb.host.workbench_mechanical_active():
		wb.refuse("The map changed. Pause and request Wideworld again.")
		return
	if _offer_overdue: create(false,false,true,true)
	else: create(_offer_sky,_offer_sky,_offer_sky)

func create(buffered: bool = false, with_basin: bool = false, meridian: bool = false, overdue: bool = false) -> bool:
	if wb.host.has_method(&"persistent_operation_allowed") and not str(wb.host.call(&"persistent_operation_allowed","strata",{})).is_empty():
		return wb.refuse("Leave the persistent profile before loading Wideworld.")
	var policy: PackedInt32Array = wb._liquids.bridge.default_liquid_policy()
	if not wb.applied.is_empty(): policy = wb.session_policy()
	var data := Recipe.make(policy)
	for model: Array in CREW:
		data.actors.append(Setup.instance(model[1],data.next_id,model[2]))
		data.next_id += 1
	data.selected = 1
	data[Setup.FINISH_REGION] = [342,268,32,52]
	if meridian: Meridian.furnish(data)
	if overdue: preload("res://scripts/workbench_overdue.gd").furnish(data)
	if overdue or (meridian and "--meridian-play" not in OS.get_cmdline_user_args()):
		var doc := Meridian.panorama()
		if overdue: preload("res://scripts/depth/workbench_overdue_art.gd").decorate(doc)
		if not wb.ensure_strata().load_document({"setup":data,"document":doc},false): return false
	elif not wb.apply(data,false,0,false,false,{},{},false): return false
	_overdue = overdue
	_meridian = meridian
	pending = wb._pending_request_serial
	_buffered = buffered or with_basin
	_signal_start = with_basin
	wb.message = "Building eight districts on one 8,192 × 512 canvas…"
	return true

func installed(serial: int, retained: bool) -> void:
	var fresh := pending > 0 and pending == serial
	pending = 0
	if Setup.extent_of(wb.applied) != Recipe.EXTENT:
		if is_instance_valid(row): row.hide()
		return
	var itinerary: bool = wb.applied.get(Setup.ROUTE_EVENTS,[]).any(func(r: Dictionary) -> bool: return r.action=="survey")
	if not fresh:
		if not retained and itinerary and not wb.test_play.child:
			if is_instance_valid(row): row.hide()
			wb.route.radio.focus_job.call_deferred()
			return
		if not retained and wb.applied.has(Setup.SURVEYS) and not wb.test_play.child:
			_build_bar()
			row.show()
			visit(0)
			wb.fieldwork.show_strip(false)
			return
		if retained: return
		if is_instance_valid(row):
			row.hide()
			_visited = false
		return
	wb._name.text = ("night-post-" if _overdue else "meridian-" if _meridian else "wideworld-")+str(int(Time.get_unix_time_from_system()))+"-"+str(Time.get_ticks_msec())
	wb.workspace_layout.apply_preset("Studio")
	_build_bar()
	row.show()
	visit(0)
	wb.message = "Wideworld · P to play. Choose a vehicle to pilot or a district to inspect. Edit the same World with PAINT."
	var generation := int(wb.host.latest_snapshot.physics_world_generation)
	if _buffered: _select_buffer.call_deferred(generation)
	if _meridian:
		if itinerary:
			wb.message = "Save a fresh start before cutting. Test opens a disposable copy. Maps opens a fresh route."
			row.hide()
			wb.route.radio.focus_job.call_deferred()
		else: wb.fieldwork.show_strip(false)
		if "--desk" in OS.get_cmdline_user_args(): wb.workspace_layout.studio.show_tools(false)

		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--survey="): wb.fieldwork.choose.call_deferred(int(arg.trim_prefix("--survey="))-1)

	print("WIDEWORLD_READY ",JSON.stringify({"serial":serial,"actors":wb.applied.actors.size(),"extent":wb.applied.extent,
		"generation":generation,"pilot":wb.pilot_id(),"preset":wb.workspace_layout.preset}))

func _select_buffer(generation: int) -> void:
	# Wait until the install callback releases the authoring fence.
	if wb.host.latest_snapshot == null or wb.host.latest_snapshot.physics_world_generation != generation: return
	var pad := Vector2i(256,128)
	if _signal_start and "--signal-tight" in OS.get_cmdline_user_args(): pad = Vector2i.ZERO
	if wb.set_simulation_scope("tiles",pad):
		wb.message = "Buffered tiles · distant rules can pause. P to play. Area shows the live bounds."
		if _signal_start: set_basin(true)

func set_basin(value: bool) -> bool:
	if wb.applied.is_empty() or Setup.extent_of(wb.applied) != Recipe.EXTENT or not wb.host.paused or wb.busy():
		return wb.refuse("Pause Wideworld and finish edits to change Signal Reach.")
	var scope: RefCounted = wb.simulation_scope
	if value and scope.mode != "tiles":
		if not wb.set_simulation_scope("tiles",Vector2i(256,128)): return false
	scope.basin = value
	wb.host.update_worker_frame_state()
	wb.message = "Camera + Signal Reach · distant rules pause. P to play." if value else "Basin off · Area controls simulation."
	return true

func _process(_delta: float) -> void:
	if not is_instance_valid(coverage) or not coverage.is_visible_in_tree(): return
	var now: Dictionary = wb.host.simulation_worker.workbench_scope_status()
	basin_button.set_pressed_no_signal(wb.simulation_scope.basin)
	basin_button.disabled = not wb.host.paused
	if not wb.simulation_scope.acknowledged(wb.host,now): now = {"pending":true}

	if now == _ack: return
	_ack = now
	coverage.queue_redraw()
	var fallback: String = now.get("fallback","")
	if now.get("pending",false):
		area.text = "Area…"
		coverage.tooltip_text = "Waiting for the current selection."
		return
	area.text = "Area…" if fallback.is_empty() else "Whole !"
	coverage.tooltip_text = "Source blocks · %s cells\nMint camera · blue basin · amber actors or combined area · dark paused.\n%s" % [
		now.active_cells if now.active_cells>=0 else "unaligned",fallback if not fallback.is_empty() else str(now.get("regions",[]))]

func _draw_scope() -> void:
	var unit := coverage.size/Vector2(Recipe.EXTENT)
	coverage.draw_rect(Rect2(Vector2.ZERO,coverage.size),Color("101722"))
	if _ack.is_empty() or _ack.get("pending",false): return

	var regions: Array = _ack.get("regions",[])
	var envelope: Rect2i = _ack.get("region",Rect2i())
	if regions.is_empty():
		regions = [envelope if envelope.has_area() else Rect2i(Vector2i.ZERO,Recipe.EXTENT)]
	for i: int in range(regions.size()-1,-1,-1):
		var r: Rect2i = regions[i]
		var tint := Color("d9a753")
		if _ack.get("independent",false) and i==1: tint = Color("389bf0")
		if _ack.get("independent",false) and i==0: tint = Color("6be2b7")
		coverage.draw_rect(Rect2(Vector2(r.position)*unit,Vector2(r.size)*unit),tint)
	if _ack.get("independent",false):
		var b: Rect2i = regions[1]
		coverage.draw_rect(Rect2(Vector2(b.position)*unit,Vector2(b.size)*unit),Color("65c4ff"),false,2.0)
	elif envelope.has_area():
		var c: Rect2i = _ack.requested
		coverage.draw_rect(Rect2(Vector2(c.position)*unit,Vector2(c.size)*unit),Color("6be2b7"))

func _area_hint() -> void:
	area.tooltip_text = wb.simulation_scope.describe(wb)+"\nPause to change the border. Buffered tiles supports an independent basin. Whole clears it."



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
	basin_button = wb._button(row,"Basin",func() -> void:
		set_basin(basin_button.button_pressed)
		basin_button.set_pressed_no_signal(wb.simulation_scope.basin))
	basin_button.focus_mode = Control.FOCUS_NONE
	basin_button.toggle_mode = true
	basin_button.tooltip_text = "Pause to keep Signal Reach active independently. Enables Buffered tiles. Off restores the combined area."
	coverage = Control.new()
	coverage.custom_minimum_size = Vector2(144,18)
	coverage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coverage.draw.connect(_draw_scope)
	row.add_child(coverage)

	_area_hint()
	wb._button(row,"Hide",row.hide).tooltip_text = "Ctrl+K → Wideworld → Show or hide stops"
	wb._button(row,"Fieldwork",wb.fieldwork.toggle).tooltip_text = "Measure material changes. Set your own targets."

	info = Label.new()
	# Let the flow row move a narrow caption below the controls, then wrap
	# longer instructions within its actual width when Studio rails are open.
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.custom_minimum_size.x = 320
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
	wb.fieldwork.district(index)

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
			wb.fieldwork.district(_current)


		_hint(spec[3]+" · P play/pause")
		return true
	return wb.refuse("No %s on this map. Use Actors to place one." % spec[0])

func sync_position(world_x: int) -> void:
	if not is_instance_valid(row) or not row.visible: return
	_current = clampi(world_x/1024,0,Recipe.STOPS.size()-1)
	menu.select(_current)
	_hint(Recipe.STOPS[_current][2])


func _hint(text: String) -> void:
	info.text = text
	info.tooltip_text = text
