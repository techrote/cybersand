extends VBoxContainer

const Fleet = preload("res://scripts/pressure_fleet.gd")
var _air := SpinBox.new()
var _auto := SpinBox.new()
var _grid := GridContainer.new()
var _rows := {}
var _count := Label.new()


func _label(parent: Control, caption: String, wrap: bool = false) -> Label:
	var text := Label.new()
	text.text = caption
	if wrap: text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(text)
	return text


func _number(parent: Control, field: SpinBox, minimum: int, maximum: int, hint: String) -> void:
	field.min_value = minimum
	field.max_value = maximum
	field.custom_minimum_size.x = 76
	field.tooltip_text = hint
	field.get_line_edit().tooltip_text = hint
	field.get_line_edit().select_all_on_focus = true
	parent.add_child(field)


func _init() -> void:
	var line := HBoxContainer.new()
	add_child(line)
	_label(line,"Airborne")
	_number(line,_air,1,Fleet.MAX_UNITS,"Airborne slots include unpowered descents until the body is resting.")
	_label(line,"Autopilots")
	_number(line,_auto,0,Fleet.MAX_UNITS,"Maximum independent orders at once. Zero leaves only the direct pilot.")
	_air.value_changed.connect(func(maximum: float) -> void: _auto.max_value = maximum)
	_label(line,"Direct pilot   1    ·")
	line.add_child(_count)
	_label(self,"Select pads and set hulls, including the first one. Midge at 0 recovers for free. A safe landing keeps the hull.",true)
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation",10)
	_grid.add_theme_constant_override("v_separation",3)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_grid)
	_label(self,"Scene → Place adds a flyer. Leave nine cells clear above its hull. Wisp and Helix can use the same pads as the smaller craft.",true)
	_label(self,"During play, View follows a craft without taking control. Pilot transfers control. Open Log for orders, targets and hull status.",true)


func _update_count() -> void:
	var count := 0
	for row: Dictionary in _rows.values():
		row.field.editable = row.toggle.button_pressed
		if row.toggle.button_pressed: count += 1
	for row: Dictionary in _rows.values():
		row.toggle.disabled = count>=Fleet.MAX_UNITS and not row.toggle.button_pressed
	_count.text = "%d / %d enrolled" % [count,Fleet.MAX_UNITS]


func configure(config: Dictionary, setup: Dictionary) -> void:
	_rows.clear()
	for control in _grid.get_children():
		_grid.remove_child(control)
		control.queue_free()
	var data: Dictionary = Fleet.fresh() if config.is_empty() else config
	_air.value = data.airborne
	_auto.max_value = data.airborne
	_auto.value = data.auto
	var saved := {}
	for row: Dictionary in data.units: saved[int(row.id)] = int(row.stock)
	# Preserve authored row order through an unmodified editor round trip.
	var eligible := {}
	for actor: Dictionary in setup.actors:
		if Fleet.Guidance.supports(actor.model): eligible[int(actor.id)] = actor
	var ordered := saved.keys()
	for id: int in eligible:
		if not saved.has(id): ordered.append(id)
	for id: int in ordered:
		if not eligible.has(id): continue
		var actor: Dictionary = eligible[id]
		var toggle := CheckBox.new()
		toggle.text = "#%d %s · %d, %d" % [id,str(actor.model).trim_prefix("pxf_").capitalize(),actor.spawn[0],actor.spawn[1]]
		toggle.tooltip_text = "Enrol this pad at its authored spawn. Unchecking keeps the aircraft in the world."
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.button_pressed = saved.has(id)
		toggle.toggled.connect(func(_on: bool) -> void: _update_count())
		_grid.add_child(toggle)
		var field := SpinBox.new()
		var low := 0 if actor.model=="midge" else 1
		_number(_grid,field,low,99,"Hull count at start. A disabled craft must land to recover."+(" Zero allows free recovery." if low==0 else ""))
		field.value = saved.get(id,low)
		_rows[id] = {"model":actor.model,"toggle":toggle,"field":field}
	_update_count()


func value() -> Dictionary:
	for field: SpinBox in [_air,_auto]:
		if field.get_line_edit().has_focus(): field.apply()
	var result := Fleet.fresh()
	result.airborne = int(_air.value)
	result.auto = int(_auto.value)
	for id: int in _rows:
		var row: Dictionary = _rows[id]
		if row.toggle.button_pressed:
			if row.field.get_line_edit().has_focus(): row.field.apply()
			result.units.append({"id":id,"model":row.model,"stock":int(row.field.value)})
	return result
