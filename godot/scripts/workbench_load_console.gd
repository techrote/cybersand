extends VBoxContainer

# An opt-in physical readout, kept separate from authoring and pilot authority.
const Gear = preload("res://scripts/workbench_harbour_gear.gd")
const Chart = preload("res://scripts/workbench_chart.gd")
const MINT := Color("79e5d0")
const GOLD := Color("ffcb86")
const DIM := Color("a0b8c5")
var wb: Control
var editor: RefCounted
var gear := Gear.new()
var chart := Chart.new()
var take: Button
var _stage: Button
var _retry: Button
var _retry_prompt: ConfirmationDialog
var _requested: Array = []

var follow: Button
var share: Button
var toggle_hold: CheckButton
var pick: Button
var split: Button
var _structure: GridContainer
var _body := 0
var _picked_tick := -1
var _preview := {}

var links := ItemList.new()
var _indicator: Label
var _progress := ProgressBar.new()
var _caption: Label
var _tool: Button
var _trip: Label
var _selected := Vector2i.ZERO
var _session: Node
var _watch := false
var _overlay := Control.new()
var _observed := {}
var _next_pilot := 0
var _pressed_id := 0
var _pilot := -1
var _pinned := false

var _last_keys := []

func mount(composer: RefCounted) -> void:
	editor = composer
	wb = editor.wb
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",5)
	var studio: Control = editor.studio
	var course: GridContainer = studio._grid(self)
	studio._button(course,"Course…",func() -> void: wb.route.design())
	studio._button(course,"Progress",func() -> void: wb.route.show_progress())
	_stage = studio._button(course,"View goal",_go_stage)
	wb.route.stage_resolved.connect(_refresh_stage)
	_retry = studio._button(course,"Restart…",_request_retry)
	_retry.tooltip_text = "Restore the authored start and return to the first driver."


	var row := HBoxContainer.new()
	add_child(row)
	studio._title(row,"Pilot").custom_minimum_size.x = 84
	_tool = studio._button(row,"Contacts",_toggle_markers)
	_tool.toggle_mode = true
	_tool.button_pressed = true
	_tool.tooltip_text = "Mark current support points on the canvas."
	add_child(chart)
	chart.mount(wb)
	var nav: GridContainer = studio._grid(self)
	follow = studio._button(nav,"Follow pilot",track)
	studio._button(nav,"Overview",func() -> void: wb.set_camera(2))
	add_child(gear)
	gear.mount(wb)
	toggle_hold = CheckButton.new()
	toggle_hold.text = "Toggle hold"
	toggle_hold.focus_mode = FOCUS_NONE
	toggle_hold.tooltip_text = "Tap a movement key to keep it held; tap again to stop that axis. Opposite replaces it. Pause, Stop, a pilot change, or focus loss clears it. Off: hold keys normally."
	toggle_hold.button_pressed = wb.host.workbench_toggle_hold
	toggle_hold.toggled.connect(func(enabled: bool) -> void: wb.host.set_workbench_toggle_hold(enabled))
	var steering := HBoxContainer.new()
	add_child(steering)
	steering.add_child(toggle_hold)
	studio._button(steering,"Helm",func() -> void: wb.helm.toggle())
	share = studio._button(self,"Share Structures",_structures)
	_structure = studio._grid(self)
	pick = studio._button(_structure,"Pick shard",_pick_mode)
	pick.toggle_mode = true
	pick.tooltip_text = "Pause and pick a material body on the map. Esc cancels."
	split = studio._button(_structure,"Split",_split)
	split.tooltip_text = "Cut the picked coherent body using its ordinary Structures action."
	_structure.hide()

	_indicator = studio._title(self,"Bearing")
	links.custom_minimum_size.y = 70
	links.size_flags_vertical = SIZE_EXPAND_FILL
	links.allow_reselect = true
	links.focus_mode = FOCUS_NONE
	links.item_selected.connect(func(i: int) -> void:
		_selected = links.get_item_metadata(i)
		_pinned = true

		refresh())
	add_child(links)
	add_child(_progress)
	_progress.custom_minimum_size.y = 5
	_progress.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = MINT
	_progress.add_theme_stylebox_override("fill",fill)
	_caption = editor._note(self,2)
	_trip = editor._note(self,2)
	_trip.add_theme_color_override("font_color",MINT)
	take = studio._button(self,"Transfer",_take)
	take.button_down.connect(func() -> void: _pressed_id = _next_pilot)
	take.tooltip_text = "Take over the other actor in a live bearing pair. Re-press held keys after the switch."
	_overlay.name = "WorkbenchBearing"
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.z_index = 39
	_overlay.clip_contents = true
	wb.host.world_view.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_markers)
	_overlay.hide()

func _exit_tree() -> void:
	if is_instance_valid(_overlay): _overlay.queue_free()

func enable(value: bool) -> void:
	_watch = value
	_body = 0
	pick.button_pressed = false

	_session = wb.host.physical_actor_session
	_selected = Vector2i.ZERO
	_pinned = false
	_pilot = -1

	_pressed_id = 0
	_next_pilot = 0
	_observed = {}
	_last_keys.clear()
	links.clear()
	if is_instance_valid(_session):
		_session.enable_workbench_load_paths(value)
	_toggle_markers()
	if value: refresh()

func _structures() -> void:
	if wb.host.workbench_mechanical_active():
		wb.host.workbench_mechanics.request_disable()
	elif wb._editable_authored_world():
		editor._tool("Inspect")
		wb.host.prepare_workbench_mechanics()
		wb.host.workbench_mechanics.enable_from_drive()
	_refresh_structures()


func _refresh_structures() -> void:
	var m: Node = wb.host.workbench_mechanics
	var on: bool = wb.host.workbench_mechanical_active()
	var pending: bool = m != null and m._enable_pending
	share.text = "Restore start…" if on else "Preparing…" if pending else "Share Structures"
	share.tooltip_text = "End shared play and restore the authored start." if on else "Pause. Enable ObjectShard with the current actors. Single plane, up to 1024 per side. Ends with Restore start."
	share.disabled = not on and (not wb.host.paused or pending or wb.busy())
	_structure.visible = on and m.active()
	if not _structure.visible:
		_body = 0
		_preview.clear()
		return
	pick.disabled = not wb.host.paused or wb.busy()
	if pick.disabled or m.selected_id != _body or _picked_tick != m.completed_intervals \
			or (_body>0 and not _preview.is_empty() and not m.material.current_preview(_body,_preview)):
		_body = 0
	if _body==0: _preview.clear()
	if pick.disabled: pick.button_pressed = false
	split.disabled = pick.disabled or _body <= 0
	split.text = "Split #%d" % _body if _body > 0 else "Split"
	if not _preview.is_empty(): split.text += " · %d" % _preview.cells.size()
	_toggle_markers()


func _pick_mode() -> void:
	editor._tool("Inspect")
	var m: Node = wb.host.workbench_mechanics
	if m != null and m._pick != null: m._pick.button_pressed = false
	if pick.button_pressed: wb.message = "Click a coherent body in the World. Right-click cancels."


func pick_input(event: InputEventMouse) -> bool:
	if not pick.button_pressed: return false
	if not event is InputEventMouseButton or not event.pressed: return true
	pick.button_pressed = false
	if event.button_index != MOUSE_BUTTON_LEFT: return true
	_body = 0
	var m: Node = wb.host.workbench_mechanics
	if m == null or not m.active() or not wb.host.paused or wb.busy(): return true
	var pos: Vector2i = wb.host.world_cell_from_pointer_position(event.position,true)
	if pos.x < 0: return true
	var result: Dictionary = m.inspect(pos)
	if result.get("domain","") != "coherent" or m.selected_id <= 0:
		wb.refuse("No coherent body there. Pick a solid shard.")
	else:
		_body = m.selected_id
		_picked_tick = m.completed_intervals
		_preview = m.material.split_preview(_body)
		wb.message = "Picked #%d at %d, %d · Split cuts the selected body." % [_body,pos.x,pos.y]
	_refresh_structures()
	return true


func _split() -> void:
	_refresh_structures()
	if not _structure.visible or split.disabled or _body <= 0: return
	_body = 0
	wb.host.workbench_mechanics.action("split")
	_refresh_structures()


func _toggle_markers() -> void:
	_overlay.visible = _watch and (_tool.button_pressed or not _preview.is_empty())
	_overlay.queue_redraw()

func _take() -> void:
	if _pressed_id <= 0 or _pressed_id != _next_pilot or not _same_session(): return
	var now: Dictionary = _session.workbench_load_paths()
	var active := false
	for row: Dictionary in now.get("pairs",[]):
		if Vector2i(row.cargo,row.support) == _selected: active = true
	if not active:
		wb.refuse("The load has come clear. Use Cast to take over.")
		return
	if wb.pilot_instance(_pressed_id): track()

func _go_stage() -> void:
	var next: int = wb.route.current_driver()
	if next > 0 and next != wb.pilot_id():
		if _stage.text != "Pilot #%d" % next: return
		if wb.pilot_instance(next): track()
	else:
		wb.route.frame_stage()


func _request_retry() -> void:
	if not is_instance_valid(_retry_prompt):
		_retry_prompt = ConfirmationDialog.new()
		add_child(_retry_prompt)
		_retry_prompt.title = "Restart course?"
		_retry_prompt.dialog_text = "Restore the authored start? Live changes and course progress will be lost."
		_retry_prompt.ok_button_text = "Restart"
		_retry_prompt.confirmed.connect(func() -> void:
			if not _same_session() or _requested != _stamp():
				wb.refuse("The course changed. Choose Restart again.")
			else: wb.route.retry())
	_requested = _stamp()
	_retry_prompt.popup_centered()


func _stamp() -> Array:
	return [wb.host.last_uploaded_world_generation,wb.host._physical_epoch,wb.route._sequence,wb.route.progress]


func track() -> void:
	if wb.pilot_id() <= 0: return
	if wb.selected_id() != wb.pilot_id() and not wb.select_instance(wb.pilot_id()): return
	wb.set_camera(1)
	if wb._camera.selected != 1: return
	if wb.host.current_view_size.x > 520:
		wb._set_view(wb.host.camera_origin,Vector2i(408,236))
	wb.focus_selected()

func _same_session() -> bool:
	return is_instance_valid(_session) and _session == wb.host.physical_actor_session and not wb.busy()

func _draw_markers() -> void:
	if not _watch or not _same_session() or _observed.is_empty() or _observed.get("epoch",-1) != _session.epoch: return
	var area: Rect2 = wb.host.view_content_rect()
	var cells := Vector2(wb.host.current_view_size)
	if not area.has_area() or cells.x <= 0 or cells.y <= 0: return
	var into: Transform2D = (_overlay.get_viewport_transform()*_overlay.get_global_transform()).affine_inverse()*wb.host.presentation_camera_screen_transform()
	if _body>0 and not _preview.is_empty() and wb.host.paused and wb.host.workbench_mechanical_active():
		_draw_cut(into*_preview.pose,area)
	if not _tool.button_pressed: return
	for pair: Dictionary in _observed.get("pairs",[]):
		var accent := GOLD if pair.cargo == wb.pilot_id() or pair.support == wb.pilot_id() else MINT
		for body: Dictionary in pair.bodies:
			var at: Vector2 = into*body.point
			if not area.has_point(at): continue
			var n: Vector2 = Vector2(body.impulse).normalized()
			var tip := at+n*clampf(7.0+sqrt(Vector2(body.impulse).length())*3.0,7,25)
			_overlay.draw_line(at,tip,Color("08121c"),4.0,true)
			_overlay.draw_line(at,tip,accent,1.7,true)
			_overlay.draw_circle(at,3.0,Color("0a1421"))
			_overlay.draw_circle(at,2.0,accent)
			for a: float in [-0.58,0.58]:
				_overlay.draw_line(tip,tip-n.rotated(a)*5.0,accent,1.5,true)

func _draw_cut(pose: Transform2D, area: Rect2) -> void:
	var width: int = _preview.width
	var visible_count := 0
	var center := Vector2.ZERO
	for i: int in _preview.cells:
		var corner := pose*Vector2(i%width,floori(float(i)/width))
		var p := corner+(pose.x+pose.y)*0.5
		if not area.has_point(p): continue
		visible_count += 1
		center += p
		_overlay.draw_colored_polygon(PackedVector2Array([
			corner,corner+pose.x,corner+pose.x+pose.y,corner+pose.y]),Color("ff693d"))
	if visible_count==0: return
	center /= float(visible_count)
	var box := Rect2(clampf(center.x-48,area.position.x,area.end.x-96),
		center.y-45 if center.y>area.position.y+50 else center.y+24,96,21)
	_overlay.draw_line(center,box.get_center(),GOLD,1)
	_overlay.draw_rect(box,Color("110f12f5"))
	_overlay.draw_string(get_theme_default_font(),box.position+Vector2(0,15),"Cut · %d cells" % _preview.cells.size(),
		HORIZONTAL_ALIGNMENT_CENTER,96,13,GOLD)


func _refresh_stage() -> void:
	_retry.visible = wb.applied.has("route_events")
	_retry.disabled = not wb.host.paused or wb.busy()
	_stage.visible = _retry.visible
	var id: int = wb.route.current_driver()
	_stage.disabled = wb.route.progress >= wb.applied.get("route_events",[]).size()
	_stage.text = "Finished" if _stage.disabled else "Pilot #%d" % id if id>0 and id != wb.pilot_id() else "View goal"

func refresh() -> void:
	if not _watch: return
	chart.queue_redraw()
	gear.refresh()
	if is_instance_valid(toggle_hold):
		toggle_hold.set_pressed_no_signal(wb.host.workbench_toggle_hold)
	_refresh_stage()
	_refresh_structures()

	follow.disabled = wb.pilot_id() <= 0
	take.disabled = true
	take.text = "Transfer"
	_next_pilot = 0
	_caption.text = "No current support between actors."
	_trip.text = "Board a deck or land to compare travel."
	_progress.value = 0
	_observed = _session.workbench_load_paths() if _same_session() else {}
	_overlay.queue_redraw()
	var keys := []
	var records := {}
	var current := {}
	for pair: Dictionary in _observed.get("pairs",[]):
		var k := Vector2i(pair.cargo,pair.support)
		current[k] = pair
	for row: Dictionary in _observed.get("history",[]):
		var k := Vector2i(row.cargo,row.support)
		records[k] = row
		keys.append(k)
	keys.sort()
	_indicator.text = "LOADS  /  %d BEARING" % current.size()
	if _observed.get("overflow",false):
		_indicator.text = "PARTIAL · CAPACITY"
	elif _observed.get("saturated_bodies",0) > 0:
		_indicator.text = "LOADS  /  %d  ·  CONTACT CAP" % current.size()
	_indicator.tooltip_text = "Upward actor contacts, including individual arms and hooks. Contact cap means a body filled its report buffer. Additional contacts may be missing."
	var pilot: int = wb.pilot_id()
	var changed := _pilot != pilot
	if changed:
		_pilot = pilot
		_pinned = false
	if keys != _last_keys or changed:
		var rebuild := keys != _last_keys
		_last_keys = keys
		if rebuild:
			links.clear()
			for k: Vector2i in keys:
				var i := links.add_item("")
				links.set_item_metadata(i,k)
		if not _selected in keys:
			_selected = keys[0] if not keys.is_empty() else Vector2i.ZERO
			_pinned = false
		if not _pinned:
			for k: Vector2i in keys:
				if pilot in [k.x,k.y] and current.has(k): _selected = k
		if not keys.is_empty(): links.select(keys.find(_selected))
	for i: int in keys.size():
		var k: Vector2i = keys[i]
		var label := "#%d  ↑  #%d     %s" % [k.x,k.y,"bearing" if current.has(k) else "clear"]
		if links.get_item_text(i)!=label: links.set_item_text(i,label)
		links.set_item_custom_fg_color(i,MINT if current.has(k) else DIM)
		links.set_item_tooltip(i,"%s receives upward support from %s" % [editor._name(wb.actor(wb.applied,k.x).model),editor._name(wb.actor(wb.applied,k.y).model)])
	if not records.has(_selected):
		if not _observed.get("last_contacts",[]).is_empty():
			var old: Dictionary = _observed.last_contacts.back()
			_trip.text = "Last contact #%d / #%d\n%d steps ago" % [old.cargo,old.support,old.age]
		return
	var row: Dictionary = records[_selected]
	_progress.value = 100.0*float(row.coverage)
	_progress.tooltip_text = "Steps carrying load in the latest window, up to 90 steps."
	_trip.text = "%d / %d steps loaded\nTravel  %.1f  /  %.1f cells" % [row.bearing_steps,row.window_steps,Vector2(row.cargo_delta).length(),Vector2(row.support_delta).length()]
	if not current.has(_selected):
		_caption.text = "Contact interrupted\nLast bearing %d steps ago" % row.age
		return
	var item: Dictionary = current[_selected]
	_caption.text = "%d stations  ·  %d contacts\nUpward impulse  %.2f" % [item.stations,item.contacts,item.upward]
	if wb.pilot_id() in [_selected.x,_selected.y]:
		_next_pilot = _selected.x if wb.pilot_id()==_selected.y else _selected.y
		var actor: Dictionary = wb.actor(wb.applied,_next_pilot)
		if not actor.is_empty() and preload("res://scripts/workbench_actor_catalog.gd").supports(actor.model,"human"):
			take.disabled = false
			take.text = "Take over #%d" % _next_pilot
