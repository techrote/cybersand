extends RefCounted
const Kit = preload("res://scripts/depth/strata_map_kit.gd")


static func furnish(kit: Kit) -> void:
	var inks := [18, 133, 101, 149, 186, 187, 188, 189, 148, 19, 14, 155, 156, 181, 158, 194, 182, 103, 53, 88, 26, 84, 130, 38, 39, 40, 41, 42, 44, 45, 46, 47, 167, 168, 169, 170, 171, 172, 173, 174, 175, 180, 109, 124, 87, 93, 91, 136, 147, 2, 139, 118, 126, 159, 157, 125, 107, 99, 98, 195, 121, 105, 122, 23]
	for i: int in inks.size():
		for k: int in 3:
			var plane: String = ["effects", "scripted", "play"][k]
			if k == 2 and inks[i] in [2, 23, 26, 14, 19, 139, 133, 149, 156, 157, 158, 159]: continue
			kit.at(plane, 7560 + (i % 16) * 34 - 250, 540 + (i / 16) * 100 + k * 28).box(0, 0, 30, 26, inks[i])


static func air() -> Array:
	return []
