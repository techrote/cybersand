extends Node2D

var lab: RefCounted
var _scale := 1.0

func _draw() -> void:
	if lab == null:
		return
	var rows: Array = lab.draw_snapshot()
	var bounds := Rect2(Vector2.ZERO, Vector2(1, 1))
	for row: Dictionary in rows:
		bounds = bounds.expand(row.state.position)
	_scale = minf(2.0, minf(1150.0 / maxf(bounds.size.x + 80.0, 1), 650.0 / maxf(bounds.size.y + 80.0, 1)))
	var offset := Vector2(60, 100) - bounds.position * _scale
	for row: Dictionary in rows:
		var state: Dictionary = row.state
		var color := Color(0.36, 0.41, 0.49) if state.mode == "static" else (Color(0.25, 0.52, 0.55) if state.sleeping else Color(0.96, 0.61, 0.24))
		for shape: Dictionary in row.shapes:
			var pose := Transform2D(float(state.angle), Vector2(state.position)) * Transform2D(float(shape.get("angle", 0.0)), shape.get("position", Vector2.ZERO))
			draw_set_transform(offset + pose.origin * _scale, pose.get_rotation(), Vector2.ONE * _scale)
			if shape.kind == "circle":
				draw_circle(Vector2.ZERO, float(shape.radius), color)
			else:
				var size: Vector2 = shape.size
				draw_rect(Rect2(-size / 2, size), color)
	draw_set_transform(Vector2.ZERO)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(28, 34), "RAPIER ADVERSARIAL LAB  |  " + str(lab.config.id), HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color.WHITE)
	draw_string(font, Vector2(28, 63), "Step %d   Bodies %d   Failures %d   Adapter %s" % [lab.step_index, rows.size(), lab._failure_count, lab.config.adapter], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.75, 0.81, 0.88))
