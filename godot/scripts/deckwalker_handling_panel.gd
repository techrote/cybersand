extends VBoxContainer

const Handling = preload("res://scripts/deckwalker_handling.gd")

signal changed(config: Dictionary)

var _value := Handling.stock()
var _profile := OptionButton.new()
var _section := OptionButton.new()
var _reset := Button.new()
var _grid := GridContainer.new()
var _fields := {}
var _keys := HBoxContainer.new()
var _actions := OptionButton.new()
var _codes := OptionButton.new()
var _summary := Label.new()
var _callback: Callable


func configure(config: Dictionary, callback: Callable = Callable()) -> void:
	if not Handling.valid(config): return
	_value = config.duplicate(true)
	if callback.is_valid(): _callback = callback
	if is_node_ready(): _refresh()


func _ready() -> void:
	var head := HBoxContainer.new()
	add_child(head)
	for name: String in Handling.PROFILES: _profile.add_item(name.capitalize())
	_choice(head,_profile,"Afterimage handling. Backslash swaps Arcade and Physical in play without moving the actor.")
	_profile.item_selected.connect(func(index: int) -> void:
		_value.profile = Handling.PROFILES[index]
		_submit())
	for group: String in Handling.GROUPS: _section.add_item(group)
	_section.add_item("Keys")
	_choice(head,_section,"Edit response, jump and camera, or the shared keyboard layout.")
	_section.item_selected.connect(func(_index: int) -> void: _refresh())
	head.add_child(_reset)
	_reset.pressed.connect(_reset_stock)
	_grid.columns = 4
	add_child(_grid)
	for field: String in Handling.FIELDS:
		var data: Array = Handling.FIELDS[field]
		var caption := Label.new()
		caption.text = data[0]
		caption.tooltip_text = data[6]
		caption.mouse_filter = Control.MOUSE_FILTER_STOP
		_grid.add_child(caption)
		var spinner := SpinBox.new()
		spinner.min_value = data[1]
		spinner.max_value = data[2]
		spinner.step = data[3]
		spinner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spinner.tooltip_text = data[6]
		spinner.get_line_edit().tooltip_text = data[6]
		_grid.add_child(spinner)
		spinner.value_changed.connect(_set_value.bind(field))
		_fields[field] = [caption,spinner]
	add_child(_keys)
	for action: String in Handling.KEYS: _actions.add_item(action.capitalize())
	_choice(_keys,_actions,"Which action to rebind. Arrow keys always move.")
	_actions.item_selected.connect(func(_index: int) -> void: _refresh())
	_choice(_keys,_codes,"Choose a key. Selecting an occupied key exchanges the two actions.")
	_codes.item_selected.connect(_rebind)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_summary)
	_refresh()


func _choice(parent: Control, picker: OptionButton, tip: String) -> void:
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.clip_text = true
	picker.tooltip_text = tip
	parent.add_child(picker)


func _set_value(value: float, field: String) -> void:
	_value[_value.profile][field] = int(value)
	_submit()


func _rebind(index: int) -> void:
	if index < 0 or index >= _codes.item_count: return
	var action: String = Handling.KEYS.keys()[_actions.selected]
	_value = Handling.rebind(_value,action,_codes.get_item_id(index))
	_submit()


func _submit() -> void:
	_refresh()
	if _callback.is_valid(): _callback.call(_value.duplicate(true))
	changed.emit(_value.duplicate(true))


func _reset_stock() -> void:
	var key: String = "bindings" if _keys.visible else _value.profile
	_value[key] = Handling.stock()[key]
	_submit()


func _refresh() -> void:
	_profile.select(Handling.PROFILES.find(_value.profile))
	var section: String = _section.get_item_text(_section.selected)
	_keys.visible = section == "Keys"
	_grid.visible = not _keys.visible and _value.profile != "original"
	_reset.text = "Reset keys" if _keys.visible else "Stock"
	_reset.tooltip_text = "Restore only the keyboard bindings." if _keys.visible else "Restore this profile. The other bank and all keys stay as set."
	if _keys.visible:
		_reset.disabled = _value.bindings == Handling.KEYS
		_codes.clear()
		var selected: String = Handling.KEYS.keys()[_actions.selected]
		for key: int in Handling.KEYS.values() + Handling.SPARES:
			var label := OS.get_keycode_string(key)
			for action: String in Handling.KEYS:
				if action != selected and int(_value.bindings[action]) == key:
					label += " ⇄ " + action
					break
			_codes.add_item(label,key)
		_codes.select(_codes.get_item_index(int(_value.bindings[selected])))
		_summary.text = "⇄ swaps actions. Arrows always move. Mouse aims.\nPad A jump · B slide · X brake · triggers use / alt\nD-pad ← cycle · → interact · ↓ drop · ↑ attach"
		return
	if not _grid.visible:
		_reset.disabled = true
		_summary.text = "Original Afterimage. Choose Arcade or Physical to edit a separate handling bank."
		return
	var bank: Dictionary = _value[_value.profile]
	_reset.disabled = bank == Handling.stock()[_value.profile]
	for name: String in _fields:
		var shown: bool = name in Handling.GROUPS[section]
		_fields[name][0].visible = shown
		_fields[name][1].visible = shown
		_fields[name][1].set_value_no_signal(bank[name])
	# Idealized response is kept separate from measured live contact.
	_summary.text = "Afterimage · Backslash swaps banks · ideal %.2fs to speed, %.1f-cell rise at g=156 before drag." % [
		float(bank.speed)/float(bank.accel), float(bank.jump)*float(bank.jump)/312.0]
