extends Control

## Survey of the original construction. This navigator has no generator,
## World or brush. Its selection becomes an edit rectangle only on request.
signal picked(area: Rect2i, open: bool)
var rooms: Array = []
var extent := Vector2i.ONE
var selected := Rect2i()
var filter := ""
var _hover := -1


func _ready() -> void:
	mouse_exited.connect(func() -> void:
		_hover = -1
		queue_redraw())
	resized.connect(queue_redraw)


func _scale() -> float:
	return minf((size.x-10)/extent.x,(size.y-28)/extent.y)


func _offset() -> Vector2:
	return (size-Vector2(0,20)-Vector2(extent)*_scale())*0.5


func _bounds(row: Array) -> Rect2i:
	return Rect2i(int(row[1]),int(row[2]),int(row[3]),int(row[4]))


func _hit(at: Vector2) -> int:
	if _scale()<=0: return -1
	var cell := Vector2i(((at-_offset())/_scale()).floor())
	for i: int in rooms.size():
		if _bounds(rooms[i]).has_point(cell): return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hit := _hit(event.position)
		if hit!=_hover:
			_hover = hit
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if hit>=0 else CURSOR_ARROW
			queue_redraw()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var hit := _hit(event.position)
		if hit>=0:
			accept_event()
			picked.emit(_bounds(rooms[hit]),event.double_click)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("101820"))
	var ratio := _scale()
	if ratio<=0: return
	var start := _offset()
	var hint := "Original footprints  ·  Click to inspect or double-click to frame  ·  Your edits stay in place"
	for i: int in rooms.size():
		var row: Array = rooms[i]
		var area := _bounds(row)
		var box := Rect2(start+Vector2(area.position)*ratio,Vector2(area.size)*ratio).grow(-0.7)
		var shade := Color("304957")
		if not filter.is_empty() and str(row[0]).findn(filter)>=0: shade = Color("38877e")
		if area == selected: shade = Color("f7b556")
		if i == _hover:
			shade = Color("7ee7d3")
			hint = "%s    %d × %d    @ %d, %d    ·    Double-click to frame the original footprint" % [row[0],area.size.x,area.size.y,area.position.x,area.position.y]
		draw_rect(box,shade)
	draw_string(get_theme_default_font(), Vector2(5,size.y-7),hint,HORIZONTAL_ALIGNMENT_CENTER,size.x-10,14,Color("b9cddd"))
