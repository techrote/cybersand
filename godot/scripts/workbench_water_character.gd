extends RefCounted
## Water Lab · Character. A named law, a blend with a second one, five directions and
## distance detail, over the same options the other tabs edit one by one. The page asks;
## only native's answer says what runs. Preview changes the running World and can be put
## back exactly. Apply keeps the change. Nothing is staged or stored before that.
const Laws = preload("res://scripts/workbench_water_laws.gd")
const Tiers = preload("res://scripts/workbench_wave_tiers_overlay.gd")
const DIRECTIONS := [
	["life","Waves",-100,"calm","lively","How long waves travel: damping, smoothing and how hard a slope pulls."],
	["flow","Flow",-100,"sedate","rushing","How much Water a pool feeds to a brink or a drain."],
	["spray","Spray",-100,"one sheet","thrown apart","How much falling Water is thrown, and how far. Needs ballistic release."],
	["glug","Glug",-100,"smooth jet","packets","Narrow drains: one jet, or separate packets. Needs ballistic release."],
	["rest","Rest",0,"never","early","Ripples too small to see may end, so old pools stop costing time."],
]
const DETAIL := ["workbench_wave_lod","workbench_wave_lod_near","workbench_wave_lod_far","workbench_wave_lod_crumb","workbench_wave_lod_crumb_limit"]
const LOSS := 8 # units: a film or drop of up to 3% of a cell
const AMBER := "ffc266"
const GREEN := "a9e5cc"
var host: Control
var wb: Control
var page: Control
var profile := OptionButton.new()
var second := OptionButton.new()
var blend := HSlider.new()
var sliders: Dictionary = {}
var ramp := SpinBox.new()
var preview := CheckButton.new()
var apply_button := Button.new()
var detail := CheckButton.new()
var near := SpinBox.new()
var far := SpinBox.new()
var lossy := CheckButton.new()
var limit := SpinBox.new()
var show_tiers := CheckButton.new()
var changed := RichTextLabel.new()
var state_line := Label.new()
var detail_line := Label.new()
var notice := Label.new()
var _numbers: Dictionary = {}
var _tiers: Control
var _running: Dictionary = {}   # the law native reports, with Ballistic Water beside it
var _custom: Dictionary = {}    # what "As it runs" stood for when the page last followed the World
var _seen := ""                 # the running law the page was last set to
var _touched := false
var _before: Dictionary = {}    # what Preview puts back
var _generation := -1
var _asked := 0                 # the request whose receipt is awaited
var _asked_law: Dictionary = {}
var _asked_why := ""
var _due := false
var _base: Dictionary = {}      # the first law alone, without distance detail
var _wanted: Dictionary = {}
var _wanted_stale := true
var _refusal := ""

func build(owner: Control, workbench: Control, row_factory: Callable, body: Control) -> void:
	host = owner
	wb = workbench
	page = body
	var row: Control = row_factory.call(body)
	_say(row,"Water")
	profile.name = "Profile"
	profile.add_item("As it runs")
	profile.set_item_metadata(0,Laws.RUNNING)
	for entry: Array in Laws.PROFILES: _offer(profile,entry)
	second.name = "Second"
	second.add_item("no second")
	second.set_item_metadata(0,"")
	for entry: Array in Laws.PROFILES: if not str(entry[0]).begins_with("stage:"): _offer(second,entry)
	for picker: OptionButton in [profile,second]:
		picker.fit_to_longest_item = false
		picker.clip_text = true
		picker.custom_minimum_size.x = 196
		picker.item_selected.connect(func(_i: int) -> void: _touch())
	profile.tooltip_text = "The law to start from. The directions below move away from it."
	second.tooltip_text = "A second law to blend towards."
	row.add_child(profile)
	_say(row,"blend")
	_slide(row,blend,0,100,120)
	_numbers["blend"] = _say(row,"0%")
	row.add_child(second)
	_say(row,"over")
	_spin(row,ramp,0,3600,10,60,"ticks")
	ramp.tooltip_text = "Ticks of the World to change over. A paused World waits; one Step moves one tick. 0 changes at once."
	preview.text = "Preview"
	preview.tooltip_text = "The running World follows this page while it is on. Off puts the earlier law back exactly. Water that has moved stays where it is."
	preview.toggled.connect(_set_preview)
	row.add_child(preview)
	apply_button.text = "Apply"
	apply_button.pressed.connect(func() -> void:
		wb._commit_field(apply_button.get_viewport())
		keep())
	row.add_child(apply_button)
	for control: Control in [preview,apply_button]: control.focus_mode = Control.FOCUS_NONE
	row = row_factory.call(body)
	for d: Array in DIRECTIONS:
		var group := HBoxContainer.new()
		group.tooltip_text = "%s\n%s … %s. 0 is the law above, unchanged." % [d[5],d[3],d[4]]
		row.add_child(group)
		_say(group,d[1]).tooltip_text = group.tooltip_text
		var slider := HSlider.new()
		_slide(group,slider,d[2],100,118)
		slider.tooltip_text = group.tooltip_text
		sliders[d[0]] = slider
		_numbers[d[0]] = _say(group,"0")
		_numbers[d[0]].custom_minimum_size.x = 34
	changed.bbcode_enabled = true
	changed.fit_content = true
	changed.custom_minimum_size.y = 22
	changed.tooltip_text = "What this page moves, from the first law to the one asked for. Amber is not running yet."
	body.add_child(changed)
	row = row_factory.call(body)
	detail.text = "Distance detail"
	detail.tooltip_text = "Distant Water runs slower. Near the view, near actors and where anything happens it keeps full speed. Off is full speed everywhere."
	detail.toggled.connect(func(_on: bool) -> void: _touch())
	row.add_child(detail)
	_say(row,"full speed to")
	_spin(row,near,0,65536,64,768,"cells")
	_say(row,"slowest from")
	_spin(row,far,0,65536,64,2048,"cells")
	lossy.text = "May lose drops"
	lossy.tooltip_text = "Far Water only: a loose drop or film of up to %d of a cell's 255 units may vanish, never more in all than the limit. Off loses nothing." % LOSS
	lossy.toggled.connect(func(_on: bool) -> void: _touch())
	row.add_child(lossy)
	_spin(row,limit,0.01,10.0,0.01,0.1,"%")
	limit.tooltip_text = "The most that may ever be lost, as a share of all the Water in this World."
	show_tiers.text = "Map"
	show_tiers.tooltip_text = "A small map of the whole World by law: green near, amber coarse, violet far, white the view. Water asleep has no colour."
	row.add_child(show_tiers)
	for toggle: CheckButton in [detail,lossy,show_tiers]: toggle.focus_mode = Control.FOCUS_NONE
	for line: Label in [detail_line,state_line,notice]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(line)
	if not Laws.available(): _block("This runtime has no live Water laws. Rebuild the source-matched library.")

func _offer(picker: OptionButton, entry: Array) -> void:
	picker.add_item(str(entry[1]))
	picker.set_item_metadata(picker.item_count-1,entry[0])
	picker.set_item_tooltip(picker.item_count-1,str(entry[2]))

func _say(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	return label

func _slide(parent: Control, slider: HSlider, low: int, high: int, width: int) -> void:
	slider.min_value = low
	slider.max_value = high
	slider.step = 1
	slider.value = 0
	slider.custom_minimum_size = Vector2(width,24)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(_value: float) -> void: _touch())
	parent.add_child(slider)

func _spin(parent: Control, field: SpinBox, low: float, high: float, step: float, value: float, suffix: String) -> void:
	field.min_value = low
	field.max_value = high
	field.step = step
	field.value = value
	field.suffix = suffix
	field.custom_minimum_size.x = 104
	if field != ramp: field.value_changed.connect(func(_value: float) -> void: _touch())
	parent.add_child(field)

func _block(reason: String) -> void:
	notice.text = reason
	for control: Control in [profile,second,preview,apply_button,detail,lossy,show_tiers]: control.set("disabled",true)

func _touch() -> void:
	_touched = true
	_wanted_stale = true
	_refusal = ""
	if preview.button_pressed: _due = true
	_describe()

func _id(picker: OptionButton) -> String: return str(picker.get_selected_metadata()) if picker.selected >= 0 else ""

func character() -> Dictionary:
	var result := {}
	for name: String in sliders: result[name] = int(sliders[name].value)
	return result

# The law this page asks for. {} when the profile is another Water law.
func wanted() -> Dictionary:
	if not _wanted_stale: return _wanted
	_wanted_stale = false
	_wanted = {}
	_base = Laws.without_detail(Laws.law(_id(profile),_custom))
	if _base.is_empty(): return _wanted
	var base := _base
	if int(blend.value) > 0 and not _id(second).is_empty():
		var other := Laws.law(_id(second),_custom)
		if not other.is_empty(): base = Laws.blended(base,Laws.without_detail(other),int(blend.value)*10)
	_wanted = Laws.shaped(base,character())
	if detail.button_pressed:
		_wanted = Laws.changed(_wanted,{"workbench_wave_lod":1,"workbench_wave_lod_near":int(near.value),
			"workbench_wave_lod_far":maxi(int(far.value),int(near.value)),
			"workbench_wave_lod_crumb":LOSS if lossy.button_pressed else 0,"workbench_wave_lod_crumb_limit":roundi(limit.value*10000.0)})
	return _wanted

# Set the page to what runs, without asking for anything.
func follow(law: Dictionary) -> void:
	_custom = law.duplicate()
	_seen = JSON.stringify(law)
	_touched = false
	_wanted_stale = true
	var plain := Laws.without_detail(law)
	var found := 0
	for i: int in range(1,profile.item_count):
		var id := str(profile.get_item_metadata(i))
		if id.begins_with("preset:") or id.begins_with("stage:"): continue
		var known := Laws.law(id,law)
		if Laws.rebuild_reason(known,law).is_empty() and Laws.differences(known,plain).is_empty():
			found = i
			break
	profile.select(found)
	second.select(0)
	blend.set_value_no_signal(0)
	for slider: HSlider in sliders.values(): slider.set_value_no_signal(0)
	detail.set_pressed_no_signal(int(law.get("workbench_wave_lod",0)) != 0)
	if detail.button_pressed:
		near.set_value_no_signal(int(law.get("workbench_wave_lod_near",768)))
		far.set_value_no_signal(int(law.get("workbench_wave_lod_far",2048)))
		lossy.set_pressed_no_signal(int(law.get("workbench_wave_lod_crumb",0)) > 0)
		limit.set_value_no_signal(int(law.get("workbench_wave_lod_crumb_limit",1000))/10000.0)
	_describe()

func shows_tiers() -> bool: return show_tiers.button_pressed and detail.button_pressed

func _ask(law: Dictionary, ticks: int, why: String) -> bool:
	var id := int(host.request_wave_law(law,ticks))
	if id == 0:
		_refusal = "The World is busy with another change. Try again."
		return false
	_asked = id
	_asked_law = law.duplicate()
	_asked_why = why
	_refusal = ""
	return true

func _set_preview(on: bool) -> void:
	if on:
		if _running.is_empty() or not Laws.rebuild_reason(wanted(),_running).is_empty() or not int(host.wave_law_state().wave.get("ramp",{}).get("left",0)) == 0:
			preview.set_pressed_no_signal(false)
			_refusal = "Preview needs a running Wave World, no ramp under way and a law it can reach without a rebuild."
		else:
			_before = _running.duplicate()
			_due = true
	elif not _before.is_empty(): put_back()
	_describe()

# The exact law from before the preview, at once.
func put_back() -> bool:
	_due = false
	preview.set_pressed_no_signal(false)
	return _ask(_before,0,"put back")

# Keep what the page asks for, in this session: live where the World can change, by the
# ordinary rebuild where it cannot.
func keep() -> bool:
	var law := wanted()
	var id := _id(profile)
	var reason := Laws.rebuild_reason(law,_running)
	if not reason.is_empty():
		if preview.button_pressed: put_back()
		if law.is_empty():
			if not id.begins_with("stage:") or not wb.water_spray.stage_water_profile(int(id.trim_prefix("stage:"))): return false
		else:
			if not wb.water_spray._option_on("workbench_wave_flow"): wb.water_spray._wave.button_pressed = true
			_stage(law)
		_touched = false
		return wb.water_spray._apply_wave()
	return _ask(law,0 if preview.button_pressed and not _due and _asked == 0 and Laws.differences(law,_running).is_empty() else int(ramp.value),"keep")

func _stage(law: Dictionary) -> void:
	for key: String in host.WAVE_SPOKEN+host.WAVE_SPILL_SPOKEN+["workbench_wave_hybrid_slot","workbench_wave_hybrid_compress_deep"]:
		host.workbench_water_options.erase(key)
	host.workbench_water_options.merge(law,true)
	wb.water_spray.show_staged()

func poll() -> void:
	if host == null or page == null or not Laws.available(): return
	if not page.is_visible_in_tree() and _asked == 0 and not _due and not shows_tiers(): return
	var state: Dictionary = host.wave_law_state()
	var wave: Dictionary = state.wave
	var generation := int(wave.get("session_generation",-1))
	_running = {}
	if wave.get("law") is Dictionary:
		_running = wave.law.duplicate()
		_running["workbench_ballistic"] = bool(wave.get("construction_options",{}).get("workbench_ballistic",false))
	if generation != _generation:
		# Another World: nothing of the old one is left to put back or to wait for.
		_generation = generation
		_asked = 0
		_due = false
		_before = {}
		preview.set_pressed_no_signal(false)
		_touched = false
		_seen = ""
	if _asked > 0 and int(state.receipt.get("request_id",0)) == _asked:
		var accepted := bool(state.receipt.get("accepted",false))
		_asked = 0
		if not accepted:
			_refusal = str(state.receipt.get("refusal","refused"))
			if _asked_why == "keep" or _asked_why == "preview": _due = false
		elif _asked_why == "keep":
			host.adopt_wave_law(_asked_law)
			wb.water_spray.show_staged()
			preview.set_pressed_no_signal(false)
			_before = {}
			_due = false
			_touched = false
		elif _asked_why == "put back":
			_before = {} # The page keeps what it asked for, so Preview can be tried again.
	elif _due and _asked == 0 and preview.button_pressed:
		_due = false
		if Laws.rebuild_reason(wanted(),_running).is_empty(): _ask(wanted(),int(ramp.value),"preview")
	var left := int(wave.get("ramp",{}).get("left",0))
	if not _touched and not preview.button_pressed and _asked == 0 and left == 0 and not _running.is_empty() and JSON.stringify(_running) != _seen:
		follow(_running)
	_overlay(state)
	if page.is_visible_in_tree(): _describe()

func _overlay(state: Dictionary) -> void:
	if not shows_tiers():
		if is_instance_valid(_tiers): _tiers.hide()
		return
	if not is_instance_valid(_tiers):
		_tiers = Tiers.new()
		host.get_node("Layout/World").add_child(_tiers)
	_tiers.present(state.tiers,int(state.wave.get("detail",{}).get("chunk_size",0)),host.world_extent,host.camera_origin,host.current_view_size,host.view_content_rect())

func _describe() -> void:
	if not Laws.available(): return
	_numbers.blend.text = "%d%%" % int(blend.value)
	blend.editable = second.selected > 0
	for name: String in sliders:
		var value := int(sliders[name].value)
		_numbers[name].text = ("+%d" if value > 0 else "%d") % value
	var law := wanted()
	var wave: Dictionary = host.wave_law_state().wave
	var reason := Laws.rebuild_reason(law,_running)
	var other := law.is_empty()
	for slider: HSlider in sliders.values(): slider.editable = not other
	second.disabled = other
	detail.disabled = other
	for field: SpinBox in [near,far]: field.editable = detail.button_pressed
	lossy.disabled = not detail.button_pressed
	limit.editable = detail.button_pressed and lossy.button_pressed
	show_tiers.disabled = not detail.button_pressed
	preview.disabled = not reason.is_empty() and not preview.button_pressed
	apply_button.text = "Apply" if reason.is_empty() else "Rebuild"
	apply_button.disabled = other and not _id(profile).begins_with("stage:")
	apply_button.tooltip_text = "Keep this law for the session. Water and waves go on." if reason.is_empty() \
		else "Needs a rebuilt World (%s). Cells and actors stay; waves start from rest." % reason
	# What the page moves, and whether it runs yet.
	var parts: PackedStringArray = []
	for key: String in Laws.differences(_base,law) if not other else []:
		if key in DETAIL: continue
		var runs: bool = _running.get(key,Laws.UNSAID.get(key)) == law.get(key,Laws.UNSAID.get(key))
		parts.append("[color=#%s]%s %s → %s[/color]" % [GREEN if runs else AMBER,Laws.short(key),_value(_base,key),_value(law,key)])
	var waiting := Laws.differences(law,_running).size() if not other else 0
	changed.text = " · ".join(parts) if not parts.is_empty() else ("Another Water law: its own settings are on the other tabs." if other else "No parameter moved from %s." % profile.get_item_text(maxi(profile.selected,0)))
	var left := int(wave.get("ramp",{}).get("left",0))
	var running := "another Water law" if _running.is_empty() else ("as asked" if waiting == 0 and not other else "%d values differ from what is asked" % waiting if not other else "Wave")
	if left > 0: running = "changing, %d ticks left" % left
	elif _asked > 0: running = "asked, not answered yet"
	state_line.text = "Running: %s%s · %.2f ms a tick · workers %d set, %d took part" % [running," · PREVIEW, not kept" if preview.button_pressed else "",
		float(wave.get("native_tick_ms",0.0)),int(wave.get("workers_requested",0)),int(wave.get("workers_observed",0))]
	if int(law.get("workbench_wave_rest_ripple",0)) > 0: state_line.text += " · %d chunks hushed" % int(wave.get("hushed_chunks",0))
	var tiers: Dictionary = wave.get("detail",{})
	detail_line.visible = bool(tiers.get("enabled",false))
	if detail_line.visible: detail_line.text = "Distant Water runs slower: %d chunks near, %d coarse, %d far · Water lost %s of at most %s units (255 = one cell)" % [
		int(tiers.near),int(tiers.coarse),int(tiers.far),_grouped(int(tiers.lost_units)),_grouped(_allowance(wave))]
	var ramp_refusal := str(wave.get("ramp",{}).get("refusal",""))
	notice.text = ("Refused: "+_refusal) if not _refusal.is_empty() else ("The change stopped: "+ramp_refusal if not ramp_refusal.is_empty() else "")
	notice.visible = not notice.text.is_empty()
	notice.modulate = Color("#"+AMBER)

func _value(law: Dictionary, key: String) -> String:
	var value: Variant = law.get(key,Laws.UNSAID.get(key))
	return "–" if value == null else ("on" if value else "off") if value is bool else str(value)

# What the limit comes to in units, out of all the Water this World has.
func _allowance(wave: Dictionary) -> int:
	if int(wave.get("parameters",{}).get("lod_crumb",0)) == 0: return 0
	return int(float(str(wave.get("water_quantity","0")))*int(wave.parameters.lod_crumb_limit)/1000000.0)

func _grouped(value: int) -> String:
	var text := str(value)
	for at: int in range(text.length()-3,0,-3): text = text.insert(at," ")
	return text
