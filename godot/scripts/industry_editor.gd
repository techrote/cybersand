extends VBoxContainer

const Shelf = preload("res://scripts/industry_library.gd")
const Heads = Shelf.Heads
const Stock = Heads.Stock
const Catalog = Heads.Catalog
const Kit = preload("res://scripts/deckwalker_kit.gd")
const Preview = preload("res://scripts/industry_preview.gd")
signal note(text: String)
signal changed
var library := Shelf.new()
var tools := Heads.defaults()
var kit := Kit.defaults()
var base := ""
var _index := 0
var _items := ItemList.new()
var _filter := LineEdit.new()
var _preset := OptionButton.new()
var _name := LineEdit.new()
var _tip := Label.new()
var _rack := HBoxContainer.new()
var _remove: Button
var _first: Button
var _power := SpinBox.new()
var _grid := GridContainer.new()
var _preview := Preview.new()
var _rate := Label.new()
var _mode := OptionButton.new()
var _flags := HBoxContainer.new()
var _bins := GridContainer.new()
var _supplies := GridContainer.new()
var _explain := Label.new()
var _shelf_id := -1
var _delete: Button


static func row(parent: Control) -> HBoxContainer:
	var bar := HBoxContainer.new()
	parent.add_child(bar)
	return bar


static func button(parent: Control, caption: String, action: Callable, tip := "") -> Button:
	var control := Button.new()
	control.text = caption
	control.tooltip_text = tip
	control.pressed.connect(action)
	parent.add_child(control)
	return control


static func label(parent: Control, caption: String, tint := Color("9ee1d2")) -> Label:
	var control := Label.new()
	control.text = caption
	control.modulate = tint
	parent.add_child(control)
	return control


static func clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


static func field(parent: Control, spec: Dictionary, current: float, edit: Callable) -> void:
	var title := label(parent,spec.label,Color("c7d7e2"))
	title.tooltip_text = spec.tip
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	var control: Control
	if spec.choices.is_empty():
		var spin := SpinBox.new()
		spin.max_value = spec.max
		spin.min_value = spec.min
		spin.step = spec.step
		spin.value = current
		spin.get_line_edit().select_all_on_focus = true
		spin.get_line_edit().tooltip_text = spec.tip
		spin.value_changed.connect(edit)
		control = spin
	else:
		var options := OptionButton.new()
		options.fit_to_longest_item = false
		options.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		for key: int in spec.choices: options.add_item(spec.choices[key],key)
		options.select(options.get_item_index(int(current)))
		options.item_selected.connect(func(i: int) -> void: edit.call(options.get_item_id(i)))
		control = options
	control.tooltip_text = spec.tip
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.x = 113
	parent.add_child(control)


func _init() -> void:
	var top := row(self)
	label(top,"Rack")
	top.add_child(_rack)
	_rack.size_flags_horizontal = SIZE_EXPAND_FILL
	label(top,"Power %")
	top.add_child(_power)
	_power.min_value = 10
	_power.max_value = 100
	_power.step = 0.1
	_power.value_changed.connect(func(n: float) -> void:
		kit.power = n/100.0
		_update_preview()
		changed.emit())
	var body := row(self)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 218
	body.add_child(list)
	_filter.placeholder_text = "Filter 32 heads"
	_filter.clear_button_enabled = true
	list.add_child(_filter)
	_filter.text_changed.connect(func(_s: String) -> void: _list())
	_items.size_flags_vertical = SIZE_EXPAND_FILL
	_items.custom_minimum_size.y = 290
	list.add_child(_items)
	_items.item_selected.connect(func(i: int) -> void: choose(_items.get_item_metadata(i)))
	var detail := VBoxContainer.new()
	body.add_child(detail)
	detail.size_flags_horizontal = SIZE_EXPAND_FILL
	var presets := row(detail)
	_preset.fit_to_longest_item = false
	_preset.custom_minimum_size.x = 200
	_preset.size_flags_horizontal = SIZE_EXPAND_FILL
	presets.add_child(_preset)
	_preset.get_popup().max_size = Vector2i(0,458)
	_preset.item_selected.connect(_load_preset)
	button(presets,"Original",_reset,"Clear this head’s overrides. Choose Legacy in Resources for original costs and sinks.")
	_delete = button(presets,"Delete copy",_delete_copy,"Remove the selected copy from this computer")
	button(presets,"Copy",_copy,"Copy this head as versioned JSON")
	button(presets,"Paste",_paste,"Inspect a head from clipboard JSON. Apply to use it in this start.")
	var name_row := row(detail)
	name_row.add_child(_name)
	_name.max_length = Heads.NAME_LIMIT
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.text_changed.connect(func(value: String) -> void: _edit(value,"name"))
	button(name_row,"Save copy",_save,"Duplicate this named definition to your personal shelf")
	_remove = button(name_row,"Add",_toggle)
	_first = button(name_row,"Equip first",_equip,"Move to first place or replace the last head on a full rack")
	detail.add_child(_grid)
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation",8)
	var preview_row := row(detail)
	_preview.clip_contents = true
	preview_row.add_child(_preview)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	preview_row.add_child(info)
	for text: Label in [_tip,_rate]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(text)
	_rate.modulate = Color("9ee1d2")


func mount_resources(parent: Control) -> void:
	var line := row(parent)
	label(line,"Supply")
	line.add_child(_mode)
	for mode: String in Stock.MODES: _mode.add_item(mode.capitalize())
	_mode.item_selected.connect(func(i: int) -> void:
		tools.mode = Stock.MODES[i]
		_resources()
		choose(_index)
		changed.emit())
	line.add_child(_flags)
	parent.add_child(_explain)
	_explain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for box: GridContainer in [_supplies,_bins]:
		box.columns = 8
		box.add_theme_constant_override("h_separation",9)
		parent.add_child(box)


func _resources() -> void:
	clear(_flags)
	clear(_bins)
	clear(_supplies)
	_mode.select(Stock.MODES.find(tools.mode))
	if tools.mode == "creative":
		_explain.text = "Unlimited hand tools and construction. Collection still needs room. Installed recipes still require real feedstock and clear outputs."
		return
	if tools.mode == "legacy":
		_explain.text = "Original battery and mounted processor limits. Unedited vacuum, drain and borer discard their cuttings. Use Original on a head to clear its overrides."
		return
	_explain.text = "Starting bins in whole cells. Water tracks exact quantities during play. R spends Coal for charge or draws Water at the nozzle. 0 returns Water. 7 / 8 load and unload a hopper."
	for key: String in Stock.FLAGS:
		var flag := CheckBox.new()
		flag.text = {"charge":"Spend charge","materials":"Spend stock","devices":"Limit mounted devices"}[key]
		flag.button_pressed = tools.stock[key]
		flag.toggled.connect(_stock_edit.bind(key))
		_flags.add_child(flag)
	for spec: Dictionary in Stock.fields(): field(_supplies,spec,tools.stock[spec.key],_stock_edit.bind(spec.key))
	for id: int in Stock.MATERIALS:
		field(_bins,{"label":Stock.MATERIALS[id],"choices":{},"min":0,"max":8192,"step":1,
			"tip":"Initial "+Stock.MATERIALS[id]+" cells. Must fit the bin."},tools.stock.start.get(str(id),0),_bin.bind(str(id)))


func _stock_edit(value: Variant, key: String) -> void:
	tools.stock[key] = value
	if key in Stock.FLAGS:
		_update_preview()
		_list()
	changed.emit()


func _bin(value: float, key: String) -> void:
	if value>0: tools.stock.start[key] = int(value)
	else: tools.stock.start.erase(key)
	changed.emit()


func configure(config: Dictionary, rack: Dictionary) -> void:
	tools = config.duplicate(true)
	kit = rack.duplicate(true)
	_filter.clear()
	_power.set_value_no_signal(kit.power*100)
	library.read()
	_resources()
	choose(Kit.first_index(kit) if not kit.items.is_empty() else 0)


func _rules() -> Dictionary:
	if tools.mode=="finite": return tools.stock
	return {"charge":tools.mode=="legacy","devices":tools.mode=="legacy","materials":false}


func _hint(index: int, item: Dictionary) -> String:
	var rules := _rules()
	var tooltip := Kit.hint(index,item,rules)
	var ammo := Heads.ammo(item)
	if ammo>0:
		tooltip += "\n%s %s" % [Stock.MATERIALS[ammo],"from bins" if rules.materials else "unlimited"]
	return tooltip


func _list() -> void:
	_items.clear()
	for i: int in Catalog.count():
		var entry := Heads.entry(tools,i)
		var caption := "U%02d  %s" % [i+1,entry.name]
		if not _filter.text.is_empty() and (caption+" "+Catalog.name_for(i)+" "+str(entry.category)).findn(_filter.text)<0: continue
		var at := _items.add_item(caption)
		_items.set_item_metadata(at,i)
		_items.set_item_tooltip(at,_hint(i,entry))
		if str(entry.id) in kit.items: _items.set_item_custom_fg_color(at,Color("86edca"))
		if _index==i: _items.select(at)
	_items.ensure_current_is_visible()


func _show_rack() -> void:
	clear(_rack)
	for id: String in kit.items:
		var n := Catalog.index_for(StringName(id))
		var head := Heads.entry(tools,n)
		var slot := button(_rack,"U%02d" % (n+1),choose.bind(n),head.name)
		if id==base: slot.modulate = Color("86edca")
	if kit.items.is_empty(): label(_rack,"No mount")
	_remove.text = "Remove" if base in kit.items else "Add"
	_remove.disabled = base not in kit.items and kit.items.size()>=Kit.LIMIT
	_first.disabled = not kit.items.is_empty() and kit.items[0]==base
	_list()


func _toggle() -> void:
	if base in kit.items: kit.items.erase(base)
	elif kit.items.size()<Kit.LIMIT: kit.items.append(base)
	_show_rack()
	changed.emit()


func _equip() -> void:
	kit.items.erase(base)
	if kit.items.size()>=Kit.LIMIT: kit.items.pop_back()
	kit.items.push_front(base)
	_show_rack()
	changed.emit()


func choose(i: int) -> void:
	_index = i
	base = str(Catalog.USABLE_IDS[i])
	_shelf_id = -1
	_delete.disabled = true
	_preset.clear()
	_preset.add_item("Presets · all heads")
	_preset.set_item_disabled(0,true)
	for preset: Dictionary in Heads.presets():
		_preset.add_item(preset.name+"  /  "+Catalog.name_for(preset.base))
		_preset.set_item_tooltip(_preset.item_count-1,preset.description)
	for entry: Dictionary in library.rows:
		_preset.add_item("Mine · "+entry.values.get("name",Catalog.name_for(entry.base)))
	_preset.select(0)
	_name.text = Heads.entry(tools,i).name
	clear(_grid)
	for spec: Dictionary in Heads.fields(base):
		var current := Heads.value(tools,base,spec.key)
		if spec.key=="collect": current = Heads.entry(tools,i).collect
		field(_grid,spec,current,_edit.bind(spec.key))
	_update_preview()
	_show_rack()


func _update_preview() -> void:
	var item := Heads.entry(tools,_index)
	_preview.head = item
	_preview.power = kit.power
	_preview.queue_redraw()
	var rules := _rules()
	var ammo := Heads.ammo(item)
	var material: String = Stock.MATERIALS.get(ammo,"")
	if material and not rules.materials: material += " unlimited"
	var target: String = Stock.MATERIALS.get(item.get("filter",0),"")
	var detail: String = item.description
	match item.category:
		Catalog.CATEGORY_TOOL:
			if item.has("collect"):
				material = ("Collect " if item.collect else "Sink ")+target
			elif target: material = ("Cut "+target) if not material else target+" → "+material
			detail = "%.1f cells reach" % Preview.reach_cells(item,kit.power)
		Catalog.CATEGORY_PROJECTILE:
			detail = "%.1f cells/s launch" % Preview.launch_speed(item,kit.power)
		Catalog.CATEGORY_OBJECT:
			if item.id==&"firewarden": detail = "Detects nearby Fire and emits Water."
			material = "%.2fs cycle" % item.period
	_tip.text = "U%02d · %s   %s" % [_index+1,Catalog.name_for(_index),detail]
	if not tools.heads.has(base) and not item.has("collect") and item.category!=Catalog.CATEGORY_OBJECT:
		_tip.text += " · "+item.description
	_rate.text = "%s  ·  %.2fs cooldown  ·  %s" % [material.strip_edges() if material else String(item.operation).capitalize(),item.cooldown,
		"%.2f charge" % item.cost if rules.charge and item.cost>0 else "no charge"]
	for i: int in _items.item_count:
		if _items.get_item_metadata(i)==_index:
			_items.set_item_tooltip(i,_hint(_index,item))
			break


func _edit(value: Variant, key: String) -> void:
	if not tools.heads.has(base): tools.heads[base] = {}
	tools.heads[base][key] = value
	_update_preview()
	if key=="name": _list()
	changed.emit()


func _load_preset(i: int) -> void:
	var presets := Heads.presets()
	if i<1: return
	var slot := i-presets.size()-1
	var entry: Dictionary = presets[i-1] if slot<0 else library.rows[slot]
	_adopt(entry)
	_shelf_id = slot
	_delete.disabled = slot<0
	_preset.select(i)
	if slot<0: _tip.text = entry.description


func _adopt(entry: Dictionary) -> void:
	tools.heads[entry.base] = entry.values.duplicate(true)
	_filter.clear()
	choose(Catalog.index_for(StringName(entry.base)))
	changed.emit()


func _reset() -> void:
	tools.heads.erase(base)
	choose(_index)
	changed.emit()


func _save() -> void:
	var error := library.store(base,tools.heads.get(base,{"name":_name.text}))
	if error.is_empty():
		choose(_index)
		_load_preset(_preset.item_count-1)
	note.emit(error if error else "Stored a personal copy. Apply to use the draft in this map.")


func _delete_copy() -> void:
	if _shelf_id<0: return
	var entry := library.rows[_shelf_id]
	var error := library.store(entry.base,entry.values,_shelf_id)
	choose(_index)
	note.emit(error if error else "Removed the personal copy. This start is unchanged.")


func _copy() -> void:
	var source := Shelf.pack(base,tools.heads.get(base,{}))
	if Shelf.parse(source).is_empty():
		note.emit("Correct the settings first.")
		return
	DisplayServer.clipboard_set(source)
	note.emit("Copied a head definition. Paste in another Equipment Lab.")


func _paste() -> void:
	var entry := Shelf.parse(DisplayServer.clipboard_get())
	if entry.is_empty():
		note.emit("Invalid clipboard preset. Use Copy on a valid head.")
		return
	_adopt(entry)
