extends VBoxContainer

# Copied drafts only. The host lab owns applying or discarding the start.
signal changed
signal pick_requested
const Frames = preload("res://scripts/industry_machine_frames.gd")
const Plan = preload("res://scripts/industry_machine_layout.gd")
var _plan := Plan.fresh()
var _slot := -1
var _picker := OptionButton.new()
var _kind := OptionButton.new()
var _notice := Label.new()
var _geometry := Label.new()
var _live := Label.new()
var _fields := VBoxContainer.new()
var _snapshot := {}
var _original := {}
var _keep := {}
var _replacing := false
var _move_button: Button
var _remove_button: Button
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


func _button(row: Control, text: String, tip: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(handler)
	row.add_child(b)
	return b


func _spin(row: Control, label: String, n: int, lo: int, hi: int, tip: String, handler := Callable()) -> SpinBox:
	_label(row,label)
	var field := SpinBox.new()
	field.min_value = lo
	field.max_value = hi
	field.value = n
	field.custom_minimum_size.x = 82
	field.tooltip_text = tip
	field.get_line_edit().tooltip_text = tip
	field.get_line_edit().accessibility_name = label+" / "+tip
	field.get_line_edit().select_all_on_focus = true
	if handler.is_valid(): field.value_changed.connect(handler)
	row.add_child(field)
	return field


func _menu(row: Control, field: OptionButton, tip: String) -> void:
	field.fit_to_longest_item = false
	field.clip_text = true
	field.accessibility_name = tip
	field.custom_minimum_size.x = 84
	field.tooltip_text = tip
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)


func _choice(row: Control, caption: String, options: Dictionary, current: Variant, tip: String, handler: Callable) -> void:
	if caption!="": _label(row,caption)
	var pick_list := OptionButton.new()
	_menu(row,pick_list,tip)
	if caption!="": pick_list.accessibility_name = caption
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
	_move_button = _button(row,"Move","Move the selected machine to X,Y with its installed frame.",_move)
	row = _row(self)
	_menu(row,_picker,"Select a machine by its stable number.")
	_picker.item_selected.connect(_select)
	_remove_button = _button(row,"Remove","Remove a machine and its preinstalled frame after unlinking consumers.",_remove)
	_live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_live.size_flags_stretch_ratio = 1.5
	_live.clip_text = true
	row.add_child(_live)
	add_child(_fields)
	_geometry.clip_text = true
	add_child(_geometry)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_notice)
	configure(Plan.fresh())


func configure(config: Dictionary) -> void:
	_replacing = true
	_plan = Plan.fresh() if config.is_empty() else Plan.canonical(config)
	_original.clear()
	_keep.clear()
	_snapshot = {}
	for u: Dictionary in _plan.units: _original[u.id] = u.duplicate(true)
	_select(0 if not _plan.units.is_empty() else -1)
	_replacing = false


func stage_frames(wb: Control, next: Dictionary) -> String:
	return Frames.stage(wb.applied,next,wb._material_baseline,wb._generated_active,_keep)


func _keep_old(on: bool) -> void:
	if _slot<0 or _replacing: return
	var id: int = _plan.units[_slot].id
	if on: _keep[id] = true
	else: _keep.erase(id)
	_notice.text = "Move or Remove will keep the old Metal." if on else "Move or Remove will clear the original plain Metal frame."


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
	var selected: Dictionary = _plan.units[_slot]
	if not _original.has(selected.id):
		_live.text = "New #%d  /  start %s" % [selected.id,"on" if selected.enabled else "off"]
		return
	for item: Dictionary in snapshot.get("units",[]):
		if item.id!=selected.id or item.kind!=selected.kind: continue
		_live.text = "Live #%d  %s" % [item.id,str(item.state).replace("_"," ")]
		if item.kind in ["switch","sensor"]:
			_live.text += "  /  signal %s" % ("on" if item.signal else "off")
		else:
			_live.text += "  /  %d cycles" % item.cycles
			if Plan.storage(item): _live.text += "  /  %d of %d stored" % [item.stored,item.capacity]
		if item.enabled!=selected.enabled: _live.text += "  /  start %s" % ("on" if selected.enabled else "off")
		_live.tooltip_text = "Live #%d at %s / generation %d / %d damaged" % [item.id,item.cell,item.generation,item.damage]
		if item.remaining>=0: _live.tooltip_text += " / %d cycles left, %.1f s" % [item.stock,item.remaining/60.0]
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
	if Plan.point(_plan.units[_slot].cell)==p:
		_notice.text = "Pick a new center or change X and Y before Move."
		return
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
	var restore := _replacing
	_replacing = true
	_slot = slot
	_move_button.disabled = slot<0
	_remove_button.disabled = slot<0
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
	_replacing = restore


func _edit(next: Variant, key: String, index := -1) -> void:
	if _slot<0 or _replacing: return
	if next is float: next = int(next)
	var u: Dictionary = _plan.units[_slot]
	if index < 0:
		u[key] = next
		if (key=="mode" and u.kind=="firewarden") or key in ["sensor","flow"]: _rebuild()
	elif key=="inlet" or key=="outlet": u[key][index] = next
	else:
		if next == 0:
			if index<u[key].size(): u[key].remove_at(index)
		elif index>=u[key].size(): u[key].append(next)
		else: u[key][index] = next
		_rebuild()
	_coordinates()
	refresh(_snapshot)
	changed.emit()


func _coordinates() -> void:
	_geometry.visible = _slot>=0
	if _slot<0: return
	var u: Dictionary = _plan.units[_slot]
	var xy := Plan.point(u.cell)
	var details := PackedStringArray(["Support %s" % str(xy+Vector2i(0,2))])
	for output: bool in [false,true]:
		if not Plan.uses_port(u,output): continue
		var coords := PackedStringArray()
		for point: Vector2i in Plan._ports(u,output): coords.append(str(point))
		details.append(("Output " if output else "Input ")+", ".join(coords))
	if u.kind not in ["switch","sensor"]: details.append("%.2f attempts/s" % (60.0/u.period))
	var error := Plan.problem(_plan,Vector2i(8192,8192))
	_geometry.modulate = Color("abd9ed") if error.is_empty() else Color("ffad83")
	_geometry.text = "   /   ".join(details) if error.is_empty() else error
	_geometry.tooltip_text = _geometry.text


func _rebuild() -> void:
	for child: Node in _fields.get_children():
		_fields.remove_child(child)
		child.queue_free()
	refresh(_snapshot)
	_coordinates()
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
	if _original.get(u.id,{}).get("existing",false):
		var keep := CheckBox.new()
		keep.text = "Keep old Metal"
		keep.button_pressed = _keep.has(u.id)
		keep.tooltip_text = "Move or Remove normally clears this plain Metal frame on Apply. Check to leave the old Play cells intact."
		keep.toggled.connect(_keep_old)
		row.add_child(keep)
	if u.kind not in ["switch","sensor"]:
		_choice(row,"Life",{"finite":"45 s","extended":"180 s","persistent":"Persistent"},u.mode,
			"Finite gives 16 operations, Firewarden 12. Extended multiplies both limits by four. Persistent still needs feed.",
			_edit.bind("mode"))
		_spin(row,"Ticks",u.period,1,600,"Turns per attempt at 60 Hz.",_edit.bind("period"))
	if u.kind!="switch": row = _row(_fields)
	if u.kind=="conveyor":
		_choice(row,"Belt",{-1:"Left",1:"Right"},signi(u.outlet[0]),"Moves cargo and supported runners.",func(side: int) -> void:
			_edit([-4*side,-2],"inlet")
			_edit([5*side,-2],"outlet"))
	else:
		for key: String in ["inlet","outlet"]:
			if not Plan.uses_port(u,key=="outlet"): continue
			_spin(row,key.capitalize()+" X",u[key][0],-12,12,"Horizontal offset from center.",_edit.bind(key,0))
			_spin(row,"Y",u[key][1],-12,12,"Vertical offset from center.",_edit.bind(key,1))
	if u.kind in ["transfer","conveyor","hopper"] or (u.kind=="sensor" and u.sensor=="material"):
		_choice(row,"Material",Plan.MATERIALS if u.kind=="hopper" else Plan.choices(),u.material,"Only this material.",_edit.bind("material"))
	if Plan.storage(u) or (u.kind=="firewarden" and u.stored>0):
		row = _row(_fields)
		_spin(row,"Stored",u.stored,0,256,"Initial full cells.",_edit.bind("stored"))
		_spin(row,"Limit",u.capacity,1,256,"Storage capacity in cells.",_edit.bind("capacity"))
		if u.kind=="hopper":
			_choice(row,"Flow",{"both":"Fill then send","in":"Fill","out":"Send"},u.flow,
				"Fill from the inlet or dispense from stock.",_edit.bind("flow"))
	if Plan.KINDS.find(u.kind)<Plan.PROCESSORS and u.kind!="firewarden":
		var items := {0:"None"}
		items.merge(Plan.choices())
		row = _row(_fields)
		for key: String in ["inputs","outputs"]:
			_label(row,"Feed" if key=="inputs" else "Make")
			for i: int in 2:
				_choice(row,"",items,u[key][i] if i<u[key].size() else 0,"%s %d. None removes the slot." % ["Feed" if key=="inputs" else "Product",i+1],_edit.bind(key,i))
		var cats := {-1:"Default",0:"None"}
		cats.merge(Plan.choices())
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
		_choice(row,"",sources,u.links[i] if i<u.links.size() else 0,"Link %d. Switch, sensor or last accepted operation." % (i+1),_edit.bind("links",i))
	if _original.get(u.id,{}).get("existing",false):
		_notice.text = "Move and Remove also edit the original Metal plate unless Keep old Metal is checked."
	if u.kind in ["switch","sensor"]:
		_notice.text += " Link by number or drive a liquid device."
	elif u.kind=="firewarden":
		_notice.text += " Persistent needs stored Water." if u.mode=="persistent" else " Finite and extended use sealed charges. Leave Stored at zero."
	else: _notice.text += " Ports are offsets. Second items use the cells above them. Broken links stop the line."
