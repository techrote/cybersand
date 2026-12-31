extends Control

# Project accepted poses onto the same content rect as the ordinary world.
# All markers are overlay pixels. They leave authored scenery untouched.
var _wb: Control
var _rows := {}
var _beam := {}
var _tick := 0


func mount(bench: Control) -> void:
	_wb = bench
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	name = "PressureSignals"
	_wb.host.world_view.add_child(self)


func refresh(units: Dictionary, beam: Dictionary, tick: int) -> void:
	_rows = units
	_beam = beam
	_tick = tick
	queue_redraw()


func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(_wb): return
	var area: Rect2 = _wb.host.view_content_rect()
	if position!=area.position: position = area.position
	if size!=area.size: size = area.size
	if _wb.host.paused: queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_wb): return
	var map: Transform2D = _wb.host._world_view_screen_transform().affine_inverse()*_wb.host.presentation_camera_screen_transform()
	map.origin -= position
	var scale_x := map.x.length()
	if not _beam.is_empty() and _beam.until>=_tick:
		var ink := Color("ff7566") if _beam.changed>0 else Color("f2bd84")
		draw_line(map*Vector2(_beam.start),map*Vector2(_beam.end),Color(ink,0.73),1.5)
		draw_circle(map*Vector2(_beam.end),3,ink,false,1)
	if scale_x<0.6: return
	for u: Dictionary in _rows.values():
		if not u.seen: continue
		var point := map*Vector2(u.position)
		if not Rect2(Vector2.ZERO,size).grow(40).has_point(point): continue
		var p := point-Vector2(0,clampf(11*scale_x,14,74))
		if u.health<=0 or u.shots<=0:
			draw_line(p-Vector2(4,0),p+Vector2(4,0),Color("8295a8"),2)
			continue
		var ink := Color("f2a960") if u.active else Color("93b5bf")
		if u.flash>_tick: ink = Color.WHITE
		elif u.state in ["fire","aim"]: ink = Color("ff505e")
		var width := clampf(scale_x*9,15,32)
		var left := p-Vector2(width*0.5,0)
		draw_rect(Rect2(left-Vector2.ONE,Vector2(width+2,6)),Color("101c28"))
		draw_rect(Rect2(left,Vector2(width*u.health/u.max_health,2)),ink)
		draw_rect(Rect2(left+Vector2.DOWN*3,Vector2(width*u.shots/u.max_shots,1)),Color("a9dbef"))
		match u.kind:
			"warden": draw_rect(Rect2(p-Vector2(2,6),Vector2(4,4)),ink)
			"skipper": draw_circle(p-Vector2(0,4),2.5,ink,false,1.5)
			"seeker": draw_polyline(PackedVector2Array([p-Vector2(4,7),p-Vector2(0,3),p+Vector2(4,-7)]),ink,2)
		if u.state=="aim" or u.state=="fire":
			draw_line(point+u.aim*8*scale_x,point+u.aim*14*scale_x,ink,2)
