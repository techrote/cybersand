extends Control

# The level owns only the recipe. Completion belongs to a particular physical
# session. No timer, saved award, or collision inferred from display pixels.
signal stage_resolved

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
var _entered_power_zone := false
var _held := ""
var _sequence := 0
var _queue := {}
var _overlay := true
var _orders := preload("res://scripts/workbench_work_orders.gd").new()
var _work_hint := ""
var _thrust := preload("res://scripts/workbench_powered_order.gd").new()
var radio: HBoxContainer
var _stamped := 0
var _origin := -1
var _progress_visible := false
const DEVICE := ["operate","process","produce","supply","service"]
const WORK := ["board","carry","tow","lift"]



func mount(bench: Control) -> void:
	wb = bench
	name = "Course"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	z_index = 34
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	radio = preload("res://scripts/workbench_course_radio.gd").new()
	radio.mount(self)
	wb.actions.register_action("course.edit","Course · Edit checkpoints…",
		"Order PAINT selections and add pause, pilot or release actions on entry.",open)
	wb.actions.register_action("course.reset","Course · Reset progress","Retry without changing terrain or moving actors.",reset)
	wb.actions.register_action("course.overlay","Course · Show / hide","Scoring continues when the overlay is hidden.",toggle)
	wb.actions.register_action("course.design","Course · Draw on map","Draw a route, assign work or change the order of stages.",design)
	wb.actions.register_action("course.progress","Course · Stage results","Show or hide stage splits and completed work.",show_progress)

	hide()
	set_process(false)


func design() -> bool:
	if not wb.host.paused or wb.busy(): return wb.refuse("Pause before drawing a course.")
	wb.workspace_layout.open_scene()
	wb.workspace_layout.studio.set_scene_mode(true,false,false,true)
	return true


func current_driver() -> int:
	return int(_rows[progress].actor) if progress < _rows.size() else 0


func frame_zone(zone: Rect2) -> void:
	if not zone.has_area() or wb.busy(): return
	wb.set_camera(0)
	if wb._camera.selected != 0: return
	var window := Vector2(wb.host.current_view_size).max(zone.size+Vector2(84,80))
	wb._set_view(zone.get_center() - window*0.5,Vector2i(window))


func frame_stage() -> void:
	if progress < _rows.size(): frame_zone(_region())


func retry() -> bool:
	if not wb.host.paused or wb.busy() or _rows.is_empty(): return wb.refuse("Pause on a settled course to restart.")
	var why: String = wb.goal.edit_guard()
	if not why.is_empty(): return wb.refuse(why)
	var first := int(_rows.front().actor)
	if not wb.restore_start(): return false
	if wb.host.workbench_toggle_hold: wb._cancel()
	if first != 0: wb._pending_pilot_id = first
	return true


func show_progress() -> bool:
	if _rows.is_empty(): return wb.refuse("Open Course to draw a route first.")
	_progress_visible = not _progress_visible
	if not _overlay: toggle()
	queue_redraw()
	return true


func open() -> bool:
	if not is_instance_valid(editor):
		editor = preload("res://scripts/workbench_route_editor.gd").new()
		editor.mount(wb)
	return editor.open()


func toggle() -> bool:
	_overlay = not _overlay
	visible = _overlay and not _rows.is_empty()
	set_process(visible)
	radio.refresh()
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
	_progress_visible = false
	var session: Node = wb.host.physical_actor_session
	if is_instance_valid(session):
		var bearing := _rows.any(func(row: Dictionary) -> bool: return row.action in ["board","carry"])
		session.enable_workbench_load_paths(bearing,true)

	visible = _overlay and not _rows.is_empty()
	set_process(visible)
	_clear()


func _clear() -> void:
	_sequence += 1
	_queue = {}
	progress = 0
	_stamped = 0
	_origin = -1

	_held = ""
	receipts.clear()
	_disarm()
	radio.refresh()
	queue_redraw()


func reset() -> bool:
	if not wb.host.paused or wb.busy(): return wb.refuse("Pause on a settled map before resetting the course.")

	if _rows.is_empty(): return wb.refuse("Add a checkpoint to the course first.")
	if wb.host.workbench_toggle_hold: wb._cancel()
	_clear()
	wb.message = "Course reset · " + status()
	return true


func status() -> String:
	if _rows.is_empty(): return "No course"
	if progress == _rows.size(): return "Course complete · %d/%d" % [progress,_rows.size()]
	var row: Dictionary = _rows[progress]
	var state := "Enter" if _armed else "Start outside"
	if row.action in WORK or row.action in DEVICE: state = _work_hint if not _work_hint.is_empty() else Setup.route_action_label(row.action)

	if row.action=="survey": state = "Fieldwork"
	elif row.get("powered",false):
		state = _work_hint if not _work_hint.is_empty() else "Drive under power"
	if row.actor>0 and wb.pilot_id()!=row.actor: state = "Pilot #%d" % row.actor
	if not _queue.is_empty(): state = "Pending"
	if not _held.is_empty(): state = "Held · "+_held
	return "%d/%d   %s   ·   %s" % [progress+1,_rows.size(),row.label,state]


func _region() -> Rect2:
	var box: Array = _rows[progress].region
	return Rect2(box[0],box[1],box[2],box[3])


func _disarm() -> void:
	_last = -1
	_entered_power_zone = false
	_pilot = 0
	_armed = false
	_orders.reset()
	_thrust.reset()
	_work_hint = ""



func action_pending() -> bool:
	return not _queue.is_empty()


# Bind at the start of a live survey. Completion cannot be banked in
# another district, borrowed from Try copy or replayed after a course reset.
func survey_ticket(survey: Dictionary) -> Array:
	if progress>=_rows.size() or _key.is_empty() or _key!=_owner() or not _held.is_empty(): return []
	var row: Dictionary = _rows[progress]
	if row.action!="survey" or row.survey!=survey.label: return []
	return [_sequence,progress,wb.host.last_uploaded_world_generation,wb.host.physical_actor_session.tick]


func survey_finished(survey: Dictionary, ticket: Array, result: Dictionary) -> void:
	if ticket.is_empty() or not result.passed or not wb.host.paused: return
	if wb.test_play.child and wb.test_play._survey>=0: return
	var now := survey_ticket(survey)
	if now.is_empty() or now.slice(0,3)!=ticket.slice(0,3) or now[3]<=ticket[3]: return
	if result.to.generation!=now[2] or result.to.tick!=wb.host.latest_snapshot.tick_index: return
	if _generation>=0 and _generation!=now[2]: return
	if _origin<0: _origin = ticket[3]
	_generation = now[2]
	_queue = {"action":"survey","label":_rows[progress].label,"actor":0,"target":0,
		"epoch":wb.host.physical_actor_session.epoch,"tick":now[3],"evidence":result.duplicate(true),
		"steps":now[3]-(_origin if receipts.is_empty() else int(receipts.back().tick))}
	_finish(true,"")


func completed_step() -> void:
	if progress >= _rows.size() or not _held.is_empty() or not _queue.is_empty(): return
	if _key.is_empty() or _key != _owner(): return
	var session: Node = wb.host.physical_actor_session
	var id: int = wb.pilot_id()
	if _last == session.tick: return
	var row: Dictionary = _rows[progress]
	if row.action=="survey": return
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
	if _origin < 0: _origin = session.tick - 1
	if row.action == "together" or row.action in WORK:
		var partner: Variant = wb.goal.accepted_root(int(row.target))
		if id == int(row.target) or not partner is Vector2 or not partner.is_finite():
			_disarm()
			return
		inside = inside and _region().has_point(partner)
		peer = partner

	var entered: bool = inside and _armed and _pilot == id and session.tick == _last+1
	var evidence := {}
	if row.action in DEVICE:
		if _pilot != id: _orders.reset()
		evidence = _orders.device(row.action,session._equipment[wb.pilot_slot].observation(row.action=="produce"),session.tick,_region())
		_work_hint = evidence.hint
		entered = evidence.accepted
	if row.action in WORK:
		if _pilot != id: _orders.reset()
		evidence = _orders.sample(wb,row,id,session.tick,pos,peer,_region())
		_work_hint = evidence.hint
		entered = evidence.accepted

	if row.get("powered",false):
		if _pilot!=id or session.tick!=_last+1:
			_thrust.reset()
			_entered_power_zone = false
		# A track can be between treads at the line. Allow a fresh run of
		# real propulsion within the box, only after an observed crossing.
		if row.action!="carry":
			_entered_power_zone = inside and (_entered_power_zone or entered)
			entered = _entered_power_zone
		var power: Dictionary = _thrust.sample(wb,row,id,session.tick,pos)
		if not power.accepted:
			_work_hint = "Exit, then drive back in" if inside and not _entered_power_zone and row.action!="carry" else power.hint
			entered = false
		elif row.action!="carry": _work_hint = "Powered · enter target" if not inside else "Exit, then re-enter"
		if entered: evidence["power"] = power

	_last = session.tick
	_pilot = id
	_armed = not inside
	if not entered: return
	_queue = {"action":row.action,"actor":id,"target":row.target,"epoch":session.epoch,
		"tick":_last,"position":pos,"label":row.label}
	if peer != null: _queue["target_position"] = peer
	if not evidence.is_empty(): _queue["evidence"] = evidence
	_queue["steps"] = _last - (_origin if receipts.is_empty() else int(receipts.back().tick))


	# Never change input or pause inside the mechanics publication callback.
	if row.action == "checkpoint": wb.deckwalker.recover(row.label)
	if row.action in ["mark","checkpoint"] or row.action in DEVICE: _finish(true,"")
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
		"pause","together","carry","lift","tow": ok = wb.toggle_pause() and wb.host.paused
		"pilot","board": ok = wb.pilot_instance(_queue.target) and wb.pilot_id()==_queue.target
		"release":
			wb.release_pilot()
			ok = wb.pilot_id()==0
	_finish(ok,"" if ok else str(wb.message))


func _finish(ok: bool, reason: String) -> void:
	_queue.accepted = ok
	_queue.reason = reason
	receipts.append(_queue)
	_queue = {}
	if ok:
		progress += 1
		_stamped = Time.get_ticks_msec()
	else: _held = reason if not reason.is_empty() else "Action refused"
	_disarm()
	wb.message = status()
	# The last action can pause play. Publish its verdict before the next
	# draw, without waiting for the periodic instrument refresh.
	queue_redraw()
	radio.refresh()
	stage_resolved.emit()


func _process(_delta: float) -> void:
	if visible: queue_redraw()


func _draw() -> void:
	if not is_instance_valid(wb) or _rows.is_empty() or _key != _owner(): return
	if wb.scene_composer != null and wb.scene_composer.active and wb.scene_composer.designing and wb.host.paused: return

	var area: Rect2 = wb.host.view_content_rect()
	var cells: Vector2i = wb.host.current_view_size
	if not area.has_area() or cells.x<=0 or cells.y<=0: return
	var ink := Color("6de6db") if _held.is_empty() else Color("ff9e7d")
	if progress < _rows.size():
		var zone := _region()
		var scale_px := area.size / Vector2(cells)
		var screen := Rect2(area.position+(zone.position-wb.host.presentation_camera_origin())*scale_px,zone.size*scale_px)
		# A band across most of the World is passed, not aimed at: painting it would only cover the view. Paused, its edges show for editing.
		var band: bool = zone.size.x*2.0 > Setup.extent_of(wb.applied).x
		if screen.intersects(area) and not (band and not wb.host.paused):
			if not band: draw_rect(screen.intersection(area),Color(ink,0.13))
			for edge: Vector2 in [screen.position,screen.end]:
				var visible_box := screen.intersection(area)
				if edge.x >= area.position.x and edge.x <= area.end.x:
					draw_line(Vector2(edge.x,visible_box.position.y),Vector2(edge.x,visible_box.end.y),ink,2)
				if edge.y >= area.position.y and edge.y <= area.end.y:
					draw_line(Vector2(visible_box.position.x,edge.y),Vector2(visible_box.end.x,edge.y),ink,2)
	var font := get_theme_default_font()
	if progress>0 and progress<_rows.size() and radio.is_visible_in_tree():
		var reply: String = _rows[progress-1].get("reply","")
		var elapsed := Time.get_ticks_msec()-_stamped
		if not reply.is_empty() and elapsed<4600:
			var fade := minf(1.0,(4600-elapsed)/550.0)
			var length := minf(area.size.x-20,font.get_string_size(reply,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+52)
			var start_at := area.position+Vector2((area.size.x-length)/2,8)
			draw_rect(Rect2(start_at,Vector2(length,29)),Color(Color("091824"),0.94*fade))
			draw_rect(Rect2(start_at,Vector2(4,29)),Color(Color("ffc760"),fade))
			draw_string(font,start_at+Vector2(13,19),"✓  "+reply,HORIZONTAL_ALIGNMENT_LEFT,length-20,14,Color(Color("ffdfa0"),fade))
	var expanded := _progress_visible
	if wb.applied.has("deckwalker") and not expanded and wb.navigator.compact and wb.navigator.context and not wb.workspace_layout.canvas_only:
		return # The Desk status row already carries the Course result.
	var label := status()
	var width := minf(area.size.x-12,maxf(360 if expanded else 168,font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+22))
	if width<20: return
	var origin := Vector2(area.position.x+6,area.end.y-32)
	draw_rect(Rect2(origin,Vector2(width,26)),Color("091824ec"))
	draw_string(font,origin+Vector2(10,18),label,HORIZONTAL_ALIGNMENT_LEFT,width-16,14,ink)
	var stride := width / _rows.size()
	for i: int in _rows.size():
		var color := Color("49ddb1") if i < progress else Color("ffbc68") if i == progress else Color("647f96")
		draw_rect(Rect2(origin + Vector2(stride*i,-3),Vector2(stride-1,3)),color)
	if not expanded: return
	var count := mini(_rows.size(),maxi(0,int((area.size.y-52)/23)))
	var start := mini(_rows.size()-count,maxi(0,progress-count+2))
	var corner := origin - Vector2(0,23*count+3)
	draw_rect(Rect2(corner,Vector2(width,23*count)),Color("08121ef3"))
	for i: int in range(start,start+count):
		var label_pos := corner + Vector2(10,16+23*(i-start))
		var result: Dictionary = receipts[i] if i < receipts.size() else {}
		var tone := Color("49ddb1") if i < progress else Color("ffbc68") if i == progress else Color("8ba1b8")
		var summary := _result(result) if not result.is_empty() else Setup.route_action_label(_rows[i].action)
		var limit := minf(width*0.46,font.get_string_size(summary,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+4)
		draw_string(font,label_pos,"%02d   %s" % [i+1,_rows[i].label],HORIZONTAL_ALIGNMENT_LEFT,width-limit-22,13,tone)
		draw_string(font,label_pos+Vector2(width-limit-19,0),summary,HORIZONTAL_ALIGNMENT_RIGHT,limit,12,tone)


static func _result(row: Dictionary) -> String:
	if not row.accepted: return "Held"
	var evidence: Dictionary = row.get("evidence",{})
	var detail := ""
	match row.action:
		"survey": detail = "%+d cells  /  " % evidence.delta
		"carry","tow": detail = "%.1f cells  /  " % evidence.travel
		"board": detail = "On deck  /  "
		"lift": detail = "↑ %.1f cells  /  " % evidence.raised
	if evidence.has("power"): detail = "Powered  /  "+detail
	return detail + "%d steps" % row.steps
