extends Node2D
## One draw owner per coherent body; cells never become scene-tree physics nodes.
var cells: Array = []
var center_of_mass := Vector2.ZERO
var overlay := "material"
var tint := Color.WHITE

func configure(snapshot: Dictionary, fragment_id: int = 0) -> void:
	cells.clear()
	for cell in snapshot.get("cells", []):
		var custody := int(cell.get("custody", 0))
		if (fragment_id == 0 and custody == 1) or (fragment_id != 0 and custody == 2 and int(cell.get("fragment_id", 0)) == fragment_id):
			cells.append(cell)
	center_of_mass = snapshot.get("properties", {}).get("center_of_mass", Vector2.ZERO)
	if fragment_id != 0:
		for fragment in snapshot.get("fragments", []):
			if int(fragment.get("id", 0)) == fragment_id:
				center_of_mass = fragment.get("properties", {}).get("center_of_mass", Vector2.ZERO)
	queue_redraw()

func _draw() -> void:
	for cell in cells:
		var color: Color
		match int(cell.get("role", 0)):
			1: color = Color("#78a6c6")
			2: color = Color("#e9b866")
			3: color = Color("#c79c64")
			4: color = Color("#b9a5e8")
			5: color = Color("#e8e0cb")
			6: color = Color("#ec876c")
			7: color = Color("#83bd9a")
			8: color = Color("#9cacae")
			_: color = Color("#526b84")
		if overlay == "strength":
			var initial := maxf(1.0, float(cell.get("initial_strength", 1)))
			color = Color("#ef6d65").lerp(Color("#7dcab7"), clampf(float(cell.get("strength", 0)) / initial, 0.0, 1.0))
		elif overlay == "support":
			color = Color("#ef8468") if not bool(cell.get("supported", false)) else Color("#8acbbb")
		draw_rect(Rect2(cell.get("center", Vector2.ZERO) - Vector2(0.47, 0.47), Vector2(0.94, 0.94)), color * tint)
	draw_line(center_of_mass - Vector2(1.2, 0), center_of_mass + Vector2(1.2, 0), Color.WHITE, 0.22)
	draw_line(center_of_mass - Vector2(0, 1.2), center_of_mass + Vector2(0, 1.2), Color.WHITE, 0.22)
