extends RefCounted

# Finite authored starts for MATERIAL-INTERACTION-AND-GAMEPLAY-LABORATORY-001.
# All motion, contact and conversion belongs to the existing native World.
# Static architecture is terrain: these recipes do not promise structural collapse.
const Setup = preload("res://scripts/workbench_setup.gd")
const IDS := ["mig001_flooded_quarry", "mig001_sorting_works"]
const EXTENT := Vector2i(1024, 512)
const AUTHORING_SEED := 13122026

static func descriptions() -> Array:
	return [
		{"id": IDS[0], "label": "Material gameplay · The Flooded Quarry",
			"help": "A terraced excavation, loose spoil, a timber ore deck and a finite flooded sump. Cut the pale timber shelf below the sand, then compare the grey Stone seam with the fixed bedrock. Tested with wetting off; the recipe preserves your experimental configuration.",
			"selected_material": 0, "brush": 2},
		{"id": IDS[1], "label": "Material gameplay · The Sorting Works",
			"help": "An abandoned loading mill with connected chutes, granular cargo and a real rigid barrel. Open the narrow hopper gate; remove the barrel shelf; compare mobile Stone with static granite architecture.",
			"selected_material": 0, "brush": 2},
	]

static func has_scene(id: String) -> bool:
	return id in IDS

static func metadata(id: String) -> Dictionary:
	if not has_scene(id): return {}
	var common := {"recipe_version": 1, "seed": AUTHORING_SEED,
		"seed_scope": "deterministic authored geometry; native randomness uses tick/cell/stream with no general seed setter", "extent": [1024, 512],
		"configuration": {"recommended_water_solver": "WaveFlow", "wetting": false,
			"behaviour_profiles": [], "objectshard": false,
			"simulation_owner": "ordinary Workbench native World", "native_workers": "record actual selected count",
			"scope": "tested configuration, preserved rather than forced by this recipe"},
		"claim_boundary": "Authored recipe and source expectations; execution evidence is recorded separately."}
	if id == IDS[0]:
		common.merge({"title": "The Flooded Quarry",
			"question": "How do loose Sand, vertically moving/braced Stone and fixed geological terrain change the routes through a working excavation after local support removal?",
			"material_ids": [0, 1, 2, 3, 7, 13, 14, 23, 27, 29, 38, 39, 40, 43, 46, 49, 56, 58, 62, 65, 66, 68, 76, 79, 81, 100, 138],
			"focal_points": [{"name": "sacrificial timber spoil shelf", "rect": [438, 330, 118, 5]},
				{"name": "grey Stone seam in lower mine", "rect": [101, 399, 140, 13]},
				{"name": "finite flooded sump", "rect": [586, 397, 148, 34]}],
			"observation_ticks": [0, 120, 240, 300, 480, 720, 960],
			"actors": []})
	else:
		common.recipe_version = 2
		common.merge({"title": "The Sorting Works",
			"question": "Can a small gate edit redirect finite granular cargo through an industrial chute, and does genuine rigid cargo respond when its terrain support is removed?",
			"material_ids": [0, 1, 2, 13, 14, 27, 29, 31, 40, 43, 46, 49, 57, 58, 62, 63, 64, 65, 66, 68, 76, 79, 81, 87, 109, 138],
			"focal_points": [{"name": "timber hopper gate", "rect": [154, 266, 24, 6]},
				{"name": "rigid barrel support", "rect": [690, 292, 62, 6]},
				{"name": "mineral discharge bay", "rect": [328, 368, 176, 80]}],
			"observation_ticks": [0, 120, 240, 300, 480, 600, 720, 960],
			"actors": [{"model": "reference_barrel", "spawn": [722, 278]}]})
	return common

static func interventions(id: String) -> Array:
	match id:
		"mig001_flooded_quarry":
			return [
				{"id": "release-spoil", "title": "Cut the timber spoil shelf", "at_tick": 240,
					"edits": [[438, 330, 118, 5, 0]],
					"expected_source_behavior": "Sand loses local support and can fall/slide into the lower quarry. Static bedrock and steel scaffolding stay terrain; no general building collapse is implied."},
				{"id": "undercut-stone", "title": "Excavate below the grey Stone seam", "at_tick": 480,
					"edits": [[94, 412, 154, 12, 0]],
					"expected_source_behavior": "Stone uses a vertical-only move and an upper-diagonal Stone bracing rule. Retained bridging is a source behavior to inspect, not proof of realistic structural support."},
				{"id": "open-sump", "title": "Open the sump's left spill lip", "at_tick": 720,
					"edits": [[577, 401, 9, 31, 0]],
					"expected_source_behavior": "The finite Water pool gains a route toward the lower excavation and meets the disturbed granular material. Absorption/cohesion remains off unless explicitly configured separately."},
			]
		"mig001_sorting_works":
			return [
				{"id": "open-hopper", "title": "Remove the hopper's narrow timber gate", "at_tick": 240,
					"edits": [[154, 266, 24, 6, 0]],
					"expected_source_behavior": "Finite Sand and Rust cargo can discharge down the connected gravity chute; clogging, material sorting and residual pockets must be observed rather than presumed."},
				{"id": "drop-barrel", "title": "Remove the rigid barrel's shelf", "at_tick": 480,
					"edits": [[690, 292, 62, 6, 0]],
					"expected_source_behavior": "The real reference_barrel loses its terrain support and should fall toward the lower loading floor. Record native edit refusal or actor suspension as adverse evidence if observed."},
				{"id": "release-stone", "title": "Open the mine's Stone stockpile floor", "at_tick": 720,
					"edits": [[814, 370, 112, 5, 0]],
					"expected_source_behavior": "Stone may retain a braced overhang unlike freely sliding Sand. Ordinary granite blocks around it remain fixed cells."},
			]
	return []

static func create(id: String, policy: PackedInt32Array) -> Dictionary:
	if not has_scene(id): return {}
	var data := Setup.fresh(policy, EXTENT)
	data.material = Setup.SAND
	data.brush = 2
	if id == IDS[0]:
		_quarry(data.edits)
	else:
		_sorting_works(data.edits)
		data.actors = [Setup.instance(Setup.BARREL, 1, Vector2(722, 278))]
		data.next_id = 2
		data.selected = 1
	return data

static func _r(e: Array, x: int, y: int, w: int, h: int, m: int) -> void:
	var left := clampi(x, 0, EXTENT.x)
	var top := clampi(y, 0, EXTENT.y)
	var right := clampi(x + w, 0, EXTENT.x)
	var bottom := clampi(y + h, 0, EXTENT.y)
	if right > left and bottom > top:
		e.append([left, top, right - left, bottom - top, m])

# Rasterized polygons are only authoring: their rectangles are installed through
# Setup exactly like existing native/scalar Workbench starts.
static func _poly(e: Array, xy: Array, m: int) -> void:
	var points: Array[Vector2] = []
	var min_x := EXTENT.x
	var max_x := 0
	for i: int in range(0, xy.size(), 2):
		points.append(Vector2(float(xy[i]), float(xy[i + 1])))
		min_x = mini(min_x, int(xy[i]))
		max_x = maxi(max_x, int(xy[i]))
	for x: int in range(maxi(0, min_x), mini(EXTENT.x, max_x)):
		var sample_x := float(x) + 0.5
		var crossings: Array[float] = []
		for i: int in points.size():
			var a := points[i]
			var b := points[(i + 1) % points.size()]
			if (a.x <= sample_x and b.x > sample_x) or (b.x <= sample_x and a.x > sample_x):
				crossings.append(a.y + (sample_x - a.x) * (b.y - a.y) / (b.x - a.x))
		crossings.sort()
		for i: int in range(0, crossings.size() - 1, 2):
			var top := ceili(crossings[i] - 0.5)
			var bottom := ceili(crossings[i + 1] - 0.5)
			_r(e, x, top, 1, bottom - top, m)

static func _beam(e: Array, x0: int, y0: int, x1: int, y1: int, width: int, m: int) -> void:
	var steps := maxi(absi(x1 - x0), absi(y1 - y0))
	if steps == 0:
		_r(e, x0, y0, width, width, m)
		return
	for i: int in steps + 1:
		var t := float(i) / float(steps)
		_r(e, roundi(lerpf(x0, x1, t)), roundi(lerpf(y0, y1, t)), width, width, m)

static func _window(e: Array, x: int, y: int, w: int, h: int) -> void:
	_r(e, x, y, w, h, 62)
	_r(e, x + 3, y + 3, w - 6, h - 6, 0)
	_r(e, x + w / 2, y + 3, 2, h - 6, 62)
	_r(e, x + 3, y + h / 2, w - 6, 2, 62)

static func _quarry(e: Array) -> void:
	# A stepped open excavation is cut into continuous mineral strata.
	_poly(e, [0, 116, 44, 106, 84, 110, 130, 136, 158, 155,
		196, 155, 196, 210, 260, 210, 260, 258, 330, 258,
		330, 304, 406, 304, 406, 350, 512, 350, 512, 436,
		622, 450, 736, 432, 736, 384, 830, 384, 830, 344,
		910, 326, 964, 303, 1024, 312, 1024, 512, 0, 512], 40)
	# Three broad geological bands; overlays are limited to the terrain profile.
	for x: int in range(0, 1024):
		var ripple := roundi(5.0 * sin(float(x) * 0.019 + float(AUTHORING_SEED % 31)))
		var top := 238 + x / 18 + ripple
		if x < 260: _r(e, x, top, 1, 18, 39)
		if x < 406: _r(e, x, 326 + ripple, 1, 11, 38)
		_r(e, x, 476 + ripple, 1, 8, 100)
	_r(e, 0, 506, 1024, 6, 1)
	# Older interconnected workings, irregular arched roofs and narrow shafts.
	_poly(e, [25, 337, 43, 318, 72, 312, 112, 318, 158, 311,
		204, 319, 245, 309, 279, 294, 330, 294, 330, 356,
		272, 361, 205, 355, 145, 363, 80, 356, 25, 361], 0)
	_poly(e, [67, 437, 84, 420, 122, 412, 182, 417, 230, 411,
		281, 425, 322, 422, 344, 437, 392, 437, 392, 462,
		310, 462, 260, 472, 198, 467, 124, 474, 67, 462], 0)
	_r(e, 260, 348, 21, 106, 0)
	_poly(e, [438, 335, 556, 335, 556, 442, 538, 454, 438, 444], 0)
	for y: int in range(354, 450, 8): _r(e, 262, y, 16, 2, 46)
	_r(e, 262, 348, 2, 108, 46)
	_r(e, 277, 348, 2, 108, 46)
	# Mining timber follows actual roofs and floors; it remains ordinary terrain.
	for x: int in [56, 126, 202]:
		_r(e, x, 318, 5, 40, 46)
		_r(e, x - 7, 315, 34, 5, 46)
	_r(e, 300, 274, 5, 82, 46)
	_r(e, 277, 274, 5, 32, 46)
	_r(e, 273, 270, 40, 5, 81)
	_r(e, 280, 279, 4, 3, 79)
	_r(e, 88, 359, 155, 2, 49)
	for x: int in range(89, 244, 16): _r(e, x, 357, 7, 2, 7)
	# The grey seam deliberately uses mobile Stone, not GraniteBlock.
	_r(e, 101, 399, 140, 13, 13)
	_r(e, 101, 398, 140, 1, 29)
	_r(e, 94, 412, 154, 12, 39)
	# Finite granular deposits in the abandoned workings.
	_poly(e, [36, 357, 61, 339, 82, 357], 27)
	_poly(e, [165, 355, 185, 345, 211, 355], 29)
	_poly(e, [286, 453, 309, 436, 337, 458], 14)
	# Elevated spoil deck over the low excavation. The pale floor is cuttable.
	_r(e, 432, 330, 6, 21, 62)
	_r(e, 556, 330, 6, 112, 62)
	_beam(e, 559, 379, 594, 442, 3, 65)
	_r(e, 438, 330, 118, 5, 81)
	_poly(e, [442, 330, 454, 314, 480, 289, 498, 276, 519, 301, 550, 330], 2)
	_poly(e, [474, 307, 498, 285, 523, 312, 512, 314, 487, 309], 138)
	_r(e, 432, 325, 5, 5, 76)
	_r(e, 556, 325, 6, 5, 76)
	# Lower haul road slopes into a deeper flood basin, with a thin spill lip.
	_poly(e, [388, 444, 506, 444, 560, 465, 579, 467, 579, 475, 388, 452], 56)
	_r(e, 577, 401, 9, 74, 38)
	_r(e, 586, 397, 148, 34, 3)
	_poly(e, [588, 432, 622, 444, 684, 436, 730, 429], 2)
	_r(e, 620, 444, 48, 4, 23)
	# Pump house sits on the high right bank, connected to the pit by a gantry.
	_r(e, 795, 271, 9, 113, 43)
	_r(e, 936, 271, 9, 57, 43)
	_r(e, 795, 271, 150, 8, 43)
	_r(e, 788, 267, 165, 5, 49)
	_r(e, 804, 335, 132, 5, 81)
	_r(e, 790, 380, 46, 4, 58)
	_window(e, 814, 289, 43, 31)
	_window(e, 878, 289, 43, 31)
	_r(e, 924, 246, 10, 21, 43)
	_r(e, 921, 243, 16, 4, 49)
	_r(e, 676, 352, 128, 5, 66)
	_r(e, 677, 352, 4, 79, 62)
	_beam(e, 680, 402, 735, 357, 3, 62)
	_r(e, 683, 339, 117, 2, 62)
	for x: int in range(685, 801, 23): _r(e, x, 340, 2, 12, 62)
	_r(e, 794, 341, 5, 82, 68)
	_r(e, 729, 420, 70, 5, 68)
	# Small finite offcuts and rubble tie the architecture to its material yard.
	_poly(e, [837, 383, 859, 367, 884, 383], 2)
	_poly(e, [884, 341, 901, 331, 915, 341], 13)
	_r(e, 874, 326, 20, 4, 81)
	_r(e, 876, 322, 16, 4, 81)

static func _sorting_works(e: Array) -> void:
	# Uneven ground and a recessed lower loading bay connect the whole mill.
	_poly(e, [0, 452, 144, 447, 270, 452, 384, 449, 512, 456,
		570, 482, 662, 482, 716, 456, 831, 448, 930, 450,
		1024, 441, 1024, 512, 0, 512], 109)
	_r(e, 0, 505, 1024, 7, 1)
	_r(e, 16, 449, 480, 7, 58)
	_r(e, 720, 449, 288, 7, 58)
	_r(e, 548, 492, 140, 6, 31)
	# Brick silo shell, high service deck, single narrow discharge throat.
	_r(e, 65, 87, 9, 360, 57)
	_r(e, 256, 87, 9, 194, 57)
	_r(e, 65, 87, 200, 8, 57)
	_poly(e, [57, 87, 102, 62, 227, 62, 272, 87], 64)
	_r(e, 72, 123, 185, 4, 62)
	_poly(e, [74, 220, 154, 266, 154, 272, 74, 226], 62)
	_poly(e, [178, 266, 256, 220, 256, 226, 178, 272], 62)
	_r(e, 154, 266, 24, 6, 81)
	_poly(e, [77, 217, 95, 162, 130, 145, 172, 140, 217, 161,
		253, 214, 177, 265, 155, 265], 2)
	_poly(e, [90, 212, 115, 190, 159, 182, 203, 196, 239, 219,
		215, 232, 174, 208, 129, 217], 29)
	# Connected gravity chute. Open space above it permits visible material flow.
	# The first executed draft left a small vertical gap below the throat and
	# lost all output to the silo's left foot. This continuous >45-degree chute
	# makes its intended physical route explicit without changing powder rules.
	_beam(e, 153, 274, 332, 455, 5, 65)
	_r(e, 153, 272, 5, 22, 62)
	_r(e, 180, 272, 5, 17, 62)
	_r(e, 250, 378, 5, 71, 62)
	_beam(e, 251, 400, 286, 449, 3, 62)
	_r(e, 94, 304, 28, 4, 81)
	_r(e, 95, 308, 4, 138, 46)
	# Warehouse silhouette and broken roof remain a continuous explorable shell.
	_r(e, 310, 167, 8, 208, 43)
	_r(e, 640, 167, 8, 282, 43)
	_r(e, 310, 167, 338, 7, 43)
	_poly(e, [301, 167, 366, 129, 470, 129, 492, 145, 490, 153,
		464, 139, 371, 139, 311, 174], 49)
	_poly(e, [516, 146, 550, 129, 605, 129, 658, 167, 647, 174,
		601, 139, 551, 139, 521, 155], 49)
	_r(e, 312, 265, 331, 6, 66)
	_r(e, 312, 361, 265, 6, 66)
	_r(e, 410, 267, 5, 182, 62)
	_r(e, 552, 267, 5, 181, 62)
	_beam(e, 414, 315, 453, 267, 3, 62)
	_beam(e, 553, 315, 594, 267, 3, 62)
	_window(e, 331, 188, 68, 48)
	_window(e, 428, 188, 68, 48)
	_window(e, 531, 188, 68, 48)
	_r(e, 325, 257, 303, 2, 62)
	for x: int in range(326, 631, 25): _r(e, x, 246, 2, 19, 62)
	_r(e, 325, 244, 304, 2, 62)
	# A diagonal ladder supplies a clear visual route between industrial levels.
	_beam(e, 578, 355, 624, 278, 2, 62)
	_beam(e, 590, 355, 636, 278, 2, 62)
	for y: int in range(284, 355, 8):
		var x := 624 - roundi(float(y - 278) * 46.0 / 77.0)
		_r(e, x, y, 13, 2, 62)
	# Dust upstairs, coal in a dry bay and granular residue down the chute.
	_poly(e, [346, 264, 370, 244, 386, 254, 395, 264], 14)
	_poly(e, [455, 360, 474, 337, 495, 330, 520, 348, 532, 360], 27)
	_poly(e, [332, 447, 363, 425, 391, 409, 419, 432, 443, 448], 138)
	_r(e, 317, 437, 10, 12, 76)
	_r(e, 495, 434, 10, 15, 76)
	# Actual rigid cargo, supported by a finite ordinary terrain shelf.
	_r(e, 680, 236, 7, 212, 62)
	_r(e, 756, 236, 7, 212, 62)
	_r(e, 680, 232, 83, 7, 63)
	_r(e, 690, 292, 62, 6, 81)
	_beam(e, 683, 328, 690, 298, 3, 62)
	_beam(e, 751, 298, 759, 328, 3, 62)
	_r(e, 690, 289, 7, 3, 76)
	_r(e, 745, 289, 7, 3, 76)
	_poly(e, [693, 448, 713, 432, 735, 447], 2)
	# Exposed rock stockpile and undercuttable floor at the edge of the works.
	_poly(e, [796, 397, 810, 375, 928, 375, 956, 404, 1024, 401,
		1024, 448, 796, 448], 40)
	_r(e, 814, 370, 112, 5, 87)
	_poly(e, [817, 369, 832, 344, 860, 322, 882, 328, 907, 344, 923, 369], 13)
	_poly(e, [811, 381, 827, 378, 907, 378, 935, 400, 941, 435,
		826, 436, 810, 416], 0)
	_r(e, 812, 375, 4, 72, 46)
	_r(e, 926, 375, 4, 72, 46)
	# Loading dock details, tools, stacked timber and non-operating pipework.
	_r(e, 828, 430, 91, 4, 49)
	for x: int in [838, 862, 886]:
		_r(e, x, 415, 18, 5, 81)
		_r(e, x + 2, 410, 14, 5, 81)
	_r(e, 957, 348, 5, 96, 68)
	_r(e, 956, 345, 54, 5, 68)
	_r(e, 1006, 345, 5, 45, 68)
	_r(e, 1003, 387, 11, 4, 65)
	_r(e, 82, 141, 3, 9, 79)
	_r(e, 625, 178, 3, 8, 79)
