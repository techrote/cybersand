extends VBoxContainer

# Local form and gesture only. Applying a step always uses the shared Course
# owner. Occurrence, arrival, control changes and receipts stay with it.
const Setup = preload("res://scripts/workbench_setup.gd")
const Catalog = preload("res://scripts/workbench_actor_catalog.gd")
const MINT := Color("79e5d0")
const GOLD := Color("ffcb86")
const DIM := Color("a0b8c5")
const INK := Color("091824")

var wb: Control
var composer: RefCounted
var active := false
var events := ItemList.new()
var label_field := LineEdit.new()
var _fields := preload("res://scripts/workbench_course_fields.gd").new()
var brief: LineEdit = _fields.brief
var powered: CheckBox = _fields.powered
var survey: OptionButton = _fields.survey
var actor := OptionButton.new()
var action := OptionButton.new()
var target := OptionButton.new()
var snap := OptionButton.new()
var overlay := Control.new()
var region: Array = []:
	get: return _fields.survey_region() if action.selected >= 0 and _effect()=="survey" else region
var feedback := Label.new()
var _header: Label
var _hint: Label
var _bounds: Label
var _subject: Label
var _partner: Label
var _survey: Label
var _add: Button
var _apply: Button
var _draw_zone: Button
var _move_zone: Button
var _up: Button
var _down: Button
var _delete: Button
var _nudges: HBoxContainer
var _rows: Array = []
var _new_defaults: Dictionary = {}
var _roster: Array = []
var _names := {}
var _index := -1
var _playing := false
var _generation := -1
var _epoch := -1
var _mode := ""
var _last_camera := Transform2D.IDENTITY
var _drag := false
var _start := Vector2i.ZERO
var _preview: Array = []
var _confirm := false


func mount(editor: RefCounted) -> void:
	composer = editor
	wb = composer.wb
	var studio: Control = composer.studio
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation",5)
	var head := _row()
	_header = studio._title(head,"Course")
	_header.custom_minimum_size.x = 108
	studio._button(head,"Try course",_try_course).tooltip_text = "Return to Drive. Existing progress is retained."
	events.custom_minimum_size.y = 102
	events.size_flags_vertical = SIZE_EXPAND_FILL
	events.focus_mode = FOCUS_NONE
	events.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	events.item_selected.connect(select_event)
	events.item_activated.connect(func(i: int) -> void:
		if i != _index: return
		if region.size() == 4: wb.route.frame_zone(Rect2(region[0],region[1],region[2],region[3])))
	events.tooltip_text = "Double-click to frame a zone on the map."

	add_child(events)
	var order := _row()
	_add = studio._button(order,"New",new_step)
	_up = studio._button(order,"↑",move_event.bind(-1))
	_down = studio._button(order,"↓",move_event.bind(1))
	_delete = studio._button(order,"Delete",_request_delete)
	_up.tooltip_text = "Move selected step earlier."
	_down.tooltip_text = "Move selected step later."
	_delete.custom_minimum_size.x = 72
	label_field.max_length = 40
	label_field.placeholder_text = "Checkpoint label"
	label_field.select_all_on_focus = true
	label_field.text_changed.connect(func(_s: String) -> void: _changed())
	label_field.text_submitted.connect(func(_s: String) -> void: submit())
	add_child(label_field)
	brief.text_changed.connect(func(_s: String) -> void: _changed())
	brief.text_submitted.connect(func(_s: String) -> void: submit())
	add_child(brief)
	_fields.reply.text_changed.connect(func(_s: String) -> void: _changed())
	_fields.reply.text_submitted.connect(func(_s: String) -> void: submit())
	add_child(_fields.reply)
	_field("Action",action)
	for effect: String in Setup.ROUTE_ACTIONS: action.add_item(Setup.route_action_label(effect))
	action.item_selected.connect(func(_i: int) -> void:
		if _effect()=="survey": cancel()
		_choices(actor.get_selected_id(),target.get_selected_id())
		_changed())
	_subject = _field("Pilot",actor)
	actor.item_selected.connect(func(_i: int) -> void:
		_fields.choose_driver(_effect(),_roster,actor.get_selected_id())
		_targets(target.get_selected_id())
		_changed())
	_partner = _field("With",target)
	target.item_selected.connect(func(_i: int) -> void: _changed())
	_survey = _field("Survey",survey)
	survey.item_selected.connect(func(_i: int) -> void: _changed())
	add_child(powered)
	powered.toggled.connect(func(_enabled: bool) -> void: _changed())
	_hint = composer._note(self,5)
	_hint.custom_minimum_size.y = 42
	_bounds = studio._title(self,"Checkpoint")
	_bounds.add_theme_color_override("font_color",GOLD)
	var tools := _row()
	_draw_zone = studio._button(tools,"Draw",arm_draw)
	_move_zone = studio._button(tools,"Move",arm_move)
	for b: Button in [_draw_zone,_move_zone]: b.toggle_mode = true
	_picker(tools,snap)
	for n: int in [1,2,4,8,16,32]: snap.add_item("Grid %d" % n,n)
	snap.select(0)
	snap.custom_minimum_size.x = 86
	snap.item_selected.connect(func(_i: int) -> void: cancel())
	_nudges = _row()
	for i: int in 4:
		var direction: Vector2i = [Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT][i]
		studio._button(_nudges,["←","↑","↓","→"][i],_nudge.bind(direction)).tooltip_text = "Shift by one grid interval."
	var edits := _row()
	_apply = studio._button(edits,"Add step",submit)
	_apply.add_theme_color_override("font_color",MINT)
	studio._button(edits,"Revert",_revert).tooltip_text = "Discard the unapplied step draft and return to the course."
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.max_lines_visible = 3
	feedback.custom_minimum_size.y = 60
	add_child(feedback)
	overlay.name = "CoursePreview"
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.clip_contents = true
	overlay.z_index = 38
	wb.host.world_view.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_course)
	visibility_changed.connect(_visibility)
	activate(false)


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",3)
	add_child(row)
	return row


func _picker(row: Control, picker: OptionButton) -> void:
	picker.fit_to_longest_item = false
	picker.clip_text = true
	picker.size_flags_horizontal = SIZE_EXPAND_FILL
	picker.focus_mode = FOCUS_NONE
	picker.get_popup().max_size = Vector2i(450,320)
	row.add_child(picker)


func _field(caption: String, picker: OptionButton) -> Label:
	var row := _row()
	var text: Label = composer.studio._label(row)
	text.custom_minimum_size.x = 58
	text.text = caption
	_picker(row,picker)
	return text


func _exit_tree() -> void:
	if is_instance_valid(overlay): overlay.queue_free()


func _visibility() -> void:
	if not is_visible_in_tree():
		cancel()
		overlay.hide()
		set_process(false)
	elif active:
		refresh()


func activate(enabled: bool) -> void:
	active = enabled
	visible = enabled
	if enabled:
		if not _current(): installed()
		refresh()
		if has_pending_draft(): _note("Draft retained. Apply or Revert before saving or testing.",true)
	else:
		cancel()
		overlay.hide()
		set_process(false)


func _try_course() -> void:
	if not _can_leave(): return
	cancel()
	composer.studio.set_scene_mode(true,false,true)


func _current() -> bool:
	if _generation != wb.host.last_uploaded_world_generation or _epoch != wb.host._physical_epoch \
			or _rows != wb.applied.get(Setup.ROUTE_EVENTS,[]) or _roster.size() != wb.applied.get("actors",[]).size(): return false
	for i: int in _roster.size():
		var a: Dictionary = wb.applied.actors[i]
		if a.id != _roster[i].id or a.model != _roster[i].model: return false
	return true


func installed() -> void:
	cancel()
	_generation = wb.host.last_uploaded_world_generation
	_epoch = wb.host._physical_epoch
	_roster.clear()
	for a: Dictionary in wb.applied.get("actors",[]):
		if not _names.has(a.model): _names[a.model] = Catalog.definition(a.model).get("name",a.model)
		_roster.append({"id":int(a.id),"model":a.model,"caption":"#%d  %s" % [a.id,_names[a.model]]})
	_reload(0)


func _reload(index: int) -> void:
	_rows = wb.applied.get(Setup.ROUTE_EVENTS,[]).duplicate(true)
	_header.text = "COURSE  %d/%d" % [_rows.size(),Setup.MAX_ROUTE_EVENTS]
	events.clear()
	for i: int in _rows.size():
		var row: Dictionary = _rows[i]
		var who := str(row.survey) if row.action=="survey" else ("#%d" % row.actor if row.actor else "Pilot")
		var peer := " → #%d" % row.target if row.target else ""
		events.add_item("%02d   %s" % [i+1,row.label])
		var info := "%s   %s%s" % [who,Setup.route_action_label(row.action),peer]
		if row.get("powered",false): info += " · powered"
		if row.has("brief"): info += "\n"+row.brief
		events.set_item_tooltip(i,info+"\n"+_describe(row.region))
	_form(clampi(index,0,_rows.size()-1) if not _rows.is_empty() else -1)


func _form(index: int) -> void:
	cancel()
	_index = index
	var row: Dictionary
	if index >= 0:
		events.select(index)
		events.ensure_current_is_visible()
		row = _rows[index]
	else:
		events.deselect_all()
		var subject := 0
		if not _rows.is_empty():
			var prior: Dictionary = _rows.back()
			subject = int(prior.target) if prior.action in ["pilot","board"] else int(prior.actor)
		row = {"label":"Gate %d" % (_rows.size()+1),"action":"mark","actor":subject,"target":0,"region":[]}
	label_field.text = row.label
	region = row.region.duplicate()
	_fields.populate(row,wb.applied.get(Setup.SURVEYS,[]))
	action.select(Setup.ROUTE_ACTIONS.find(row.action))
	_choices(int(row.actor),int(row.target))
	_new_defaults = _draft() if index < 0 else {}
	_note("Choose Draw, drag on Play, then add the step." if index < 0 else "Double-click a step to frame it. Apply edits before saving your start.")
	refresh()


func _effect() -> String:
	return Setup.ROUTE_ACTIONS[action.selected]


func _choices(subject: int, peer: int) -> void:
	var effect := _effect()
	actor.clear()
	actor.add_item("Current pilot",0)
	for a: Dictionary in _roster:
		if Setup.route_actor_allowed(effect,a.model): actor.add_item(a.caption,a.id)
	actor.select(maxi(0,actor.get_item_index(subject)))
	_fields.choose_driver(effect,_roster,actor.get_selected_id())
	_survey.get_parent().visible = effect=="survey"
	_subject.get_parent().visible = effect!="survey"
	_draw_zone.get_parent().visible = effect!="survey"
	_subject.text = {"board":"Cargo","carry":"Carrier","tow":"Tug","lift":"Crane"}.get(effect,"Pilot")
	_hint.text = Setup.route_action_hint(effect)
	_hint.tooltip_text = _hint.text
	_targets(peer)


func _targets(peer: int) -> void:
	var effect := _effect()
	target.clear()
	_partner.get_parent().visible = Setup.route_uses_target(effect)
	if not Setup.route_uses_target(effect): return
	_partner.text = {"pilot":"To","board":"Deck","carry":"Cargo","tow":"Tow","lift":"Load"}.get(effect,"With")
	for a: Dictionary in _roster:
		if effect != "pilot" and a.id == actor.get_selected_id(): continue
		# Current pilot still needs a possible driver distinct from this partner.
		if actor.get_selected_id() == 0 and effect in ["board","carry","tow","lift"] \
				and (actor.item_count < 2 or (actor.item_count == 2 and actor.get_item_id(1) == a.id)): continue
		if Setup.route_target_allowed(effect,a.model): target.add_item(a.caption,a.id)
	target.disabled = target.item_count == 0
	if not target.disabled: target.select(maxi(0,target.get_item_index(peer)))
	else: target.text = "No matching actor"


func _note(message: String, warning: bool = false) -> void:
	feedback.text = message
	feedback.tooltip_text = message
	feedback.add_theme_color_override("font_color",GOLD if warning else DIM)


func _draft() -> Dictionary:
	return _fields.draft(label_field.text,_effect(),actor.get_selected_id(),target.get_selected_id(),region)


func _changed_row() -> bool:
	if _index < 0: return not _new_defaults.is_empty() and _draft() != _new_defaults
	return _draft() != _rows[_index]


# Switching rails keeps the form. A draft from a retired document cannot
# veto the new start. An armed tool alone has not changed any checkpoint.
func has_pending_draft() -> bool:
	return _generation >= 0 and is_instance_valid(wb) and is_instance_valid(wb.host) \
		and _current() and (_drag or _changed_row())


func _changed() -> void:
	_confirm = false
	if _effect()=="survey" and survey.selected < 0: _note("Create a uniquely named survey in Fieldwork first.",true)
	elif Setup.route_uses_target(_effect()) and target.selected < 0: _note("No matching target. Add one in Scene.",true)
	elif _index >= 0: _note("Apply to update this step.")
	else: _note("Draw a zone and add this step." if region.is_empty() else "Add this step to the course.")
	refresh()


func _editable() -> bool:
	if not active or not is_visible_in_tree(): return false
	if not _current():
		installed()
		_note("Map or course changed. Check the reloaded steps.",true)
		return false
	var why: String = wb.goal.edit_guard()
	if not why.is_empty():
		_note(why,true)
		return false
	return true


func _can_leave() -> bool:
	if _drag:
		_note("Finish the drag or press Esc first.",true)
		return false
	if not _changed_row(): return true
	_note("Apply or revert the draft first.",true)
	if _index >= 0: events.select(_index)
	else: events.deselect_all()
	return false


func select_event(index: int) -> void:
	if index >= 0 and index < _rows.size() and _can_leave(): _form(index)


func _revert() -> void:
	_form(0 if _index < 0 and not _rows.is_empty() else _index)
	_note("Draft discarded. Course unchanged.")


func new_step() -> bool:
	if not _editable() or not _can_leave() or _rows.size() >= Setup.MAX_ROUTE_EVENTS: return false
	_form(-1)
	return arm_draw()


func _save(rows: Array, next: int) -> bool:
	if not _editable(): return false
	if not wb.route.replace(rows):
		_note(wb.message,true)
		return false
	_reload(next)
	_note("Course updated. Save start to keep it.")
	return true


func submit() -> bool:
	if not _editable(): return false
	_fields.sync_surveys(wb.applied.get(Setup.SURVEYS,[]))
	if _effect()=="survey" and survey.selected < 0:
		_note("Choose a uniquely named Fieldwork survey.",true)
		return false
	if region.is_empty() or _drag:
		_note("Finish drawing a box on Play.",true)
		return false
	if Setup.route_uses_target(_effect()) and target.selected < 0:
		_note("No matching target. Place one in Scene.",true)
		return false
	var rows := _rows.duplicate()
	if _index < 0: rows.append(_draft())
	else: rows[_index] = _draft()
	return _save(rows,rows.size()-1 if _index < 0 else _index)


func move_event(delta: int) -> bool:
	var dest := _index + delta
	if _index < 0 or absi(delta) != 1 or dest < 0 or dest >= _rows.size() or not _can_leave(): return false
	var rows := _rows.duplicate()
	var row: Dictionary = rows.pop_at(_index)
	rows.insert(dest,row)
	return _save(rows,dest)


func _request_delete() -> void:
	if _confirm: delete_event()
	else:
		_confirm = true
		_delete.text = "Confirm"
		_note("Delete step %d? Click Confirm or Esc to cancel." % (_index+1),true)


func delete_event() -> bool:
	if _index < 0 or not _can_leave(): return false
	var rows := _rows.duplicate()
	rows.remove_at(_index)
	return _save(rows,_index)


func cancel() -> void:
	_drag = false
	_mode = ""
	_preview = []
	_confirm = false
	_delete.text = "Delete"
	_draw_zone.set_pressed_no_signal(false)
	_move_zone.set_pressed_no_signal(false)
	overlay.queue_redraw()


func _arm(mode: String) -> bool:
	if _effect()=="survey" or not _editable() or (mode == "move" and region.is_empty()):
		cancel()
		return false
	wb._commit_field()
	composer._tool("Inspect")
	_mode = mode
	_draw_zone.set_pressed_no_signal(mode == "draw")
	_move_zone.set_pressed_no_signal(mode == "move")
	_note("Drag from inside the box. Esc cancels." if mode == "move" else "Drag across Play. Right click or Esc cancels.")
	return true


func arm_move() -> bool:
	return _arm("move")


func arm_draw() -> bool:
	return _arm("draw")


func _shift(delta: Vector2i) -> Array:
	var last := Setup.extent_of(wb.applied)-Vector2i(region[2],region[3])
	var origin := (Vector2i(region[0],region[1])+delta).clamp(Vector2i.ZERO,last)
	return [origin.x,origin.y,region[2],region[3]]


func _nudge(direction: Vector2i) -> void:
	if _effect()=="survey" or region.is_empty() or not _editable(): return
	cancel()
	region = _shift(direction*snap.get_selected_id())
	_changed()


func key_input(event: InputEvent) -> bool:
	if not active or not is_visible_in_tree() or not event is InputEventKey or not event.pressed: return false
	if event.keycode != KEY_ESCAPE or (_mode.is_empty() and not _confirm): return false
	if wb.modal_input_blocked() or label_field.has_focus() or brief.has_focus() or _fields.reply.has_focus(): return false
	cancel()
	_note("Cancelled. Earlier edits still need Apply or Revert." if has_pending_draft() else "Cancelled. Course unchanged.")
	return true


func _box(cell: Vector2i) -> Array:
	var grid := snap.get_selected_id()
	if _mode == "move":
		return _shift(Vector2i((Vector2(cell-_start)/float(grid)).round())*grid)
	# Inclusive pointer cells, exclusive region end. Setup extents are
	# multiples of 64, so every offered grid ends on the canvas boundary.
	var hi := _start.max(cell)
	var first := _start.min(cell)
	var lo := first-Vector2i(first.x%grid,first.y%grid)
	hi = hi-Vector2i(hi.x%grid,hi.y%grid)+Vector2i.ONE*grid
	return [lo.x,lo.y,hi.x-lo.x,hi.y-lo.y]


func world_input(event: InputEvent) -> bool:
	if not active or _mode.is_empty() or _effect()=="survey" or not is_visible_in_tree() or wb._pan or not event is InputEventMouse: return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		cancel()
		_note("Cancelled. Earlier edits still need Apply or Revert." if has_pending_draft() else "Cancelled. Course unchanged.")
		return true
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return false
	if event is InputEventMouseMotion and not _drag: return true
	if event is InputEventMouseButton and not _editable():
		cancel()
		return true
	var cell: Vector2i = wb.host.world_cell_from_pointer_position(event.position,true)
	if cell.x < 0 or cell.y < 0:
		if event is InputEventMouseButton:
			cancel()
			_note("Keep both ends inside the canvas.",true)
		return true
	if event is InputEventMouseButton and event.pressed:
		if _mode == "move" and not Rect2i(region[0],region[1],region[2],region[3]).has_point(cell):
			_note("Start the drag inside the selected box.",true)
			return true
		_start = cell
		_drag = true
	if not _drag: return true
	_preview = _box(cell)
	_bounds.text = _describe(_preview)
	overlay.queue_redraw()
	if event is InputEventMouseButton and not event.pressed:
		region = _preview
		cancel()
		_changed()
	return true


static func _describe(bounds: Array) -> String:
	return "Draw on Play" if bounds.is_empty() else "X %d  Y %d   ·   %d × %d" % bounds


func refresh() -> void:
	if not active or not is_visible_in_tree(): return
	if not _current():
		installed()
		return
	var paused: bool = wb.host.paused and not wb.applied.is_empty()
	var field := _effect()=="survey"
	if field: _fields.sync_surveys(wb.applied.get(Setup.SURVEYS,[]))
	var ready: bool = paused and not wb.busy()
	if not ready and (_confirm or not _mode.is_empty()): cancel()
	var existing := _index >= 0
	_up.disabled = not ready or _index <= 0
	_down.disabled = not ready or not existing or _index >= _rows.size()-1
	_delete.disabled = not ready or not existing
	_delete.text = "Confirm" if _confirm else "Delete"
	_add.disabled = not ready or _rows.size() >= Setup.MAX_ROUTE_EVENTS
	_draw_zone.disabled = field or not ready
	_draw_zone.text = "Redraw" if not region.is_empty() else "Draw"
	_move_zone.disabled = field or not ready or region.is_empty()
	_nudges.visible = not field and not region.is_empty()
	for item: Button in _nudges.get_children(): item.disabled = not ready
	_apply.disabled = not ready or region.is_empty() or _drag
	_apply.text = "Apply #%d" % (_index+1) if existing else "Add step"
	_bounds.text = "Choose a survey" if field and region.is_empty() else _describe(_preview if _drag else region)
	if not paused: _note("Pause on Play before editing the course.")
	elif _playing: _note("Choose a step to edit, or New to draw a checkpoint.")
	_playing = not paused
	overlay.visible = paused and wb.strata_play_edit_reason().is_empty()
	set_process(overlay.visible)
	if overlay.visible: overlay.queue_redraw()


func _process(_delta: float) -> void:
	# Keep boxes aligned while panning a paused canvas.
	if not wb.host.paused or not is_visible_in_tree():
		overlay.hide()
		set_process(false)
	elif not _rows.is_empty() or not region.is_empty() or _drag:
		var camera: Transform2D = wb.host.presentation_camera_screen_transform()
		if _last_camera != camera:
			_last_camera = camera
			overlay.queue_redraw()


func _draw_course() -> void:
	if not active or not is_visible_in_tree() or not wb.host.paused or _generation != wb.host.last_uploaded_world_generation or _epoch != wb.host._physical_epoch: return
	var area: Rect2 = wb.host.view_content_rect()
	if not area.has_area(): return
	var into: Transform2D = (overlay.get_viewport_transform()*overlay.get_global_transform()).affine_inverse()*wb.host.presentation_camera_screen_transform()
	for i: int in _rows.size():
		if i != _index: _draw_box(_rows[i].region,i+1,into,area,DIM)
	var box := _preview if _drag else region
	if not box.is_empty():
		var number := _index+1 if _index>=0 else _rows.size()+1
		_draw_box(box,number,into,area,GOLD if _drag or _changed_row() else MINT)


func _draw_box(box: Array, number: int, into: Transform2D, area: Rect2, ink: Color) -> void:
	var screen := into*Rect2(box[0],box[1],box[2],box[3])
	var clipped := screen.intersection(area)
	if not clipped.has_area(): return
	overlay.draw_rect(clipped,Color(ink,0.07 if ink == DIM else 0.16))
	# Clip the real edges, avoiding a phantom outline at the viewport border.
	for point: Vector2 in [screen.position,screen.end]:
		if point.x >= area.position.x and point.x <= area.end.x:
			overlay.draw_line(Vector2(point.x,clipped.position.y),Vector2(point.x,clipped.end.y),ink,2)
		if point.y >= area.position.y and point.y <= area.end.y:
			overlay.draw_line(Vector2(clipped.position.x,point.y),Vector2(clipped.end.x,point.y),ink,2)
	if area.size.x < 26 or area.size.y < 22: return
	var pos := (clipped.position+Vector2.ONE*2).min(area.end-Vector2(26,22))
	overlay.draw_rect(Rect2(pos,Vector2(25,21)),INK)
	overlay.draw_string(overlay.get_theme_default_font(),pos+Vector2(0,16),str(number),HORIZONTAL_ALIGNMENT_CENTER,25,14,ink)
