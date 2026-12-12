extends RefCounted

# Presentation-only view of the native owned-water receipt. One bounded pass
# over 168 bytes; no World query, transfer, simulation or independent fluid.
const COLUMNS := 14
const ROWS := 6
const COMPARTMENTS := 2
const CELLS := COLUMNS*ROWS*COMPARTMENTS

static func draw_owned_water(canvas: CanvasItem, flooding: Dictionary, hull_pose: Transform2D,
		world_to_screen: Callable, show_boundaries: bool = false) -> int:
	if canvas == null or not hull_pose.is_finite() or not world_to_screen.is_valid(): return 0
	var value: Variant = flooding.get("occupancy")
	if not value is PackedByteArray or value.size() != CELLS: return 0
	if int(flooding.get("compartment_columns",COLUMNS)) != COLUMNS or int(flooding.get("compartment_rows",ROWS)) != ROWS: return 0
	var origin: Vector2 = flooding.get("grid_origin",Vector2(-14,-3))
	if not origin.is_finite(): return 0
	var projected: Vector2 = world_to_screen.call(hull_pose*origin)
	var next: Vector2 = world_to_screen.call(hull_pose*(origin+Vector2.RIGHT))
	# At overview scale the normal HUD retains the exact amount; subpixel cell
	# patches would shimmer and cannot communicate the reservoir distribution.
	if not projected.is_finite() or not next.is_finite() or projected.distance_to(next)<0.65: return 0
	var drawn := 0
	for compartment: int in COMPARTMENTS:
		for row: int in ROWS:
			for column: int in COLUMNS:
				var index := compartment*COLUMNS*ROWS+row*COLUMNS+column
				var amount := int(value[index])
				if amount == 0: continue
				var fraction := float(amount)/255.0
				var left := origin.x+compartment*COLUMNS+column
				var bottom := origin.y+row+1.0
				var polygon := PackedVector2Array()
				for corner: Vector2 in [Vector2(left,bottom-fraction),Vector2(left+1,bottom-fraction),Vector2(left+1,bottom),Vector2(left,bottom)]:
					polygon.append(world_to_screen.call(hull_pose*corner))
				# This is always an affine four-corner cell rectangle. Submit the
				# quad directly: a one-byte wet fraction can be thinner than the
				# general polygon triangulator's epsilon after camera projection.
				# Its true projected area is retained, including subpixel amounts.
				canvas.draw_primitive(polygon,PackedColorArray([Color(0.12,0.67,1.0,0.90)]),PackedVector2Array())
				drawn+=1
		if show_boundaries:
			var left := origin.x+compartment*COLUMNS
			var outline := PackedVector2Array()
			for corner: Vector2 in [Vector2(left,origin.y),Vector2(left+COLUMNS,origin.y),Vector2(left+COLUMNS,origin.y+ROWS),Vector2(left,origin.y+ROWS),Vector2(left,origin.y)]:
				outline.append(world_to_screen.call(hull_pose*corner))
			canvas.draw_polyline(outline,Color(0.65,0.90,1.0,0.7),1.0,false)
	return drawn
