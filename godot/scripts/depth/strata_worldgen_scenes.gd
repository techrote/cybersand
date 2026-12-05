extends RefCounted

## Seeded authored proposals for the existing Strata native material owners.
## No renderer, physics owner, persistence format or native runtime is replaced.
const Recipes = preload("res://scripts/depth/strata_showcase_scenes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Profiles = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const Project = preload("res://scripts/architectural_generator_project.gd")
const GENERATOR := "godot/scripts/depth/strata_worldgen_scenes.gd"
const PLANES := ["play", "scripted", "effects", "background"]
const NATIVE_ID := "native-architecture-quarter"
const MAX_SEED := 2147483647
# id, title, extent, default seed, design description
const CATALOGUE := [
	["industrial-valley", "Industrial Valley", [2048, 1024], 41001, "Refinery towers, linked pipe racks, terraced working floors and a distant factory skyline."],
	["ancient-mountain-citadel", "Ancient Mountain Citadel", [2048, 1536], 41002, "A terraced stone citadel, stepped foundations, gatehouse and distant mountain ranges."],
	["flooded-underground-metropolis", "Flooded Underground Metropolis", [2048, 1024], 41003, "Submerged transit channels, retained Water basins, upper concourses and rear subterranean platforms."],
	["coastal-megastructure", "Coastal Megastructure", [2048, 1024], 41004, "A working seawall, enclosed Water basin, pier caissons, rear cranes and a distant coastal skyline."],
	["volcanic-foundry", "Volcanic Foundry", [2048, 1024], 41005, "Basalt terrain, stepped furnace halls, enclosed Lava pocket and rear thermal infrastructure."],
	["alpine-viaduct", "Alpine Viaduct", [2048, 1536], 41006, "Long elevated route, stepped piers, alpine rock and snow silhouettes with decorative truss spans."],
	["overgrown-botanical-temple", "Overgrown Botanical Temple", [1536, 1536], 41007, "Stone colonnades, terrace gardens, timber and seed patches, and moss-covered rear ruins."],
	["deep-geological-cavern", "Deep Geological Cavern", [1536, 1536], 41008, "Layered mineral roof and floor, quarry platforms, crystal seams and a broad excavation chamber."],
	["abandoned-research-city", "Abandoned Research City", [2048, 1024], 41009, "Interrupted laboratories, damaged multi-level towers, service platforms and distant research blocks."],
	["grand-reservoir-aqueduct", "Grand Reservoir and Aqueduct", [2048, 1024], 41010, "A retained native Water reservoir, gatehouse, spillway platforms and monumental rear aqueduct."],
	[NATIVE_ID, "Native Architecture Quarter", [2048, 1024], 41011, "A bounded native GEN-007 two-style rear district, surrounded by authored Play platforms and distant civic silhouettes."]
]

static func ids() -> Array[String]:
	var result: Array[String] = []
	for spec: Array in CATALOGUE:
		result.append(str(spec[0]))
	return result

static func _spec(id: String) -> Array:
	for spec: Array in CATALOGUE:
		if spec[0] == id:
			return spec
	return []

static func metadata(id: String) -> Dictionary:
	var spec := _spec(id)
	if spec.is_empty(): return {"error":"Unknown procedural Strata identity."}
	return {"id":id, "title":spec[1], "extent":spec[2].duplicate(), "seed":spec[3],
		"description":spec[4] + " Seeded authored native layout; decorative planes do not collide with Play."}

# Independent, portable integer lanes. Avoid global RNG and floating-point
# noise decisions, including when a new decorative layer is added later.
static func _lane(seed: int, index: int, salt: int, limit: int) -> int:
	var value := (seed ^ (index * 0x45d9f3b) ^ (salt * 0x119de1f3)) & 0x7fffffff
	value = ((value ^ (value >> 16)) * 0x45d9f3b) & 0x7fffffff
	value = ((value ^ (value >> 16)) * 0x45d9f3b) & 0x7fffffff
	return (value ^ (value >> 16)) % limit

static func _triangle(x: int, period: int, amplitude: int) -> int:
	var phase := posmod(x, period)
	return floori(float(mini(phase, period - phase) * 2 * amplitude) / period)

static func _r(rows: Array, x: int, y: int, w: int, h: int, material: int) -> void:
	if w > 0 and h > 0:
		rows.append([x, y, w, h, material])

static func _frame(rows: Array, x: int, y: int, w: int, h: int, t: int, material: int) -> void:
	_r(rows, x, y, w, t, material)
	_r(rows, x, y + h - t, w, t, material)
	_r(rows, x, y + t, t, h - 2 * t, material)
	_r(rows, x + w - t, y + t, t, h - 2 * t, material)

static func _deck(rows: Array, x: int, y: int, w: int, material: int = 62) -> void:
	_r(rows, x, y, w, 14, material)
	_r(rows, x, y, w, 3, 114)
	for offset: int in range(12, w - 8, 48):
		_r(rows, x + offset, y + 6, 8, 3, 66)

static func _windows(rows: Array, x: int, y: int, w: int, h: int, seed: int, accent: int) -> void:
	for dy: int in range(14, h - 12, 42):
		for dx: int in range(12, w - 12, 32):
			if _lane(seed, dx + dy * 37, 17, 7) < 4:
				_r(rows, x + dx, y + dy, 8, 12, accent)

# Bounded, stair-stepped arch crown with continuous horizontal overlap.
# At this resolution geometry is an authored motif, not a load rating.
static func _arch(rows: Array, x: int, y: int, w: int, rise: int, leg: int, t: int, material: int) -> void:
	var step := 4
	for dx: int in range(0, w, step):
		var width := mini(step, w - dx)
		var d := absi(2 * dx + width - w)
		var top := y + floori(float(d * d * rise) / float(w * w))
		var next_d := absi(2 * mini(dx + step, w) - w)
		var next_top := y + floori(float(next_d * next_d * rise) / float(w * w))
		_r(rows, x + dx, mini(top, next_top), width, t + absi(next_top - top) + 2, material)
	_r(rows, x, y + rise - t, t, leg + t, material)
	_r(rows, x + w - t, y + rise - t, t, leg + t, material)

static func _tower(rows: Array, x: int, base_y: int, w: int, h: int, seed: int, material: int, accent: int) -> void:
	var y := base_y - h
	_frame(rows, x, y, w, h, 8, material)
	for dy: int in range(54, h - 12, 54):
		_r(rows, x + 8, y + dy, w - 16, 6, material)
	_windows(rows, x + 8, y + 8, w - 16, h - 16, seed, accent)
	_r(rows, x + w / 3, y - 16, w / 3, 16, material)

# A solid, explicit Play floor. Three contiguous geological bands, plus
# multiscale seeded surface. Every scene keeps a clear left staging area.
static func _terrain(rows: Array, width: int, height: int, ground: int, seed: int, surface: int, sub: int, amplitude: int) -> void:
	for x: int in range(16, width - 16, 16):
		var wave := _triangle(x + _lane(seed, 0, 1, 511), 512, amplitude)
		wave += _triangle(x + _lane(seed, 0, 2, 127), 128, amplitude / 3)
		var y := ground + wave - amplitude / 2
		var depth := 28 + _lane(seed, x / 16, 3, 18)
		_r(rows, x, y, 16, depth, surface)
		_r(rows, x, y + depth, 16, 24, sub)
		_r(rows, x, y + depth + 24, 16, height - 16 - (y + depth + 24), 13)

static func _horizon(rows: Array, width: int, ground: int, seed: int, amplitude: int, material: int, accent: int) -> void:
	for x: int in range(16, width - 16, 16):
		var ridge := ground - 45 - _triangle(x + _lane(seed, 0, 4, 700), 704, amplitude)
		ridge -= _triangle(x + _lane(seed, 0, 5, 231), 256, amplitude / 3)
		_r(rows, x, ridge, 16, ground + 70 - ridge, material)
		_r(rows, x, ridge, 16, 8, accent)

# The only liquid is explicitly authored on Play inside an independent
# stone/concrete trough. No decorative cell supplies containment.
static func _basin(rows: Array, x: int, y: int, w: int, h: int, liquid: int, wall: int) -> void:
	_r(rows, x, y, 16, h, wall)
	_r(rows, x + w - 16, y, 16, h, wall)
	_r(rows, x, y + h - 16, w, 16, wall)
	_r(rows, x + 16, y + 28, w - 32, h - 44, liquid)

static func _roof(rows: Array, width: int, seed: int, base_y: int, amplitude: int, material: int) -> void:
	for x: int in range(16, width - 16, 16):
		var y := base_y + _triangle(x + _lane(seed, 0, 9, 389), 512, amplitude)
		_r(rows, x, 16, 16, y - 16, material)
		_r(rows, x, y - 14, 16, 14, 101)

static func _atmosphere(seed: int, w: int, h: int, preset: String, light: String) -> Dictionary:
	var value := Profiles.default_configuration()
	value.enabled = true
	value.seed = seed
	value.effects = [
		Profiles.make_effect(preset, "background", Rect2i(40, 80, w - 80, h - 220), seed, "world-haze"),
		Profiles.make_effect(light, "scripted", Rect2i(180, 100, w - 360, h - 260), _lane(seed, 1, 37, MAX_SEED), "architecture-light")
	]
	return value

# The existing native project compiler and C++ CyberWorldGenerator remain the
# authority for this district. Convert only a finite, detached 256² proposal
# into existing native material rectangles; never construct another Play owner.
static func _native_district(rows: Array, seed: int, origin: Vector2i) -> String:
	if not ClassDB.class_exists(&"CyberWorldGenerator"):
		return "Native GEN-007 is unavailable; no substitute district was installed."
	var project := Project.default_project()
	project.seed = seed
	project.extent = [256, 256]
	project.zone_scale = 64
	var styles: Array = []
	for preset: Dictionary in Project.builtin_presets():
		if preset.id in ["interlock-brutalism", "stepped-aqueduct"]:
			styles.append({"enabled":true, "share":50.0, "preset":preset})
	if styles.size() != 2: return "The accepted GEN-007 district styles are unavailable."
	project.styles = styles
	var compiled := Project.compile(project)
	if not compiled.get("ok", false): return str(compiled.get("error", "GEN-007 project refused."))
	var generator: Variant = ClassDB.instantiate(&"CyberWorldGenerator")
	if generator == null: return "Could not instantiate the accepted native generator."
	var receipt: Dictionary = generator.configure(compiled.recipe)
	if not receipt.get("ok", false): return str(receipt.get("error", "GEN-007 configuration refused."))
	var cells := PackedByteArray()
	cells.resize(256 * 256)
	for cy: int in 2:
		for cx: int in 2:
			var packet: Dictionary = generator.generate_chunk(Vector2i(cx, cy))
			if not packet.get("ok", false) or packet.get("state", "") != "ready":
				return "GEN-007 district chunk failed: " + str(packet.get("error", "incomplete"))
			var chunk: PackedByteArray = packet.get("cells", PackedByteArray())
			if chunk.size() != 128 * 128: return "GEN-007 district returned an incomplete chunk."
			for yy: int in 128:
				for xx: int in 128:
					cells[(cy * 128 + yy) * 256 + cx * 128 + xx] = chunk[yy * 128 + xx]
	var open: Dictionary = {}
	var generated: Array = []
	for y: int in 256:
		var current: Dictionary = {}
		var x := 0
		while x < 256:
			var material: int = cells[y * 256 + x]
			var end := x + 1
			while end < 256 and cells[y * 256 + end] == material:
				end += 1
			if material != 0:
				if not Setup._stamp_material(material): return "GEN-007 returned an unadmitted material."
				var key := Vector3i(x, end - x, material)
				if open.has(key):
					var index: int = open[key]
					generated[index][3] += 1
					current[key] = index
				else:
					if generated.size() >= 8192: return "GEN-007 district exceeds its bounded rectangle allocation."
					current[key] = generated.size()
					generated.append([origin.x + x, origin.y + y, end - x, 1, material])
			x = end
		open = current
	if generated.is_empty(): return "GEN-007 district produced no nonempty native cells."
	rows.append_array(generated)
	return ""

static func source(id: String, requested_seed: int = -1) -> Dictionary:
	var spec := _spec(id)
	if spec.is_empty(): return {"error":"Unknown procedural Strata identity."}
	var seed: int = int(spec[3]) if requested_seed == -1 else requested_seed
	if seed < 0 or seed > MAX_SEED: return {"error":"Procedural seed must be between 0 and 2147483647."}
	var w: int = spec[2][0]
	var h: int = spec[2][1]
	var ground := h - 160
	var p: Array = []
	var s: Array = []
	var e: Array = []
	var b: Array = []
	var layers := {"play":p, "scripted":s, "effects":e, "background":b}
	var terrain_material := 13
	var sub := 100
	var relief := 30
	var mountain := 190
	var distant := 130
	var skyline_accent := 72
	var weather := "drifting_haze"
	var light := "architectural_light_shafts"
	match id:
		"industrial-valley":
			terrain_material = 58
			sub = 57
			relief = 8
			mountain = 140
			for x: int in range(240, w - 250, 280):
				var tall := 230 + _lane(seed, x, 21, 180)
				_tower(s, x, ground - 22, 208, tall, seed + x, 62, 79)
				_r(s, x + 68, ground - tall - 145, 30, 122, 64)
				_r(s, x + 50, ground - tall - 151, 66, 8, 65)
				_deck(p, x, ground - 92, 176)
				_r(p, x + 12, ground - 78, 18, 96, 58)
				_r(p, x + 144, ground - 78, 18, 96, 58)
				_r(e, x + 12, ground - tall - 12, 36, 5, 79)
			_r(s, 232, ground - 430, w - 464, 12, 69)
			_r(s, 232, ground - 414, w - 464, 6, 68)
			light = "local_light_pools"
		"ancient-mountain-citadel":
			terrain_material = 13
			sub = 101
			relief = 54
			mountain = 540
			distant = 100
			skyline_accent = 99
			for tier: int in 5:
				var inset := 260 + tier * 126
				var y := ground - 80 - tier * 102
				_r(p, inset, y, w - 2 * inset, 24, 98)
				var pier_depth := 128 if tier == 0 else 80
				_r(p, inset + 24, y + 24, 28, pier_depth, 13)
				_r(p, w - inset - 52, y + 24, 28, pier_depth, 13)
				_r(s, inset, y + 26, w - 2 * inset, 74, 57)
				for x: int in range(inset + 16, w - inset - 18, 44):
					_r(s, x, y - 20, 18, 20, 98)
			for x: int in [340, w - 500]:
				_tower(s, x, ground - 80, 160, 390, seed + x, 98, 119)
			_arch(s, w / 2 - 120, ground - 650, 240, 120, 120, 18, 98)
		"flooded-underground-metropolis":
			terrain_material = 58
			sub = 100
			relief = 6
			mountain = 120
			_roof(p, w, seed, 72, 100, 100)
			_basin(p, 420, ground - 250, 1080, 254, 3, 58)
			for x: int in range(240, w - 220, 240):
				_deck(p, x, ground - 300, 180)
				_r(p, x + 8, ground - 286, 12, 40, 62)
				_r(p, x + 158, ground - 286, 12, 40, 62)
				_frame(s, x, 270, 196, 270, 9, 62)
				_r(s, x + 10, 390, 176, 9, 66)
				_windows(s, x, 270, 196, 270, seed + x, 77)
			_r(s, 180, 230, w - 360, 14, 68)
			weather = "vent_steam"
			light = "local_light_pools"
		"coastal-megastructure":
			terrain_material = 58
			sub = 13
			relief = 10
			mountain = 100
			_basin(p, 320, ground - 220, 1240, 224, 3, 58)
			for x: int in range(360, 1500, 260):
				_r(p, x, ground - 258, 32, 258, 58)
				_deck(p, x - 24, ground - 272, 126)
				_frame(s, x, ground - 520, 196, 280, 8, 62)
				_r(s, x - 30, ground - 520, 260, 8, 114)
				_r(s, x + 132, ground - 512, 4, 136, 74)
				_r(e, x + 132, ground - 376, 26, 8, 79)
			_tower(s, 1640, ground - 10, 224, 540, seed, 58, 77)
			weather = "slant_rain"
		"volcanic-foundry":
			terrain_material = 100
			sub = 101
			relief = 44
			mountain = 320
			distant = 101
			skyline_accent = 65
			_basin(p, 620, ground - 116, 460, 132, 8, 101)
			for x: int in [250, 1180, 1550]:
				_r(p, x, ground - 200, 180, 18, 100)
				_r(p, x, ground - 182, 20, 230, 100)
				_r(p, x + 160, ground - 182, 20, 230, 100)
				_frame(s, x, ground - 500, 240, 380, 18, 100)
				_r(s, x + 52, ground - 456, 136, 38, 131)
				_r(s, x + 90, ground - 610, 60, 110, 65)
				_r(e, x + 56, ground - 400, 128, 10, 79)
			weather = "suspended_dust"
			light = "local_light_pools"
		"alpine-viaduct":
			terrain_material = 13
			sub = 100
			relief = 70
			mountain = 620
			distant = 100
			skyline_accent = 121
			_deck(p, 196, ground - 360, w - 392, 58)
			for x: int in range(256, w - 300, 288):
				_r(p, x, ground - 346, 38, 410, 58)
				_r(p, x - 12, ground - 44, 62, 88, 13)
				_arch(s, x, ground - 330, 288, 96, 210, 14, 98)
				_r(s, x + 18, ground - 396, 6, 36, 62)
			_r(s, 196, ground - 385, w - 392, 8, 62)
			for x: int in range(250, w - 260, 230):
				_r(e, x, ground - 385, 24, 4, 80)
			weather = "slant_rain"
		"overgrown-botanical-temple":
			terrain_material = 13
			sub = 109
			relief = 38
			mountain = 320
			distant = 100
			skyline_accent = 97
			for x: int in range(230, w - 250, 240):
				_r(p, x, ground - 94, 204, 24, 98)
				_r(p, x + 10, ground - 70, 24, 118, 13)
				_r(p, x + 170, ground - 70, 24, 118, 13)
				_r(p, x + 42, ground - 134, 6, 40, 46)
				_r(p, x + 156, ground - 134, 6, 40, 46)
				_r(p, x + 52, ground - 108, 94, 14, 109)
				_r(p, x + 78, ground - 112, 2, 4, 19)
				_arch(s, x, ground - 540, 216, 100, 286, 16, 98)
				_r(s, x + 8, ground - 440, 8, 230, 97)
				_r(s, x + 192, ground - 340, 12, 170, 97)
				_r(e, x + 20, ground - 280, 64, 7, 97)
			for tier: int in 4:
				_r(s, 250 + tier * 88, ground - 560 - tier * 35, w - 500 - tier * 176, 20, 98)
		"deep-geological-cavern":
			terrain_material = 100
			sub = 101
			relief = 58
			mountain = 280
			distant = 101
			skyline_accent = 122
			_roof(p, w, seed, 130, 150, 100)
			_roof(b, w, seed + 51, 180, 160, 101)
			for x: int in range(240, w - 190, 210):
				var yy := ground - 140 - _lane(seed, x, 29, 300)
				_r(p, x, yy, 156, 22, 100)
				_r(p, x + 24, yy + 22, 16, ground + 52 - yy - 22, 13)
				_r(s, x, 300, 40, yy - 250, 101)
				for vein: int in 5:
					_r(s, x + 12 + vein * 7, yy - 50 - vein * 22, 8, 58, 122)
				_r(e, x + 40, yy - 20, 12, 20, 77)
			weather = "suspended_dust"
			light = "local_light_pools"
		"abandoned-research-city":
			terrain_material = 58
			sub = 57
			relief = 12
			mountain = 130
			for x: int in range(230, w - 240, 250):
				var high := 260 + _lane(seed, x, 31, 260)
				_frame(s, x, ground - high, 188, high, 9, 58)
				for level: int in range(40, high - 20, 56):
					if _lane(seed, x + level, 33, 5) != 0:
						_r(s, x + 8, ground - high + level, 172, 5, 62)
				_windows(s, x, ground - high, 188, high, seed + x, 72)
				_deck(p, x, ground - 116, 162)
				_r(p, x + 12, ground - 102, 16, 126, 58)
				_r(p, x + 132, ground - 102, 16, 126, 58)
				_r(e, x + 20, ground - high + 22, 14, 6, 77)
			weather = "suspended_dust"
		"grand-reservoir-aqueduct":
			terrain_material = 58
			sub = 13
			relief = 10
			mountain = 260
			distant = 100
			_basin(p, 380, ground - 250, 1270, 252, 3, 58)
			_deck(p, 240, ground - 274, 220, 58)
			_deck(p, 1600, ground - 274, 220, 58)
			for x: int in range(300, w - 250, 240):
				_arch(s, x, ground - 570, 240, 104, 270, 18, 98)
				_r(s, x + 10, ground - 196, 26, 160, 98)
			_r(s, 300, ground - 590, w - 600, 20, 98)
			_r(e, 320, ground - 582, w - 640, 4, 77)
			_frame(p, 1690, ground - 420, 140, 146, 12, 58)
		NATIVE_ID:
			terrain_material = 58
			sub = 57
			relief = 12
			mountain = 140
			for x: int in [240, 560, 1320, 1660]:
				_deck(p, x, ground - 100, 180, 58)
				_r(p, x + 24, ground - 86, 24, 104, 58)
				_tower(s, x, ground - 30, 156, 300, seed + x, 58, 79)
			var native_error := _native_district(s, seed, Vector2i(896, 350))
			if not native_error.is_empty(): return {"error":native_error}
			_frame(s, 888, 342, 272, 272, 8, 98)
			_deck(s, 840, 614, 368, 58)
	# Terrain is behind the structure in the authored order: insert first so
	# foundations and liquid containment retain their explicitly chosen IDs.
	var terrain: Array = []
	_terrain(terrain, w, h, ground, seed, terrain_material, sub, relief)
	terrain.append_array(p)
	p = terrain
	layers.play = p
	_horizon(b, w, ground - 60, seed, mountain, distant, skyline_accent)
	if id in ["industrial-valley", "coastal-megastructure", "abandoned-research-city", NATIVE_ID]:
		for x: int in range(96, w - 150, 192):
			var high := 150 + _lane(seed, x, 51, 245)
			var width := 90 + _lane(seed, x, 52, 55)
			_r(b, x, ground - high, width, high, 130)
			_r(b, x + width / 3, ground - high - 28, width / 3, 28, 64)
			_windows(b, x, ground - high, width, high, seed + x, 72)
	# Sparse foreground/effects framing, never a physical obstacle.
	for x: int in [34, w - 64]:
		_r(e, x, ground - 100, 20, 160, 130)
		_r(e, x - 6, ground - 104, 32, 8, 114)
	var raw := {"format":"cybersand-strata-showcase", "version":1, "id":id, "title":spec[1],
		"description":spec[4], "extent":[w,h], "spawn":[112,ground-105],
		"presentation":{"fog_strength":0.24, "parallax_strength":0.42},
		"play_rectangles":p, "planes":{}, "atmosphere":_atmosphere(seed,w,h,weather,light),
		"route_probes":[], "detail_views":[{"id":"architecture-overview","center":[w/2,ground-320],"zoom":0.65},
			{"id":"play-staging","center":[112,ground-100],"zoom":1.25}],
		"provenance":{"kind":"original-native-material-construction","generator":GENERATOR,
			"generator_version":1,"seed":seed,"source_art":"none",
			"geometry_semantics":"Ordered seeded exact-grid material rectangles; GEN-007 quarter uses the accepted native generator.",
			"physical_claim":"Only Play contains collision and active materials; no traversal or structural strength claim.",
			"plane_roles":{"play":"Authoritative initial simulation layout","scripted":"Static rear architecture",
				"effects":"Sparse visual details; no Play collision","background":"Distant geological and architectural silhouettes"},
			"plane_geometry_sha256":{},"ordered_rectangles":{},"authored_write_cells":{}}}
	var depths := [0.30, 0.12, 0.82]
	var opacities := [0.84, 0.70, 0.52]
	for i: int in range(1, PLANES.size()):
		var plane: String = PLANES[i]
		raw.planes[plane] = {"depth":depths[i-1],"opacity":opacities[i-1],"rectangles":layers[plane]}
	for plane: String in PLANES:
		var rows: Array = layers[plane]
		var writes := 0
		for row: Array in rows:
			writes += int(row[2]) * int(row[3])
		raw.provenance.plane_geometry_sha256[plane] = JSON.stringify(rows).sha256_text()
		raw.provenance.ordered_rectangles[plane] = rows.size()
		raw.provenance.authored_write_cells[plane] = writes
	return raw

static func make(id: String, policy: PackedInt32Array, seed: int = -1) -> Dictionary:
	var started := Time.get_ticks_usec()
	var raw := source(id, seed)
	if raw.has("error"): return raw
	var recipe_us := Time.get_ticks_usec() - started
	var result := Recipes.make_source(raw, id, policy, ids(), GENERATOR, 1)
	if not result.has("error"):
		result.generation_metrics = {"recipe_us":recipe_us, "validation_and_setup_us":Time.get_ticks_usec()-started-recipe_us}
	return result
