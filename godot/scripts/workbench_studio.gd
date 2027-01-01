extends Control

# An optional frame around the Workbench. No additional painter or input route.
const Rulers = preload("res://scripts/workbench_studio_rulers.gd")
const PLANES := ["play","scripted","effects","background"]
const DECORATIVE := ["GEN brush","Brush","Eraser","Line","Rectangle","Outline","Select","Paste","Flip H","Flip V","Rotate 90","Repeat Stamp"]
const GROUPS := [
	["Draw","Brush","GEN brush","Eraser","Line","Curve","Rectangle","Outline","Taper Line","Mirror Line"],
	["Edit","Select","Fill","Copy","Paste","Undo","Redo","Flip H","Flip V","Rotate 90","Repeat Stamp","Tile"],
	["Surface","Gradient","Texture","Pattern","Contour","Replace Material","Gallery Stamp","Creative…"],
]
const SHORT := {"Replace Material":"Replace","Gallery Stamp":"Gallery","Repeat Stamp":"Repeat","Mirror Line":"Mirror","Taper Line":"Taper","Rectangle":"Rect","Rotate 90":"Rotate"}
const COMMANDS := {"Actors":"actors","Boating":"boats","Flight":"pixelflyers","Structures":"mechanics",
	"Generate":"generator","Blueprints":"architecture","Art batches":"art","STRATA":"strata"}
const ACCENT := Color("79e5d0")
const HINT := Color("90acbd")
const ALERT := Color("ffcb86")
# Tiny line icons share one 16-unit drawing grid. Retain readable names and
# tooltips even if SVG support is absent from a platform build.
const GLYPHS := {
	"Brush":"M2 14L5 13 14 4 12 2 3 11Z M9 5L11 7",
	"Eraser":"M6 13L2 9 9 2 14 7 8 13H14 M5 6L10 11",
	"Line":"M3 13L13 3 M2 12V14H4 M12 2H14V4",
	"Curve":"M2 13Q3 1 14 3 M2 12V14H4 M12 2H14V4",
	"Rectangle":"M2 3H14V13H2Z M3 5H13 M3 7H13 M3 9H13 M3 11H13",
	"Outline":"M2 3H14V13H2Z",
	"Taper Line":"M2 11L14 2 5 14Z",
	"Mirror Line":"M2 4L6 11 M14 4L10 11 M8 2V5 M8 7V9 M8 11V14",
	"Select":"M2 5V2H5 M11 2H14V5 M14 11V14H11 M5 14H2V11 M2 8H2.1 M14 8H14.1 M8 2H8.1 M8 14H8.1",
	"Fill":"M1 9L7 3 12 8 6 14Z M4 1L8 6 M3 9H10 M14 10L13 13H15Z",
	"Copy":"M5 5H13V14H5Z M3 11H2V2H10V3",
	"Paste":"M5 3H2V14H13V3H10 M5 2H10V5H5Z M5 8H10 M5 11H9",
	"Undo":"M6 2L2 6 6 10 M2 6H9Q14 6 14 10Q14 14 8 14",
	"Redo":"M10 2L14 6 10 10 M14 6H7Q2 6 2 10Q2 14 8 14",
	"Flip H":"M2 3L6 12H2Z M14 3L10 12H14Z M8 2V14",
	"Flip V":"M3 2L12 6H3Z M3 14L12 10H3Z M2 8H14",
	"Rotate 90":"M2 6V2L6 6H2 M3 5Q5 1 10 2Q15 3 14 9L12 12 M3 9H8V14H3Z",
	"Repeat Stamp":"M2 2H6V6H2Z M10 2H14V6H10Z M2 10H6V14H2Z M10 10H14V14H10Z",
	"Tile":"M1 1H15V15H1Z M1 8H15 M8 1V15",
	"Gradient":"M2 3V13 M4 3V13 M6 3V13 M9 3V13 M13 3V13",
	"Texture":"M3 3H4 M9 3H9.5 M13 5H13.5 M6 7H7 M3 11H3.5 M11 10H12 M8 13H8.5",
	"Pattern":"M2 2L8 8 14 2 M2 8L8 14 14 8",
	"Contour":"M1 9C11 10 3 2 14 2 M1 13C14 14 6 6 14 6 M9 14L14 10",
	"Replace Material":"M2 5H14L11 2 M14 11H2L5 14",
	"Gallery Stamp":"M2 3H14V13H2Z M2 11L6 7 9 10 11 8 14 11 M10 5H11",
	"Creative…":"M2 4H7 M11 4H14 M2 12H5 M9 12H14 M7 2H11V6H7Z M5 10H9V14H5Z",
}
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
const Help = preload("res://scripts/material_renaissance_help.gd")
var family := OptionButton.new()
var dropper: Button
var swap: Button
var second := false
var status: Label
var target: Label
var layers := {}
var buttons := {}
var group_buttons := {}
var swatches := {}
var rulers := Rulers.new()
var ruler_button: Button
var tools_tab: Button
var palette_tab: Button
var _tabs: GridContainer
var _aside: VBoxContainer
var _operations: VBoxContainer
var _grid_button: Button
var compare: Button
var play_button: Button

var _palette_first := false
var scene_mode := false
var scene_button: Button
var kits_button: Button
var drive_button: Button


var paint_button: Button
var composer: RefCounted
var paint_controls: Array[Node] = []

var _single := false
var _zoom: Label
var _mode: Label
var _material_title: Label
var _scale := 0.0
var _source_theme: Theme
var _last_material := Vector2i(-1,-1)
var _remaining := 0.0

func mount(bench: Control, owner_layout: Node, row: Container) -> void:
	name = "WorkbenchStudio"
	wb = bench
	layout = owner_layout
	frame = wb.host.get_node("Layout")
	margins = Vector2(frame.offset_left,frame.offset_right)
	paint_controls = row.get_children()

	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tools = _button(layout.quick_actions,"Hide studio",func() -> void: show_tools(not visible))
	tools.clip_text = false
	tools.size_flags_horizontal = SIZE_SHRINK_BEGIN
	meters = _button(layout.quick_actions,"Instruments",func() -> void:
		layout.studio_instruments = meters.button_pressed
		wb._last_status_ms = -1000)
	meters.toggle_mode = true
	meters.clip_text = false
	meters.size_flags_horizontal = SIZE_SHRINK_BEGIN
	meters.tooltip_text = "Show boating, flight and performance readouts while editing"
	left = _panel("StudioTools")
	right = _panel("StudioInspector")
	rulers.mount(wb, frame)
	_tabs = _grid(_aside)
	_aside.move_child(_tabs, 0)
	var mode := _grid(_aside)
	mode.columns = 4

	_aside.move_child(mode, 0)
	paint_button = _button(mode,"Paint",set_scene_mode.bind(false))
	scene_button = _button(mode,"Scene",set_scene_mode.bind(true))
	kits_button = _button(mode,"Kits",set_scene_mode.bind(true,true))
	kits_button.toggle_mode = true
	drive_button = _button(mode,"Drive",set_scene_mode.bind(true,false,true))
	drive_button.toggle_mode = true
	drive_button.tooltip_text = "Operate machinery, work a towline and see real load transfer."

	kits_button.tooltip_text = "Save a group of actors and stamp it onto this or another map."

	paint_button.toggle_mode = true
	paint_button.button_pressed = true
	scene_button.toggle_mode = true
	scene_button.tooltip_text = "Compose a cast on this World. Place, tune, pilot and test an authored start."

	tools_tab = _button(_tabs,"Tools",show_palette.bind(false))
	palette_tab = _button(_tabs,"Palette",show_palette.bind(true))
	tools_tab.toggle_mode = true
	palette_tab.toggle_mode = true
	_operations = VBoxContainer.new()
	_operations.add_theme_constant_override("separation", 3)
	left.add_child(_operations)
	_mode = _title(_operations,"Paint")
	wb.paint_editor.gen_brush = preload("res://scripts/workbench_gen_brush.gd").new()
	_operations.add_child(wb.paint_editor.gen_brush)
	wb.paint_editor.gen_brush.mount(wb.paint_editor)
	var assets := _grid(_operations)
	wb.paint_editor.review = preload("res://scripts/workbench_art_review.gd").new()
	_operations.add_child(wb.paint_editor.review)
	wb.paint_editor.review.mount(wb.paint_editor)
	_button(assets,"Parts + art",wb.paint_editor.review.open).tooltip_text = "Build a lining, truss, kiln or repair station. Compare art proposals and adopt checked parts."
	_button(assets,"Worldsmith…",_action.bind("studio.worldsmith")).tooltip_text = "Keep a working part of a map as a piece and build with it anywhere"
	_button(assets,"Patterns…",_action.bind("studio.patterns")).tooltip_text = "Stamp, tile and draw ribbons on decorative layers"

	for group: Array in GROUPS:
		if group.front() != "Draw": _title(_operations,group.front())
		var grid := _grid(_operations)
		for caption: String in group.slice(1):
			var item := _button(grid,SHORT.get(caption,caption),_edit.bind(caption))
			buttons[caption] = item
			item.tooltip_text = caption
			item.toggle_mode = caption in wb.paint_editor.TOOLS
			item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title(_operations,"Workbench")
	var skip := _button(_operations,"Skip Empty on paste",func() -> void:
		var original: CheckBox = wb.paint_editor._transparent_paste
		original.button_pressed = not original.button_pressed)
	skip.toggle_mode = true
	skip.tooltip_text = wb.paint_editor._transparent_paste.tooltip_text
	skip.set_pressed_no_signal(wb.paint_editor._transparent_paste.button_pressed)
	wb.paint_editor._transparent_paste.toggled.connect(skip.set_pressed_no_signal)

	var controls := _grid(_operations)
	for caption: String in COMMANDS:
		var item := _button(controls,caption,_action.bind("tools."+COMMANDS[caption]))
		item.tooltip_text = caption
		group_buttons[caption] = item
	var mark := _button(controls,"Finish",_action.bind("goal.set"))
	play_button = _button(controls,"Test play",func() -> void:
		_action("play.return" if wb.test_play.child else "play.test"))
	play_button.visible = not OS.has_feature("web")
	play_button.tooltip_text = "Try a disposable copy of the paused authored start. Close it to resume editing."
	compare = _button(controls,"Play only",_action.bind("studio.isolate"))
	compare.toggle_mode = true
	compare.tooltip_text = "Compare this same view without scenery. Preserves camera, visibility, current layer and history."

	mark.tooltip_text = "Set a finish from the current Play selection. Search Finish in Commands for retry, visibility and removal."
	_button(controls,"Save…",func() -> void:
		layout.set_collapsed(false)
		layout.tabs.current_tab = 0
		wb._name.grab_focus()
		wb._name.select_all()).tooltip_text = "Name, save or load a start"
	_button(controls,"Wideworld…",_action.bind("wideworld.open")).tooltip_text = "Open the eight-district map"
	_button(controls,"Fit World",_action.bind("camera.fit_world")).tooltip_text = "Show the complete canvas · Home"
	ruler_button = _button(controls,"Rulers",func() -> void: set_rulers(ruler_button.button_pressed))
	ruler_button.toggle_mode = true
	ruler_button.set_pressed_no_signal(true)
	ruler_button.tooltip_text = "Cell coordinates, pointer and selection on the active layer"
	_grid_button = _button(controls,"Grid",_action.bind("workspace.blueprint"))
	_grid_button.toggle_mode = true
	_grid_button.tooltip_text = "Toggle blueprint backdrop on the single Play plane"

	dock = VBoxContainer.new()
	right.add_child(dock)
	_material_title = _title(dock,"Material")
	var pair := _grid(dock)
	primary = _button(pair,"A",_select_slot.bind(false))
	secondary = _button(pair,"B",_select_slot.bind(true))
	for slot: Button in [primary,secondary]: slot.toggle_mode = true
	_select_slot(false)
	var filters := HBoxContainer.new()
	dock.add_child(filters)
	family.fit_to_longest_item = false
	family.size_flags_horizontal = SIZE_EXPAND_FILL
	family.size_flags_stretch_ratio = 2.0
	family.focus_mode = FOCUS_NONE
	for title: String in ["All stock","New · 72","Build","Sort","Living","Signal","Finishes"]:
		family.add_item(title)
	family.tooltip_text = "Show all materials, one new family, or finishes across the catalogue."
	family.item_selected.connect(func(_i: int) -> void: _filter(search.text))
	filters.add_child(family)
	dropper = _button(filters,"Pick",_pick)
	dropper.tooltip_text = "Sample the stored material and finish from one Play cell, including after reopen."
	dropper.toggle_mode = true
	swap = _button(filters,"Swap",_swap)
	swap.tooltip_text = "Swap A and B, including finishes. Paint with A."
	search = LineEdit.new()
	search.placeholder_text = "Name, finish, use or ID"
	search.clear_button_enabled = true
	search.text_changed.connect(_filter)
	search.text_submitted.connect(func(_query: String) -> void:
		if palette.item_count > 0: _choose(0))
	dock.add_child(search)
	wb.paint_editor.shelf = preload("res://scripts/workbench_surface_shelf.gd").new()
	dock.add_child(wb.paint_editor.shelf)
	wb.paint_editor.shelf.mount(wb.paint_editor)
	palette = ItemList.new()
	palette.name = "Swatches"
	palette.custom_minimum_size.y = 176
	palette.size_flags_vertical = SIZE_EXPAND_FILL
	palette.allow_search = false
	palette.add_theme_color_override("font_selected_color",Color("e9fff9"))
	palette.add_theme_constant_override("v_separation",2)
	for state: String in ["selected","selected_focus"]:
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("205750")
		palette.add_theme_stylebox_override(state,fill)
	palette.allow_reselect = true
	palette.allow_rmb_select = false
	palette.item_clicked.connect(func(index: int,_point: Vector2,button: int) -> void:
		if button != MOUSE_BUTTON_RIGHT or wb.modal_input_blocked() or wb._camera_gesture_active(): return
		_select_slot(true)
		_choose(index)
		wb.paint_editor.shelf.compare.button_pressed = true)
	palette.item_selected.connect(_choose)
	dock.add_child(palette)
	dock.size_flags_vertical = SIZE_EXPAND_FILL
	_filter("")
	_title(dock,"Layers")
	target = _label(dock)
	for id: String in PLANES:
		var line := HBoxContainer.new()
		dock.add_child(line)
		var pick := _button(line,id.capitalize(),_layer.bind(id,"active"))
		pick.toggle_mode = true
		var eye := _button(line,"Show",_layer.bind(id,"visible"))
		var lock := _button(line,"Lock",_layer.bind(id,"locked"))
		pick.tooltip_text = "Edit %s" % id.capitalize()
		for item: Button in [eye,lock]:
			item.size_flags_horizontal = SIZE_SHRINK_END
			item.clip_text = false
			item.toggle_mode = true
		layers[id] = [pick,eye,lock]
	_button(dock,"STRATA Theatre…",_action.bind("tools.strata"))
	_zoom = _title(dock,"Cell  /  selection")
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
	style.bg_color = Color("101b25")
	style.set_border_width_all(1)
	style.border_color = Color("304755")
	style.set_content_margin_all(7)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel",style)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	if title == "StudioTools": _aside = stack
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column

func _grid(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",3)
	grid.add_theme_constant_override("v_separation",3)
	parent.add_child(grid)
	return grid

func _label(parent: Control) -> Label:
	var item := Label.new()
	item.clip_text = true
	parent.add_child(item)
	return item

func _title(parent: Control, caption: String) -> Label:
	var item := _label(parent)
	item.text = caption.to_upper()
	item.add_theme_color_override("font_color",ACCENT)
	return item

func _button(parent: Control, caption: String, fn: Callable) -> Button:
	var item := Button.new()
	item.text = caption
	item.clip_text = true
	item.focus_mode = FOCUS_NONE
	item.size_flags_horizontal = SIZE_EXPAND_FILL
	item.add_theme_color_override("font_pressed_color",ACCENT)
	item.add_theme_color_override("icon_normal_color",HINT)
	item.add_theme_color_override("icon_pressed_color",ACCENT)
	item.add_theme_color_override("icon_hover_pressed_color",ACCENT)
	item.pressed.connect(fn)
	parent.add_child(item)
	return item

func activate(value: bool) -> void:
	if not value and scene_mode: set_scene_mode(false)

	wb._last_status_ms = -1000
	tools.visible = value
	meters.visible = value

	show_tools(value)

func set_scene_mode(value: bool, kits: bool = false, driving: bool = false, design: bool = false) -> void:
	if is_instance_valid(wb.patterns) and wb.patterns.opened: wb.patterns.close()
	if is_instance_valid(wb.worldsmith): wb.worldsmith.close()

	if value and composer == null:
		composer = preload("res://scripts/workbench_scene_composer.gd").new()
		composer.mount(self)
		wb.scene_composer = composer
	if scene_mode != value:
		_release_focus()
		_palette_first = false
		scene_mode = value
		composer.activate(value and visible)
		left.get_parent().scroll_vertical = 0
		right.get_parent().scroll_vertical = 0
	paint_button.set_pressed_no_signal(not value)
	scene_button.set_pressed_no_signal(value and not kits and not driving and not design)
	if composer != null and composer.designing != design:
		_palette_first = false
		composer.set_designer(design)
		left.get_parent().scroll_vertical = 0
	drive_button.set_pressed_no_signal(value and driving)
	if composer != null and composer.driving != driving:
		_palette_first = false
		composer.set_driving(driving)
		left.get_parent().scroll_vertical = 0
	kits_button.set_pressed_no_signal(value and kits)
	if composer != null and composer.packing != kits:
		_palette_first = false
		composer.set_packing(kits)
		left.get_parent().scroll_vertical = 0
	for item: Control in paint_controls: item.visible = not value
	layout.compose_button.visible = not value
	reflow()


func show_tools(value: bool) -> void:
	if not value and is_instance_valid(wb.patterns) and wb.patterns.opened: wb.patterns.close()
	if not value and is_instance_valid(wb.worldsmith): wb.worldsmith.close()

	if not is_instance_valid(frame): return
	_release_focus()
	visible = value
	set_process(value)
	if scene_mode: composer.activate(value)

	if not value:
		frame.offset_left = margins.x
		frame.offset_right = margins.y
		if is_instance_valid(rulers): rulers.configure(false,1.0)
	if is_instance_valid(tools): tools.text = "Hide studio" if value else "Show studio"
	reflow()


func _release_focus() -> void:
	if not is_inside_tree(): return

	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and is_ancestor_of(focus): focus.release_focus()

	if is_instance_valid(search) and search.has_focus(): search.release_focus()
	if is_instance_valid(palette) and palette.has_focus(): palette.release_focus()


func _exit_tree() -> void:
	if is_instance_valid(rulers) and not rulers.is_queued_for_deletion(): rulers.queue_free()


func set_rulers(value: bool) -> void:
	ruler_button.set_pressed_no_signal(value)
	reflow()


func show_palette(value: bool) -> void:
	_palette_first = value
	_sync_tabs()
	var scroll: ScrollContainer = left.get_parent()
	scroll.scroll_vertical = 0


func _sync_tabs() -> void:
	_tabs.visible = _single
	tools_tab.set_pressed_no_signal(not _palette_first)
	palette_tab.set_pressed_no_signal(_palette_first)
	tools_tab.text = ("Course" if composer.designing else "Drive" if composer.driving else "Kits" if composer.packing else "Library") if scene_mode else "Tools"
	palette_tab.text = "Cast" if scene_mode else "Palette"
	var arranging: bool = is_instance_valid(wb.patterns) and wb.patterns.opened
	if is_instance_valid(wb.worldsmith):
		var building: bool = wb.worldsmith.opened
		wb.worldsmith.visible = building and not scene_mode and (not _single or not _palette_first)
		if building: tools_tab.text = "Worldsmith"
		arranging = arranging or building
	if is_instance_valid(wb.patterns):
		wb.patterns.visible = wb.patterns.opened and not scene_mode and (not _single or not _palette_first)
		if wb.patterns.opened: tools_tab.text = "Patterns"
	_operations.visible = not arranging and not scene_mode and (not _single or not _palette_first)
	dock.visible = not scene_mode and (not _single or _palette_first)
	if composer != null:
		var show_left := scene_mode and (not _single or not _palette_first)
		composer.live.visible = show_left and composer.driving
		if composer.designer != null: composer.designer.visible = show_left and composer.designing
		composer.library.visible = show_left and not composer.packing and not composer.driving and not composer.designing
		composer.kits.visible = show_left and composer.packing
		composer.inspector.visible = scene_mode and (not _single or _palette_first)
	if not dock.visible and not scene_mode: _release_focus()


func _style(factor: float) -> void:
	if _source_theme == wb.theme and _scale == factor: return
	_source_theme = wb.theme
	var skin: Theme = wb.theme.duplicate() if wb.theme != null else Theme.new()
	for state: String in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style := StyleBoxFlat.new()
		var on := state in ["pressed","hover_pressed"]
		style.bg_color = Color("1a4241") if on else Color("152431")
		if state == "disabled": style.bg_color = Color("101b25")
		if state.begins_with("hover"): style.bg_color = style.bg_color.lightened(0.08)
		style.border_color = Color("51bda9") if on else Color("273d4c")
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		style.set_content_margin_all(3)
		style.content_margin_left = 5
		style.content_margin_right = 5
		skin.set_stylebox(state,"Button",style)
	skin.set_color("font_color","Button",Color("d0dce4"))
	skin.set_color("font_hover_pressed_color","Button",ACCENT)
	theme = skin
	if _scale == factor: return
	_scale = factor
	_last_material = Vector2i(-1,-1)
	for caption: String in GLYPHS:
		var icon := Image.new()
		var xml := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><path stroke="white" stroke-width="1.4" fill="none" stroke-linecap="round" stroke-linejoin="round" d="%s"/></svg>' % GLYPHS[caption]
		if icon.load_svg_from_string(xml, factor) == OK:
			buttons[caption].icon = ImageTexture.create_from_image(icon)


func reflow() -> void:
	if not visible or not is_instance_valid(dock) or not is_instance_valid(palette): return
	var scale_factor := float(layout.text_scale)/100.0
	_style(scale_factor)
	rulers.configure(ruler_button.button_pressed,scale_factor)
	var gutter: int = rulers.gutter + 2 if rulers.visible else 0
	var l := roundf((250 if scene_mode else 276 if is_instance_valid(wb.worldsmith) and wb.worldsmith.opened else 210) * scale_factor)
	var r := roundf((258 if scene_mode else 234) * scale_factor)
	_single = size.x < (640 if scene_mode else 740) + l + r + gutter
	if _single: l = maxf(l,r)
	var slot := left if _single else right
	if search.has_focus() or palette.has_focus(): _palette_first = true
	if dock.get_parent() != slot: dock.reparent(slot,false)
	if composer != null and composer.inspector.get_parent() != slot: composer.inspector.reparent(slot,false)

	_sync_tabs()
	var a: Control = _aside.get_parent()
	var b: Control = right.get_parent().get_parent().get_parent()
	a.position = Vector2(6,10)
	a.size = Vector2(l,size.y-20)
	b.visible = not _single
	b.position = Vector2(size.x-r-6,10)
	b.size = Vector2(r,size.y-20)
	frame.offset_left = l+14+gutter
	frame.offset_right = margins.y if _single else -r-14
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

func _basis(value: int) -> String:
	return wb.host.material_name(value & 65535).capitalize()


func _name_of(value: int) -> String:
	var finish := CyberMaterialFinish.finish_of(value)
	return _basis(value) + (" · "+CyberMaterialFinish.label(finish) if finish else "")


func _matches(words: PackedStringArray, haystack: String) -> bool:
	for word: String in words:
		if not haystack.containsn(word): return false
	return true


func _swatch(value: int) -> Texture2D:
	if swatches.has(value): return swatches[value]
	var id := value & 65535
	if id >= CyberMaterialAppearanceLut.BASE_RGBA8.size(): return null
	var sample := Image.create(14,14,false,Image.FORMAT_RGBA8)
	var finish := CyberMaterialFinish.finish_of(value)
	if finish:
		var row: Array = CyberMaterialFinish.ROWS[finish-1]
		sample.fill(Color.hex(row[6]))
		sample.fill_rect(Rect2i(0,0,3,14),Color.hex(row[5]))
		sample.fill_rect(Rect2i(11,0,3,14),Color.hex(row[7]))
	else:
		sample.fill(Color.hex(CyberMaterialAppearanceLut.BASE_RGBA8[id]))
	swatches[value] = ImageTexture.create_from_image(sample)
	return swatches[value]


func _filter(query: String) -> void:
	palette.clear()
	var menu: OptionButton = wb._material
	var text := query.strip_edges()
	var words := text.replace("-"," ").replace("#","").split(" ",false)
	var group := family.selected
	var hits := [[],[],[]]
	for i: int in menu.item_count:
		if menu.is_item_separator(i) or menu.is_item_disabled(i): continue
		var id := menu.get_item_id(i)
		if id < 0 or (text.is_valid_int() and id != int(text)): continue
		var sub := id-254
		var value := id
		var category := 0
		if id >= 302:
			category = 2
		elif id >= 254:
			category = 2 if sub < 16 else 3 if sub < 24 else 4 if sub < 32 else 5
		elif id >= 238:
			category = 2 if id < 246 else 4 if id < 250 else 5
		if group == 1 and category == 0: continue
		if group in [2,3,4,5] and category != group: continue
		var label := menu.get_item_text(i)
		var help := Help.for_material(id)
		if help.is_empty(): help = menu.get_item_tooltip(i)
		var number := str(id)
		var query_words := words.duplicate()
		if number in query_words: query_words.remove_at(query_words.find(number))
		var direct := text.is_valid_int() or _matches(query_words,label.replace("-"," "))
		var rows := CyberMaterialFinish.for_base(id)
		if group != 6 and direct:
			hits[0].append([value,label,help])
			if text.is_empty(): continue
		var matched := false
		for row: Array in rows:
			if not direct and not _matches(query_words,label+" "+str(row[3])+" "+str(row[1]).replace("-"," ")): continue
			hits[1].append([CyberMaterialFinish.value(id,row[0]),"↳ "+row[3],label+" · "+row[4]+"\n"+help])
			matched = true
		if not direct and not matched and group != 6 and _matches(words,label+" "+help):
			hits[2].append([value,label,help])
	for bucket: Array in hits:
		for hit: Array in bucket:
			var index := palette.add_item(hit[1],_swatch(hit[0]))
			palette.set_item_metadata(index,hit[0])
			palette.set_item_tooltip(index,_name_of(hit[0])+" · "+str(hit[0]&65535)+"\n"+hit[2]+"\nRight-click to compare as B")
	_material_title.text = "MATERIALS" if text.is_empty() else ("NO MATCHES" if palette.item_count == 0 else "MATCHES   %d" % palette.item_count)
	_last_material = Vector2i(-1,-1)
	_remaining = 0


func _load_choice(value: int, slot_b: bool) -> bool:
	var editor: Control = wb.paint_editor
	var id := value & 65535
	if not CyberMaterialFinish.valid_value(value) or id not in wb.host.simulation_worker.paint_materials(): return false
	if slot_b:
		var pos: int = editor._secondary_select.get_item_index(id)
		if pos < 0 or not editor.set_procedural_option("secondary",value): return false
		editor._secondary_select.select(pos)
	else:
		editor.select_material(id)
		if not editor.select_finish(CyberMaterialFinish.finish_of(value)): return false
	editor._say(("B · " if slot_b else "Paint · ")+_name_of(value))
	_last_material = Vector2i(-1,-1)
	_remaining = 0
	return true


func _choose(index: int) -> void:
	if wb.modal_input_blocked() or wb._camera_gesture_active(): return
	dropper.set_pressed_no_signal(false)
	if not _load_choice(palette.get_item_metadata(index),second): wb.refuse("Unavailable in this runtime.")
	wb._commit_field()
	palette.release_focus()


func _swap() -> void:
	if wb.modal_input_blocked() or wb._camera_gesture_active(): return
	var editor: Control = wb.paint_editor
	var a: int = editor.paint_value()
	var b: int = editor.procedural_options.secondary
	if _load_choice(a,true):
		_load_choice(b,false)
		_select_slot(false)


func _pick() -> void:
	var editor: Control = wb.paint_editor
	if not dropper.button_pressed: return
	if not editor.paint_mode_active() or not wb.host.paused or not wb.strata_play_edit_reason().is_empty() or editor.busy():
		dropper.set_pressed_no_signal(false)
		wb.refuse("Pause on the Play plane to sample a saved material.")
		return
	editor.cancel_preview()
	editor._say("Pick a Play cell · right-click cancels")


func sample_cell(cell: Vector2i, cancel: bool) -> void:
	dropper.set_pressed_no_signal(false)
	if cancel or cell.x < 0 or not wb.strata_play_edit_reason().is_empty(): return
	var target_b := second
	var request: Dictionary = wb.paint_editor.art_context_capture(Rect2i(cell,Vector2i.ONE),func(receipt: Dictionary) -> void:
		if receipt.get("status") != "completed": return
		var value := int(receipt.materials[0])
		if _load_choice(value,target_b):
			if not search.text.is_empty() or family.selected != 0:
				family.select(0)
				search.text = str(value & 65535)
				_filter(search.text)
			wb.paint_editor._say("At %d, %d · %s" % [cell.x,cell.y,_name_of(value)])
		else: wb.refuse("Sampled material unavailable in this palette."),true)
	if not request.ok: wb.refuse(request.error)

func _layer(id: String, key: String) -> void:
	if wb.modal_input_blocked() or wb._camera_gesture_active(): return
	if not is_instance_valid(wb.strata): return
	if is_instance_valid(wb.patterns) and wb.patterns.opened:
		if key == "active" and id == "play": wb.patterns.close()
		else: wb.patterns.cancel()

	for plane: Dictionary in wb.strata.tool_layers():
		if plane.id != id: continue
		if key == "active": wb.strata.select_layer(id)
		else: wb.strata.set_layer_option(id,key,not plane[key])
	_remaining = 0

func _process(delta: float) -> void:
	_remaining -= delta
	if _remaining > 0: return
	_remaining = 0.08
	if scene_mode:
		composer.refresh()
		return

	var editor: Control = wb.paint_editor
	var painting: bool = editor.paint_mode_active()
	var current: String = editor.tool_name() if painting else wb._tool.get_item_text(wb._tool.selected)
	_mode.text = "DRAW   /   "+str(SHORT.get(current,current)) if painting else "CURSOR   /   "+current
	_mode.tooltip_text = current
	if editor.recovery_required():
		_mode.text = "RECOVERY REQUIRED"
		_mode.tooltip_text = "Partial edit · Undo or Restore start before saving."
	_mode.modulate = Color("ffb379") if editor.recovery_required() else Color.WHITE
	var ids := Vector2i(editor.paint_value(),editor.procedural_options.secondary)
	if ids != _last_material:
		_last_material = ids
		for slot: int in 2:
			var chip: Button = [primary,secondary][slot]
			var finish := CyberMaterialFinish.finish_of(ids[slot])
			var label := CyberMaterialFinish.label(finish) if finish else _basis(ids[slot])
			var prefix := "B " if slot else "A "
			chip.tooltip_text = ("Secondary · " if slot else "Paint · ")+_name_of(ids[slot])+" · "+str(ids[slot] & 65535)
			chip.text = prefix + label
			chip.add_theme_font_size_override("font_size",12 if label.length()<12 else 11)
			chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			chip.icon = _swatch(ids[slot])
		palette.deselect_all()
		for i: int in palette.item_count:
			if palette.get_item_metadata(i) == (ids[int(second)] if family.selected == 6 or not search.text.is_empty() else ids[int(second)] & 65535):
				palette.select(i)
				palette.ensure_current_is_visible()
				break
	var planes: Array = wb.strata.tool_layers() if is_instance_valid(wb.strata) else []
	var active: String = wb.strata.active_layer() if not planes.is_empty() else "play"
	var physical := active == "play"
	if not painting or not physical or not wb.host.paused: dropper.set_pressed_no_signal(false)
	play_button.text = "Return" if wb.test_play.child else "Testing…" if wb.test_play.running() else "Test play"
	play_button.disabled = not wb.test_play.child and wb.test_play.running()
	var comparing: bool = not planes.is_empty() and wb.strata.presenter.play_preview
	compare.disabled = planes.is_empty()
	compare.set_pressed_no_signal(comparing)
	compare.text = "Show layers" if comparing else "Play only"

	_grid_button.disabled = not planes.is_empty()
	_grid_button.set_pressed_no_signal(layout.blueprint.enabled and planes.is_empty())
	for id: String in PLANES: layers[id][0].get_parent().visible = not planes.is_empty()
	target.text = "Play · physics · %d edits" % wb.applied.get("edits",[]).size() if physical else active.capitalize()+" · visual"
	target.tooltip_text = "Play owns collisions and simulation. Other layers only draw."
	var blocked := false
	for plane: Dictionary in planes:
		var row: Array = layers[plane.id]
		row[0].set_pressed_no_signal(plane.id == active)
		row[1].text = "Hide" if plane.visible else "Show"
		row[2].text = "Unlock" if plane.locked else "Lock"
		row[1].set_pressed_no_signal(not plane.visible)
		row[2].set_pressed_no_signal(plane.locked)
		row[1].tooltip_text = row[1].text+" "+str(plane.id).capitalize()+" in the layer stack"
		row[2].tooltip_text = row[2].text+" edits on "+str(plane.id).capitalize()
		if plane.id == active:
			if not physical:
				var left := preload("res://scripts/depth/workbench_layer_document.gd").MAX_RECTANGLES-int(plane.rectangles)
				target.text += " · %d left" % left
				target.tooltip_text += "\n%d authored rectangles. Room for %d more." % [plane.rectangles,left]
			blocked = not plane.shown or plane.locked
			if blocked:
				target.text = active.capitalize()+(" · hidden" if not plane.shown else "")+(" · locked" if plane.locked else "")
	if comparing:
		target.text = "Play only · inspect"
		blocked = true
	target.modulate = ALERT if blocked else Color.WHITE
	target.tooltip_text = target.text
	for caption: String in buttons:
		var item: Button = buttons[caption]
		if item.toggle_mode:
			item.disabled = not physical and caption not in DECORATIVE
			item.set_pressed_no_signal(painting and caption == current)
		else: item.disabled = layout._buttons[caption].disabled
	var rect: Rect2i = editor.selection if physical else wb.strata.selection
	var point: Vector2i = editor.cursor if physical else wb.strata.cursor
	var detail := "%d × %d at %d, %d" % [rect.size.x,rect.size.y,rect.position.x,rect.position.y] if rect.has_area() else "No selection"
	status.text = ("X %d   Y %d" % [point.x,point.y] if point.x >= 0 else "Outside canvas")+"\n"+detail
	status.tooltip_text = status.text
	var screen_mapping: Transform2D = wb.host.presentation_camera_screen_transform()
	_zoom.text = "CELL   /   %d%%" % roundi(100.0 * screen_mapping.x.length())
	_zoom.tooltip_text = "Zoom relative to a single screen pixel per World cell."
