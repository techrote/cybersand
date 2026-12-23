extends Control

# Optional field notebook for actual Workbench play. A reference is a
# measurement, never a second World or replayed controller.
const MINT := Color("62e3ca")
const SKY := Color("81bfff")
const GOLD := Color("ffc573")
const DIM := Color("a4bacb")
const PAPER := Color("e1ecf9")
const LIMIT := 6
const MAX_PATH := 1536
const WIDTH := 334
const RECENT := 80
const PERIOD := 250000
var recorder := preload("res://scripts/workbench_run_recorder.gd").new()
var wb: Control
var history: Array[Dictionary] = []
var pinned := {}
var exported := ""
var shortcut: Button
var record: Button
var compare: Button
var trail: Button
var _latest: Button
var _copy: Button
var _graph := Control.new()
var _panel := PanelContainer.new()
var _picker := OptionButton.new()
var _span := OptionButton.new()
var _readout := Label.new()
var _note := Label.new()
var _detail := Label.new()
var _caption := Label.new()
var _serial := 0
var _child_serial := 0
var _points: Array = []
var _series: Array = []
var _identity := {}
var _packet := {}
var _selected := 0
var _show := false
var _left := false
var _minimised := false
var _next := 0
var _view := []

var _last_sample := -1
var _index := 0
var _retired := false

func mount(bench: Control) -> void:
	wb = bench
	recorder.mount(wb)
	name = "PlaytestRuns"
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	z_index = 43
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var layout: Node = wb.workspace_layout
	shortcut = layout._button(layout.quick_actions,"Runs",toggle,"Measure gameplay, compare paths and review Test play results.")
	shortcut.toggle_mode = true
	shortcut.focus_mode = FOCUS_NONE
	wb.actions.register_action("runs.show","Runs · Performance and paths","Compare test drives, frame pacing, travel and course results.",toggle)
	wb.actions.register_action("runs.record","Runs · Record or stop","Start a play measurement. Pause to finish.",record_or_stop)
	hide()
	resized.connect(_layout)

func _button(row: Control, text: String, fn: Callable, hint: String) -> Button:
	var b := Button.new()
	row.add_child(b)
	b.text = text
	b.tooltip_text = hint
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(fn)
	return b

func _label(column: Control, field: Label, tone: Color, lines: int = 1) -> void:
	column.add_child(field)
	field.add_theme_color_override("font_color",tone)
	field.clip_text = true
	field.max_lines_visible = lines
	field.mouse_filter = MOUSE_FILTER_PASS

func _build() -> void:
	if _panel.is_inside_tree(): return
	add_child(_panel)
	_panel.name = "Results"
	_panel.mouse_filter = MOUSE_FILTER_STOP
	_panel.theme = wb.theme
	_panel.add_theme_constant_override("separation",4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("0c1926f9")
	bg.border_color = Color("426175")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(5)
	bg.set_content_margin_all(9)
	_panel.add_theme_stylebox_override("panel",bg)
	var v := VBoxContainer.new()
	_panel.add_child(v)
	v.add_theme_constant_override("separation",5)
	var head := HBoxContainer.new()
	v.add_child(head)
	_label(head,_caption,MINT)
	_caption.size_flags_horizontal = SIZE_EXPAND_FILL
	_button(head,"⇄",func() -> void:
		_left = not _left
		_layout(),"Move to the other side")
	_button(head,"±",func() -> void:
		_minimised = not _minimised
		_refresh(),"Fold or expand charts")
	_button(head,"×",toggle,"Hide panel. Recording continues until pause or stop.")
	var capture := HBoxContainer.new()
	v.add_child(capture)
	record = _button(capture,"Record",record_or_stop,"Start now or arm until play. Pause ends the run.")
	record.size_flags_horizontal = SIZE_EXPAND_FILL
	capture.add_child(_span)
	_span.focus_mode = FOCUS_NONE
	_span.add_item("To pause",0)
	for seconds: int in [5,15,30,60]: _span.add_item("%d s" % seconds,seconds)
	trail = _button(capture,"Paths",queue_redraw,"Draw sampled pilot paths. Gold shows the pinned run.")
	trail.toggle_mode = true
	_graph.custom_minimum_size.y = 72
	_graph.draw.connect(_plot)
	_graph.tooltip_text = "Native Hz (mint), rendered FPS (blue) and physical steps/s (gold). Dashed line at 60. Wall rates, not scan-out."
	v.add_child(_graph)
	_label(v,_readout,PAPER,3)
	_readout.tooltip_text = "Native ticks and physics steps are separate counters. p95 and p99 use process frame gaps."
	var browse := HBoxContainer.new()
	v.add_child(browse)
	browse.add_child(_picker)
	_picker.size_flags_horizontal = SIZE_EXPAND_FILL
	_picker.clip_text = true
	_picker.fit_to_longest_item = false
	_picker.focus_mode = FOCUS_NONE
	_picker.item_selected.connect(_select)
	compare = _button(browse,"Pin A",pin,"Keep this run as the reference for later comparisons.")
	_copy = _button(browse,"Copy",copy,"Copy a short summary of selected results.")
	_latest = _button(browse,"Export",save,"Write a new JSON report with timing samples, path and splits. Copy the path.")
	_label(v,_detail,GOLD,3)
	_label(v,_note,DIM,2)
	_note.custom_minimum_size.y = 37
	_layout()

func _layout() -> void:
	if not _panel.is_inside_tree() or not visible: return
	var box := _panel.get_combined_minimum_size()
	var width := maxf(box.x,minf(WIDTH,size.x-16))
	_panel.size = Vector2(width,box.y)
	_panel.position = Vector2(8 if _left else maxf(0,size.x-width-8),8)
	queue_redraw()

func toggle() -> bool:
	_show = not _show
	if _show and wb.workspace_layout.canvas_only: wb.workspace_layout.toggle_canvas()
	sync_visibility()
	return true

func sync_visibility() -> void:
	visible = _show and not wb.workspace_layout.canvas_only
	shortcut.set_pressed_no_signal(visible)
	if visible:
		if not recorder.active: shortcut.text = "Runs"
		_build()
		_refresh()

func retire() -> void:
	if _retired: return
	_retired = true
	recorder.retire()
	if not _panel.get_parent():
		for item: Control in [_panel,_picker,_span,_readout,_note,_detail,_caption,_graph]: item.free()
	queue_free()

func record_or_stop() -> bool:
	if not visible:
		if _show: wb.workspace_layout.toggle_canvas()
		else: toggle()
	if recorder.active:
		recorder.stop("Stopped")
		_finish()
		return true
	return arm(float(_span.get_selected_id()))

func arm(seconds: float = 0) -> bool:
	if recorder.active or wb.applied.is_empty(): return false
	var doc: Dictionary = wb.applied
	var base := {"source":OS.get_environment("CYBERSAND_SOURCE_REVISION"),"runtime":wb._runtime_label,
		"device":wb._processor_label,"extent":doc.extent.duplicate(),"actors":doc.actors.size(),
		"pilot":wb.pilot_id(),"name":wb._name.text.left(60),"world":wb.host.last_uploaded_world_generation,
		"stage":wb.route.progress,"scope":wb.simulation_scope.mode,"camera":str(wb.host.current_view_size),
		"studio":wb.workspace_layout.preset,"course_size":doc.get("route_events",[]).size()}
	if not recorder.arm(seconds): return false
	_identity = base
	_points = []
	_series = []
	_last_sample = -1
	_next = 0
	shortcut.text = "● Runs"
	if visible: _refresh()
	return true

func track_step() -> void:
	if _points.size() >= MAX_PATH: return
	var session: Node = wb.host.physical_actor_session
	if not is_instance_valid(session) or session.tick < _last_sample+4 or _identity.get("world") != wb.host.last_uploaded_world_generation: return
	var pilot: int = wb.pilot_id()
	if pilot <= 0: return
	var at: Variant = wb.goal.accepted_root(pilot)
	if not at is Vector2: return
	_last_sample = session.tick
	_points.append([session.tick,pilot,at.x,at.y])

func poll() -> void:
	if _retired: return
	if visible and is_instance_valid(trail) and trail.button_pressed:
		var camera: Array = [wb.host.presentation_camera_origin(),wb.host.current_view_size]
		if _view != camera:
			_view = camera
			queue_redraw()
	if is_instance_valid(wb.test_play) and wb.test_play.result_serial != _child_serial:
		_child_serial = wb.test_play.result_serial
		_append({"child":true,"result":wb.test_play.last_result.duplicate(true)})
		if not visible: shortcut.text = "Runs ·"
	if not recorder.active: return
	recorder.sample()
	if recorder.serial != _serial:
		_finish()
		return
	var now := Time.get_ticks_usec()
	if now < _next: return
	_next = now + PERIOD
	if recorder.recording and not recorder.live.is_empty():
		_series.append([recorder.live.elapsed,recorder.live.native_hz,recorder.live.fps,recorder.live.actor_hz])
		if _series.size()>RECENT: _series.pop_front()
	if visible: _refresh()

func _finish() -> void:
	if recorder.serial == _serial: return
	_serial = recorder.serial
	shortcut.text = "Runs"
	var receipts := []
	if recorder.last.get("status")=="Complete" and _identity.get("world")==wb.host.last_uploaded_world_generation:
		for row: Dictionary in wb.route.receipts:
			if row.accepted and row.tick>recorder.last.context.get("first_step",-1): receipts.append({"label":row.label,"actor":row.actor,"tick":row.tick,"steps":row.steps})
	_append({"child":false,"scene":_identity,"result":recorder.last,"path":_points,"splits":receipts,"series":_series})
	_points = []
	_series = []

func _append(row: Dictionary) -> void:
	_index += 1
	row["number"] = _index
	history.push_front(row)
	if history.size()>LIMIT: history.pop_back()
	_select(0)

func _select(i: int) -> void:
	if i<0 or i>=history.size(): return
	_selected = i
	_packet = history[i]
	exported = ""
	if visible: _refresh()

func pin() -> void:
	if _packet.is_empty() or recorder.active: return
	pinned = {} if pinned.get("number")==_packet.number else _packet
	_refresh()

func _display(value: float, digits: int=1) -> String:
	return "—" if value<0 else String.num(value,digits)

func _summary(row: Dictionary) -> String:
	if row.get("child",false):
		var res: Dictionary = row.result
		var c: Dictionary = res.get("course",{})
		if not res.get("ok",false): return "Test play · no verified return"
		if c.is_empty(): return "Test play · %d steps  /  %.2f s simulated" % [res.get("ticks",0),res.get("seconds",0.0)]
		return "Test play · %d / %d stages  ·  %.2f s simulated\n%s" % [c.progress,c.total,c.seconds,c.reason]
	var r: Dictionary = row.get("result",{})
	if r.is_empty(): return "Record from play or arm before starting.\nReturned Test play results appear here too."
	return "%s Hz native    %s Hz actors    %s FPS\np95 %s  /  p99 %s ms    ·    %.2f s\nNative %s ms    ·    %s cells" % [
		_display(r.native_hz),_display(r.actor_hz),_display(r.fps),_display(r.p95_ms),_display(r.p99_ms),r.elapsed,
		_display(r.native_ms,2),_display(r.active_cells,0)]

func _change(r: Dictionary, prior: Dictionary, key: String) -> String:
	if r.get(key,-1)<0 or prior.get(key,-1)<0: return "—"
	return "%+.1f" % (float(r[key])-float(prior[key]))

func _comparison(row: Dictionary) -> String:
	if row.is_empty() or pinned.is_empty(): return ""
	if row.get("number")==pinned.number: return "A  #%d   ·   Pinned for comparison" % pinned.number
	if pinned.child != row.child: return "A  #%d   ·   Different result type" % pinned.number
	if row.child:
		if row.result.get("setup_sha256","") != pinned.result.get("setup_sha256",""): return "Different authored starts"
		if row.result.get("ok",false) and pinned.result.get("ok",false):
			if row.result.course.get("complete",false) and pinned.result.course.get("complete",false):
				return "vs #%d   %+.2f s to finish" % [pinned.number,row.result.course.seconds-pinned.result.course.seconds]
			return "vs #%d    %+.2f s simulated to return" % [pinned.number,row.result.seconds-pinned.result.seconds]
		return "Partial result"
	return "vs #%d   %s Hz    %s FPS    %s ms p95" % [pinned.number,_change(row.result,pinned.result,"native_hz"),
		_change(row.result,pinned.result,"fps"),_change(row.result,pinned.result,"p95_ms")]

func _refresh() -> void:
	if not visible: return
	var active: bool = recorder.active
	_caption.text = "●   REC" if recorder.recording else "○   PLAY TO START" if active else "PLAYTEST   /   RUNS"
	_caption.add_theme_color_override("font_color",GOLD if active else MINT)
	record.text = "Stop" if recorder.recording else "Cancel" if active else "Record"
	_span.disabled = active
	_picker.clear()
	for item: Dictionary in history:
		var value := "Test play" if item.child else "%s · %.1f s" % [item.scene.name.left(16),item.result.elapsed]
		_picker.add_item("#%d · %s" % [item.number,value])
	if history.is_empty(): _picker.add_item("No runs yet")
	_picker.select(_selected)
	_picker.disabled = active or history.is_empty()
	compare.disabled = _picker.disabled
	compare.text = "Unpin" if not pinned.is_empty() and pinned.get("number")==_packet.get("number") else "Pin A"
	_copy.disabled = _picker.disabled
	_latest.disabled = _picker.disabled
	var packet := {"result":recorder.live,"child":false} if active else _packet
	_readout.text = _summary(packet) if not active or recorder.recording else "Armed · press P to begin"
	_readout.tooltip_text = _readout.text+"\nNative ticks and physics steps are separate counters. p95 and p99 use process frame gaps."
	var extra := _comparison(packet)
	var note := "Pause ends a run. Pin A to compare. Recent six kept until exit."
	if not packet.is_empty() and not packet.result.is_empty():
		var r: Dictionary = packet.result
		if packet.child:
			var splits: Array = r.get("course",{}).get("splits",[])
			for i: int in range(maxi(0,splits.size()-2),splits.size()):
				extra += "\n%s   ·   %d steps" % [splits[i].label,splits[i].steps]
			note = "Fresh process · # %s · %s" % [str(r.get("pid","—")),str(r.get("setup_sha256","")).left(16)]
		else:
			note = "%s   ·   %s" % [r.status,r.get("reason","")]
			if not str(r.fallback).is_empty(): note += "  ·  Whole / "+str(r.fallback)
			if r.get("shared",false): note += "  ·  %d substeps" % r.rapier_steps
			if not active:
				note += "\n%s  /  %s  /  %s" % [packet.scene.studio,packet.scene.scope,str(packet.scene.extent)]
				if r.get("shared",false):
					extra += "\nStructures  ·  %s ms owner" % _display(r.owner_ms,2)
				if not packet.splits.is_empty():
					var last: Dictionary = packet.splits.back()
					extra += "\n%s   ·   %d steps" % [last.label,last.steps]
	_detail.text = extra.strip_edges()
	_detail.visible = not _minimised and not _detail.text.is_empty()
	_note.text = note if exported.is_empty() or active else "Path copied · "+exported
	_note.tooltip_text = _note.text
	_note.visible = not _minimised
	_graph.visible = not _minimised and not packet.get("child",false)
	_graph.queue_redraw()
	_layout.call_deferred()
	queue_redraw()

func copy() -> void:
	if _packet.is_empty(): return
	DisplayServer.clipboard_set(_summary(_packet)+"\n"+_comparison(_packet))
	_note.text = "Summary copied"

func save() -> bool:
	if _packet.is_empty(): return false
	var folder := ProjectSettings.globalize_path("user://playtest-runs")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return wb.refuse("Could not create playtest-runs.")
	var path := folder.path_join("run-%d-%d-%d.json" % [int(Time.get_unix_time_from_system()),OS.get_process_id(),Time.get_ticks_usec()])
	if FileAccess.file_exists(path): return wb.refuse("Run name already in use.")
	var out := FileAccess.open(path,FileAccess.WRITE)
	if out == null: return wb.refuse("Run export failed.")
	var data := JSON.stringify({"version":1,"run":_packet,"reference":pinned if _packet.number!=pinned.get("number") else {}},
		"",false,true).to_utf8_buffer()
	out.store_buffer(data)
	out.flush()
	var ok := out.get_error()==OK and out.get_length()==data.size()
	out.close()
	if not ok: return wb.refuse("Run export incomplete.")
	exported = path
	DisplayServer.clipboard_set(path)
	_refresh()
	return true

func _plot() -> void:
	var data: Array = _series if recorder.active else _packet.get("series",[])
	var area := _graph.size
	_graph.draw_rect(Rect2(Vector2.ZERO,area),Color("07111a"))
	var font := get_theme_default_font()
	var goal := floorf(area.y/4)
	for x: int in range(0,int(area.x),6):
		_graph.draw_line(Vector2(x,goal),Vector2(x+3,goal),Color("476477"))
	var tones := [MINT,SKY,GOLD]
	for k: int in 3:
		var previous := Vector2(-1,0)
		for i: int in data.size():
			var value := float(data[i][k+1])
			if value<0:
				previous.x = -1
				continue
			var pt := Vector2(i*area.x/maxi(12,data.size()-1),area.y*(1.0-minf(1,value/80.0)))
			if previous.x>=0: _graph.draw_line(previous,pt,tones[k],1.4,true)
			previous = pt
		_graph.draw_string(font,Vector2(7+k*91,area.y-5),["NATIVE","FPS","ACTORS"][k],HORIZONTAL_ALIGNMENT_LEFT,90,10,tones[k])
	_graph.draw_string(font,Vector2(area.x-18,goal-2),"60",HORIZONTAL_ALIGNMENT_LEFT,-1,10,DIM)

func _draw() -> void:
	if not is_instance_valid(trail) or not trail.button_pressed or wb.applied.is_empty(): return
	if not pinned.is_empty(): _path(pinned.get("scene",{}),pinned.get("path",[]),GOLD)
	if recorder.active: _path(_identity,_points,MINT)
	elif not _packet.is_empty() and _packet.get("number")!=pinned.get("number"):
		_path(_packet.get("scene",{}),_packet.get("path",[]),MINT)

func _path(meta: Dictionary, series: Array, color: Color) -> void:
	if series.is_empty() or meta.get("extent",[])!=wb.applied.extent: return
	var area: Rect2 = wb.host.view_content_rect()
	var cells: Vector2i = wb.host.current_view_size
	if not area.has_area() or cells.x <= 0 or cells.y <= 0: return
	var pixels := area.size/Vector2(cells)
	var origin: Vector2 = wb.host.presentation_camera_origin()
	var prior := Vector2.ZERO
	var previous := []
	for row: Array in series:
		var pos := area.position + (Vector2(row[2],row[3])-origin)*pixels
		if not previous.is_empty() and previous[1]==row[1] and row[0]-previous[0]<=6:
			if area.has_point(pos) and area.has_point(prior): draw_line(prior,pos,Color(color,0.78),2,true)
		elif area.has_point(pos):
			draw_circle(pos,3,color)
		previous = row
		prior = pos
	if area.has_point(prior): draw_arc(prior,5,0,TAU,16,color,2)
