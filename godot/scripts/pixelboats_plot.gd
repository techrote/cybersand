extends Control

# Bounded sampled telemetry: missing measurements remain gaps, never invented zeroes.
var samples: Array = []
var field := "y"
var title := "Vertical position / cells"

func _init() -> void:
	custom_minimum_size = Vector2(300,150)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func present(history: Array, key: String, caption: String) -> void:
	samples = history
	field = key
	title = caption
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#111d29"))
	draw_string(ThemeDB.fallback_font,Vector2(10,20),title,HORIZONTAL_ALIGNMENT_LEFT,size.x-20,14,Color("#dbe5ed"))
	var minimum := INF
	var maximum := -INF
	var count := 0
	for sample: Dictionary in samples:
		var value: Variant = sample.get(field)
		if (value is int or value is float) and is_finite(float(value)):
			minimum = minf(minimum,float(value))
			maximum = maxf(maximum,float(value))
			count += 1
	if count < 2:
		draw_string(ThemeDB.fallback_font,Vector2(10,48),"Waiting for measured samples",HORIZONTAL_ALIGNMENT_LEFT,size.x-20,12,Color("#8fa5b4"))
		return
	var span := maxf(0.001,maximum-minimum)
	var points := PackedVector2Array()
	for index: int in samples.size():
		var value: Variant = samples[index].get(field)
		if (value is int or value is float) and is_finite(float(value)):
			points.append(Vector2(10.0+float(index)/maxf(1.0,samples.size()-1)*(size.x-20.0),
				size.y-25.0-(float(value)-minimum)/span*(size.y-60.0)))
		else:
			if points.size() > 1: draw_polyline(points,Color("#63d6c0"),1.5,true)
			points.clear()
	if points.size() > 1: draw_polyline(points,Color("#63d6c0"),1.5,true)
	draw_string(ThemeDB.fallback_font,Vector2(10,size.y-7),"%.3f … %.3f · %d samples" % [minimum,maximum,count],
		HORIZONTAL_ALIGNMENT_LEFT,size.x-20,11,Color("#8fa5b4"))
