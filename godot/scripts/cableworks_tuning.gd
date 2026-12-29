extends Window

const Policy = preload("res://scripts/workbench_lab_window_policy.gd")
const Settings = preload("res://scripts/cableworks_settings.gd")
const PARAMETERS := {
	"reel":["Reel · cells/s",1.0], "pump":["Pump · cells/s²",1.0],
	"cast":["Miss lock · s",0.001], "rehook":["Rehook · s",0.001],
	"jet":["Jet · cells/s",1.0], "boost":["Kick · cells/s",1.0],
	"reserve":["Reserve · shots",1.0], "recharge":["Shots/s",0.05],
	"gyro":["Gyro ×",0.05], "grab":["Grip ×",0.05]}
const COMMANDS := ["Cast","Release","Release","Reel in","Pay out","Jet left","Jet right","Use tool","Cycle","Pure","Sidejet","Hauler"]
var strip: Control
var profiles: OptionButton
var fields := {}
var keys := {}
var _waiting: Key = KEY_NONE
var _hint: Label
var _boost: Button
var _punch: Button
var _grid: GridContainer
var _profile := ""
var _profile_hint: Label
var _impacts: Button
var _log: TextEdit

func mount(controls: Control) -> void:
	strip = controls
	hide()
	name = "CableworksTuning"
	title = "Cableworks · pilot settings"
	exclusive = true
	transient = true
	Policy.configure(self,controls.get_window(),Vector2i(680,410),Vector2i(496,326))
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
	scroll.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_label(header,"Tune")
	profiles = OptionButton.new()
	for label: String in controls.TITLES: profiles.add_item(label)
	profiles.item_selected.connect(_select)
	header.add_child(profiles)
	_punch = strip.wb._button(header,"Punch 32",_set_jet.bind(32.0))
	_boost = strip.wb._button(header,"Overdrive 75",_set_jet.bind(75.0))
	strip.wb._button(header,"Done",hide)
	_profile_hint = _label(column,"")
	_profile_hint.add_theme_color_override("font_color",Color("70e5cf"))
	_grid = _grid_for(column,4)
	for key: String in PARAMETERS:
		var label := _label(_grid,PARAMETERS[key][0])
		var spin := SpinBox.new()
		spin.custom_minimum_size.x = 110
		spin.min_value = Settings.BOUNDS[key].x
		spin.max_value = Settings.BOUNDS[key].y
		spin.step = PARAMETERS[key][1]
		spin.tooltip_text = "%s  ·  %s – %s" % [label.text,spin.min_value,spin.max_value]
		spin.value_changed.connect(_change.bind(key))
		_grid.add_child(spin)
		fields[key] = spin
	column.add_child(HSeparator.new())
	_label(column,"Pilot keys   ·   select a key, then press a new one. Occupied keys swap.")
	var keys_grid := _grid_for(column,6)
	var bindings: Array = strip.KEYS + strip.SLOTS
	for index in bindings.size():
		var key: Key = bindings[index]
		_label(keys_grid,COMMANDS[index])
		var button: Button = strip.wb._button(keys_grid,"",_listen.bind(key))
		button.custom_minimum_size.x = 82
		keys[key] = button
	_hint = _label(column,"")
	_hint.add_theme_color_override("font_color",Color("ffcb80"))
	var footer := HBoxContainer.new()
	column.add_child(footer)
	_impacts = strip.wb._button(footer,"Impacts",func() -> void: _log.visible = not _log.visible)
	_impacts.tooltip_text = "Last 12 material edits by this pilot, captured when Tune opened."
	_log = TextEdit.new()
	_log.editable = false
	_log.custom_minimum_size.y = 120
	_log.add_theme_font_size_override("font_size",13)
	column.add_child(_log)
	strip.wb._button(footer,"Copy table",func() -> void: DisplayServer.clipboard_set(_log.text))

func _snapshot_impacts() -> void:
	var session: Node = strip.wb.host.physical_actor_session
	var rows: Array = session.salvage_impacts(strip.wb.pilot_slot) if session != null else []
	_impacts.text = "Impacts (%d)" % rows.size()
	_log.hide()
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

func _grid_for(parent: Control, count: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = count
	grid.add_theme_constant_override("h_separation",10)
	parent.add_child(grid)
	return grid

func present(profile: String) -> bool:
	_waiting = KEY_NONE
	_show_keys()
	_select(maxi(0,Settings.IDS.find(profile)))
	_snapshot_impacts()
	strip.wb._cancel()
	if not Policy.open(self): return strip.wb.refuse("The pilot settings need a larger window.")
	return true

func _select(index: int) -> void:
	_profile = Settings.IDS[index]
	profiles.select(index)
	_punch.visible = _profile == "cw_sidejet"
	_boost.visible = _punch.visible
	_profile_hint.text = "Session only  ·  changes apply on the next %s turn." % strip.TITLES[index]
	var resolved := Settings.resolve(_profile,{"cw_tuning":strip.tuning.get(_profile,{})})
	for key: String in fields:
		var spin: SpinBox = fields[key]
		var active := true
		match key:
			"jet": active = _profile == "cw_sidejet"
			"reserve","recharge": active = _profile in ["cw_sidejet","cw_trihex"]
			"boost","gyro","grab": active = _profile == "cw_trihex"
		spin.visible = active
		_grid.get_child(spin.get_index()-1).visible = active
		spin.set_value_no_signal(resolved[key])

func _set_jet(value: float) -> void:
	fields.jet.value = value

func _change(value: float, key: String) -> void:
	if not strip.tuning.has(_profile): strip.tuning[_profile] = {}
	strip.tuning[_profile][key] = value

func _listen(key: Key) -> void:
	_waiting = key
	_show_keys()
	_hint.text = "Press a pilot key or Esc to cancel. Movement and editor shortcuts stay reserved."

func _show_keys() -> void:
	for key: Key in keys:
		keys[key].text = "…" if key == _waiting else strip.legend(key)
	_hint.text = "A/D steer   ·   S brake or grip   ·   W leap   ·   keep mouse aim on the world."

func _capture_key(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_ESCAPE:
		if _waiting == KEY_NONE: hide()
		_waiting = KEY_NONE
		_show_keys()
		set_input_as_handled()
	elif _waiting != KEY_NONE:
		set_input_as_handled()
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed or not strip.rebind(_waiting,event.keycode):
			_hint.text = "Reserved. Try a pilot key, I, L, O, Y, comma, slash or a keypad digit."
			return
		_waiting = KEY_NONE
		_show_keys()
