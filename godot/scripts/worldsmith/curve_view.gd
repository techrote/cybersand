extends Control

## A curve along a stroke, drawn and pulled by its points. Left to right is from where the stroke
## begins to where it ends; the middle line is the number itself. Click adds a point, a pull moves
## one, the right button takes one away. The two ends stay.
const Brush = preload("res://scripts/worldsmith/brush.gd")
const NEAR := 9.0

signal changed(points: Array)

var points: Array = [[0.0,1.0],[1.0,1.0]]
var ink := Color("7fe0c0")
var _held := -1


func _init() -> void:
	custom_minimum_size = Vector2(0,84)
	size_flags_horizontal = SIZE_EXPAND_FILL
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_CROSS
	tooltip_text = "From the start of the stroke to its end, as a share of the number. The middle line is the number itself.\nClick adds a point, drag moves it, right-click takes it off."


func put(wanted: Array) -> void:
	points = wanted.duplicate(true)
	queue_redraw()


func _place(p: Array) -> Vector2: return Vector2(5.0+p[0]*(size.x-10.0),size.y-5.0-p[1]*0.5*(size.y-10.0))
func _read(at: Vector2) -> Array: return [clampf((at.x-5.0)/maxf(1.0,size.x-10.0),0.0,1.0),clampf(snappedf((size.y-5.0-at.y)/maxf(1.0,size.y-10.0)*2.0,0.05),0.0,2.0)]


func _at(at: Vector2) -> int:
	for i: int in points.size(): if _place(points[i]).distance_to(at) < NEAR: return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			var i := _at(event.position)
			if i > 0 and i < points.size()-1:
				points.remove_at(i)
				_say()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if not event.pressed: _held = -1; return
			_held = _at(event.position)
			if _held >= 0 or points.size() >= Brush.MOST_POINTS: return
			var p := _read(event.position)
			for i: int in range(1,points.size()):
				if p[0] <= points[i-1][0]+0.02 or p[0] >= points[i][0]-0.02: continue
				points.insert(i,p)
				_held = i
				_say()
				return
	elif event is InputEventMouseMotion and _held >= 0:
		var p := _read(event.position)
		# A point stays between its neighbours, and the ends at their ends.
		if _held == 0: p[0] = 0.0
		elif _held == points.size()-1: p[0] = 1.0
		else: p[0] = clampf(p[0],points[_held-1][0]+0.02,points[_held+1][0]-0.02)
		if p != points[_held]:
			points[_held] = p
			_say()
		accept_event()


func _say() -> void:
	queue_redraw()
	changed.emit(points.duplicate(true))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0d1820"))
	for v: float in [0.5,1.0,1.5]: draw_line(_place([0.0,v]),_place([1.0,v]),Color(1,1,1,0.16 if v == 1.0 else 0.06))
	var path := PackedVector2Array()
	for i: int in 65: path.append(_place([i/64.0,Brush.curve_at(points,i/64.0)]))
	draw_polyline(path,ink,1.5,true)
	for p: Array in points: draw_circle(_place(p),3.5,ink)
