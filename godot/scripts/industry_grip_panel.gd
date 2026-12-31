extends VBoxContainer

const Grip = preload("res://scripts/industry_grip.gd")
var _key := OptionButton.new()
var _fields := {}
var _flags := {}


func _init() -> void:
	var top := HBoxContainer.new()
	add_child(top)
	for key: String in Grip.SWITCHES:
		var toggle := CheckBox.new()
		_flags[key] = toggle
		toggle.text = Grip.SWITCHES[key]
		toggle.tooltip_text = {"enabled":"Hold Grip to catch a loose piece or dropped head.",
			"assist":"Catch a reachable lip, climb a low step or buffer a grip for eight ticks.",
			"damage":"A hard contact can briefly jam held equipment."}[key]
		top.add_child(toggle)
		if key=="enabled":
			_key.add_item("G",KEY_G)
			_key.add_item("L",KEY_L)
			_key.tooltip_text = "Only during Industry play. G takes priority over Drain and L over Line."
			top.add_child(_key)
	var grid := GridContainer.new()
	grid.columns = 4
	add_child(grid)
	for key: String in Grip.FIELDS:
		var entry: Array = Grip.FIELDS[key]
		var title := Label.new()
		title.text = entry[0]
		title.tooltip_text = entry[4]
		grid.add_child(title)
		var field := SpinBox.new()
		field.min_value = entry[1]
		field.max_value = entry[2]
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.tooltip_text = entry[4]
		field.get_line_edit().tooltip_text = entry[4]
		field.get_line_edit().select_all_on_focus = true
		grid.add_child(field)
		_fields[key] = field
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Aim and hold Grip. Use Up / Down to lift or lower light loads. For a heavy load, hold Slide too and walk to push or pull. Release Grip to let go."
	add_child(hint)
	configure(Grip.stock())


func configure(config: Dictionary) -> void:
	if not Grip.problem(config).is_empty(): return
	_key.select(_key.get_item_index(config.key))
	for key: String in _fields: _fields[key].value = config[key]
	for key: String in _flags: _flags[key].button_pressed = config[key]


func value() -> Dictionary:
	var result := {"key":_key.get_selected_id()}
	for key: String in _flags: result[key] = _flags[key].button_pressed
	for key: String in _fields:
		if _fields[key].get_line_edit().has_focus(): _fields[key].apply()
		result[key] = int(_fields[key].value)
	return result
