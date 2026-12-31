extends Control

# Small-scale preview of the draft, centred on the selected unit. Click
# another frame to inspect it. Empty space sets the panel's pending X,Y.
const Plan = preload("res://scripts/industry_machine_layout.gd")
const IN := Color("6dcffa")
const OUT := Color("83efb1")
const LINK := Color("ffbf67")
var panel: Control
var _scale := 10.0
var _origin := Vector2.ZERO
var _cached_slot := -2


func _init() -> void:
	custom_minimum_size = Vector2(520,168)
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_CROSS
	tooltip_text = "Draft around the selected frame. Click a neighbour to inspect, or empty space to set X and Y. Port dots share one cell when aligned."


func _process(_dt: float) -> void:
	if is_visible_in_tree() and _cached_slot!=panel._slot:
		_cached_slot = panel._slot
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var cell := Vector2i(((event.position-_origin)/_scale).floor())
		panel.pick(cell)
		queue_redraw()
		accept_event()


func _pos(cell: Vector2i) -> Vector2:
	return _origin+(Vector2(cell)+Vector2.ONE*0.5)*_scale


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b1723"))
	var units: Array = panel._plan.units
	var center := Vector2i(int(panel._x.value),int(panel._y.value))
	var selected: Dictionary = {}
	if panel._slot>=0 and panel._slot<units.size():
		selected = units[panel._slot]
		center = Plan.point(selected.cell)
	var span := 6
	var width := 32
	for u: Dictionary in units:
		if not selected.is_empty() and (u.id in selected.links or selected.id in u.links):
			width = maxi(width,mini(absi(int(u.cell[0])-center.x)+4,52))
		if absi(int(u.cell[0])-center.x)>31 or absi(int(u.cell[1])-center.y)>14: continue
		for key: String in ["inlet","outlet"]:
			span = maxi(span,absi(int(u[key][1]))+2)
	_scale = maxf(2,floorf(minf(minf(13,size.y/(2*span)),size.x/(2*width))))
	_origin = (size/2-(Vector2(center)+Vector2.ONE*0.5)*_scale).round()
	for axis: Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
		var dimension := axis.dot(size)
		var offset := axis.dot(_origin)
		for i: int in ceili(dimension/_scale):
			var p := axis*(fposmod(offset,_scale)+i*_scale)
			draw_line(p,p+size*(Vector2.ONE-axis),Color("1a2a3a"))
	var font := get_theme_default_font()
	for u: Dictionary in units:
		var p := Plan.point(u.cell)
		var c := _pos(p)
		var rect := Rect2(_origin+Vector2(Plan.box(u).position)*_scale,Vector2(Plan.box(u).size)*_scale)
		if not selected.is_empty() and (u.id in selected.links or selected.id in u.links):
			var link := _pos(center)-Vector2(0,_scale)
			draw_dashed_line(link,link+(c-_pos(center)).limit_length(size.length()),LINK,1.5,4)
		if not Rect2(-Vector2(130,130),size+Vector2(260,260)).intersects(rect): continue
		var picked: bool = u.id==selected.get("id",0)
		draw_rect(rect,Color("244759") if u.enabled else Color("293342"))
		draw_rect(rect,Color.WHITE if picked else Color("7794a9"),false,2 if picked else 1)
		draw_string(font,c+Vector2(-21,5),"#%d" % u.id,HORIZONTAL_ALIGNMENT_CENTER,42,13,Color.WHITE)
		draw_line(_pos(p+Vector2i(0,2))-Vector2(_scale*0.5,0),_pos(p+Vector2i(0,2))+Vector2(_scale*0.5,0),LINK,3)
		for output: bool in [false,true]:
			if not Plan.uses_port(u,output): continue
			for port: Vector2i in Plan._ports(u,output):
				var dest := _pos(port)
				var tint := OUT if output else IN
				draw_line(Vector2(clampf(dest.x,rect.position.x,rect.end.x),clampf(dest.y,rect.position.y,rect.end.y)),dest,tint,1.4)
				draw_circle(dest,_scale*(0.24 if output else 0.41),tint,output,-1.0 if output else 1.4)
	for i: int in 3:
		draw_string(font,Vector2(9+96*i,16),["○ inlet","● outlet","— support"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,13,[IN,OUT,LINK][i])
