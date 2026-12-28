extends RefCounted
## Saved PAINT choices are consumed once on document install. They are not
## part of simulation state or the input to a terrain or actor rebuild.
const KEY := "paint_context"
const DisplayPanel = preload("res://scripts/workbench_display_panel.gd")
const TOOLS := ["Brush","Eraser","Line","Rectangle","Outline","Select","Fill","Taper Line","Curve","Mirror Line","GEN brush"]


static func snapshot(bench: Control) -> Dictionary:
	var start: Dictionary = bench.authored_start().duplicate()
	var layout: Node = bench.workspace_layout
	var editor: Control = bench.paint_editor
	if not is_instance_valid(layout) or layout.preset != "Studio" or not is_instance_valid(editor) \
			or not is_instance_valid(layout.studio) or layout.studio.scene_mode: return start
	var studio: Control = layout.studio
	var origin: Vector2 = bench.host.camera_origin
	var selection: Rect2i = editor.selection
	var region := []
	if selection.has_area() and Rect2i(Vector2i.ZERO,editor.extent()).encloses(selection):
		region = [selection.position.x,selection.position.y,selection.size.x,selection.size.y]
	var tool: String = editor.tool_name()
	# Do not arm a clipboard-dependent tool, pending proposal or live gesture.
	start[KEY] = {"a":editor.paint_value(),"b":int(editor.procedural_options.secondary),
		"second":studio.second,"family":studio.family.selected,"query":studio.search.text,
		"palette":studio._palette_first,"selection":region,"radius":editor.radius(),
		"tool":tool if tool in TOOLS else "Brush","origin":[origin.x,origin.y],
		"mode":bench._applied_camera_mode,"zoom":bench._zoom,
		"view":[bench.host.current_view_size.x,bench.host.current_view_size.y]}
	# Zoom is a legacy preset index. Wheel steps at whole-pixel scale are
	# independent of those presets and the canvas may resize after Save.
	if bench._applied_camera_mode==0 and bench.display.whole() and bench.host.view_cell_pixels>0.0:
		start[KEY].cell_pixels = bench.host.view_cell_pixels
	return start


static func _integer(v: Variant, low: int, high: int) -> bool:
	return (v is int or v is float) and v >= low and v <= high and int(v) == v


static func _cell_pixels(value: Variant) -> float:
	if (value is int or value is float) and is_finite(value):
		for step: float in DisplayPanel.LADDER:
			if is_equal_approx(step,float(value)): return step
	return 0.0


static func valid(row: Variant, extent: Vector2i) -> bool:
	var keys := ["a","b","second","family","query","palette","selection","radius","tool","origin","mode","zoom","view"]
	if not row is Dictionary or not row.has_all(keys): return false
	if row.size()!=keys.size()+int(row.has("cell_pixels")): return false
	for v: Variant in [row.a,row.b]:
		if not _integer(v,0,0xffffff) or CyberMaterialFinish.material_of(int(v))>=4096 \
				or not CyberMaterialFinish.valid_value(int(v)): return false
	if not row.second is bool or not row.palette is bool or not row.query is String or not row.tool in TOOLS: return false
	if not _integer(row.radius,0,24) or not _integer(row.family,0,6) or not _integer(row.mode,0,2) or not _integer(row.zoom,0,2): return false
	if row.has("cell_pixels") and (_cell_pixels(row.cell_pixels)==0.0 or row.mode!=0): return false
	if not row.view is Array or row.view.size()!=2: return false
	for n: Variant in row.view:
		if not _integer(n,1,8192): return false
	if not row.origin is Array or row.origin.size() != 2: return false
	for n: Variant in row.origin:
		if not (n is float or n is int) or not is_finite(n) or absf(n)>8192: return false
	var box: Variant = row.selection
	if not box is Array or box.size() not in [0,4]: return false
	if box.is_empty(): return true
	for i: int in 4:
		if not _integer(box[i],int(i>=2),extent[i%2]): return false
	return Rect2i(Vector2i.ZERO,extent).encloses(Rect2i(box[0],box[1],box[2],box[3]))


static func restore(bench: Control, row: Dictionary) -> void:
	var editor: Control = bench.paint_editor
	var layout: Node = bench.workspace_layout
	if not is_instance_valid(editor) or not is_instance_valid(layout): return
	if layout.preset != "Studio" and not layout.apply_preset("Studio"): return
	var studio: Control = layout.studio
	studio.set_scene_mode(false)
	studio.show_palette(row.palette)
	studio.family.select(int(row.family))
	studio.search.text = row.query
	studio._filter(row.query)
	studio._select_slot(row.second)
	# Restoring both paint slots updates the local paint readout. Let the
	# Workbench keep the acknowledged document name instead of reporting
	# the last swatch as a new author action.
	var notice: String = bench.message
	var primary: bool = studio._load_choice(int(row.a),false)
	var secondary: bool = studio._load_choice(int(row.b),true)
	if primary and secondary: bench.message = notice
	bench._brush.set_value_no_signal(row.radius)
	editor.select_tool(row.tool)
	var region: Array = row.selection
	if not region.is_empty():
		editor.selection = Rect2i(region[0],region[1],region[2],region[3])
		editor.selection_changed.emit(editor.selection)
	bench._zoom = int(row.zoom)
	bench.host.current_view_size = Vector2i(row.view[0],row.view[1])
	bench._select_camera_mode(int(row.mode))
	bench.host.camera_origin = Vector2(row.origin[0],row.origin[1])
	if int(row.mode)==2: bench.set_camera(2)
	elif int(row.mode)==0:
		bench.display.restore_placement(_cell_pixels(row.get("cell_pixels")),editor.extent())
	bench.host.update_worker_frame_state()
