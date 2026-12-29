extends Control

## A passive row before the existing World view. The side ruler uses the
## corresponding Studio margin. Neither draws over an editable cell.
const ACCENT := Color("79e5d0")
const MARK := Color("ffcb86")
const BAR := Color("111e29")
const MAJOR := Color("658492")
const MINOR := Color("39515e")
const INK := Color("bdd0dd")
const MAX_MARKS := 256
var wb: Control
var gutter := 0
var mapping := Transform2D.IDENTITY
var content := Rect2()
var layer := ""
var cursor := Vector2i(-1, -1)
var selection := Rect2i()
var extent := Vector2i.ZERO
var spacing := 1
var font_size := 11
var _view := Rect2()


func mount(bench: Control, frame: Control) -> void:
	wb = bench
	name = "StudioRulers"
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	# Refresh after the normal camera/STRATA presentation has been submitted.
	process_priority = 50
	set_process(false)
	hide()
	frame.add_child(self)
	frame.move_child(self, wb.host.world_view.get_index())


func configure(enabled: bool, factor: float) -> void:
	font_size = roundi(11 * factor)
	gutter = roundi(38 * factor)
	custom_minimum_size.y = roundf(18 * factor)
	visible = enabled
	set_process(enabled)
	content = Rect2()
	queue_redraw()


func _process(_delta: float) -> void:
	if not is_instance_valid(wb): return
	var host: Control = wb.host
	var view: Control = host.world_view
	var local := get_global_transform().affine_inverse()
	var into_ruler := local * view.get_global_transform()
	var bounds: Rect2 = into_ruler * Rect2(Vector2.ZERO, view.size)
	var shown: Rect2 = into_ruler * host.view_content_rect()
	var plane: String = wb.strata.active_layer() if is_instance_valid(wb.strata) else "play"
	var source: Node = wb.paint_editor if plane == "play" else wb.strata
	var transform_to_ruler: Transform2D
	if plane == "play":
		# Use the same snapped/submitted camera as native cell picking, including
		# final viewport stretch. A requested camera origin may be a frame ahead.
		transform_to_ruler = (get_viewport_transform() * get_global_transform()).affine_inverse() \
			* host.presentation_camera_screen_transform()
	else:
		# The decorative drawing surface already contains its exact parallax
		# offset. Read that placement without asking optics to render again.
		var presenter: Node = wb.strata.presenter
		var surface: Control = presenter._drawables.get(plane)
		if not is_instance_valid(surface) or presenter.extent.x < 1 or presenter.extent.y < 1:
			if content.has_area():
				content = Rect2()
				queue_redraw()
			return
		transform_to_ruler = local * surface.get_global_transform() \
			* Transform2D(0.0, surface.size / Vector2(presenter.extent), 0.0, Vector2.ZERO)
	if content == shown and _view == bounds and mapping == transform_to_ruler and layer == plane \
			and cursor == source.cursor and selection == source.selection and extent == host.world_extent:
		return
	_view = bounds
	content = shown
	layer = plane
	mapping = transform_to_ruler
	cursor = source.cursor
	selection = source.selection
	extent = host.world_extent
	queue_redraw()


func _draw() -> void:
	if not content.has_area() or not mapping.is_finite() or mapping.x.x <= 0 or mapping.y.y <= 0 \
			or not is_zero_approx(mapping.x.y) or not is_zero_approx(mapping.y.x): return
	var font := get_theme_default_font()
	var baseline := roundf((size.y - font.get_height(font_size)) * 0.5 + font.get_ascent(font_size)) - 1
	var left := _view.position.x
	draw_rect(Rect2(left - gutter,0,gutter + _view.size.x,size.y), BAR)
	draw_rect(Rect2(left - gutter,_view.position.y,gutter,_view.size.y), BAR)
	draw_string(font,Vector2(left - gutter + 4, baseline),"XY",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,ACCENT)
	spacing = 1
	while spacing < 8192 and spacing * minf(mapping.x.x, mapping.y.y) < font_size * 5:
		spacing *= 2
	for axis: int in 2:
		var scale_px := mapping[axis][axis]
		var origin := mapping.origin[axis]
		var low := content.position[axis]
		var high := content.end[axis]
		var stride := maxi(1, spacing / 4)
		var first := maxi(0, ceili((low - origin) / scale_px / stride)) * stride
		var last := mini(extent[axis], floori((high - origin) / scale_px))
		for cell: int in range(first, mini(last + 1, first + stride * MAX_MARKS), stride):
			var pixel := roundf(origin + cell * scale_px)
			var major := cell % spacing == 0
			var length := 5 if major else 2
			var ink := MAJOR if major else MINOR
			if axis == 0:
				draw_line(Vector2(pixel,size.y-length),Vector2(pixel,size.y),ink)
				if major and pixel + gutter < high:
					draw_string(font, Vector2(pixel+3,baseline),str(cell),HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,INK)
			else:
				draw_line(Vector2(left-length,pixel),Vector2(left,pixel),ink)
				if major and pixel + font_size < high:
					draw_string(font,Vector2(left-gutter+1,pixel+font_size),str(cell),HORIZONTAL_ALIGNMENT_RIGHT,gutter-7,font_size,INK)
		if selection.has_area():
			var a := maxf(low, origin + selection.position[axis] * scale_px)
			var b := minf(high, origin + selection.end[axis] * scale_px)
			if b > a: _mark(axis, a, b-a, 2, ACCENT)
		if cursor[axis] >= 0:
			var centre := origin + (cursor[axis] + 0.5) * scale_px
			if centre >= low and centre < high: _mark(axis, roundf(centre)-1, 2, 8, MARK)


func _mark(axis: int, start: float, length: float, depth: float, ink: Color) -> void:
	if axis == 0: draw_rect(Rect2(start, size.y-depth, length, depth), ink)
	else: draw_rect(Rect2(_view.position.x-depth, start, depth, length), ink)
