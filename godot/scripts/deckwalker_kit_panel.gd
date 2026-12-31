extends VBoxContainer

signal changed(value: Dictionary)

const Kit = preload("res://scripts/deckwalker_kit.gd")
const Catalog = Kit.Catalog

var _value: Dictionary = Kit.defaults()
var _catalog := OptionButton.new()
var _heads := OptionButton.new()
var _power := SpinBox.new()
var _add := Button.new()
var _remove := Button.new()
var _first := Button.new()
var _info := Label.new()
var _index := 0


func _ready() -> void:
	var rack := HBoxContainer.new()
	add_child(rack)
	_choice(rack, _heads, "First head starts equipped. Pick another head here to move or remove it.")
	_heads.item_selected.connect(_inspect)
	_button(rack, _first, "First", "Move selected head to starting position", _pin)
	_button(rack, _remove, "−", "Remove selected head. Empty racks still allow interaction.", _erase)

	var row := HBoxContainer.new()
	add_child(row)
	_choice(row, _catalog, "All authored tools, contact payloads and processors")
	for i: int in Catalog.count():
		match i:
			0: _catalog.add_separator("Material")
			12: _catalog.add_separator("Payload")
			22: _catalog.add_separator("Install")
		_catalog.add_item("U%02d  %s" % [i + 1, Catalog.name_for(i)], i)
		_catalog.get_popup().set_item_tooltip(_catalog.item_count - 1, Kit.hint(i))
	_catalog.item_selected.connect(func(_selected: int) -> void: _refresh())
	_button(row, _add, "+", "Fit one of up to six unique heads to the same physical chassis", _append)
	_power.min_value = Kit.MIN_POWER * 100
	_power.max_value = 100
	_power.step = 1
	_power.suffix = "%"
	_power.tooltip_text = "Applied power for every head. Charge costs stay fixed."
	_power.value_changed.connect(func(percent: float) -> void:
		_value.power = percent * 0.01
		changed.emit(_value.duplicate(true)))
	row.add_child(_power)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)
	var guide := Label.new()
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide.text = "Cycle while held · Recover before swapping\nInteract within 14 cells of a valve, drain or nozzle, or aim at Metal to send a Spark (3 charge)."
	add_child(guide)
	configure(_value)


func _choice(row: Control, choice: OptionButton, tip: String) -> void:
	choice.fit_to_longest_item = false
	choice.clip_text = true
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.tooltip_text = tip
	row.add_child(choice)


func _button(row: Control, button: Button, caption: String, tip: String, action: Callable) -> void:
	button.text = caption
	button.tooltip_text = tip
	button.pressed.connect(action)
	row.add_child(button)


func configure(value: Dictionary) -> void:
	if not Kit.valid(value): return
	_value = value.duplicate(true)
	_index = 0
	if not is_node_ready(): return
	_power.set_value_no_signal(float(value.power) * 100)
	_inspect(0)


func _inspect(slot: int) -> void:
	_index = clampi(slot, 0, maxi(0, _value.items.size() - 1))
	var head := 0 if _value.items.is_empty() else Catalog.index_for(StringName(_value.items[_index]))
	_catalog.select(_catalog.get_item_index(head))
	_refresh()


func _refresh() -> void:
	var head := _catalog.get_selected_id()
	_info.text = Kit.hint(head)
	_add.disabled = _value.items.size() >= Kit.LIMIT or _value.items.has(str(Catalog.USABLE_IDS[head]))
	_first.disabled = _index == 0
	_remove.disabled = _value.items.is_empty()
	_heads.clear()
	for i: int in _value.items.size():
		_heads.add_item("%d/%d  %s" % [i + 1, _value.items.size(), Catalog.name_for(_value.items[i])])
	_heads.disabled = _value.items.is_empty()
	if _heads.disabled: _heads.add_item("Empty rack")
	_heads.select(_index)


func _pin() -> void:
	_value.items.push_front(_value.items.pop_at(_index))
	_inspect(0)
	changed.emit(_value.duplicate(true))


func _erase() -> void:
	_value.items.remove_at(_index)
	_inspect(_index)
	changed.emit(_value.duplicate(true))


func _append() -> void:
	_value.items.append(str(Catalog.USABLE_IDS[_catalog.get_selected_id()]))
	_inspect(_value.items.size() - 1)
	changed.emit(_value.duplicate(true))
