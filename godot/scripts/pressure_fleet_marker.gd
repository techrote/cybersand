extends Control

# Overlay only. Follow the published pose so the ring stays with what is
# actually visible at the current presentation scale.
var _owner: Control
var _host: Control


func mount(fleet: Control, host: Control) -> void:
	_owner = fleet
	_host = host
	name = "FlightMarker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	if not _owner._units.has(_owner._selected): return
	var unit: Dictionary = _owner._units[_owner._selected]
	if unit.mode=="lost": return
	var frame: Dictionary = _host.workbench_presentation_frame
	if not _owner._wb._submitted_pick_frame_valid(frame): return
	var session: Node = _host.physical_actor_session
	var body: int = session.bridge.actor_body_index(session.slot_for_instance(unit.id))
	var pose: Variant = frame.poses.get(body)
	if not pose is Transform2D: return
	var map: Transform2D = _host._world_view_screen_transform().affine_inverse()*_host.presentation_camera_screen_transform()
	map.origin -= position
	var centre: Vector2 = map*pose.origin
	var ink := Color("8ce7db")
	if unit.blocked or unit.health<45.0: ink = Color("ffb669")
	if unit.health<=0.0: ink = Color("f87461")
	var radius := clampf(map.x.length()*unit.profile.half.length()+4.0,7.0,52.0)
	for i: int in 4:
		var theta := PI*(0.25+float(i)*0.5)
		draw_arc(centre,radius,theta-0.29,theta+0.29,5,Color(ink,0.75),1.5)
	if unit.health<100.0:
		var left := centre-Vector2(9,radius+4)
		draw_rect(Rect2(left-Vector2.ONE,Vector2(20,4)),Color("101c28"))
		draw_rect(Rect2(left,Vector2(18*unit.health/100.0,2)),ink)
	var cursor: bool = _owner._point_id!=0
	if not cursor and unit.mode not in ["follow","move","home"]: return
	var target: Vector2 = get_local_mouse_position() if cursor else map*unit.target
	if cursor and map.affine_inverse().basis_xform(target-centre).length()>_owner.POINTER_RANGE:
		ink = Color("f87461")
	if target.distance_to(centre)<radius+7.0: return
	var direction := centre.direction_to(target)
	draw_line(centre+direction*radius,centre+direction*(radius+6),ink,1.5)
	draw_circle(target,5.0,ink,false,1.5)
	draw_circle(target,1.0,ink)
