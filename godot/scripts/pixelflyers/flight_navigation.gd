extends Control

# Presentation-only route chart: bounded authored destinations and actual
# physical pose. It never scans, copies or deactivates World material.
const MAX_LANDMARKS := 32
var extent := Vector2i(512,512)
var aircraft_position := Vector2.ZERO
var view := Rect2()
var landmarks: Array = []
var caption := "Flight chart"
var _nearest := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -370.0
	offset_top = -162.0
	offset_right = -18.0
	offset_bottom = -18.0
	hide()

func present(world_name: String, world_extent: Vector2i, position: Vector2,
		destinations: Array, camera: Rect2) -> void:
	if world_extent.x<=0 or world_extent.y<=0 or not position.is_finite():
		hide()
		return
	extent = world_extent
	aircraft_position = position
	view = camera
	caption = world_name.to_upper()
	landmarks = []
	var distance := INF
	_nearest = ""
	for landmark: Dictionary in destinations:
		if landmarks.size()>=MAX_LANDMARKS: break
		var point: Variant = landmark.get("position")
		if not point is Vector2 or not point.is_finite(): continue
		landmarks.append(landmark)
		var separation: float = position.distance_to(point)
		if separation<distance:
			distance = separation
			_nearest = "%s · %.0f cells" % [str(landmark.get("label","Destination")),separation]
	show()
	queue_redraw()

func _map(point: Vector2, area: Rect2) -> Vector2:
	var fraction := Vector2(point.x/float(extent.x),point.y/float(extent.y))
	return area.position+fraction.clamp(Vector2.ZERO,Vector2.ONE)*area.size

func _draw() -> void:
	var outer := Rect2(Vector2.ZERO,size)
	draw_rect(outer,Color(0.025,0.04,0.055,0.94))
	draw_rect(outer,Color(0.18,0.35,0.40),false,1.0)
	var font := ThemeDB.fallback_font
	draw_string(font,Vector2(12,20),"%s · %.1f%% across" % [caption,100.0*aircraft_position.x/float(extent.x)],
		HORIZONTAL_ALIGNMENT_LEFT,size.x-24,13,Color(0.66,0.9,0.94))
	var area := Rect2(Vector2(12,31),Vector2(maxf(1.0,size.x-24),67))
	draw_rect(area,Color(0.035,0.065,0.08))
	draw_line(area.position+Vector2(0,area.size.y),area.end,Color(0.26,0.4,0.45),1.0)
	var camera_from := _map(view.position,area)
	var camera_to := _map(view.end,area)
	draw_rect(Rect2(camera_from,camera_to-camera_from),Color(0.25,0.52,0.57,0.25))
	draw_rect(Rect2(camera_from,camera_to-camera_from),Color(0.3,0.65,0.7),false,1.0)
	for landmark: Dictionary in landmarks:
		var location := _map(landmark.position,area)
		var tint := Color(0.45,0.73,0.95) if str(landmark.get("kind",""))=="water" else Color(0.73,0.77,0.8)
		draw_circle(location,2.5,tint)
	var marker := _map(aircraft_position,area)
	draw_line(marker-Vector2(5,0),marker+Vector2(5,0),Color(1.0,0.76,0.32),2.0)
	draw_line(marker-Vector2(0,5),marker+Vector2(0,5),Color(1.0,0.76,0.32),2.0)
	draw_string(font,Vector2(12,116),"Nearest: "+_nearest,HORIZONTAL_ALIGNMENT_LEFT,size.x-24,12,Color(0.82,0.86,0.89))
	draw_string(font,Vector2(12,134),"X %.0f / %d · altitude %.0f above bottom" % [aircraft_position.x,extent.x,extent.y-aircraft_position.y],
		HORIZONTAL_ALIGNMENT_LEFT,size.x-24,12,Color(0.56,0.69,0.74))
