extends Control

# An optional frame around the Workbench. No additional painter or input route.
const PLANES := ["play","scripted","effects","background"]
const DECORATIVE := ["Brush","Eraser","Line","Rectangle","Outline","Select","Paste"]
const GROUPS := [
	["Draw","Brush","Eraser","Line","Curve","Rectangle","Outline","Taper Line","Mirror Line"],
	["Edit","Select","Fill","Copy","Paste","Undo","Redo","Flip H","Flip V","Rotate 90","Repeat Stamp"],
	["Surface","Gradient","Texture","Pattern","Contour","Replace Material","Gallery Stamp","Creative…"],
]
const SHORT := {"Replace Material":"Replace","Gallery Stamp":"Gallery","Repeat Stamp":"Repeat","Mirror Line":"Mirror","Taper Line":"Taper","Rectangle":"Rect","Rotate 90":"Rotate"}
const COMMANDS := {"Actors":"actors","Boating":"boats","Flight":"pixelflyers","Structures":"mechanics",
	"Generate":"generator","Blueprints":"architecture","Art batches":"art","STRATA":"strata"}
const ACCENT := Color("79e5d0")
var wb: Control
var layout: Node
var frame: Control
var margins: Vector2
var tools: Button
var meters: Button

var left: VBoxContainer
var right: VBoxContainer
var dock: VBoxContainer
var search: LineEdit
var palette: ItemList
var primary: Button
var secondary: Button
var second := false
var status: Label
var target: Label
var layers := {}
var buttons := {}
var group_buttons := {}
var swatches := {}
var _last_material := Vector2i(-1,-1)
var _remaining := 0.0

func mount(bench: Control, owner_layout: Node, row: Container) -> void:
	name = "WorkbenchStudio"
	wb = bench
	layout = owner_layout
	frame = wb.host.get_node("Layout")
	margins = Vector2(frame.offset_left,frame.offset_right)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tools = _button(row,"Hide studio",func() -> void: show_tools(not visible))
	tools.clip_text = false
	tools.size_flags_horizontal = SIZE_SHRINK_BEGIN
	meters = _button(row,"Instruments",func() -> void:
		layout.studio_instruments = meters.button_pressed
		wb._last_status_ms = -1000)
	meters.toggle_mode = true
	meters.clip_text = false
	meters.size_flags_horizontal = SIZE_SHRINK_BEGIN
	meters.tooltip_text = "Show boating, flight and performance readouts while editing"
	left = _panel("StudioTools")
	right = _panel("StudioInspector")
	for group: Array in GROUPS:
		_title(left,group.front())
		var grid := _grid(left)
		for caption: String in group.slice(1):
			var item := _button(grid,SHORT.get(caption,caption),_edit.bind(caption))
			buttons[caption] = item
			item.tooltip_text = caption
			item.toggle_mode = caption in wb.paint_editor.TOOLS
	_title(left,"Workbench")
	var controls := _grid(left)
	for caption: String in COMMANDS:
		var item := _button(controls,caption,_action.bind("tools."+COMMANDS[caption]))
		item.tooltip_text = caption
		group_buttons[caption] = item
	var mark := _button(controls,"Finish",_action.bind("goal.set"))
	mark.tooltip_text = "Set a finish from the current Play selection. Search Finish in Commands for retry, visibility and removal."
	_button(controls,"Save…",func() -> void:
		layout.set_collapsed(false)
		layout.tabs.current_tab = 0
		wb._name.grab_focus()
		wb._name.select_all()).tooltip_text = "Name, save or load a start"
	if wb.get("wideworld") != null:
		_button(left,"Wideworld…",_action.bind("wideworld.open")).tooltip_text = "Open the eight-district map"

	dock = VBoxContainer.new()
	right.add_child(dock)
	_title(dock,"Material")
	var pair := _grid(dock)
	primary = _button(pair,"A",_select_slot.bind(false))
	secondary = _button(pair,"B",_select_slot.bind(true))
	for slot: Button in [primary,secondary]: slot.toggle_mode = true
	_select_slot(false)
	search = LineEdit.new()
	search.placeholder_text = "Find material or ID"
	search.clear_button_enabled = true
	search.text_changed.connect(_filter)
	search.text_submitted.connect(func(_query: String) -> void:
		if palette.item_count > 0: _choose(0))
	dock.add_child(search)
	palette = ItemList.new()
	palette.name = "Swatches"
	palette.custom_minimum_size.y = 176
	palette.size_flags_vertical = SIZE_EXPAND_FILL
	palette.allow_reselect = true
	palette.item_selected.connect(_choose)
	dock.add_child(palette)
	dock.size_flags_vertical = SIZE_EXPAND_FILL
	_filter("")
	_title(dock,"Layer target")
	target = _label(dock)
	for id: String in PLANES:
		var line := HBoxContainer.new()
		dock.add_child(line)
		var pick := _button(line,id.capitalize(),_layer.bind(id,"active"))
		pick.toggle_mode = true
		var eye := _button(line,"Show",_layer.bind(id,"visible"))
		var lock := _button(line,"Lock",_layer.bind(id,"locked"))
		for item: Button in [eye,lock]:
			item.size_flags_horizontal = SIZE_SHRINK_END
			item.clip_text = false
		layers[id] = [pick,eye,lock]
	_button(dock,"STRATA Theatre…",_action.bind("tools.strata"))
	_title(dock,"Cell  /  selection")
	status = _label(dock)
	resized.connect(reflow)
	wb.visibility_changed.connect(_follow_workspace)

func _follow_workspace() -> void:
	if layout.preset == "Studio" and wb.is_visible_in_tree() != visible:
		show_tools(wb.is_visible_in_tree())

func _panel(title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = title
	add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("111c26")
	style.set_border_width_all(1)
	style.border_color = Color("304755")
	style.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel",style)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column

func _grid(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	parent.add_child(grid)
	return grid

func _label(parent: Control) -> Label:
	var item := Label.new()
	item.clip_text = true
	parent.add_child(item)
	return item

func _title(parent: Control, caption: String) -> void:
	var item := _label(parent)
	item.text = caption.to_upper()
	item.add_theme_color_override("font_color",ACCENT)

func _button(parent: Control, caption: String, fn: Callable) -> Button:
	var item := Button.new()
	item.text = caption
	item.clip_text = true
	item.focus_mode = FOCUS_NONE
	item.size_flags_horizontal = SIZE_EXPAND_FILL
	item.add_theme_color_override("font_pressed_color",ACCENT)
	item.pressed.connect(fn)
	parent.add_child(item)
	return item

func activate(value: bool) -> void:
	wb._last_status_ms = -1000
	tools.visible = value
	meters.visible = value

	show_tools(value)

func show_tools(value: bool) -> void:
	if not is_instance_valid(frame): return
	if is_instance_valid(search) and search.has_focus(): search.release_focus()
	visible = value
	set_process(value)
	if not value:
		frame.offset_left = margins.x
		frame.offset_right = margins.y
	if is_instance_valid(tools): tools.text = "Hide studio" if value else "Show studio"
	reflow()

func reflow() -> void:
	if not visible or not is_instance_valid(dock) or not is_instance_valid(palette): return
	theme = wb.theme
	var scale_factor := float(layout.text_scale)/100.0
	var l := roundf(198 * scale_factor)
	var r := roundf(222 * scale_factor)
	var wide := size.x >= 775 + l + r
	if not wide: l = maxf(l,r)
	var slot := right if wide else left
	if dock.get_parent() != slot: dock.reparent(slot,false)
	var a: Control = left.get_parent().get_parent()
	var b: Control = right.get_parent().get_parent()
	a.position = Vector2(6,10)
	a.size = Vector2(l,size.y-20)
	b.visible = wide
	b.position = Vector2(size.x-r-6,10)
	b.size = Vector2(r,size.y-20)
	frame.offset_left = l+14
	frame.offset_right = -r-14 if wide else margins.y
	palette.custom_minimum_size.y = roundf(176 * scale_factor)
	_remaining = 0

func _action(id: String) -> void:
	wb.actions.invoke(id)

func _edit(caption: String) -> void:
	if caption in wb.paint_editor.TOOLS:
		_action("paint."+caption.to_lower().replace(" ","_"))
	elif caption == "Creative…":
		_action("tools.creative")
	else:
		var item: Button = layout._buttons[caption]
		if not item.disabled and not wb.modal_input_blocked():
			wb._commit_field()
			item.pressed.emit()
	_remaining = 0

func _select_slot(value: bool) -> void:
	second = value
	primary.set_pressed_no_signal(not value)
	secondary.set_pressed_no_signal(value)
	_last_material = Vector2i(-1,-1)
	_remaining = 0

func _filter(query: String) -> void:
	palette.clear()
	var menu: OptionButton = wb._material
	var text := query.strip_edges()
	for i: int in menu.item_count:
		if menu.is_item_separator(i) or menu.is_item_disabled(i): continue
		var id := menu.get_item_id(i)
		var label := menu.get_item_text(i)
		if text.is_valid_int():
			if id != int(text): continue
		elif not text.is_empty() and not label.containsn(text): continue
		if not swatches.has(id) and id >= 0 and id < CyberMaterialAppearanceLut.BASE_RGBA8.size():
			var sample := Image.create(14,14,false,Image.FORMAT_RGBA8)
			sample.fill(Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id]))
			swatches[id] = ImageTexture.create_from_image(sample)
		var index := palette.add_item(label,swatches.get(id))
		palette.set_item_metadata(index,id)
		palette.set_item_tooltip(index,label+"\n"+menu.get_item_tooltip(i))
	_last_material = Vector2i(-1,-1)
	_remaining = 0

func _choose(index: int) -> void:
	if wb.modal_input_blocked() or wb._camera_gesture_active(): return
	var id: int = palette.get_item_metadata(index)
	var editor: Control = wb.paint_editor
	if second:
		var pos: int = editor._secondary_select.get_item_index(id)
		if pos < 0 or not editor.set_procedural_option("secondary",id):
			wb.refuse("Choose a supported secondary material.")
		else: editor._secondary_select.select(pos)
	else: editor.select_material(id)
	_last_material = Vector2i(-1,-1)
	wb._commit_field()
	palette.release_focus()
	_remaining = 0

func _layer(id: String, key: String) -> void:
	if wb.modal_input_blocked() or wb._camera_gesture_active(): return
	if not is_instance_valid(wb.strata): return
	for plane: Dictionary in wb.strata.tool_layers():
		if plane.id != id: continue
		if key == "active": wb.strata.select_layer(id)
		else: wb.strata.set_layer_option(id,key,not plane[key])
	_remaining = 0

func _process(delta: float) -> void:
	_remaining -= delta
	if _remaining > 0: return
	_remaining = 0.08
	var editor: Control = wb.paint_editor
	var ids := Vector2i(editor.material_id,editor.procedural_options.secondary)
	if ids != _last_material:
		_last_material = ids
		for slot: int in 2:
			var chip: Button = [primary,secondary][slot]
			var label: String = wb.host.material_name(ids[slot]).capitalize()
			if label.length() > 9: label = "#"+str(ids[slot])
			chip.text = ("B  " if slot else "A  ")+label
			chip.tooltip_text = ("Secondary for patterns and replacement" if slot else "Primary paint")+" · "+wb.host.material_name(ids[slot]).capitalize()
			chip.icon = swatches.get(ids[slot])
		palette.deselect_all()
		for i: int in palette.item_count:
			if palette.get_item_metadata(i) == ids[int(second)]:
				palette.select(i)
				palette.ensure_current_is_visible()
				break
	var planes: Array = wb.strata.tool_layers() if is_instance_valid(wb.strata) else []
	var active: String = wb.strata.active_layer() if not planes.is_empty() else "play"
	var physical := active == "play"
	for id: String in PLANES: layers[id][0].get_parent().visible = not planes.is_empty()
	target.text = "Play · native physics" if physical else active.capitalize()+" · visual"
	for plane: Dictionary in planes:
		var row: Array = layers[plane.id]
		row[0].set_pressed_no_signal(plane.id == active)
		row[1].text = "Hide" if plane.visible else "Show"
		row[2].text = "Unlock" if plane.locked else "Lock"
		if plane.id == active:
			if not plane.shown: target.text = active.capitalize()+" · hidden"
			elif plane.locked: target.text = active.capitalize()+" · locked"
	for caption: String in buttons:
		var item: Button = buttons[caption]
		if item.toggle_mode:
			item.disabled = not physical and caption not in DECORATIVE
			item.set_pressed_no_signal(editor.paint_mode_active() and caption == editor.tool_name())
		else: item.disabled = layout._buttons[caption].disabled
	var rect: Rect2i = editor.selection if physical else wb.strata.selection
	var point: Vector2i = editor.cursor if physical else wb.strata.cursor
	var detail := "%d × %d at %d, %d" % [rect.size.x,rect.size.y,rect.position.x,rect.position.y] if rect.has_area() else "No selection"
	status.text = ("X %d   Y %d" % [point.x,point.y] if point.x >= 0 else "Outside canvas")+"\n"+detail
