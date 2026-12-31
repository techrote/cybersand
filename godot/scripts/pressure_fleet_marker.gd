extends Control

# Overlay only. Keep actual hull markers on submitted poses. The target
# crosses denote requested points and never count as arrivals.
var _owner: Control
var _host: Control
const MINT := Color("8ce7db")
const SKY := Color("85c7ff")
const RED := Color("ff8267")
const INK := Color("091522da")


func mount(fleet: Control, host: Control) -> void:
	_owner = fleet
	_host = host
	name = "FlightMarker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 70
	clip_contents = true
	hide()
	host.world_view.add_child(self)


func _process(_dt: float) -> void:
	if not visible or not is_instance_valid(_owner): return
	var rect: Rect2 = _host.view_content_rect()
	position = rect.position
	size = rect.size
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(_owner) or not _owner.is_visible_in_tree() or not _owner._active(): return
	var frame: Dictionary = _host.workbench_presentation_frame
	if not _owner._wb._submitted_pick_frame_valid(frame): return
	var session: Node = _host.physical_actor_session
	var map: Transform2D = _host._world_view_screen_transform().affine_inverse()*_host.presentation_camera_screen_transform()
	map.origin -= position
	var game: Control = _owner._wb.deckwalker.pressure
	var watch: int = game.watch_id()
	var notice: Dictionary = game.order_notice
	var refusal: int = notice.id if notice.get("refused",false) and Time.get_ticks_msec()<notice.until else 0
	for u: Dictionary in _owner._units.values():
		var selected: bool = u.id==_owner._selected
		var watched: bool = u.id==watch
		var refused: bool = u.id==refusal
		if u.mode=="lost" or (u.mode=="parked" and not (selected or watched or refused)): continue
		var body: int = session.bridge.actor_body_index(session.slot_for_instance(u.id))
		var pose: Variant = frame.poses.get(body)
		if not pose is Transform2D: continue
		var centre: Vector2 = map*pose.origin
		var ink := SKY if watched else MINT
		if u.blocked or u.health<45.0: ink = Color("ffb669")
		if u.health<=0.0 or refused: ink = RED
		var radius := clampf(map.x.length()*u.profile.half.length()+4.0,7.0,52.0)
		if selected or watched or refused or u.mode=="direct":
			for i: int in 4:
				var theta := PI*(0.25+float(i)*0.5)
				draw_arc(centre,radius,theta-0.29,theta+0.29,5,Color(ink,0.85),1.5)
		if u.health<100.0:
			var left := centre-Vector2(9,radius+4)
			draw_rect(Rect2(left-Vector2.ONE,Vector2(20,4)),INK)
			draw_rect(Rect2(left,Vector2(18*u.health/100.0,2)),ink)
		var cursor: bool = _owner._point_id==u.id
		if cursor or u.mode in _owner.AUTO:
			_target(u,map,centre,radius,ink,cursor)
		if u.mode!="parked" or refused or watched:
			var tag := "#%d" % u.id
			if refused: tag += "  !"
			elif u.mode=="direct": tag += "  Pilot"
			elif u.mode in _owner.AUTO and not u.reason.is_empty(): tag += "  "+str(u.reason)
			elif selected or watched: tag += "  "+str(u.mode).capitalize()
			var point := centre+Vector2(radius+3,-radius)
			var width := ThemeDB.fallback_font.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+10
			if point.x+width>size.x: point.x = centre.x-radius-width-3
			if point.y<14: point.y = centre.y+radius
			draw_rect(Rect2(point-Vector2(0,12),Vector2(width,16)),INK)
			draw_string(ThemeDB.fallback_font,point+Vector2(5,0),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)


func _target(u: Dictionary, map: Transform2D, centre: Vector2, radius: float, ink: Color, cursor: bool) -> void:
	var target: Vector2 = get_local_mouse_position() if cursor else map*u.target
	if cursor and map.affine_inverse().basis_xform(target-centre).length()>_owner.POINTER_RANGE:
		ink = RED
	if target.distance_to(centre)<radius+7.0: return
	var direction := centre.direction_to(target)
	draw_line(centre+direction*radius,centre+direction*(radius+6),ink,1.5)
	if cursor or u.id==_owner._selected or u.id==_owner._wb.deckwalker.pressure.watch_id():
		var start := centre+direction*(radius+6)
		# Fixed segment count also bounds work for an offscreen destination.
		for i: int in 9:
			draw_line(start.lerp(target,i/9.0),start.lerp(target,(i+0.45)/9.0),Color(ink,0.45),1.0)
		if not cursor and u.steering=="bypass" and u.waypoint.is_finite():
			draw_circle(map*u.waypoint,3.0,Color("ffb669"),false,1.5)
	draw_circle(target,5.0,ink,false,1.5)
	draw_line(target-Vector2(3,0),target+Vector2(3,0),ink)
	draw_line(target-Vector2(0,3),target+Vector2(0,3),ink)
