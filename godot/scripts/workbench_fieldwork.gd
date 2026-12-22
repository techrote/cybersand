extends Control
## Material surveys share PAINT's one owner, one undo record and paused native
## readback. While running, watch the published tick only. No polling of cells.
const Setup = preload("res://scripts/workbench_setup.gd")
const Surveys = preload("res://scripts/workbench_surveys.gd")
const TEAL := Color("73f5dc")
const GOLD := Color("ffcb78")
const ACTIVE := Color("d7eafa")

var wb: Control
var current := 0
var rows := []
var results := {}
var trials := {}


var strip: HFlowContainer
var menu: OptionButton
var score: Label
var status: Label
var operate: Button
var observe: Button
var trial_button: Button
var duration: OptionButton
var editor: Window
var _row := {}
var _ticket := 0
var _token := 0
var _phase := ""
var _baseline := {}
var _paints := 0
var _last := -1
var _duration := 0
var _generation := -1
var _started := 0
var _gate_changed := 0
var _course_ticket := []

func mount(bench: Control) -> void:
	wb = bench
	name = "Fieldwork"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	z_index = 35
	wb.host.world_view.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wb.actions.register_action("fieldwork.toggle","Fieldwork · Material surveys",
		"Track changes inside a region of Play. Run a gate or watch your own experiment.",toggle)
	wb.actions.register_action("fieldwork.edit","Fieldwork · Design surveys…",
		"Make a target and optional gate from PAINT selections.",design)
	hide()
	set_process(false)

func _button(title: String, tip: String, action: Callable) -> Button:
	var button: Button = wb._button(strip,title,action)
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tip
	return button

func _build() -> void:
	if is_instance_valid(strip): return
	strip = wb._row(wb)
	strip.name = "SurveyShelf"
	score = Label.new()
	score.add_theme_color_override("font_color",TEAL)
	strip.add_child(score)
	menu = OptionButton.new()
	menu.focus_mode = Control.FOCUS_NONE
	menu.fit_to_longest_item = false
	menu.custom_minimum_size.x = 204
	menu.item_selected.connect(choose)
	strip.add_child(menu)
	_button("Locate","Frame both the amber edit and mint survey area.",locate)
	_button("›","Visit the next survey.",func() -> void: choose((current+1)%rows.size()))
	operate = _button("Open + run","",begin.bind(true))
	operate.add_theme_color_override("font_color",GOLD)
	observe = _button("Watch","Run without making an edit. Use this after opening a gate yourself.",begin.bind(false))
	duration = OptionButton.new()
	duration.focus_mode = Control.FOCUS_NONE
	for ticks: int in [60,180,360,720,0]:
		duration.add_item("≥ %dt"%ticks if ticks else "Until P",ticks)
	duration.select(1)
	duration.tooltip_text = "Pause for a count when the displayed tick reaches this interval. Press P to read sooner."
	strip.add_child(duration)
	if not wb.test_play.child:
		trial_button = _button("Try copy","Run the gate on a fresh Whole copy of this authored start. Return automatically and compare your last try. No edits come back.",try_copy)
		trial_button.add_theme_color_override("font_color",TEAL)

	_button("Edit…","Design a survey. Set your own target, gate and instructions.",design)
	_button("Hide","Dismiss the overlay and release auto-pause. Committed gate edits remain.",dismiss)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.custom_minimum_size.x = 280
	strip.add_child(status)
	wb.paint_editor.cells_operation_finished.connect(_edited)

func installed() -> void:
	dismiss()
	rows = wb.applied.get(Setup.SURVEYS,[]).duplicate(true)
	results.clear()
	trials.clear()
	current = 0
	_row = {}

func replace(proposed: Array, index: int) -> bool:
	if not _phase.is_empty() or not wb.host.paused or wb.busy() or not wb._editable_authored_world():
		return wb.refuse("Pause and finish the current survey or edit first.")
	var why: String = wb.goal.edit_guard()
	if not why.is_empty(): return wb.refuse(why)
	var candidate: Dictionary = wb.applied.duplicate()
	if proposed.is_empty(): candidate.erase(Setup.SURVEYS)
	else: candidate[Setup.SURVEYS] = proposed.duplicate(true)
	var reason := Setup.validate(candidate,false)
	if not reason.is_empty(): return wb.refuse(reason)
	if proposed.is_empty(): wb.applied.erase(Setup.SURVEYS)
	else: wb.applied[Setup.SURVEYS] = candidate[Setup.SURVEYS]
	var linked: bool = wb.applied.get(Setup.ROUTE_EVENTS,[]).any(func(r: Dictionary) -> bool: return r.action=="survey")
	installed()
	if linked: wb.route.installed()
	if not rows.is_empty():
		current = clampi(index,0,rows.size()-1)
		show_strip(false)
	wb.message = "Fieldwork updated. Save start to keep the survey list."
	return true

func design() -> bool:
	if not _phase.is_empty() or not wb.host.paused or wb.busy():
		return wb.refuse("Finish the trial and pause to edit surveys.")
	if not is_instance_valid(editor):
		editor = load("res://scripts/workbench_survey_editor.gd").new()
		editor.mount(wb,self)
	return editor.open()

func toggle() -> bool:
	if visible: return dismiss()
	return show_strip(true)

func dismiss() -> bool:
	_ticket += 1
	_phase = ""
	_baseline = {}
	_token = 0
	hide()
	set_process(false)
	if is_instance_valid(strip): strip.hide()
	return true

func show_strip(frame: bool = true) -> bool:
	if rows.is_empty(): return design()
	_build()
	strip.show()
	show()
	set_process(true)
	return choose(current,frame)

func _refresh() -> void:
	menu.clear()
	var completed := 0
	for i: int in rows.size():
		var cleared: bool = results.get(i,{}).get("passed",false) or trials.get(i,{}).get("passed",false)
		completed += int(cleared)
		menu.add_item(("✓ " if cleared else "") + str(rows[i].label))
		menu.get_popup().set_item_tooltip(i,rows[i].hint)
	score.text = "FIELD %d/%d" % [completed,rows.size()]
	menu.select(current)
	menu.tooltip_text = _row.hint
	operate.visible = not _row.gate.is_empty()
	operate.text = "Cut + run" if _row.ink==0 else ("Light + run" if _row.ink==Setup.FIRE else "Paint + run")
	var gate := Surveys.rect(_row.gate)
	operate.tooltip_text = "Set %d cells in the amber box to %s using PAINT, then start. Save an untouched start first." % [
		gate.get_area(),wb.host.material_name(_row.ink)]
	queue_redraw()

func choose(index: int, frame: bool = true) -> bool:
	_build()
	if not _phase.is_empty() or index<0 or index>=rows.size():
		menu.select(current)
		return wb.refuse("Finish this survey first.")
	current = index
	_row = rows[index]
	_refresh()
	if trials.has(index): _show_trial(trials[index])
	elif results.has(index): _report(results[index])
	else: _say(_row.hint)
	return locate() if frame else true

func focus_row(row: Dictionary) -> bool:
	var why: String = wb.camera_navigation.unavailable()
	if not why.is_empty(): return wb.refuse(why)
	var zone := Surveys.rect(row.region)
	if not zone.has_area(): return false
	var gate := Surveys.rect(row.gate)
	if gate.has_area(): zone = zone.merge(gate)
	wb.camera_navigation.remember_view()
	wb.set_camera(0)
	wb.wideworld.sync_position(zone.get_center().x)
	var width := maxi(600,maxi(zone.size.x+210,(zone.size.y+154)*2))
	var view := Vector2i(width,width/2)
	wb._set_view(Vector2(zone.get_center())-Vector2(view)*0.5-Vector2(0,36),view)
	return true

func locate() -> bool:
	return not _row.is_empty() and focus_row(_row)

func _say(message: String, tint: Color = ACTIVE) -> void:
	status.text = message
	status.tooltip_text = message+"\n"+_row.hint
	status.add_theme_color_override("font_color",tint)
	if wb.message != message: wb.message = message

func _fail(message: String) -> bool:
	_phase = ""
	_token = 0
	_say(message if not message.is_empty() else "Survey stopped. Check PAINT status.",GOLD)
	return false

func _enter(phase: String) -> void:
	_phase = phase
	_started = Time.get_ticks_msec()

func begin(use_gate: bool) -> bool:
	if not visible or _row.is_empty() or not _phase.is_empty(): return false
	if not wb.host.paused or wb.busy(): return _fail("Pause first. Wait for the current edit.")
	var why: String = wb.strata_play_edit_reason()
	if not why.is_empty(): return _fail(why)
	if not locate(): return false
	_ticket += 1
	_gate_changed = 0
	_course_ticket = wb.route.survey_ticket(_row)
	_duration = duration.get_selected_id()
	_generation = wb.host.last_uploaded_world_generation
	_baseline = {}
	_last = -1
	if use_gate:
		var gate := Surveys.rect(_row.gate)
		if not gate.has_area(): return _fail("This survey has no gate. Choose Watch.")
		var cells := PackedInt32Array()
		for y: int in range(gate.position.y,gate.end.y):
			for x: int in range(gate.position.x,gate.end.x):
				cells.append(x)
				cells.append(y)
				cells.append(_row.ink)
		_enter("gate")
		_token = 1000000000 + _ticket
		if not wb.paint_editor.commit_cells(cells,"Fieldwork · "+_row.label,_token):
			return _fail(wb.message)
		_say("Applying the amber edit…")
	else:
		_enter("start")
		_say("Reading Play…")
	return true

func _edited(token: int, receipt: Dictionary) -> void:
	if _phase != "gate" or token != _token: return
	_token = 0
	if receipt.get("status")!="completed" or not receipt.get("recorded",true) or receipt.get("generation")!=_generation:
		_fail(str(receipt.get("reason","Gate refused. Check PAINT history.")))
		return
	_gate_changed = int(receipt.changed)
	_enter("start")

func _receive(receipt: Dictionary, serial: int, first: bool) -> void:
	if serial != _ticket or _phase!="reading": return
	var sample := Surveys.count(_row,receipt)

	if not sample.ok:
		_fail(sample.error)
		return
	if first:
		_baseline = sample
		_paints = wb.paint_editor.completed_actions
		_enter("play")
		return
	if _paints != wb.paint_editor.completed_actions:
		_fail("Play was edited during this run. Take a new reading.")
		return
	var result := Surveys.compare(_row,_baseline,sample)
	if not result.ok:
		_fail(result.error)
		return
	result.merge({"label":_row.label,"material":_row.material,"region":_row.region,"from":_baseline.source,
		"to":sample.source,"gate_changed":_gate_changed})
	results[current] = result
	_phase = ""
	_refresh()
	_report(result)
	wb.route.survey_finished(_row,_course_ticket,result)
	_course_ticket = []
	if is_instance_valid(wb.navigator): wb.navigator._update()

func _report(r: Dictionary) -> void:
	_say("%s · %d → %d (%+d) · %dt" % ["Target met" if r.passed else "Below target",
		r.before,r.after,r.delta,r.steps],TEAL if r.passed else GOLD)

func _process(_dt: float) -> void:
	queue_redraw()
	menu.disabled = not _phase.is_empty()
	operate.disabled = menu.disabled or not wb.host.paused
	observe.disabled = operate.disabled
	duration.disabled = menu.disabled
	if is_instance_valid(trial_button): trial_button.disabled = operate.disabled or duration.get_selected_id()==0

	if _phase.is_empty(): return
	if wb.host.last_uploaded_world_generation != _generation or wb.host.simulation_worker.has_failed():
		_fail("Play changed or stopped. Start a new survey.")
		return
	if _phase=="running":
		var elapsed := int(wb.host.latest_snapshot.tick_index)-int(_baseline.tick)
		if not wb.host.paused:
			if _duration<=0 or elapsed<_duration:
				if elapsed/12 != _last:
					_last = elapsed/12
					_say("From %d · %dt · P to read now" % [_baseline.count,elapsed])
				return
			if not wb.toggle_pause(): return
		_enter("end")
	if not wb.host.paused:
		_fail("Pause to take survey readings.")
		return
	if Time.get_ticks_msec()-_started>15000:
		_fail("Reading timed out. Check the World and PAINT.")
		return
	if _phase in ["gate","reading"] or wb.busy(): return
	var state: Dictionary = wb.paint_editor.art_context_state()
	if state.busy or not state.paused or state.source.tick!=wb.host.latest_snapshot.tick_index: return
	if not wb.host.latest_snapshot.paused or not wb.host.simulation_worker.paint_state().get("paused",false): return
	if _phase=="play":
		if state.source!=_baseline.source:
			_fail("Play changed before starting. Try again.")
		elif wb.toggle_pause(): _enter("running")
		else: _fail(wb.message)
		return
	var first := _phase=="start"
	_enter("reading")
	var request: Dictionary = wb.paint_editor.art_context_capture(Surveys.rect(_row.region),_receive.bind(_ticket,first))
	if not request.ok: _fail(request.error)

func _draw() -> void:
	if _row.is_empty(): return
	var area: Rect2 = wb.host.view_content_rect()
	var cells: Vector2i = wb.host.current_view_size
	if not area.has_area() or cells.x<=0 or cells.y<=0: return
	var unit := area.size/Vector2(cells)
	var font := get_theme_default_font()
	for key: String in ["region","gate"]:
		var zone := Surveys.rect(_row[key])
		if not zone.has_area(): continue
		var box := Rect2(area.position+(Vector2(zone.position)-wb.host.presentation_camera_origin())*unit,Vector2(zone.size)*unit)
		if not area.intersects(box): continue
		var tint := TEAL if key=="region" else GOLD
		var crop := box.intersection(area)
		draw_rect(crop,Color(tint,0.035 if key=="region" else 0.18))
		draw_rect(crop,Color(tint,0.76),false,1.5)
		if key=="gate": continue
		var caption := "%s  ·  %+d cells" % [wb.host.material_name(_row.material),_row.change]
		var w := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+20
		var point := Vector2(clampf(crop.position.x,area.position.x,maxf(area.position.x,area.end.x-w)),
			maxf(crop.position.y-25,area.position.y) if not _row.gate.is_empty() and _row.gate[1]>=zone.end.y else minf(crop.end.y+3,area.end.y-24))
		draw_rect(Rect2(point,Vector2(w,22)),Color("0c1821ed"))
		draw_string(font,point+Vector2(9,16),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14,tint)

func district(index: int) -> void:
	if not visible or not _phase.is_empty(): return
	for i: int in rows.size():
		var middle := Surveys.rect(rows[i].region).get_center()
		if middle.x/1024==index:
			choose(i,false)
			return
	_say("No survey here. Pilot a vehicle or select a survey to travel.")

func try_copy() -> bool:
	if not visible or _row.is_empty() or not _phase.is_empty(): return false
	if not locate(): return false
	if not wb.test_play.try_survey(current,duration.get_selected_id()): return false
	_say("Testing a copy of this start · Whole · the editor stays here.")
	return true

func prepare_trial(index: int, ticks: int) -> bool:
	if not wb.test_play.child or index<0 or index>=rows.size(): return false
	current = index
	if not show_strip(true): return false
	duration.select(duration.get_item_index(ticks))
	return true

# Only bounded full-interval counts cross the test boundary. Recompute the
# verdict from the staged row. No child-supplied edits or labels cross back.
func validate_return(value: Variant, index: int, target: Dictionary, ticks: int, ack: Dictionary) -> Dictionary:
	if index<0 or index>=rows.size() or rows[index]!=target or not value is Dictionary: return {}
	var area := Surveys.rect(target.region).get_area()
	if not Setup._integer(value.get("before"),0,area) or not Setup._integer(value.get("after"),0,area) \
			or not Setup._integer(value.get("steps"),ticks,2147483647) or value.steps!=ack.get("tick") \
			or not Setup.valid_finish_region(value.get("region"),Setup.extent_of(wb.applied)) \
			or Surveys.rect(value.region)!=Surveys.rect(target.region) or value.get("material")!=target.material: return {}
	for key: String in ["from","to"]:
		var source: Variant = value.get(key)
		if not source is Dictionary or source.get("generation")!=ack.get("generation") \
				or source.get("tick")!=(0 if key=="from" else value.steps): return {}
	var delta := int(value.after)-int(value.before)
	return {"before":int(value.before),"after":int(value.after),"delta":delta,"steps":int(value.steps),
		"duration":ticks,"passed":delta>=target.change if target.change>0 else delta<=target.change}

func receive_trial(index: int, trial: Dictionary) -> void:
	var prior: Dictionary = trials.get(index,{})
	if prior.get("duration")==trial.duration:
		trial.previous = prior.delta
		trial.previous_ticks = prior.steps
	trials[index] = trial
	if visible and current==index:
		_refresh()
		_show_trial(trial)

func _show_trial(r: Dictionary) -> void:
	var comparison := " · prior %+d / %dt" % [r.previous,r.previous_ticks] if r.has("previous") else ""
	_say("Copy %s · %d → %d (%+d) / %dt%s" % ["met" if r.passed else "short",
		r.before,r.after,r.delta,r.steps,comparison],TEAL if r.passed else GOLD)

func trial_stopped() -> void:
	if visible: _say("Copy stopped early. No fresh count. The editor is unchanged.",GOLD)
