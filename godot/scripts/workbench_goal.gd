extends Control

# Optional authored finish zone. Main already publishes one authenticated root
# pose per completed physics step. This observer never steps or moves a body.
const Setup = preload("res://scripts/workbench_setup.gd")
var wb: Control
var region := Rect2i()
var pilot := 0
var armed := false
var finished_step := -1
var _world := -1
var _owner := 0
var _epoch := -1
var _last_step := -1
var _show_marker := true
var _status := ""

func mount(workbench: Control) -> void:
	wb = workbench
	name = "WorkbenchFinishRegion"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	z_index = 35
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	wb.actions.register_action("goal.set","Finish region · Set from PAINT selection",
		"Pause, use Select on Play and drag. The pilot's main body must enter from outside during Play.",
		_edit.bind(true),_edit_reason.bind(true))
	wb.actions.register_action("goal.clear","Finish region · Remove",
		"Remove the finish rectangle from this authored start.",_edit.bind(false),_edit_reason.bind(false))
	wb.actions.register_action("goal.reset","Finish region · Retry",
		"Clear progress only. Leave the zone and enter again without grabbing.",_retry,_missing)
	wb.actions.register_action("goal.overlay","Finish region · Hide / show marker",
		"Toggle the zone and its status. Scoring continues.",_toggle,_missing)

func _missing() -> String:
	return "" if wb.applied.has(Setup.FINISH_REGION) else "Set a finish region first."

func edit_guard() -> String:
	if wb.applied.is_empty() or not wb.host.paused: return "Pause on an installed map first."
	if wb._mechanical_owner_retired(): return "Restore the authored start before editing the retired World."
	if wb.busy() or wb._camera_gesture_active(): return "Finish the current edit or step first."
	var reason: String = wb.strata_play_edit_reason()
	if not reason.is_empty(): return reason
	reason = wb.authored_world_change_block_reason()
	if not reason.is_empty(): return reason
	reason = wb._save_block_reason()
	if not reason.is_empty(): return reason
	return ""

func _edit_reason(create: bool) -> String:
	var reason := edit_guard()
	if not reason.is_empty(): return reason
	if not create: return _missing()
	var rect: Rect2i = wb.paint_editor.selection
	if not rect.has_area() or not Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied)).encloses(rect):
		return "Use PAINT Select and drag a rectangle on Play first."
	return ""

func _edit(create: bool) -> bool:
	var reason := _edit_reason(create)
	if not reason.is_empty(): return wb.refuse(reason)
	# Only authored metadata changes. No World replacement or PAINT replay.
	if create:
		var rect: Rect2i = wb.paint_editor.selection
		wb.applied[Setup.FINISH_REGION] = [rect.position.x,rect.position.y,rect.size.x,rect.size.y]
		_show_marker = true
		wb.message = "Finish region set. Pilot into it from outside during Play. Save start keeps the region."
	else:
		wb.applied.erase(Setup.FINISH_REGION)
		wb.message = "Finish region removed."
	_reset_progress()
	_sync()
	return true

func _reset_progress() -> void:
	armed = false
	finished_step = -1
	_last_step = -1
	_status = "Start outside"

func _retry() -> void:
	_reset_progress()
	wb.message = "Finish reset. Leave the region and enter again during Play."

func _toggle() -> void:
	_show_marker = not _show_marker
	visible = _show_marker and region.has_area()

func _sync() -> void:
	var raw: Array = wb.applied.get(Setup.FINISH_REGION,[])
	var current := Rect2i() if raw.is_empty() else Rect2i(int(raw[0]),int(raw[1]),int(raw[2]),int(raw[3]))
	var session: Node = wb.host.physical_actor_session
	var owner: int = session.get_instance_id() if is_instance_valid(session) else 0
	var epoch: int = session.epoch if owner != 0 else -1
	if current != region or pilot != wb.pilot_id() or _world != wb.host.last_uploaded_world_generation \
			or _owner != owner or _epoch != epoch:
		region = current
		pilot = wb.pilot_id()
		_world = wb.host.last_uploaded_world_generation
		_owner = owner
		_epoch = epoch
		_reset_progress()
	visible = region.has_area() and _show_marker

func _process(_delta: float) -> void:
	if not is_instance_valid(wb) or not is_instance_valid(wb.host): return
	if not region.has_area() and not wb.applied.has(Setup.FINISH_REGION): return
	_sync()
	if visible: queue_redraw()

func _root_pose() -> Variant:
	return accepted_root(pilot)

func accepted_root(actor: int) -> Variant:
	var host: Control = wb.host
	var session: Node = host.physical_actor_session
	var frame: Dictionary = host._workbench_actor_frame
	if not host.workbench_physical_frame_owned(frame) or frame.step <= 0 or frame.step != session.tick \
			or frame.step != host._workbench_completed_step or frame.step != session.bridge.manual_step_count() \
			or frame.completed_usec != host._workbench_completed_step_usec: return null
	var slot: int = session.slot_for_instance(actor)
	if slot < 0 or not str(session._rigs[slot].fault).is_empty(): return null
	var bridge: RefCounted = session.bridge
	var root: int = bridge.actor_body_index(slot)
	if root < 0 or root >= bridge._members.size(): return null
	var member: Dictionary = bridge._members[root]
	var row: Dictionary = frame.instances.get(member.instance_id,{})
	if member.actor_instance_id != actor or member.part_index != 0 or row.get("generation",-1) != member.generation \
			or row.get("slot",-1) != root or row.get("rid",-1) != bridge._body_rids[root].get_id(): return null
	return row.pose.origin

func completed_step() -> void:
	if not wb.applied.has(Setup.FINISH_REGION): return
	_sync()
	if pilot <= 0 or _owner == 0 or finished_step >= 0: return
	var session: Node = wb.host.physical_actor_session
	if session.tick == _last_step: return
	if wb.host.paused or session._suspended or session._manipulated_actor >= 0 or not wb.actor_interaction.placement.is_empty():
		_reset_progress()
		if session._manipulated_actor >= 0: _status = "Release and start outside"
		return
	var centre: Variant = _root_pose()
	if not centre is Vector2 or not centre.is_finite():
		_reset_progress()
		_status = "Awaiting physical pose"
		return
	var entered: bool = Rect2(region).has_point(centre)
	if entered and armed and session.tick == _last_step + 1:
		finished_step = session.tick
		_status = "Finished · step %d" % finished_step
	else:
		_status = "Leave, then re-enter" if entered else "Armed"
	armed = not entered
	_last_step = session.tick

func _draw() -> void:
	if not region.has_area() or not is_instance_valid(wb): return
	var area: Rect2 = wb.host.view_content_rect()
	var cells: Vector2i = wb.host.current_view_size
	if not area.has_area() or cells.x <= 0 or cells.y <= 0: return
	var scale_px := area.size / Vector2(cells)
	var zone := Rect2(area.position + (Vector2(region.position) - wb.host.presentation_camera_origin()) * scale_px, Vector2(region.size) * scale_px)
	if not zone.intersects(area): return
	var ink := Color("81f4b7") if finished_step >= 0 else Color("fcd671")
	# Clip to the submitted canvas, including at letterboxed zooms. Only
	# real zone boundaries get a line, never a fictitious edge at the viewport.
	var visible_zone := area.intersection(zone)
	draw_rect(visible_zone,Color(ink,0.08))
	for x: float in [zone.position.x,zone.end.x]:
		if x >= area.position.x and x <= area.end.x:
			draw_line(Vector2(x,visible_zone.position.y),Vector2(x,visible_zone.end.y),ink,2.0)
	for y: float in [zone.position.y,zone.end.y]:
		if y >= area.position.y and y <= area.end.y:
			draw_line(Vector2(visible_zone.position.x,y),Vector2(visible_zone.end.x,y),ink,2.0)
	var caption := "FINISH  ·  " + ("Choose a pilot" if pilot <= 0 else _status)
	var font := ThemeDB.fallback_font
	var width := minf(area.size.x,font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x + 16.0)
	var corner := Vector2(clampf(zone.position.x,area.position.x,area.end.x-width),clampf(zone.position.y-24,area.position.y,area.end.y-23))
	draw_rect(Rect2(corner,Vector2(width,23)),Color("112133ed"))
	draw_string(font,corner+Vector2(8,16),caption,HORIZONTAL_ALIGNMENT_LEFT,maxf(1.0,width-16.0),13,ink)
