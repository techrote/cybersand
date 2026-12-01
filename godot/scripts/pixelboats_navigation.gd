extends Control

# A bounded authored-landmark strip; it never scans or copies the cellular world.
var extent := Vector2i(768,512)
var landmarks: Array = []
var vessel_position := Vector2.ZERO
var visited: Dictionary = {}
var navigation_text := ""

func _init() -> void:
	custom_minimum_size = Vector2(400,48)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func configure(world_extent: Vector2i, points: Array) -> void:
	extent = world_extent
	landmarks = points.duplicate(true)
	visited.clear()
	queue_redraw()

func present(value: Vector2) -> void:
	if not value.is_finite(): return
	vessel_position = value
	var next_label := "Destination reached"
	for point: Dictionary in landmarks:
		var target: Vector2 = point.get("position",Vector2.ZERO)
		if absf(target.x-value.x) < 60.0: visited[str(point.get("id",""))] = true
	for point: Dictionary in landmarks:
		if not visited.has(str(point.get("id",""))):
			next_label = str(point.get("label","Landmark"))
			break
	navigation_text = "%d/%d landmarks · x %.0f / %d · %s" % [visited.size(),landmarks.size(),value.x,extent.x,next_label]
	queue_redraw()

func _draw() -> void:
	draw_style_box(_background(),Rect2(Vector2.ZERO,size))
	var left := 12.0
	var width := maxf(1.0,size.x-24.0)
	draw_line(Vector2(left,17),Vector2(left+width,17),Color("#4f7181"),2.0)
	for point: Dictionary in landmarks:
		var location: Vector2 = point.get("position",Vector2.ZERO)
		var x := left+clampf(location.x/maxf(1.0,extent.x),0.0,1.0)*width
		var color := Color("#71d9ba") if visited.has(str(point.get("id",""))) else Color("#8794a6")
		draw_circle(Vector2(x,17),3.0,color)
	var x := left+clampf(vessel_position.x/maxf(1.0,extent.x),0.0,1.0)*width
	draw_colored_polygon(PackedVector2Array([Vector2(x,22),Vector2(x-5,9),Vector2(x+5,9)]),Color("#ffc064"))
	draw_string(ThemeDB.fallback_font,Vector2(left,40),navigation_text,HORIZONTAL_ALIGNMENT_LEFT,width,12,Color("#d6e1e9"))

func _background() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#13202b")
	box.corner_radius_top_left = 4
	box.corner_radius_top_right = 4
	box.corner_radius_bottom_left = 4
	box.corner_radius_bottom_right = 4
	return box
