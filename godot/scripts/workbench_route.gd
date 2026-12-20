extends Control

# The level owns only the recipe. Completion belongs to a particular physical
# session. No timer, saved award, or collision inferred from display pixels.
const Setup = preload("res://scripts/workbench_setup.gd")
var wb: Control
var editor: Window
var receipts: Array[Dictionary] = []
var progress := 0
var _rows: Array = []
var _key := []
var _generation := -1
var _last := -1
var _pilot := 0
var _armed := false
var _held := ""
var _sequence := 0
var _queue := {}
var _overlay := true


func mount(bench: Control) -> void:
	wb = bench
	name = "Course"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	z_index = 34
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wb.actions.register_action("course.edit","Course · Edit checkpoints…",
		"Order PAINT selections and add pause, pilot or release actions on entry.",open)
	wb.actions.register_action("course.reset","Course · Reset progress","Retry without changing terrain or moving actors.",reset)
	wb.actions.register_action("course.overlay","Course · Show / hide","Scoring continues when the overlay is hidden.",toggle)
	hide()
	set_process(false)


func open() -> bool:
	if not is_instance_valid(editor):
		editor = preload("res://scripts/workbench_route_editor.gd").new()
		editor.mount(wb)
	return editor.open()


func toggle() -> bool:
	_overlay = not _overlay
	visible = _overlay and not _rows.is_empty()
	set_process(visible)
	return true


func _owner() -> Array:
	var session: Node = wb.host.physical_actor_session
	if not is_instance_valid(session): return []
	return [session.get_instance_id(),session.epoch]


func replace(rows: Array) -> bool:
	if not wb.host.paused or wb.applied.is_empty(): return wb.refuse("Pause before changing the course.")
	var why: String = wb.goal.edit_guard()
	if not why.is_empty(): return wb.refuse(why)
	if wb.busy() or not wb._editable_authored_world(): return false
	var proposal: Dictionary = wb.applied.duplicate()
	if rows.is_empty(): proposal.erase(Setup.ROUTE_EVENTS)
	else: proposal[Setup.ROUTE_EVENTS] = rows.duplicate(true)
	var error := Setup.validate(proposal,false)
	if not error.is_empty(): return wb.refuse(error)
	if rows.is_empty(): wb.applied.erase(Setup.ROUTE_EVENTS)
	else: wb.applied[Setup.ROUTE_EVENTS] = proposal[Setup.ROUTE_EVENTS]
	installed()
	wb.message = "Course updated. Save start to keep it." if not rows.is_empty() else "Course removed."
	return true


func installed() -> void:
	_rows = wb.applied.get(Setup.ROUTE_EVENTS,[]).duplicate(true)
	_generation = -1

	_key = _owner() if not _rows.is_empty() else []
	visible = _overlay and not _rows.is_empty()
	set_process(visible)
	_clear()


func _clear() -> void:
	_sequence += 1
	_queue = {}
	progress = 0
	_held = ""
	receipts.clear()
	_disarm()
	queue_redraw()


func reset() -> bool:
	if not wb.host.paused or wb.busy(): return wb.refuse("Pause on a settled map before resetting the course.")

	if _rows.is_empty(): return wb.refuse("Add a checkpoint to the course first.")
	_clear()
	wb.message = "Course reset. Start outside the highlighted area."
	return true


func status() -> String:
	if _rows.is_empty(): return "No course"
	if progress == _rows.size(): return "Course complete · %d/%d" % [progress,_rows.size()]
	var row: Dictionary = _rows[progress]
	var state := "Enter" if _armed else "Start outside"
	if row.actor>0 and wb.pilot_id()!=row.actor: state = "Pilot #%d" % row.actor
	if not _queue.is_empty(): state = "Pending"
	if not _held.is_empty(): state = "Held · "+_held
	return "%d/%d   %s   ·   %s" % [progress+1,_rows.size(),row.label,state]


func _region() -> Rect2:
	var box: Array = _rows[progress].region
	return Rect2(box[0],box[1],box[2],box[3])


func _disarm() -> void:
	_last = -1
	_pilot = 0
	_armed = false


func completed_step() -> void:
	if progress >= _rows.size() or not _held.is_empty() or not _queue.is_empty(): return
	if _key.is_empty() or _key != _owner(): return
	var session: Node = wb.host.physical_actor_session
	var id: int = wb.pilot_id()
	if _last == session.tick: return
	var row: Dictionary = _rows[progress]
	if id <= 0 or (row.actor != 0 and id != row.actor) or wb.host.paused or session._suspended \
			or session._manipulated_actor >= 0 or not wb.actor_interaction.placement.is_empty():
		_disarm()
		return
	var pos: Variant = wb.goal.accepted_root(id)
	if not pos is Vector2 or not pos.is_finite():
		_disarm()
		return
	# installed() precedes publication of the new World texture. Bind its
	# generation at the first authenticated physical frame, never to the
	# outgoing image. Session and epoch are pinned from install onwards.
	var generation := int(wb.host.last_uploaded_world_generation)
	if generation <= 0 or (_generation != -1 and generation != _generation):
		_disarm()
		return
	_generation = generation
	var inside := _region().has_point(pos)
	var peer: Variant = null
	if row.action == "together":
		var partner: Variant = wb.goal.accepted_root(int(row.target))
		if id == int(row.target) or not partner is Vector2 or not partner.is_finite():
			_disarm()
			return
		inside = inside and _region().has_point(partner)
		peer = partner

	var entered: bool = inside and _armed and _pilot == id and session.tick == _last+1
	_last = session.tick
	_pilot = id
	_armed = not inside
	if not entered: return
	_queue = {"action":row.action,"actor":id,"target":row.target,"epoch":session.epoch,
		"tick":_last,"position":pos,"label":row.label}
	if peer != null: _queue["target_position"] = peer

	# Never change input or pause inside the mechanics publication callback.
	if row.action == "mark": _finish(true,"")
	else: _deliver.call_deferred(_sequence)


func _deliver(seq: int) -> void:
	if seq != _sequence or _queue.is_empty() or not is_instance_valid(wb): return
	if _key != _owner() or _generation != wb.host.last_uploaded_world_generation or wb.busy() or wb.host.paused or wb.pilot_id()!=_queue.actor \
			or wb._mechanical_owner_retired() or wb.host.physical_actor_session._suspended \
			or wb.host.physical_actor_session._manipulated_actor >= 0 or not wb.actor_interaction.placement.is_empty():
		_finish(false,"Controls or session changed before the action. Reset to retry.")
		return
	var ok := false
	match _queue.action:
		"pause","together": ok = wb.toggle_pause() and wb.host.paused
		"pilot": ok = wb.pilot_instance(_queue.target) and wb.pilot_id()==_queue.target
		"release":
			wb.release_pilot()
			ok = wb.pilot_id()==0
	_finish(ok,"" if ok else str(wb.message))


func _finish(ok: bool, reason: String) -> void:
	_queue.accepted = ok
	_queue.reason = reason
	receipts.append(_queue)
	_queue = {}
	if ok: progress += 1
	else: _held = reason if not reason.is_empty() else "Action refused"
	_disarm()
	wb.message = status()


func _process(_delta: float) -> void:
	if visible: queue_redraw()


func _draw() -> void:
	if not is_instance_valid(wb) or _rows.is_empty() or _key != _owner(): return
	var area: Rect2 = wb.host.view_content_rect()
	var cells: Vector2i = wb.host.current_view_size
	if not area.has_area() or cells.x<=0 or cells.y<=0: return
	var ink := Color("6de6db") if _held.is_empty() else Color("ff9e7d")
	if progress < _rows.size():
		var zone := _region()
		var scale_px := area.size / Vector2(cells)
		var screen := Rect2(area.position+(zone.position-wb.host.presentation_camera_origin())*scale_px,zone.size*scale_px)
		if screen.intersects(area):
			draw_rect(screen.intersection(area),Color(ink,0.13))
			for edge: Vector2 in [screen.position,screen.end]:
				var visible_box := screen.intersection(area)
				if edge.x >= area.position.x and edge.x <= area.end.x:
					draw_line(Vector2(edge.x,visible_box.position.y),Vector2(edge.x,visible_box.end.y),ink,2)
				if edge.y >= area.position.y and edge.y <= area.end.y:
					draw_line(Vector2(visible_box.position.x,edge.y),Vector2(visible_box.end.x,edge.y),ink,2)
	var font := get_theme_default_font()
	var label := status()
	var width := minf(area.size.x-12,font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+20)
	if width<20: return
	var origin := Vector2(area.position.x+6,area.end.y-32)
	draw_rect(Rect2(origin,Vector2(width,26)),Color("091824ec"))
	draw_string(font,origin+Vector2(10,18),label,HORIZONTAL_ALIGNMENT_LEFT,width-16,14,ink)
