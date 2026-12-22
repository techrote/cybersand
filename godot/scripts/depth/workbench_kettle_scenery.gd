extends RefCounted
## One sky from midnight to sunrise, one skyline behind it, then each
## district's own middle and near distance. Rear planes never move, so sand,
## coal and ash are used here as flat paints beside the solid materials.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Profiles = preload("res://scripts/depth/strata_optical_profiles.gd")
const Atmosphere = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const M = preload("res://scripts/workbench_kettle.gd")
const DISTRICTS := ["tin_row", "cut", "crane_court", "rainworks", "glass_fen", "cinder_stair", "kettle", "dawn_quay"]

const STARS := 101
const COAL := 27
const DUSK := 146
const BLUE := 146
const SLATE := 140
const PURPLE := 155
const PLUM := 14
const CORAL := 156
const PEACH := 194
const CREAM := 125
const GOLD := 2
const SUN := Vector2(7860, 700)
const MOON := Vector2(560, 236)
const FAR_FOOT := 668


static func furnish(kit: Kit) -> void:
	_sky(kit)
	_skyline(kit)
	for district: Script in districts(): district.furnish(kit)


## Each district is its own file. KETTLE_ONLY=cut,kettle draws just those,
## which keeps previews quick while one of them is being worked on.
static func districts() -> Array:
	var only := OS.get_environment("KETTLE_ONLY").split(",", false)
	var found: Array = []
	for id: String in DISTRICTS:
		var path := "res://scripts/depth/workbench_kettle_%s.gd" % id
		if (only.is_empty() or id in only) and ResourceLoader.exists(path): found.append(load(path))
	return found


static func light(document: Dictionary) -> Dictionary:
	document.presentation.enabled = true
	document.presentation.fog_strength = 0.0
	var air := Atmosphere.default_configuration()
	air.enabled = true
	for district: Script in districts(): air.effects.append_array(district.air())
	document.atmosphere = air
	var optics := Profiles.configuration("cinematic_deep_focus")
	optics.atmosphere = 0.10
	optics.planes.background.merge({"saturation":1.12, "contrast":1.04, "brightness":1.04, "tint":[0.98, 0.98, 1.06]}, true)
	optics.planes.effects.merge({"saturation":0.96, "contrast":0.98}, true)
	optics.planes.scripted.merge({"saturation":1.04, "contrast":1.04}, true)
	return Kit.Layers.with_optics(document, optics)


## Rings around the sun crossed with a cool band on the western horizon.
## Rows end a few cells apart, which feathers each edge without noise.
static func _sky(kit: Kit) -> void:
	var sun := kit.seen("background", SUN)
	var rings := [[4300, 1060, 26], [3350, 900, SLATE], [2620, 760, BLUE], [1960, 640, PURPLE],
		[1420, 520, PLUM], [980, 400, CORAL], [640, 280, PEACH], [380, 180, CREAM]]
	# The far tier of the skyline is solid from here down.
	var covered := int(kit.seen("background", Vector2(0, FAR_FOOT - 52)).y)
	for y: int in range(0, covered, 4):
		var row := y / 4
		# Ordered rows step the zenith into blue and blue into horizon teal.
		var order: float = [0.1, 0.6, 0.35, 0.85][row % 4]
		var night := (y - 300) / 90.0
		var base := STARS if night < order else BLUE if night - 2.6 < order else 21
		var feather: int = [0, 16, 5, 28][row % 4]
		# Disjoint spans, outside in: a wide sky must not pay for overdraw.
		var left := 0
		var right: int = kit.extent.x
		var ink: int = base
		for ring: Array in rings.slice(1):
			var grown := 1.0 + feather / float(ring[0])
			var away: float = (y + 2 - sun.y) / (ring[1] * grown)
			if absf(away) >= 1.0: break
			var half := int(ring[0] * grown * sqrt(1.0 - away * away))
			var inner := maxi(left, sun.x - half)
			var outer := mini(right, sun.x + half)
			kit.put("background", left, y, inner - left, 4, ink)
			kit.put("background", outer, y, right - outer, 4, ink)
			left = inner
			right = outer
			ink = ring[2]
		kit.put("background", left, y, right - left, 4, ink)
	var m := kit.at("background", MOON.x, MOON.y)
	for y: int in range(-150, 150, 4):
		for r: Array in [[128, BLUE], [92, 21]]:
			var over: int = r[0] + (8 if (y / 4) % 2 == 0 else 0)
			if absi(y) < over:
				var half := int(sqrt(float(over * over - y * y)))
				m.box(-half, y, half * 2, 4, r[1])
	m.disc(0, 0, 66, 66, 121)
	m.disc(-5, -5, 60, 60, 107)
	for c: Array in [[-24, -22, 13], [14, 18, 16], [26, -20, 8], [-18, 26, 9], [2, -40, 6], [38, 6, 5]]:
		m.disc(c[0], c[1], c[2], c[2], 121)
		m.disc(c[0] + 2, c[1] + 2, maxi(2, c[2] - 3), maxi(2, c[2] - 3), 23)
	var s := kit.at("background", SUN.x, SUN.y)
	s.disc(0, 0, 168, 168, GOLD)
	s.disc(0, 0, 152, 152, 107)
	# Cloud banks. [x, y, width, body, lit, belly]
	for c: Array in [[1500, 290, 420, SLATE, 21, 50], [2500, 190, 300, SLATE, BLUE, 50], [3300, 300, 520, 21, 145, BLUE],
			[4300, 200, 360, BLUE, PURPLE, SLATE], [5000, 320, 480, PURPLE, PLUM, BLUE], [5900, 220, 520, PLUM, CORAL, PURPLE],
			[6700, 330, 420, CORAL, PEACH, PLUM], [7300, 180, 560, CORAL, CREAM, PLUM], [8000, 300, 400, PEACH, 107, CORAL]]:
		cloud(kit.at("background", c[0], c[1]), c[2], c[3], c[4], c[5], int(c[0]))


## A flat-bottomed bank. The lit side faces the sun, always east.
static func cloud(b: Kit.Brush, wide: int, body: int, lit: int, belly: int, seed: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed
	b.step = 4
	var puffs: Array = []
	var count := wide / 44
	for i: int in count:
		var u := (i + 0.5) / count
		var r := int((22 + random.randi_range(0, 22)) * (0.55 + 1.1 * sin(u * PI)))
		puffs.append([int((u - 0.5) * wide), -r / 3, r])
	for p: Array in puffs: b.arc(p[0] + 5, p[1] - 4, p[2] * 4 / 3, p[2], 0, lit, -1.0, 0.34)
	for p: Array in puffs: b.arc(p[0], p[1], p[2] * 4 / 3, p[2], 0, body, -1.0, 0.34)
	b.box(-wide / 2 + 10, 2, wide - 30, 6, body)
	b.box(-wide / 2 + 40, 8, wide - 100, 4, belly)
	b.box(-wide / 2 + 96, 14, wide / 3, 3, belly)


## Three tiers. Far roofs take the sky's colour, near ones are cut from it.
static func _skyline(kit: Kit) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1204
	# Wide enough for the ends of the map, where the camera sees past x 0 and 8192.
	for tier: int in 3:
		_tier(kit, tier, -200.0, 8900.0, random)
	random.seed = 77
	for tier: int in 3: _tier(kit, tier, -760.0, -260.0, random)


static func _tier(kit: Kit, tier: int, from: float, to: float, random: RandomNumberGenerator) -> void:
	var foot: int = [FAR_FOOT, 700, 744][tier]
	var x := from
	while x < to:
		var t := clampf(x / 8192.0, 0.0, 1.0)
		var ink: int = [[BLUE, BLUE, BLUE, PURPLE, 19, 182], [SLATE, SLATE, SLATE, SLATE, 148, 148],
			[50, 50, 50, SLATE, 26, 85]][tier][int(t * 5.99)]
		var edge: int = [[145, 145, PURPLE, PLUM, PLUM, PEACH], [BLUE, BLUE, BLUE, PURPLE, 182, PEACH],
			[SLATE, SLATE, BLUE, BLUE, 148, 182]][tier][int(t * 5.99)]
		var b := kit.at("background", x, foot)
		b.step = 4
		var w := random.randi_range(70, 170)
		var h: int = [150, 96, 50][tier] + random.randi_range(0, [170, 120, 60][tier])
		# Tiers overlap at the foot so no sky shows through below a roofline.
		b.box(-20, -[60, 40, 26][tier], w + 80, [130, 120, 420][tier], ink)
		_works(b, random.randi() % 7, w, h, ink, edge, random)
		if tier > 0:
			for i: int in random.randi_range(1, 5):
				b.box(random.randi_range(4, w - 6), -random.randi_range(8, [0, 60, 34][tier]), 3, 5, GOLD if random.randf() < 0.7 else PEACH)
		x += (w + random.randi_range(-10, 50)) / kit.factor("background")


static func _works(b: Kit.Brush, kind: int, w: int, h: int, ink: int, edge: int, random: RandomNumberGenerator) -> void:
	match kind:
		0, 1: # cooling tower, lit along its eastern flank
			for y: int in range(0, h, 4):
				var u := float(y) / h
				var half := int(w * 0.44 * (0.64 + 0.36 * pow(absf(u - 0.34) / 0.66, 1.7)))
				b.box(w / 2 - half, y - h, half * 2, 4, ink)
				b.box(w / 2 + half - maxi(4, half / 5), y - h, maxi(4, half / 5), 4, edge)
			b.box(w / 2 - int(w * 0.31), -h - 4, int(w * 0.62), 5, edge)
		2: # stacks
			for k: int in 3:
				var top := h + 30 - k * 34
				b.box(k * w / 3 + 6, -top, 13, top, ink)
				b.box(k * w / 3 + 16, -top, 3, top, edge)
				b.box(k * w / 3 + 3, -top - 3, 19, 5, edge)
		3: # gasholder
			b.box(0, -h * 2 / 3, w, h * 2 / 3, ink)
			for k: int in 5: b.box(k * (w - 4) / 4, -h, 4, h, ink)
			for k: int in 3: b.box(0, -h + k * h / 6, w, 3, edge if k == 0 else ink)
		4: # boiler house with a saw roof
			b.box(0, -h / 2, w, h / 2, ink)
			for k: int in 4:
				b.poly([Vector2(k * w / 4, -h / 2), Vector2((k + 1) * w / 4, -h / 2), Vector2((k + 1) * w / 4, -h / 2 - 34)], ink)
				b.box((k + 1) * w / 4 - 3, -h / 2 - 32, 3, 32, edge)
		5: # dome
			b.box(0, -h / 3, w, h / 3, ink)
			b.arc(w / 2, -h / 3, w / 2, w / 2, 0, edge, -1.0, 0.0)
			b.arc(w / 2 - 6, -h / 3 + 2, w / 2 - 4, w / 2 - 2, 0, ink, -1.0, 0.0)
			b.box(w / 2 - 3, -h / 3 - w / 2 - 24, 5, 26, ink)
		_: # stepped block with a mast
			b.box(0, -h / 2, w, h / 2, ink)
			b.box(w / 6, -h * 3 / 4, w * 2 / 3, h / 3, ink)
			b.box(w / 3, -h, w / 3, h / 2, ink)
			b.box(w * 2 / 3 - 4, -h, 4, h / 4, edge)
			b.box(w / 2, -h - 40, 3, 42, ink)
