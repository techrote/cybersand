class_name CyberPixelTanksAmphibiousCourse
extends RefCounted

# Shared product and qualification course using actual native materials.
const WALL: int = 58
const WATER: int = 3

static func definition(extent: Vector2i) -> Dictionary:
	if extent.x < 512 or extent.y < 512: return {}
	var width: int = mini(extent.x, 1024)
	var land: int = 120
	var deep_width: int = int(width * 0.235)
	var ramp: int = maxi(32, int((width - land * 2 - deep_width) / 2))
	var floor_y: int = int(extent.y * 0.70)
	var drop: int = mini(92, int(ramp * 0.46))
	var bottom: int = mini(extent.y - 16, floor_y + drop)
	var surface: int = floor_y + 12
	var deep_start: int = land + ramp
	var deep_end: int = deep_start + deep_width
	var dry_return: int = deep_end + ramp
	var rows: Array[Dictionary] = []
	# Water first, then solid banks. Inventory is measured after authoring.
	# No ongoing drain, refill or completion-trigger material edit exists.
	rows.append({"origin": Vector2i(land, surface), "size": Vector2i(dry_return - land, bottom - surface), "material": WATER})
	rows.append({"origin": Vector2i(0, bottom), "size": Vector2i(extent.x, extent.y - bottom), "material": WALL})
	rows.append({"origin": Vector2i.ZERO, "size": Vector2i(4, extent.y), "material": WALL})
	rows.append({"origin": Vector2i(extent.x - 4, 0), "size": Vector2i(4, extent.y), "material": WALL})
	for x: int in range(4, extent.x - 4, 4):
		var ground: int = floor_y
		if x >= land and x < deep_start:
			ground += int(float(x - land) * float(bottom - floor_y) / float(ramp))
		elif x >= deep_start and x < deep_end:
			ground = bottom
		elif x >= deep_end and x < dry_return:
			ground = bottom - int(float(x - deep_end) * float(bottom - floor_y) / float(ramp))
		if ground < bottom:
			rows.append({"origin": Vector2i(x, ground), "size": Vector2i(4, bottom - ground), "material": WALL})

	var spawn := Vector2(84, floor_y - 30)
	return {"id": "amphibious", "extent": extent, "spawn": spawn, "rectangles": rows,
		"title": "Amphibious Transition Laboratory", "seed": 0,
		"landmarks": [{"name": "Dry departure", "position": spawn},
			{"name": "Deep-water flotation", "position": Vector2((deep_start + deep_end) * 0.5, surface)},
			{"name": "Dry return", "position": Vector2(dry_return + 60, floor_y)}],
		"course": {"floor_y": floor_y, "water_surface": surface, "bottom": bottom,
			"deep_start": deep_start, "deep_end": deep_end, "dry_return": dry_return}}
