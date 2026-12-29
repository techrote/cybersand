extends RefCounted
## Opt-in local diagnostics. Store no text, aim positions or global input.
## Repeated identical commands compress to contiguous tick ranges.
const LIMIT := 512
var wb: Control
var enabled := false
var rows: Array[Dictionary] = []
var dropped := 0
var file := ""
var _pending := {}
var _tail := {}

func mount(bench: Control) -> void:
	wb = bench
	wb.route.stage_resolved.connect(_stamp)

func start() -> void:
	if enabled: return
	rows.clear()
	dropped = 0
	_tail = {}
	file = "user://helm-%d-%d-%d.json" % [int(Time.get_unix_time_from_system()),OS.get_process_id(),Time.get_ticks_usec()]
	enabled = true
	note("start",{"source":OS.get_environment("CYBERSAND_SOURCE_REVISION")})
	RenderingServer.frame_post_draw.connect(_drawn)

func stop() -> void:
	if not enabled: return
	note("stop")
	enabled = false
	RenderingServer.frame_post_draw.disconnect(_drawn)
	_pending = {}
	var f := FileAccess.open(file,FileAccess.WRITE)
	if f == null:
		wb.message = "Could not save Helm trace."
		return
	f.store_string(JSON.stringify({"dropped":dropped,"rows":rows},"\t"))
	f.flush()
	wb.message = "Saved "+file if f.get_error()==OK else "Could not finish writing Helm trace."
	f.close()

func _stamp() -> void:
	if not enabled or wb.route.receipts.is_empty(): return
	var r: Dictionary = wb.route.receipts.back()
	note("objective",{"label":r.label,"at":r.tick,"ok":r.accepted,"why":r.reason,
		"power":r.get("evidence",{}).get("power",{})})

func note(kind: String, data: Dictionary = {}) -> void:
	if not enabled: return
	var s: Node = wb.host.physical_actor_session
	if not is_instance_valid(s): return
	var row := {"event":kind,"us":Time.get_ticks_usec(),"session":s.get_instance_id(),
		"epoch":s.epoch,"tick":s.tick,"pilot":wb.pilot_id(),"done":wb.route.progress,
		"latch":wb.host.workbench_latched_movement(),"paused":wb.host.paused}
	row.merge(data)
	if rows.size()>=LIMIT:
		rows.pop_front()
		dropped += 1
	rows.append(row)
	if kind in ["clear","release_all","focus"]: _pending = {}

func input_edge(key: Key, source: String, pressed: bool, echo: bool) -> void:
	if not enabled: return
	note("input",{"key":OS.get_keycode_string(key),"device":source,"down":pressed,"echo":echo})
	if pressed and not echo and not wb.host._actor_input_rearm:
		var s: Node = wb.host.physical_actor_session
		var body: int = s.bridge.actor_body_index(wb.pilot_slot)
		_pending = {"body":body,"pilot":wb.pilot_id(),"session":s.bridge._session,
			"key":key,"input":rows.back().us,"before":wb.host.workbench_presentation_frame.get("poses",{}).get(body)}

func _axes(command: Dictionary) -> Vector2:
	if command.has("pixelflyers"):
		return Vector2(command.pixelflyers.torque,-command.pixelflyers.thrust)
	return command.get("move",Vector2.ZERO)

func admitted(ok: bool) -> void:
	if not enabled: return
	var s: Node = wb.host.physical_actor_session
	var slot: int = wb.pilot_slot
	if not ok:
		note("rejected")
		return
	var axes := _axes(s._commands[slot])
	var generation: int = s._generations[slot]
	if _tail.get("pilot")!=wb.pilot_id() or _tail.get("generation")!=generation or _tail.get("session")!=s.get_instance_id() or _tail.get("axes")!=axes:
		note("admitted",{"axes":axes,"generation":generation,"seq":s._sequences[slot]})
		_tail = rows.back()
	if not _pending.is_empty() and axes!=Vector2.ZERO and not _pending.has("accepted"):
		_pending.accepted = Time.get_ticks_usec()

func completed() -> void:
	if not enabled or wb.pilot_slot < 0: return
	var s: Node = wb.host.physical_actor_session
	var slot: int = wb.pilot_slot
	if not is_instance_valid(s) or slot>=s._rigs.size() or not str(s._rigs[slot].fault).is_empty(): return
	var rig: Node = s._rigs[slot]
	if not "_action" in rig: return
	var axes := _axes(rig._action)
	var last: Dictionary = rows.back()
	if last.event=="steps" and last.pilot==wb.pilot_id() and last.session==s.get_instance_id() and last.until+1==s.tick and last.axes==axes and last.generation==s._generations[slot]:
		last.until = s.tick
		last.end_us = Time.get_ticks_usec()
	else:
		note("steps",{"axes":axes,"until":s.tick,"generation":s._generations[slot],"seq":s._sequences[slot]})
	if _pending.has("accepted") and not _pending.has("applied") and axes!=Vector2.ZERO:
		_pending.applied = s.tick
		_pending.applied_us = Time.get_ticks_usec()

func _drawn() -> void:
	if _pending.is_empty(): return
	var now := Time.get_ticks_usec()
	if now-_pending.input>1000000 or _pending.pilot!=wb.pilot_id():
		_pending = {}
		return
	if not _pending.has("applied"): return
	var frame: Dictionary = wb.host.workbench_presentation_frame
	var body: int = _pending.body
	var pose: Variant = frame.get("poses",{}).get(body)
	var step: int = frame.get("selected_steps",{}).get(body,-1)
	if frame.get("session")!=_pending.session or step<_pending.applied or not pose is Transform2D or not _pending.before is Transform2D or pose==_pending.before: return
	# A changing waterline or suspension can move a resting actor. Keep
	# first visible pose change and first travel along the requested axis separate.
	var view := Rect2(frame.camera_origin,frame.view_size)
	if not view.has_point(pose.origin): return
	var delta: Vector2 = pose.origin - _pending.before.origin
	var drive: Vector2 = Vector2.ZERO
	match preload("res://scripts/workbench_movement_latch.gd").direction(_pending.key):
		KEY_D: drive = Vector2.RIGHT
		KEY_A: drive = Vector2.LEFT
		KEY_W: drive = Vector2.RIGHT if wb.host._workbench_boat_piloted() else Vector2.UP
		KEY_S: drive = Vector2.LEFT if wb.host._workbench_boat_piloted() else Vector2.DOWN
	var along := drive.dot(delta)>0.001
	if not _pending.has("changed") or along:
		note("travel" if _pending.has("changed") else "draw",{"input_us":_pending.input,
			"admitted_us":_pending.accepted,"step":_pending.applied,"along":along,
			"applied_us":_pending.applied_us,"presented_step":step,"draw_us":now,"from":_pending.before.origin,"to":pose.origin})
		_pending.changed = true
	if along: _pending = {}
