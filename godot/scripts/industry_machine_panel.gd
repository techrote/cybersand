extends VBoxContainer

# Copied drafts only. The host lab owns applying or discarding the start.
signal changed
signal pick_requested
const Plan = preload("res://scripts/industry_machine_layout.gd")
var _plan := Plan.fresh()
var _slot := -1
var _picker := OptionButton.new()
var _kind := OptionButton.new()
var _notice := Label.new()
var _live := Label.new()
var _fields := VBoxContainer.new()
var _snapshot := {}
var _x: SpinBox
var _y: SpinBox


func _row(parent: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	parent.add_child(line)
	return line


func _label(row: Control, text: String) -> Label:
	var title := Label.new()
	title.text = text
	row.add_child(title)
	return title


func _button(row: Control, text: String, tip: String, handler: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(handler)
	row.add_child(b)


func _spin(row: Control, label: String, n: int, lo: int, hi: int, tip: String, handler := Callable()) -> SpinBox:
	_label(row,label)
	var field := SpinBox.new()
	field.min_value = lo
	field.max_value = hi
	field.value = n
	field.custom_minimum_size.x = 82
	field.tooltip_text = tip
	field.get_line_edit().tooltip_text = tip
	field.get_line_edit().select_all_on_focus = true
	if handler.is_valid(): field.value_changed.connect(handler)
	row.add_child(field)
	return field


func _menu(row: Control, field: OptionButton, tip: String) -> void:
	field.fit_to_longest_item = false
	field.clip_text = true
	field.custom_minimum_size.x = 84
	field.tooltip_text = tip
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)


func _choice(row: Control, caption: String, options: Dictionary, current: Variant, tip: String, handler: Callable) -> void:
	if caption!="": _label(row,caption)
	var pick_list := OptionButton.new()
	_menu(row,pick_list,tip)
	for key: Variant in options:
		pick_list.add_item(str(options[key]))
		if key==current: pick_list.select(pick_list.item_count-1)
	pick_list.item_selected.connect(func(i: int) -> void: handler.call(options.keys()[i]))


func _init() -> void:
	var row := _row(self)
	_menu(row,_kind,"Choose what to add. Existing frames retain their recipes.")
	for kind: String in Plan.KINDS: _kind.add_item(Plan.name_for(kind))
	_x = _spin(row,"X",32,0,8191,"Center column in Play.")
	_y = _spin(row,"Y",32,0,8191,"Solid support goes two cells below this row.")
	_button(row,"From Paint","Use the current Play selection.",func() -> void: pick_requested.emit())
	_button(row,"Add","Place a new machine at X,Y.",_add)
	_button(row,"Move","Move the selected machine to X,Y.",_move)
	row = _row(self)
	_menu(row,_picker,"Select a machine by its stable number.")
	_picker.item_selected.connect(_select)
	_button(row,"Remove","Remove after unlinking consumers.",_remove)
	_live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_live.size_flags_stretch_ratio = 1.5
	_live.clip_text = true
	row.add_child(_live)
	add_child(_fields)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_notice)
	configure(Plan.fresh())


func configure(config: Dictionary) -> void:
	_plan = Plan.fresh() if config.is_empty() else Plan.canonical(config)
	_select(0 if not _plan.units.is_empty() else -1)


func value() -> Dictionary:
	for row: Node in _fields.get_children():
		for child: Node in row.get_children():
			if child is SpinBox and child.get_line_edit().has_focus(): child.apply()
	return _plan.duplicate(true)


func refresh(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	_live.text = "No installation" if _slot<0 else "Awaiting applied state"
	_live.tooltip_text = ""
	if _slot<0: return
	for item: Dictionary in snapshot.get("units",[]):
		if item.id!=_plan.units[_slot].id: continue
		_live.text = "Live #%d  %s  ·  %d cycles  ·  %d/%d stored" % [item.id,str(item.state).replace("_"," "),item.cycles,item.stored,item.capacity]
		_live.tooltip_text = "Generation %d · %s · %d damaged" % [item.generation,
			"persistent" if item.remaining<0 else "%d cycles left, %.1f s" % [item.stock,item.remaining/60.0],item.damage]
		return


func pick(cell: Vector2i) -> void:
	for i: int in _plan.units.size():
		if Plan.box(_plan.units[i]).has_point(cell):
			_select(i)
			return
	_x.value = cell.x
	_y.value = cell.y
	_notice.text = "Picked %d, %d. Add a machine or Move the selection." % [cell.x,cell.y]


func _position() -> Vector2i:
	if _x.get_line_edit().has_focus(): _x.apply()
	if _y.get_line_edit().has_focus(): _y.apply()
	return Vector2i(int(_x.value),int(_y.value))


func _add() -> void:
	if _plan.units.size()>=Plan.MAX_UNITS or _plan.next_id>Plan.MAX_ID:
		_notice.text = "Machine limit reached."
		return
	_plan.units.append(Plan.unit(_plan.next_id,Plan.KINDS[_kind.selected],_position()))
	_plan.next_id += 1
	_select(_plan.units.size()-1)
	changed.emit()


func _move() -> void:
	if _slot<0: return
	var p := _position()
	_plan.units[_slot].cell = [p.x,p.y]
	_select(_slot)
	changed.emit()


func _remove() -> void:
	if _slot<0: return
	for item: Dictionary in _plan.units:
		if _plan.units[_slot].id in item.links:
			_notice.text = "Unlink #%d before removing its source." % item.id
			return
	_plan.units.remove_at(_slot)
	_select(mini(_slot,_plan.units.size()-1))
	changed.emit()


func _select(slot: int) -> void:
	_slot = slot
	_picker.clear()
	for item: Dictionary in _plan.units:
		_picker.add_item("#%d  %s   %d, %d" % [item.id,Plan.name_for(item.kind),item.cell[0],item.cell[1]])
	if slot>=0:
		_picker.select(slot)
		_x.value = _plan.units[slot].cell[0]
		_y.value = _plan.units[slot].cell[1]
	else: _picker.add_item("No installations")
	_picker.disabled = slot<0
	_rebuild()


func _edit(next: Variant, key: String, index := -1) -> void:
	if _slot<0: return
	if next is float: next = int(next)
	var u: Dictionary = _plan.units[_slot]
	if index < 0: u[key] = next
	elif key=="inlet" or key=="outlet": u[key][index] = next
	else:
		if next == 0:
			if index<u[key].size(): u[key].remove_at(index)
		elif index>=u[key].size(): u[key].append(next)
		else: u[key][index] = next
		_rebuild()
	changed.emit()


func _rebuild() -> void:
	for child: Node in _fields.get_children():
		_fields.remove_child(child)
		child.queue_free()
	refresh(_snapshot)
	_notice.text = "Choose the center of a clear 5 × 3 space. Belts need 9 × 3. Put solid Play under the middle cell."
	if _slot<0: return
	var u: Dictionary = _plan.units[_slot]
	var row := _row(_fields)
	for key: String in ["enabled","existing"]:
		var flag := CheckBox.new()
		flag.text = "On" if key=="enabled" else "Existing metal"
		flag.button_pressed = u[key]
		flag.tooltip_text = "Initially enabled." if key=="enabled" else "Use a frame you painted in Metal. Otherwise install in empty Play."
		flag.toggled.connect(_edit.bind(key))
		row.add_child(flag)
	_choice(row,"Life",{"finite":"45 s","extended":"180 s","persistent":"Persistent"},u.mode,
		"Finite gives 16 operations, Firewarden 12. Extended multiplies both limits by four. Persistent still needs feed.",
		_edit.bind("mode"))
	_spin(row,"Ticks",u.period,1,600,"Turns per attempt at 60 Hz.",_edit.bind("period"))
	row = _row(_fields)
	if u.kind=="conveyor":
		_choice(row,"Belt",{-1:"Left",1:"Right"},signi(u.outlet[0]),"Moves cargo and supported runners.",func(side: int) -> void:
			_edit([-4*side,-2],"inlet")
			_edit([5*side,-2],"outlet"))
	else:
		for key: String in ["inlet","outlet"]:
			_spin(row,key.capitalize()+" X",u[key][0],-12,12,"Horizontal offset from center.",_edit.bind(key,0))
			_spin(row,"Y",u[key][1],-12,12,"Vertical offset from center.",_edit.bind(key,1))
	if u.kind in ["transfer","conveyor","sensor","hopper"]:
		_choice(row,"Material",Plan.MATERIALS,u.material,"Only this material.",_edit.bind("material"))
	if u.kind in ["hopper","firewarden"]:
		row = _row(_fields)
		_spin(row,"Stored",u.stored,0,256,"Initial full cells.",_edit.bind("stored"))
		_spin(row,"Limit",u.capacity,1,256,"Storage capacity in cells.",_edit.bind("capacity"))
		if u.kind=="hopper":
			_choice(row,"Flow",{"both":"Fill then send","in":"Fill","out":"Send"},u.flow,
				"Fill from the inlet or dispense from stock.",_edit.bind("flow"))
	if Plan.KINDS.find(u.kind)<Plan.PROCESSORS and u.kind!="firewarden":
		var items := {0:"None"}
		items.merge(Plan.MATERIALS)
		row = _row(_fields)
		for key: String in ["inputs","outputs"]:
			_label(row,"Feed" if key=="inputs" else "Make")
			for i: int in 2:
				_choice(row,"",items,u[key][i] if i<u[key].size() else 0,"Choose up to two materials.",_edit.bind(key,i))
		var cats := {-1:"Default",0:"None"}
		cats.merge(Plan.MATERIALS)
		_choice(row,"Catalyst",cats,u.catalyst,"One nearby cell within three of the center.",_edit.bind("catalyst"))
	if u.kind in ["switch","sensor"]:
		row = _row(_fields)
		if u.kind=="sensor":
			_choice(row,"Detect",{"material":"Material","near":"Nearby actor","lamp":"Lit lamp"},u.sensor,
				"Checks the inlet or actor roots within 18 cells.",_edit.bind("sensor"))
		var outputs := {"":"None"}
		for drive: String in Plan.DRIVES:
			if drive!="": outputs[drive] = "Valve %d" % (int(drive.get_slice(":",1))+1) if drive.begins_with("valve") else drive.capitalize()
		_choice(row,"Liquid device",outputs,u.drive,"Operate an installed Workbench liquid device.",_edit.bind("drive"))
	row = _row(_fields)
	_choice(row,"Require",{"all":"All on","any":"Any on","none":"All off"},u.when,
		"Missing or damaged links stop work.",_edit.bind("when"))
	var sources := {0:"No link"}
	for source: Dictionary in _plan.units:
		if source.id!=u.id: sources[source.id] = "#%d %s" % [source.id,Plan.name_for(source.kind)]
	for i: int in 2:
		_choice(row,"",sources,u.links[i] if i<u.links.size() else 0,"Switch, sensor or last accepted operation.",_edit.bind("links",i))
	_notice.text += " Ports are offsets. Second items use the cells above them. Broken links stop the line."
