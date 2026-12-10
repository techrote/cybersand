extends RefCounted
## Additive component workloads. These do not replace any original fixture or
## model active Main/Workbench gameplay. Original LUT/program, history, sampling
## and output bindings are supplied unchanged by the separate benchmark.

const SIZE := Vector2i(176, 96)
const SCENES := ["legacy-plant-cells", "corrosion-panels"]
const CELL_IDS := [11, 11, 11, 90, 101, 106, 108, 111, 112, 113, 122, 126]
const CORROSION_IDS := [29, 65, 117]

static func panels(scene: String, previous_side: bool) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if scene == "legacy-plant-cells":
		for index: int in range(12):
			var column: int = index % 4
			var line: int = index / 4
			# Narrow vertical and short horizontal panels accompany the large
			# panels. The latter reach the original eight-cell extent probes.
			var width := 12 if column == 2 else 36
			var height := 12 if column == 3 else 24
			result.append({"id": int(CELL_IDS[(index + (5 if previous_side else 0)) % CELL_IDS.size()]),
				"rect": Rect2i(4 + column * 43, 5 + line * 30, width, height),
				"closed_top": column == 1 or column == 3})
	elif scene == "corrosion-panels":
		for line: int in range(2):
			for column: int in range(3):
				result.append({"id": int(CORROSION_IDS[(column + (1 if previous_side else 0)) % CORROSION_IDS.size()]),
					"rect": Rect2i(6 + column * 56, 6 + line * 48, 48, 32),
					"closed_top": line == 1})
	return result

static func plane(scene: String, previous_side: bool) -> Image:
	if scene not in SCENES:
		push_error("Unregistered 006A execution fixture: " + scene)
		return null
	var result := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RG8)
	result.fill(Color(0, 0, 0, 1))
	var phase := 83 if previous_side else 0
	for panel: Dictionary in panels(scene, previous_side):
		var area: Rect2i = panel.rect
		if panel.closed_top:
			# A distinct solid cap closes the original top-open predicate without
			# extending the material's own run. Empty remains on the other sides.
			result.fill_rect(Rect2i(area.position.x, area.position.y - 1, area.size.x, 1),
				Color(1.0 / 255.0, 0, 0, 1))
		for y: int in range(area.position.y, area.end.y):
			for x: int in range(area.position.x, area.end.x):
				var condition: int = (x * 11 + y * 23 + phase) % 256
				result.set_pixel(x, y, Color(float(panel.id) / 255.0,
					float(condition) / 255.0, 0, 1))
	return result

static func description(scene: String) -> Dictionary:
	if scene not in SCENES: return {}
	return {"scene": scene, "size": [SIZE.x, SIZE.y], "format": "RG8",
		"scope": "additive fixed-input shader component; not original admission or gameplay",
		"material_ids": CELL_IDS if scene == "legacy-plant-cells" else CORROSION_IDS,
		"background_id": 0, "solid_cap_id": 1,
		"current_condition": "(x * 11 + y * 23) % 256",
		"previous_condition": "(x * 11 + y * 23 + 83) % 256",
		"previous_material_rotation": 5 if scene == "legacy-plant-cells" else 1,
		"original_lut_program_and_history_bindings_required": true,
		"native_exactness_and_performance": "requires actual original controls and measurements"}
