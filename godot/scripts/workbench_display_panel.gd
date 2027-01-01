extends PopupPanel

## Window mode, render resolution and how big a World cell is on screen.
## "Whole pixels" sizes the view from the pixels the canvas really has, so every cell is an exact
## square and nothing is stretched. Presentation only: no World, save or simulation setting changes.
const FILE := "user://workbench/display.json"
const DEFAULTS := {"cells":"whole","mode":"windowed","size":[1600,900],"render":[0,0],"edges":2,"screen":-1,"fill":true}
const MODES := [["windowed","Window"],["borderless","Borderless fullscreen"],["exclusive","Exclusive fullscreen"]]
const SIZES: Array[Vector2i] = [Vector2i(1280,720),Vector2i(1366,768),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]
const EDGES := [["Off",Viewport.MSAA_DISABLED],["2×",Viewport.MSAA_2X],["4×",Viewport.MSAA_4X],["8×",Viewport.MSAA_8X]]
## Pixels a cell may take. Below one, a pixel stands for a whole number of cells, so a pan never shimmers.
const LADDER: Array[float] = [0.125,1.0/6.0,0.25,1.0/3.0,0.5,1.0,2.0,3.0,4.0,5.0,6.0,7.0,8.0,10.0,12.0,16.0,20.0,24.0,32.0]
var wb: Control
var values := DEFAULTS.duplicate(true)
var _mode := OptionButton.new()
var _screen := OptionButton.new()
var _size := OptionButton.new()
var _size_label: Label
var _cells := OptionButton.new()
var _edges := OptionButton.new()
var _fill := CheckBox.new()
var _state := Label.new()
var _filling := false
var _peek := false
var _canvas := Vector2.ZERO
var _view := Vector2i.ZERO

func mount(bench: Control) -> void:
	wb = bench
	var grid := GridContainer.new()
	grid.columns = 2
	_row(grid,"Window",_mode,"Alt+Enter switches between window and borderless fullscreen from anywhere.")
	for row: Array in MODES: _mode.add_item(row[1])
	_mode.item_selected.connect(func(i: int) -> void: change("mode",MODES[i][0]))
	_row(grid,"Monitor",_screen,"Fullscreen opens here.")
	_screen.item_selected.connect(func(i: int) -> void: change("screen",i-1))
	_size_label = _row(grid,"Size",_size,"Window size, or the resolution drawn in fullscreen and then scaled to the monitor.")
	_size.item_selected.connect(func(i: int) -> void:
		var pick: Vector2i = _size.get_item_metadata(i)
		change("size" if values.mode == "windowed" else "render",[pick.x,pick.y]))
	_row(grid,"Fullscreen",_fill,"Toolbars step aside in fullscreen. Push the pointer against the top edge to bring them back.")
	_fill.text = "Picture fills the monitor"
	_fill.toggled.connect(func(on: bool) -> void: change("fill",on))
	_row(grid,"Cells",_cells,"Whole pixels: the view shows as many cells as fit and each is an exact square. Fit: a fixed view stretched to the canvas, as before.")
	_cells.add_item("Whole pixels · view follows the canvas")
	_cells.add_item("Fit a fixed view to the canvas")
	_cells.item_selected.connect(func(i: int) -> void: change("cells",["whole","fit"][i]))
	_row(grid,"Actor edges",_edges,"Multisampling for turned vehicles, limbs and overlays. Cells are already exact. Vulkan renderers only.")
	for row: Array in EDGES: _edges.add_item(row[0])
	_edges.item_selected.connect(func(i: int) -> void: change("edges",i))
	var box := VBoxContainer.new()
	if OS.has_feature("web"):
		# The page owns the browser window, screen and fullscreen state.
		# Keep the same cell scale control and pixel-aware camera mapping.
		for child: Control in grid.get_children():
			if child == _cells or child is Label and child.text == "Cells": continue
			child.hide()
		var fullscreen := Button.new()
		fullscreen.text = "Toggle browser fullscreen"
		fullscreen.tooltip_text = "Use Escape to leave fullscreen. Browser tools also offers fullscreen."
		fullscreen.pressed.connect(toggle_fullscreen)
		box.add_child(fullscreen)
	box.add_child(grid)
	# One toolbar button serves both panels: two would wrap the Canvas row on a small window with large text.
	var light := Button.new()
	light.text = "Lighting…"
	light.tooltip_text = "Relief, lamp light, shadows and night. Vulkan renderers only."
	light.pressed.connect(func() -> void: hide(); wb.lighting.open.call_deferred())
	box.add_child(light)
	_state.add_theme_font_size_override("font_size",12)
	box.add_child(_state)
	add_child(box)
	wb.add_child(self)
	about_to_popup.connect(refresh)
	# Scripted harnesses pin exact views and window sizes for their comparisons; they opt in with start().
	if get_tree().get_script() != null: values.cells = "fit"
	else: start()

func start() -> void:
	values = DEFAULTS.duplicate(true)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if saved is Dictionary: _admit(saved)
	if OS.has_feature("web"):
		values.mode = "windowed"
	elif saved is Dictionary and DisplayServer.get_name() != "headless": _window()
	_edge_quality()

func _row(grid: GridContainer, title_: String, control: Control, hint: String) -> Label:
	var label := Label.new()
	label.text = title_
	grid.add_child(label)
	control.custom_minimum_size.x = 270
	control.tooltip_text = hint
	grid.add_child(control)
	return label

func _admit(saved: Dictionary) -> void:
	if saved.get("cells") in ["whole","fit"]: values.cells = saved.cells
	if saved.get("fill") is bool: values.fill = saved.fill
	for row: Array in MODES: if saved.get("mode") == row[0]: values.mode = row[0]
	for key: String in ["size","render"]:
		var pair: Variant = saved.get(key)
		if pair is Array and pair.size() == 2 and pair.all(func(v: Variant) -> bool: return v is float and is_finite(v)):
			values[key] = [clampi(int(pair[0]),0,7680),clampi(int(pair[1]),0,4320)]
	if values.size[0] < 640 or values.size[1] < 360: values.size = DEFAULTS.size.duplicate()
	if values.render[0] < 640 or values.render[1] < 360: values.render = [0,0]
	for key: String in ["edges","screen"]:
		if saved.get(key) is float: values[key] = clampi(int(saved[key]),-1 if key == "screen" else 0,EDGES.size()-1 if key == "edges" else 15)

func change(key: String, value: Variant) -> void:
	values[key] = value
	if key in ["mode","size","render","screen"]: _window()
	elif key == "edges": _edge_quality()
	else: _canvas = Vector2.ZERO
	refresh()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FILE.get_base_dir()))
	var file := FileAccess.open(FILE,FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(values))

func toggle_fullscreen() -> bool:
	if OS.has_feature("web"):
		var requested: Variant = JavaScriptBridge.eval("""
(() => {
  const control = document.getElementById('cybersand-browser-fullscreen');
  if (!control || control.disabled || navigator.userActivation?.isActive === false) return false;
  control.click();
  return true;
})()
""",true)
		if not requested: return wb.refuse("Use Browser tools to enter fullscreen. Escape leaves fullscreen.")
		hide()
		return true
	change("mode","borderless" if values.mode == "windowed" else "windowed")
	return true

func _monitor() -> int:
	return values.screen if values.screen >= 0 and values.screen < DisplayServer.get_screen_count() else get_tree().root.current_screen

func _window() -> void:
	var window := get_tree().root
	var screen := _monitor()
	if values.mode == "windowed":
		_render_at(Vector2i.ZERO)
		if window.mode != Window.MODE_WINDOWED: window.mode = Window.MODE_WINDOWED
		var room := DisplayServer.screen_get_usable_rect(screen)
		var frame := DisplayServer.window_get_size_with_decorations()-window.size
		window.size = Vector2i(values.size[0],values.size[1]).min(room.size-frame.max(Vector2i.ZERO))
		window.position = room.position+(room.size-window.size)/2
		return
	if window.current_screen != screen:
		window.mode = Window.MODE_WINDOWED
		window.current_screen = screen
	window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN if values.mode == "exclusive" else Window.MODE_FULLSCREEN
	var wanted := Vector2i(values.render[0],values.render[1])
	_render_at(wanted if wanted != DisplayServer.screen_get_size(screen) else Vector2i.ZERO)

## Draw at a chosen resolution and let the monitor image be scaled from it. Zero is native.
func _render_at(resolution: Vector2i) -> void:
	var window := get_tree().root
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if resolution == Vector2i.ZERO else Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = resolution

func _edge_quality() -> void:
	get_tree().root.msaa_2d = EDGES[values.edges][1] if RenderingServer.get_rendering_device() != null else Viewport.MSAA_DISABLED

func refresh() -> void:
	for i: int in MODES.size(): if MODES[i][0] == values.mode: _mode.select(i)
	_fill.set_pressed_no_signal(values.fill)
	_fill.disabled = values.mode == "windowed"
	_screen.clear()
	_screen.add_item("Where the window is")
	for i: int in DisplayServer.get_screen_count(): _screen.add_item("%d · %d×%d" % [i+1,DisplayServer.screen_get_size(i).x,DisplayServer.screen_get_size(i).y])
	_screen.select(clampi(values.screen+1,0,_screen.item_count-1))
	var full: bool = values.mode != "windowed"
	var native := DisplayServer.screen_get_size(_monitor())
	_size_label.text = "Resolution" if full else "Size"
	_size.clear()
	var now := Vector2i(values.render[0],values.render[1]) if full else get_tree().root.size
	var choices: Array[Vector2i] = []
	if full: choices.append(Vector2i.ZERO)
	for size_: Vector2i in SIZES: if size_.x <= native.x and size_.y <= native.y and not (full and size_ == native): choices.append(size_)
	if now not in choices: choices.append(now)
	for size_: Vector2i in choices:
		_size.add_item("Native · %d×%d" % [native.x,native.y] if size_ == Vector2i.ZERO else "%d×%d" % [size_.x,size_.y])
		_size.set_item_metadata(_size.item_count-1,size_)
		if size_ == now: _size.select(_size.item_count-1)
	_cells.select(0 if values.cells == "whole" else 1)
	_edges.select(values.edges)
	_edges.disabled = RenderingServer.get_rendering_device() == null
	var view: Vector2i = wb.host.current_view_size
	var pixels: float = wb.host.view_cell_pixels
	_state.text = "Showing %d×%d cells%s" % [view.x,view.y," at a stretched size." if pixels <= 0.0 else ", %d pixels each. Mouse wheel changes it." % int(pixels) if pixels >= 1.0 else ", one pixel for every %d cells." % roundi(1.0/pixels)]

func open() -> bool:
	refresh()
	popup_centered(Vector2i(400,265))
	return true

## In fullscreen the picture takes the whole monitor. The top edge brings the toolbars back, and they
## stay for as long as the pointer, a menu or a dialog is using them. Nothing is closed or paused.
func _process(_delta: float) -> void:
	var view: Control = wb.host.world_view if is_instance_valid(wb) and wb.host != null else null
	if view == null or not view.is_inside_tree(): return
	var root := get_tree().root
	var want: bool = values.fill and values.mode != "windowed" and root.mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN] and not wb.applied.is_empty()
	if want:
		var y := root.get_mouse_position().y
		if y <= 2.0: _peek = true
		elif _peek and y > view.global_position.y+40.0 and not wb.modal_input_blocked() and not visible \
				and not (root.gui_get_focus_owner() is LineEdit) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _peek = false
	else: _peek = false
	want = want and not _peek
	if want == _filling and (not want or view.size == root.get_visible_rect().size): return
	_filling = want
	view.top_level = want
	if want:
		view.position = Vector2.ZERO
		view.size = root.get_visible_rect().size
	else: view.get_parent().queue_sort()

func _exit_tree() -> void:
	if _filling and is_instance_valid(wb) and is_instance_valid(wb.host) and is_instance_valid(wb.host.world_view): wb.host.world_view.top_level = false

# ---- view sizing, called by the Workbench before it publishes a frame
func whole() -> bool: return values.cells == "whole"

func canvas_pixels() -> Vector2:
	var screen: Transform2D = wb.host._world_view_screen_transform()
	return wb.host.world_view.size*Vector2(screen.x.x,screen.y.y)

## The largest exact cell that still shows all of a requested area.
static func pixels_for(area: Vector2, view: Vector2i) -> float:
	var room := minf(area.x/maxf(view.x,1.0),area.y/maxf(view.y,1.0))*1.0001
	var best := LADDER[0]
	for step: float in LADDER: if step <= room: best = step
	return best

static func view_for(area: Vector2, pixels: float, extent: Vector2i) -> Vector2i:
	return Vector2i((area/pixels+Vector2(0.0001,0.0001)).floor()).max(Vector2i.ONE).min(extent)

static func next_step(pixels: float, direction: int) -> float:
	var at := 0
	for i: int in LADDER.size(): if LADDER[i] <= pixels*1.0001: at = i
	return LADDER[clampi(at-direction,0,LADDER.size()-1)]

## A named PAINT view has an exact zoom. Treat a change of available space
## (e.g. Save just opened the location receipt) like an ordinary panel resize.
## Fresh map, Overview and Follow framing still use the ordinary settle path.
func restore_placement(pixels: float, extent: Vector2i) -> void:
	if not whole() or wb._camera.selected != 0: return
	# Opening from My starts can reparent the canvas into Studio. While
	# the rails are sorting, fitting to the old full width can clamp away
	# part of the authored centre. Fit provisionally for this frame, then
	# use the original request once more if that layout changed underneath.
	var area := canvas_pixels()
	var origin: Vector2 = wb.host.camera_origin
	var view: Vector2i = wb.host.current_view_size
	var document: Dictionary = wb.applied
	_fit_placement(pixels,extent,origin,view)
	var fitted_origin: Vector2 = wb.host.camera_origin
	var fitted_view: Vector2i = wb.host.current_view_size
	var fitted_pixels: float = wb.host.view_cell_pixels
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(wb) or not is_same(document,wb.applied): return
	if not whole() or wb._camera.selected != 0 or area == canvas_pixels(): return
	# A newer pan or zoom has priority over this saved view.
	if wb.host.view_cell_pixels != fitted_pixels: return
	var now: Vector2i = wb.host.current_view_size
	var expected := fitted_origin+Vector2(fitted_view-now)*0.5
	if wb.host.camera_origin != expected.clamp(Vector2.ZERO,Vector2(extent-now)): return
	_fit_placement(pixels,extent,origin,view)


func _fit_placement(pixels: float, extent: Vector2i, origin: Vector2, view: Vector2i) -> void:
	if pixels == 0.0:
		# Older starts only recorded cell counts. An unchanged, uncropped
		# width identifies the old pixel step even with a shorter canvas.
		if view.x >= extent.x: return
		var available := canvas_pixels()
		var step := pixels_for(available,Vector2i(view.x,1))
		if view_for(available,step,extent).x != view.x: return
		pixels = step
	wb.host.view_cell_pixels = pixels
	wb.host.current_view_size = view
	wb.host.camera_origin = origin
	_view = view
	_canvas = Vector2.ZERO
	settle(extent)


## Keeps the view matched to the canvas. A resize keeps the cell size; a view somebody asked for by
## its extent (a course, a bookmark, a saved camera) picks the nearest exact cell size that shows it all.
func settle(extent: Vector2i) -> void:
	if not whole():
		wb.host.view_cell_pixels = 0.0
		return
	var area := canvas_pixels()
	if area.x < 8.0 or area.y < 8.0: return
	var view: Vector2i = wb.host.current_view_size
	if wb.host.view_cell_pixels > 0.0 and area == _canvas and view == _view: return
	# Overview means the whole canvas. Refit it when a panel opens or closes instead of cropping.
	if view == _view and wb._camera.selected == 2:
		view = extent
		wb.host.view_cell_pixels = 0.0
	if wb.host.view_cell_pixels <= 0.0 or view != _view: wb.host.view_cell_pixels = pixels_for(area,view)
	var middle: Vector2 = wb.host.camera_origin+Vector2(view)*0.5
	_canvas = area
	_view = view_for(area,wb.host.view_cell_pixels,extent)
	wb.host.current_view_size = _view
	wb.host.camera_origin = (middle-Vector2(_view)*0.5).clamp(Vector2.ZERO,Vector2(extent-_view))

## One wheel step. Returns the new view, or zero when there is nowhere to go.
func step(direction: int, extent: Vector2i) -> Vector2i:
	settle(extent)
	var pixels: float = wb.host.view_cell_pixels
	if direction > 0 and wb.host.current_view_size == extent: return Vector2i.ZERO
	var next := next_step(pixels,direction)
	if next == pixels: return Vector2i.ZERO
	wb.host.view_cell_pixels = next
	_view = view_for(_canvas,next,extent)
	return _view
