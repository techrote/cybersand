extends Window

const Policy = preload("res://scripts/workbench_lab_window_policy.gd")
const Settings = preload("res://scripts/cableworks_settings.gd")
const Library = preload("res://scripts/cableworks_presets.gd")
# Labels, control increments and physical meaning. The motor owns the bounds.
const LINE := {
	"reach":["Reach · cells",1.0,"Range for a new catch. Shortening it keeps a live hold."],
	"reel":["Reel · cells/s",1.0,"Rate of take-up and payout."],
	"pump":["Pump · cells/s²",1.0,"A/D acceleration along a taut swing. Zero gives jet-only Sidejet."],
	"stiffness":["Stiffness · 1/s",0.5,"How hard extra line length pulls back."],
	"damping":["Damping ×",0.01,"How much separation speed contributes to pull."],
	"response":["Response · 1/s",1.0,"Higher values build tension more quickly."],
	"cast":["Miss lock · s",0.001,"Wait after a missed cast."],
	"rehook":["Rehook · s",0.001,"Wait after releasing an anchor."],
	"buffer":["Buffer · s",0.001,"Remember a fresh cast during lockout. Release clears it."],
	"assist":["Assist · °",0.5,"On a miss, look for a nearby catch within this angle. Zero disables it."],
	"unwrap":["Unwrap · s",0.001,"Hold a clear corner briefly to stop line flicker."],
	"lead":["Camera lead ×",0.05,"Preview travel in Follow view. Zero keeps the pilot centred."],
	"winch":["Pull · cells/s²",10.0,"Maximum acceleration from line tension."]}
const RIDE := {
	"brake":["Brake · cells/s²",10.0,"Maximum braking on a support while S is held."],
	"traction":["Traction · 0–1",0.01,"Counter line pull along the deck while braced. Zero allows more slip."],
	"jet":["Jet · cells/s",1.0,"Velocity change per lateral burst. Always screen-relative."],
	"reserve":["Reserve · shots",1.0,"Capacity shared by both directions. Bank changes do not refill it."],
	"recharge":["Recharge · shots/s",0.05,"Sidejet recharges outside burst lock. Trihex needs purchase."],
	"leap":["Leap · cells/s",1.0,"Initial launch from two feet."],
	"boost":["Boost · cells/s",1.0,"Speed change delivered over a powered burst."],
	"burn":["Burn · s",0.001,"Duration of the boost. A shorter burn delivers it faster."],
	"gyro":["Gyro ×",0.05,"Attitude correction. Zero disables assistance."],
	"twist":["Twist ×",0.01,"Rotation from directional bursts."],
	"aggression":["Scrabble ×",0.05,"How strongly the feet react to a snag."],
	"seek":["Seek · s",0.01,"Time to search for purchase after pressing S."],
	"grab":["Grip ×",0.05,"Grip authority of the selected claw."]}
const COMMANDS := {KEY_SPACE:"Cast",KEY_SHIFT:"Release",KEY_C:"Release",KEY_X:"Reel in",KEY_Z:"Pay out",
	KEY_Q:"Jet / twist left",KEY_E:"Jet / twist right",KEY_M:"Use tool",KEY_T:"Cycle tool",KEY_Y:"Swap A/B",
	KEY_O:"Brace shape",KEY_1:"Pure",KEY_2:"Sidejet",KEY_3:"Hauler"}
const PURPOSE := {
	"Free":"Fast take-up, responsive line, exact aim.",
	"Physical":"Weightier 9d5e43b motor values with current geometry.",
	"Catch assist":"6° catch cone and 0.13 s buffer. Set Assist to zero for exact aim.",
	"Tight turns":"76-cell reach and fast reel under low ceilings. Rehook immediately.",
	"Steady lift":"Slower take-up, more damping and stronger deck braking.",
	"Roll":"Lower kicks, less gyro and stronger twists around a planted claw.",
	"Blended":"Combine A/D swing pump with lateral jets.",
	"Jet only":"No swing pump. Aim short 32 cells/s bursts left or right.",
	"Overdrive":"No swing pump. 75 cells/s bursts and faster recharge."}

var strip: Control
var profiles: OptionButton
var fields := {}
var keys := {}
var library := Library.new()
var _waiting: Key = KEY_NONE
var _hint: Label
var _boost: Button
var _punch: Button
var _profile := ""
var _impacts: Control
var _log: TextEdit
var _tabs: TabContainer
var _choices: OptionButton
var _load_button: Button
var _release_hint: Label
var _name: LineEdit
var _with_keys: CheckBox
var _left: Button
var _right: Button
var _copy: Button
var _rename: Button
var _delete: Button
var _description: Label
var _quick: CheckBox
var _latch: CheckBox
var _original := {}
var _old_input := {}
var _confirm := ""
var _labels := {}

func mount(controls: Control) -> void:
	strip = controls
	hide()
	name = "CableworksTuning"
	title = "Cableworks · locomotion lab"
	exclusive = true
	transient = true
	Policy.configure(self,controls.get_window(),Vector2i(814,432),Vector2i(596,360))
	controls.add_child(self)
	close_requested.connect(hide)
	window_input.connect(_capture_key)
	var surface := PanelContainer.new()
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side: String in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,10)
	surface.add_child(margin)
	var scroll := ScrollContainer.new()
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	profiles = OptionButton.new()
	for label: String in controls.TITLES: profiles.add_item(label)
	profiles.item_selected.connect(_select)
	header.add_child(profiles)
	_left = strip.wb._button(header,"A",_activate.bind(false))
	_right = strip.wb._button(header,"B",_activate.bind(true))
	for bank in [_left,_right]:
		bank.toggle_mode = true
		bank.clip_text = true
		bank.custom_minimum_size.x = 100
		bank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_copy = strip.wb._button(header,"Copy",_fork)
	_copy.tooltip_text = "Copy this ride to the other bank. Other rides keep their tuning."
	strip.wb._button(header,"Revert",_revert).tooltip_text = "Undo edits to the current ride and bank since opening, loading or saving."
	strip.wb._button(header,"Done",hide)
	var row := HBoxContainer.new()
	column.add_child(row)
	_choices = OptionButton.new()
	_choices.fit_to_longest_item = false
	_choices.clip_text = true
	_choices.custom_minimum_size.x = 142
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.item_selected.connect(_choose)
	row.add_child(_choices)
	_load_button = strip.wb._button(row,"Load",_load_choice)
	_with_keys = CheckBox.new()
	_with_keys.text = "Load keys"
	_with_keys.tooltip_text = "Also restore the saved pilot keys, latch and quick-slot preferences for every ride."
	row.add_child(_with_keys)
	_name = LineEdit.new()
	_name.placeholder_text = "Preset name"
	_name.max_length = Library.NAME_LENGTH
	_name.custom_minimum_size.x = 135
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(func(_text): _confirm = "")
	row.add_child(_name)
	strip.wb._button(row,"Save",_save).tooltip_text = "Save the selected ride with the current keys. Loading keys is optional."
	_rename = strip.wb._button(row,"Rename",_rename_choice)
	_delete = strip.wb._button(row,"Delete",_delete_choice)
	_hint = _label(column,"")
	_hint.clip_text = true
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_tabs)
	var handling := _tab("Handling")
	var grid := _grid_for(handling)
	for key: String in LINE: _field(grid,key,LINE[key])
	for key: String in RIDE: _field(grid,key,RIDE[key])
	var compare := HBoxContainer.new()
	handling.add_child(compare)
	_punch = strip.wb._button(compare,"Jet 32",_set_jet.bind(32.0))
	_boost = strip.wb._button(compare,"Jet 75",_set_jet.bind(75.0))
	for button in [_punch,_boost]:
		button.tooltip_text = "Change only burst speed in cells/s. Keep the current pump and recharge."
	_description = _label(compare,"")
	_description.clip_text = true
	_description.add_theme_color_override("font_color",Color("70e5cf"))
	_build_keys(_tab("Pilot keys"))
	_impacts = _tab("Impacts")
	var copy := HBoxContainer.new()
	_impacts.add_child(copy)
	_label(copy,"Last 12 pilot edits when Tune opened")
	strip.wb._button(copy,"Copy table",func() -> void: DisplayServer.clipboard_set(_log.text))
	_log = TextEdit.new()
	_log.editable = false
	_log.custom_minimum_size.y = 190
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("font_size",13)
	_impacts.add_child(_log)
	_tabs.tab_changed.connect(_tab_changed)

func _field(grid: GridContainer, key: String, spec: Array) -> void:
	var label := _label(grid,spec[0])
	var spin := SpinBox.new()
	spin.custom_minimum_size.x = 95
	spin.min_value = Settings.BOUNDS[key].x
	spin.max_value = Settings.BOUNDS[key].y
	spin.step = spec[1]
	var note := "%s–%s  ·  %s" % [spin.min_value,spin.max_value,spec[2]]
	for item: Control in [label,spin,spin.get_line_edit()]:
		item.tooltip_text = note
		item.mouse_entered.connect(_describe.bind(note))
	spin.get_line_edit().focus_entered.connect(_describe.bind(note))
	spin.value_changed.connect(_change.bind(key))
	grid.add_child(spin)
	fields[key] = spin
	_labels[key] = label

func _describe(text: String) -> void:
	_description.text = text
	_description.tooltip_text = text

func _tab(caption: String) -> VBoxContainer:
	var tab := VBoxContainer.new()
	tab.name = caption
	_tabs.add_child(tab)
	tab.add_theme_constant_override("separation",8)
	return tab

func _tab_changed(_index: int) -> void:
	_waiting = KEY_NONE
	_show_keys()
	_explain()

func _build_keys(parent: Control) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_quick = CheckBox.new()
	_quick.text = "Quick slots"
	_quick.toggled.connect(func(on): strip.quick = on)
	row.add_child(_quick)
	_latch = CheckBox.new()
	_latch.text = "Latch rope"
	_latch.toggled.connect(func(on):
		strip.latch = on
		_show_keys())
	row.add_child(_latch)
	_label(row,"All rides and both banks")
	strip.wb._button(row,"Default keys",_default_keys)
	strip.wb._button(row,"Revert keys",_restore_keys)
	var grid := _grid_for(parent)
	for key: Key in strip.KEYS + strip.SLOTS:
		_label(grid,COMMANDS[key])
		var button: Button = strip.wb._button(grid,"",_listen.bind(key))
		button.custom_minimum_size.x = 95
		keys[key] = button
	_label(parent,"Select a key, then press its replacement. Occupied keys swap. Esc cancels.")
	_label(parent,"A/D steer   ·   S brake or grip   ·   W leap   ·   1/2/3 swap only with each other.")
	_release_hint = _label(parent,"")

func _snapshot_impacts() -> void:
	var session: Node = strip.wb.host.physical_actor_session
	var rows: Array = session.salvage_impacts(strip.wb.pilot_slot) if session != null else []
	_tabs.set_tab_title(_impacts.get_index(),"Impacts (%d)" % rows.size())
	var lines := PackedStringArray(["Turn\tTool\tX\tY\tRadius or width\tCells\tAccepted"])
	for row: Dictionary in rows:
		lines.append("%d\t%s\t%d\t%d\t%d\t%d\t%s" % [row.turn,row.tool,row.at.x,row.at.y,row.radius,row.count,row.ok])
	_log.text = "\n".join(lines)

func _label(parent: Control, caption: String) -> Label:
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _grid_for(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",7)
	parent.add_child(grid)
	return grid

func present(profile: String) -> bool:
	_waiting = KEY_NONE
	library.refresh(strip)
	_original = {strip.bank_b:strip.tuning.duplicate(true),not strip.bank_b:strip.alternate.duplicate(true)}
	_old_input = Library.input_of(strip)
	_show_keys()
	_tabs.current_tab = 0
	_select(maxi(0,Settings.IDS.find(profile)))
	_snapshot_impacts()
	strip.wb._cancel()
	if not Policy.open(self): return strip.wb.refuse("The locomotion lab needs a larger window.")
	return true

func _select(index: int) -> void:
	_with_keys.button_pressed = false
	_profile = Settings.IDS[index]
	profiles.select(index)
	_punch.visible = _profile == "cw_sidejet"
	_boost.visible = _punch.visible
	var tuning := _values(strip.tuning)
	for key: String in fields:
		var active := true
		match key:
			"jet": active = _profile == "cw_sidejet"
			"brake","traction": active = _profile in ["cw_hauler","cw_winchbug"]
			"reserve","recharge": active = _profile in ["cw_sidejet","cw_trihex"]
			"boost","gyro","grab","leap","twist","aggression","seek","burn": active = _profile == "cw_trihex"
		fields[key].visible = active
		_labels[key].visible = active
		fields[key].set_value_no_signal(tuning[key])
	_refresh_choices(_match(tuning))
	_update_banks()
	_explain()
	if not library.error.is_empty(): _message(library.error,true)

func _values(bank: Dictionary) -> Dictionary:
	return Settings.resolve(_profile,{"cw_tuning":bank.get(_profile,{})})

func _match(values: Dictionary) -> String:
	for label: String in Settings.lab_presets(_profile):
		if Settings.preset(_profile,label) == values: return _factory_label(label)
	for label: String in _saved():
		if _saved()[label].tune == values: return label
	return "Custom"

func _factory_label(label: String) -> String:
	# Preserve v1 user names, even those identical to a newer preset.
	while _saved().has(label): label = "• " + label
	return label

func _saved() -> Dictionary:
	return library.rides.get(_profile,{})

func _update_banks() -> void:
	var current := _values(strip.tuning)
	var other := _values(strip.alternate)
	for bank in [_left,_right]:
		var is_b: bool = bank == _right
		var active: bool = is_b == strip.bank_b
		bank.set_pressed_no_signal(active)
		bank.text = ("B · " if is_b else "A · ") + _match(current if active else other)
		bank.tooltip_text = bank.text + (" · active" if active else " · activate all rides in this bank")
	_copy.text = "Copy B → A" if strip.bank_b else "Copy A → B"
	_load_button.text = "Load → B" if strip.bank_b else "Load → A"
	_copy.disabled = current == other
	for key: String in fields:
		var differs: bool = not is_equal_approx(current[key],other[key])
		_labels[key].modulate = Color("83dfd5") if differs else Color.WHITE
	_describe("Teal differs across banks. Hover a field for limits and effect.")

func _activate(is_b: bool) -> void:
	if strip.bank_b != is_b:
		strip.swap_banks()
	_select(profiles.selected)

func _fork() -> void:
	strip.alternate[_profile] = _values(strip.tuning)
	_update_banks()
	_message("Copied this ride to the other bank. Revert there to undo.")

func _revert() -> void:
	strip.tuning[_profile] = _values(_original[strip.bank_b])
	_select(profiles.selected)
	_message("Restored this ride in the active bank.")

func _set_jet(value: float) -> void:
	fields.jet.value = value

func _change(value: float, key: String) -> void:
	if not strip.tuning.has(_profile): strip.tuning[_profile] = {}
	strip.tuning[_profile][key] = value
	_update_banks()
	_describe(fields[key].tooltip_text)
	_explain()

func _refresh_choices(preferred: String) -> void:
	_choices.clear()
	var labels: Array[String] = []
	for preset: String in Settings.lab_presets(_profile):
		labels.append(_factory_label(preset))
		_choices.add_item(labels.back())
		_choices.set_item_metadata(_choices.item_count-1,preset)
	var names := _saved().keys()
	names.sort()
	labels.append_array(names)
	for label in names: _choices.add_item(label)
	var index := maxi(0,labels.find(preferred))
	_choices.select(index)
	_choose(index)

func _choice() -> String:
	return _choices.get_item_text(_choices.selected)

func _choose(index: int) -> void:
	_confirm = ""
	var choice := _choices.get_item_text(index)
	var custom := _saved().has(choice)
	_choices.tooltip_text = choice
	_name.text = choice if custom else ""
	_rename.disabled = not custom
	_delete.disabled = not custom
	_with_keys.disabled = not custom
	_with_keys.button_pressed = false
	if custom:
		_message("Saved preset · Load to apply. Check Load keys to replace shared bindings.")
	else:
		_message("Built-in · Load to apply. " + PURPOSE[_choices.get_item_metadata(index)])

func _load_choice() -> void:
	var label := _choice()
	var row: Dictionary = _saved().get(label,{})
	strip.tuning[_profile] = Settings.preset(_profile,_choices.get_item_metadata(_choices.selected)) if row.is_empty() else row.tune.duplicate()
	_original[strip.bank_b][_profile] = strip.tuning[_profile].duplicate()
	var restore: bool = not row.is_empty() and _with_keys.button_pressed
	if restore:
		Library.apply_keys(strip,row.input)
		_old_input = Library.input_of(strip)
		_show_keys()
	_select(profiles.selected)
	_refresh_choices(label)
	_message("Loaded %s into %s for %s. %s" % [label,"B" if strip.bank_b else "A",strip.TITLES[profiles.selected],
		"Restored shared keys and modes." if restore else "Shared keys unchanged."])

func _target() -> String:
	var label := _name.text.strip_edges()
	if not Library.valid_name(_profile,label):
		_message("Use a name of 1–36 characters. Original preset names and Custom are reserved.",true)
		return ""
	return label

func _persist(bank: Dictionary, chosen: String, message: String) -> bool:
	var reason := library.write(strip,_profile,bank)
	if not reason.is_empty():
		_message(reason,true)
		return false
	strip._bank_key = ""
	_refresh_choices(chosen)
	_update_banks()
	_message(message)
	return true

func _save() -> void:
	var label := _target()
	if label.is_empty(): return
	var bank := _saved().duplicate()
	if bank.has(label) and _confirm != "save:"+label:
		_message("Save again to replace “%s” and its key snapshot." % label,true)
		_confirm = "save:"+label
		return
	bank[label] = {"tune":_values(strip.tuning),"input":Library.input_of(strip)}
	if _persist(bank,label,"Saved “%s” with current pilot keys." % label):
		_original[strip.bank_b][_profile] = bank[label].tune.duplicate()
		_old_input = bank[label].input

func _rename_choice() -> void:
	var target := _target()
	if target.is_empty(): return
	var bank := _saved().duplicate()
	if bank.has(target):
		_message("Choose an unused name for this ride.",true)
		return
	bank[target] = bank[_choice()]
	bank.erase(_choice())
	_persist(bank,target,"Renamed stored preset to “%s”." % target)

func _delete_choice() -> void:
	var label := _choice()
	if _confirm != "delete:"+label:
		_message("Delete again to remove “%s” from saved presets." % label,true)
		_confirm = "delete:"+label
		return
	var bank := _saved().duplicate()
	bank.erase(label)
	_persist(bank,"Free","Deleted “%s”. Active values remain in use." % label)

func _message(text: String, warn: bool = false) -> void:
	_confirm = ""
	_hint.text = text
	_hint.tooltip_text = text
	_hint.add_theme_color_override("font_color",Color("ffcb80") if warn else Color("9fbfd3"))

func _explain() -> void:
	_message("Editing %s · Choose then Load. %s swaps banks in play with rope intact. Tune releases controls." % [
		"B" if strip.bank_b else "A",strip.legend(KEY_Y)])

func _default_keys() -> void:
	strip.bindings.clear()
	_waiting = KEY_NONE
	_show_keys()
	_message("Default pilot bindings restored. Quick slots and latch unchanged.")

func _restore_keys() -> void:
	Library.apply_keys(strip,_old_input)
	_waiting = KEY_NONE
	_show_keys()
	_message("Restored pilot keys and modes.")

func _listen(key: Key) -> void:
	_waiting = key
	_show_keys()
	_message("Press a pilot key or Esc to cancel. Movement and editor shortcuts stay reserved.")

func _show_keys() -> void:
	for key: Key in keys:
		keys[key].text = "…" if key == _waiting else strip.legend(key)
	_latch.set_pressed_no_signal(strip.latch)
	_quick.set_pressed_no_signal(strip.quick)
	var cast := "Tap %s to latch." if strip.latch else "Hold %s to cast. Let go to release."
	_release_hint.text = "Mouse aims   ·   " + cast % strip.legend(KEY_SPACE) + "   ·   %s or %s releases." % [
		strip.legend(KEY_SHIFT),strip.legend(KEY_C)]

func _capture_key(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_ESCAPE:
		if _waiting == KEY_NONE: hide()
		_waiting = KEY_NONE
		_show_keys()
		_explain()
		set_input_as_handled()
	elif _waiting != KEY_NONE:
		set_input_as_handled()
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed or not strip.rebind(_waiting,event.keycode):
			_message("Quick slots swap only among 1, 2 and 3." if _waiting in strip.SLOTS else
				"Reserved. Try a pilot key, I, L, comma, slash or a keypad digit.",true)
			return
		_waiting = KEY_NONE
		_show_keys()
		_explain()
