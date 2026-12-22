extends RefCounted
## The Cut. A quarry the city keeps digging because nobody told it to stop.
## One bucket-wheel excavator chews the last cliff, its driver knits, and the
## road dives underneath. Below: a haulage tunnel, a bath, a canteen, a laundry,
## the museum's back room and a mole.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const Air = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const INK := 27
const LAMP := 79

## Rock reads [line, shade, body, light, edge], like Parts.ROLES.
const LOAM := [27, 26, 20, 188, 124]
const GREY := [27, 27, 50, 140, 134]
const DIM := [27, 27, 26, 20, 188]
const DUSK := [27, 27, 50, 50, 140]
const GLOW := [20, 189, 147]


static func furnish(kit: Kit) -> void:
	var from := {}
	for id: String in Kit.PLANES: from[id] = kit.rows[id].size()
	for step: Callable in [_far, _middle, _upper, _ropeway, _walls, _under, _tunnel, _face, _fossil, _excavator, _ground, _buried, _loose]: step.call(kit)
	for id: String in Kit.PLANES: _tidy(kit, id, from[id])


## A cup of tea that is, after sixty million years, still hot.
static func air() -> Array:
	var tea := Air.make_effect("vent_steam", "scripted", Rect2i(1708, 508, 22, 42), 7, "cut_tea")
	tea.count = 5
	tea.speed = 7.0
	return [tea]


static func toys() -> Array:
	return []


# --- Levels -----------------------------------------------------------------

## Surface of the upper road, as authored in workbench_kettle.gd.
static func high(x: int) -> int:
	if x < 1060: return 560
	if x < 1700: return 562 + (x - 1060) / 8 * 2
	if x < 1960: return 720
	return 718 - mini(49, (x - 1960) / 10) * 2


## Surface of the tunnel and low road.
static func low(x: int) -> int:
	if x < 1700: return 702 + maxi(0, x - 1060) / 8 * 2
	if x < 1760: return 880
	return 878 - mini(49, (x - 1760) / 8) * 2


# --- Small drawing helpers --------------------------------------------------

static func _person(b: Kit.Brush, x: int, foot: int, coat := 53, arm := 0, hat := 2) -> void:
	b.box(x, foot - 5, 2, 5, INK)
	b.box(x + 3, foot - 5, 2, 5, INK)
	b.box(x, foot - 11, 5, 6, coat)
	b.box(x + 1, foot - 14, 3, 3, 87)
	b.box(x, foot - 16, 5, 2, hat)
	if arm: b.box(x + (5 if arm > 0 else -4), foot - 11, 4, 2, coat)


## Octagon wheel in three boxes a tone. Cheap enough for whole tracks.
static func _roller(b: Kit.Brush, x: int, y: int, r: int, rim: int, face: int) -> void:
	for t: Array in [[r, rim], [r - 2, face]]:
		var k: int = t[0]
		var c := maxi(1, k * 2 / 5)
		b.box(x - k, y - k + c, k * 2, (k - c) * 2, t[1])
		b.box(x - k + c, y - k, (k - c) * 2, k * 2, t[1])


## A blasted face in a few big slabs, not a wall of bricks. Each one has a lit
## left plane, a slanted shadow on the right, drill marks and one ledge.
## `floor` is a depth, or a Callable giving one for each slab.
static func _bluff(b: Kit.Brush, x0: int, x1: int, top: int, floor: Variant, t: Array, seed: int, small := 110, big := 200) -> void:
	var random := Parts.rng(seed)
	var x := x0
	var was := b.step
	while x < x1:
		var w := random.randi_range(small, big)
		if x1 - x - w < small * 2 / 3: w = x1 - x
		var y := top + random.randi_range(-5, 5)
		var h: int = (floor.call(x + w) if floor is Callable else floor) - y
		if h < 16:
			x += w
			continue
		b.step = 12 if h > 90 else 7
		b.box(x, y, w, h, t[2])
		var knee := random.randf_range(0.4, 0.62)
		if t[3] != t[2]: b.poly([Vector2(x, y), Vector2(x + w * 0.5, y), Vector2(x + w * 0.34, y + h * knee), Vector2(x + w * 0.1, y + h * 0.84), Vector2(x, y + h * 0.7)], t[3])
		b.poly([Vector2(x + w * 0.95, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x + w * 0.78, y + h), Vector2(x + w * 0.88, y + h * knee)], t[1])
		# Drill marks: this rock was asked to leave in a straight line.
		if t[3] == 188:
			for k: int in w / 40: b.box(x + 9 + k * 16, y + 7, 1, int(h * random.randf_range(0.2, 0.42)), t[2])
		var ly := y + int(h * knee)
		var lx := x + int(w * random.randf_range(0.3, 0.45))
		var lw := int(w * random.randf_range(0.2, 0.36))
		b.box(lx, ly, lw, 5, t[3])
		b.box(lx, ly, lw * 2 / 3, 1, t[4])
		b.box(lx + 3, ly + 5, lw - 3, 5, t[1])
		b.box(x, y, w - 3, 3, t[4])
		b.box(x + w - 2, y + 3, 2, h - 3, t[0])
		x += w
	b.step = was


## Lamplight on a wall: three hard-edged pools kept inside `area`.
static func _pool(b: Kit.Brush, area: Rect2i, x: int, y: int, rx: int, ry: int, inks := GLOW, tall := 6) -> void:
	for i: int in inks.size():
		var u := 1.0 - float(i) / inks.size()
		var h := int(ry * u)
		for row: int in range(-h, h, tall):
			var v := (row + tall * 0.5) / float(h)
			if absf(v) >= 1.0: continue
			var half := int(rx * u * sqrt(1.0 - v * v))
			var piece := Rect2i(x - half, y + row, half * 2, tall).intersection(area)
			if piece.has_area(): b.box(piece.position.x, piece.position.y, piece.size.x, piece.size.y, inks[i])


static func _lamp(b: Kit.Brush, x: int, y: int, drop: int) -> void:
	b.box(x, y - drop, 1, drop, INK)
	b.box(x - 4, y, 9, 2, INK)
	b.box(x - 2, y + 2, 5, 3, LAMP)


## One bed of rock crossing a cliff, broken into slipped lengths.
static func _seam(b: Kit.Brush, x0: int, x1: int, y: int, thick: int, ink: int, seed: int) -> void:
	var random := Parts.rng(seed)
	var x := x0
	while x < x1:
		var w := mini(random.randi_range(24, 74), x1 - x)
		b.box(x, y + random.randi_range(-3, 3), w, thick + random.randi_range(-1, 2), ink)
		x += w


## A timbered hole in the rock with somebody at home.
static func _gallery(b: Kit.Brush, x: int, foot: int, w: int, h: int, kind: int) -> void:
	b.box(x, foot - h, w, h, 26)
	_pool(b, Rect2i(x, foot - h + 4, w, h - 4), x + w / 2, foot - h + 12, w * 6 / 10, h, GLOW, 6)
	b.box(x, foot - h, w, 4, INK)
	_lamp(b, x + w / 2, foot - h + 8, 6)
	match kind:
		0: # tub of ore on rails
			b.box(x, foot - 2, w, 2, 117)
			b.box(x + 9, foot - 15, 22, 10, INK)
			b.box(x + 10, foot - 14, 20, 8, 186)
			b.box(x + 10, foot - 14, 20, 2, 53)
			b.box(x + 12, foot - 18, 15, 4, 134)
			for k: int in [11, 23]: b.box(x + k, foot - 6, 5, 4, 113)
			_person(b, x + 37, foot - 2, 63, -1)
		1: # bunks, one occupied
			for level: int in 2:
				b.box(x + 8, foot - 7 - level * 15, 30, 3, 91)
				b.box(x + 9, foot - 11 - level * 15, 28, 4, [182, 146][level])
			b.box(x + 9, foot - 13, 6, 3, 107)
			b.box(x + 10, foot - 14, 4, 3, 87)
			b.box(x + 7, foot - 28, 2, 28, 84)
		2: # table and two hands of cards
			b.box(x + 16, foot - 9, 22, 2, 87)
			b.box(x + 26, foot - 7, 2, 7, 84)
			_person(b, x + 8, foot, 148, 1)
			_person(b, x + 41, foot, 54, -1)
			b.box(x + 22, foot - 12, 3, 3, 107)
		_: # stores
			Parts.stores(b, x + 6, foot, w - 12, kind)
	# Frame: posts and a lintel that carries the rock.
	for px: int in [x - 5, x + w]:
		b.box(px, foot - h, 5, h, 7)
		b.box(px, foot - h, 2, h, 91)
	b.box(x - 9, foot - h - 7, w + 18, 7, 7)
	b.box(x - 9, foot - h - 7, w + 18, 2, 87)


# --- Far and middle ---------------------------------------------------------

## Older cuts beyond this one: flat hazy tones, small cranes, late windows.
static func _far(kit: Kit) -> void:
	var b := kit.at("background", 1900, 640)
	var random := Parts.rng(5)
	Parts.silhouette(b.moved(150, -196), 0, 130, 96, 146, 145)
	Parts.silhouette(b.moved(-190, -128), 1, 150, 70, 140, 146)
	for s: Array in [[-60, 420, -200, 146, 145, 140, 100], [-330, 330, -136, 140, 146, 50, 96], [40, 480, -150, 140, 146, 50, 110]]:
		var x: int = s[0]
		var y: int = s[2] + 14
		while x < s[0] + s[1]:
			var w := random.randi_range(44, 110)
			y = clampi(y + random.randi_range(-12, 11), s[2] - 12, s[2] + 16)
			b.box(x, y, w, s[6], s[3])
			b.box(x + w * 2 / 3, y + random.randi_range(8, 20), w / 3, s[6] - 20, s[5])
			b.box(x, y, w, 2, s[4])
			if random.randf() < 0.4:
				for k: int in random.randi_range(1, 4): b.box(x + 8 + k * 8, y + 16, 3, 4, 2 if k % 3 else 125)
			x += w
	# Haul road, zigzagging up the far wall with one late truck on it.
	for z: Array in [[130, -90, 20, -136], [20, -136, 150, -196]]:
		b.line(Vector2(z[0], z[1]), Vector2(z[2], z[3]), 5, 145)
	b.box(70, -124, 14, 7, 50)
	b.box(66, -121, 4, 3, 125)


## Across the pit: three dark lifts, the stacker that carries the spoil away,
## its heap, and a truck waiting for somebody to say when.
static func _middle(kit: Kit) -> void:
	var b := kit.at("effects", 2100, 600)
	_bluff(b, 60, 640, -132, 190, DUSK, 3, 130, 220)
	# Stacker: a long belt on two trestles, dropping onto its own mountain.
	var h := b.moved(300, -132)
	h.step = 4
	h.poly([Vector2(-60, 0), Vector2(56, -74), Vector2(70, -74), Vector2(190, 0)], 50)
	h.poly([Vector2(-60, 0), Vector2(56, -74), Vector2(62, -74), Vector2(20, 0)], 26)
	h.line(Vector2(-150, -14), Vector2(64, -100), 9, INK)
	h.line(Vector2(-150, -18), Vector2(64, -104), 2, 117)
	Parts.mast(h, -116, -28, 16, 30, "dark")
	Parts.mast(h, -34, -60, 16, 62, "dark")
	h.box(58, -108, 14, 14, INK)
	h.box(62, -94, 4, 18, 26)
	for k: int in 3: h.box(-120 + k * 70, -26 - k * 28, 3, 3, LAMP)
	_bluff(b, -120, 640, -84, 190, DUSK, 4, 130, 230)
	_bluff(b, -420, 640, -30, 190, DUSK, 6, 140, 240)
	for w: Array in [[196, -60, 4], [320, -64, 3], [-54, -10, 5], [120, -6, 6], [270, 2, 3], [-250, 0, 4]]:
		for k: int in w[2]: b.box(w[0] + k * 9, w[1], 5, 7, 136 if (k * 5 + w[0]) % 3 else 2)
	# The truck, lamps on.
	var t := b.moved(-84, -86)
	t.box(0, -16, 34, 11, INK)
	t.box(2, -18, 32, 3, 85)
	t.box(-13, -14, 12, 9, 85)
	t.box(-11, -12, 6, 4, 2)
	for x: int in [-6, 14, 25]: _roller(t, x, -3, 4, INK, 50)
	t.box(-16, -7, 3, 3, LAMP)
	for i: int in 3: t.box(-34 - i * 10, -7 + i * 2, 18 + i * 3, 5 - i, [20, 26, 50][i])
	# Stairs down the pit, with a lamp at each landing.
	for i: int in 3:
		var y := -84 + i * 18
		b.line(Vector2(20 + (i % 2) * 46, y), Vector2(66 - (i % 2) * 46, y + 18), 3, 117)
		b.box(14 if i % 2 else 62, y + 18, 14, 2, 117)


## The upper lifts, set back, stepping down to the pit, with the old
## headframe on top of them.
static func _upper(kit: Kit) -> void:
	var b := kit.at("effects", 1430, 560)
	var f := b.moved(-160, 0)
	Parts.mast(f, 96, -312, 24, 140, "dark")
	f.line(Vector2(118, -300), Vector2(180, -172), 7, 50)
	f.disc(108, -314, 18, 18, 50)
	f.disc(108, -314, 14, 14, INK)
	f.disc(108, -314, 4, 4, 117)
	f.plate(60, -204, 70, 34, [27, 26, 117])
	for k: int in 3: f.box(70 + k * 18, -194, 8, 10, 2 if k == 1 else 136)
	_bluff(b, -262, 360, -172, -112, DIM, 11, 120, 190)
	_seam(b, -262, 360, -138, 4, 27, 12)
	_bluff(b, -276, 410, -116, 40, DIM, 31, 130, 210)
	_seam(b, -262, 410, -92, 3, 188, 13)
	_bluff(b, 300, 470, -40, 190, DUSK, 32, 80, 120)
	for r: Array in [[-256, 90], [60, 74], [250, 70]]: Parts.rail(b, r[0], -172, r[1])
	Parts.ladder(b, -160, -172, 58)
	_gallery(b, -92, -114, 66, 36, 0)
	_gallery(b, 196, -114, 52, 34, 2)
	_person(b, -200, -172, 53, 1)
	_person(b, 276, -172, 54)


## Everything under the road, as far back as the lamps reach. The tunnel wall
## comes first, then one wall for each landlord below the climb.
static func _walls(kit: Kit) -> void:
	for i: int in 8:
		var x := 1094 + i * 80
		var b := kit.at("scripted", x, low(x) - 33)
		b.box(-42, -58, 84, 116, 26)
		b.box(-36 + i * 23 % 40, 14, 34, 8, INK)
		_pool(b, Rect2i(-37, -50, 74, 104), 0, -26, [38, 30, 36, 28][i % 4], [46, 38, 50, 34][i % 4], GLOW, 10)
	# Pump hall: one deep brick vault with the light at the far end of it.
	var p := kit.at("scripted", 1830, 800)
	p.box(-134, -84, 268, 190, 84)
	p.step = 6
	p.arc(6, 10, 104, 74, 0, 57, -1.0, 0.0)
	p.box(-98, 10, 208, 90, 57)
	p.arc(6, 10, 92, 62, 0, 26, -1.0, 0.0)
	p.box(-86, 10, 184, 90, 26)
	p.step = 2
	_cone(p, 22, -34, 112, [20, 188], 10)
	_lamp(p, 22, -40, 14)
	# Canteen: timber and plaster, low on the left where the road comes down.
	var c := kit.at("scripted", 2052, 730)
	c.box(-86, -56, 166, 170, 26)
	c.box(-86, -56, 166, 104, 20)
	for k: int in 5: c.box(-78 + k * 34, -56, 4, 104, 84)
	c.box(-86, 13, 166, 2, 91)
	_cone(c, -40, 5, 41, [188, 189, 147], 7)
	_cone(c, 32, -12, 58, [188, 189, 147], 7)
	# Laundry: tile and tube light.
	var l := kit.at("scripted", 2216, 730)
	l.box(-74, -84, 148, 160, 63)
	l.box(-74, -84, 148, 60, 50)
	l.box(-74, 18, 148, 2, 145)
	for q: Array in [[-38, -26], [22, -38]]:
		_cone(l, q[0], q[1] + 4, 14 - q[1], [21, 145], 8)
		l.box(q[0] - 14, q[1], 28, 4, INK)
		l.box(q[0] - 11, q[1] + 3, 22, 2, Parts.LAMP_COOL)
	# Museum store: dark, two floors, a lamp only where the work is.
	var m := kit.at("scripted", 2378, 730)
	for i: int in 8: m.box(-76 + i * 19, high(2302 + i * 19) - 716, 19, 792 - high(2302 + i * 19), 26)
	_cone(m, -3, -6, 54, [20, 188], 7)
	_pool(m, Rect2i(-74, -71, 148, 47), -12, -54, 72, 30, [84, 20], 7)
	for k: int in 3: m.box(-60 + k * 52, -71, 5, 47, INK)


# --- Ropeway ----------------------------------------------------------------

## Ore goes east by bucket. Every tenth bucket goes for lunch.
static func _ropeway(kit: Kit) -> void:
	var b := kit.at("effects", 1822, 240)
	for t: Array in [[-487, 260], [460, 440]]:
		Parts.mast(b, t[0] - 13, -44, 26, t[1] + 44, "steel", 34)
		b.box(t[0] - 34, -50, 68, 7, INK)
		b.box(t[0] - 33, -49, 66, 4, 147)
		b.box(t[0] - 33, -49, 66, 1, 139)
		for k: int in [-26, 20]: _roller(b, t[0] + k, -55, 6, INK, 113)
	# Somebody has worked out that the tower top is the best seat in the city.
	var s := b.moved(-487, -50)
	_person(s, -26, 0, 148, 1, 182)
	s.line(Vector2(-19, -9), Vector2(-4, -18), 4, 2)
	s.line(Vector2(-12, -10), Vector2(-16, 0), 1, 113)
	s.line(Vector2(-12, -10), Vector2(-7, 0), 1, 113)
	# And brought a kite.
	s.line(Vector2(-24, -12), Vector2(46, -86), 1, 113)
	s.poly([Vector2(46, -112), Vector2(60, -96), Vector2(46, -78), Vector2(36, -96)], 182)
	s.box(45, -111, 2, 32, 107)
	s.box(37, -97, 22, 2, 107)
	s.box(47, -78, 1, 34, 113)
	for i: int in 4: s.box(44 - (i % 2) * 6, -74 + i * 7, 7, 3, [2, 107][i % 2])
	var span := 947.0
	var drop := func(x: float) -> int: return -54 + int(66.0 * 4.0 * (x + 487.0) / span * (1.0 - (x + 487.0) / span))
	for i: int in 79:
		var x := -487 + i * 12
		var y: int = drop.call(float(x))
		var n: int = drop.call(float(x + 12))
		b.box(x, mini(y, n), 12, 2 + absi(n - y), 113)
	for x: int in [-380, -240, 70, 218]: _bucket(b.moved(x, drop.call(float(x))), x)
	_picnic(b.moved(-90, drop.call(-90.0)))


static func _hanger(b: Kit.Brush) -> void:
	for x: int in [-9, 3]:
		b.box(x, -5, 7, 7, INK)
		b.box(x + 1, -4, 5, 5, 113)
	b.box(-8, 2, 17, 3, 147)
	b.box(-1, 4, 3, 22, 50)


static func _bucket(b: Kit.Brush, seed: int) -> void:
	_hanger(b)
	b.frame(-17, 24, 35, 14, 2, 50)
	for i: int in 4:
		b.box(-20 + i * 3, 36 + i * 6, 41 - i * 6, 6, 186)
		b.box(-20 + i * 3, 36 + i * 6, 4, 6, 53)
		b.box(14 - i * 3, 36 + i * 6, 7, 6, 85)
	b.box(-22, 34, 45, 3, 104)
	if seed % 4:
		b.box(-14, 30, 26, 4, 134)
		b.box(-8, 27, 12, 3, 134)


static func _picnic(b: Kit.Brush) -> void:
	_hanger(b)
	b.box(-1, 24, 3, 30, 50)
	b.box(-40, 58, 80, 3, 104)
	for i: int in 5: b.box(-38 + i * 3, 61 + i * 4, 76 - i * 6, 4, 186)
	for i: int in 5: b.box(-38 + i * 3, 61 + i * 4, 4, 4, 53)
	# Checked cloth over the rim, parasol, basket, bottle, cake.
	for i: int in 6: b.box(-16 + i * 6, 56, 6, 9 if i % 2 else 7, [182, 107][i % 2])
	for i: int in 6: b.box(-34 + i * 11, 20 + absi(i * 2 - 5), 11, 12 - absi(i * 2 - 5), [182, 107][i % 2])
	b.box(-34, 30, 66, 2, 85)
	_person(b, -30, 60, 63, 1, 118)
	_person(b, 24, 60, 148, -1, 107)
	b.box(-20, 44, 3, 3, 107)
	b.box(-10, 49, 12, 7, 91)
	b.box(-10, 49, 12, 2, 87)
	b.box(8, 48, 4, 8, 54)
	b.box(9, 45, 2, 3, 54)


# --- The quarry face --------------------------------------------------------

static func _face(kit: Kit) -> void:
	var b := kit.at("scripted", 1430, 560)
	var floor := func(x: int) -> int: return high(1430 + x) - 560 + (24 if x < 240 else 6)
	# An earth bench standing on one tall face of slate.
	_bluff(b, -330, 384, -104, -36, LOAM, 14, 130, 210)
	_seam(b, -330, 384, -72, 4, 186, 15)
	_bluff(b, -368, 404, -48, floor, GREY, 17, 140, 220)
	# Bite mark: the wheel has been here all week. Fresh rock, then air.
	for y: int in range(-96, 72, 8):
		var x := 442 - int(sqrt(float(maxi(0, 96 * 96 - y * y))))
		b.box(x - 8, -108 + y, 8, 8, 188 if y > 0 else 26)
		b.box(x, -108 + y, 420 - x, 8, 0)
	for r: Array in [[-320, -104, 74], [60, -104, 74], [-300, -48, 58]]: Parts.rail(b, r[0], r[1], r[2])
	Parts.ladder(b, 20, -104, 56)
	_gallery(b, -246, -50, 58, 36, 1)
	_gallery(b, 200, 40, 78, 46, 9)
	Parts.slab(b, 150, 40, 142, "wood", 8)
	Parts.rail(b, 156, 40, 36)
	# Two lamps on brackets, so the ledges are somewhere and not just geology.
	for l: Array in [[-200, 2], [352, 24]]:
		_pool(b, Rect2i(l[0] - 60, l[1] - 40, 120, 100), l[0], l[1] + 9, 34, 26, [140, 188, 147], 7)
		b.box(l[0] - 1, l[1] - 8, 10, 2, INK)
		_lamp(b, l[0], l[1] - 2, 6)


## Exhibit: one tyrant, extinct, mid-sip.
static func _fossil(kit: Kit) -> void:
	var b := kit.at("scripted", 1440, 550)
	b.box(-126, -40, 252, 96, INK)
	b.box(-122, -36, 244, 90, 20)
	_pool(b, Rect2i(-122, -36, 244, 90), 0, 14, 130, 62, [189], 7)
	_seam(b, -122, 122, -14, 3, 187, 4)
	_seam(b, -122, 122, 26, 4, 20, 5)
	b.box(-122, -36, 244, 4, 26)
	var skull := [
		"......##########..............",
		"....################..........",
		"...####################.......",
		"..#####ooo###############.....",
		"..####ooooo####oo##########...",
		"..####ooooo###oooo##########..",
		".######ooo#####oo####oo#####..",
		".###########################..",
		".##ss#####################s...",
		"###sss#ssssssssssssssssss.....",
		"##ss...#.##.##.##.##.#........",
		"##s.....#..#..#..#..#.........",
		"##s....#..#..#..#..#..........",
		"###s..##.##.##.##.##.#........",
		".#########################....",
		"..######################s.....",
		"....sssssssssssssssss.........",
	]
	b.sprite(42, -34, skull, {"#":125, "s":124, "o":84}, 2)
	# Backbone, nose to tail.
	var spine := [Vector2(42, -12), Vector2(20, -6), Vector2(-8, -12), Vector2(-42, -4), Vector2(-76, 6), Vector2(-104, 22), Vector2(-120, 20)]
	var n := 0
	for i: int in spine.size() - 1:
		var a: Vector2 = spine[i]
		var c: Vector2 = spine[i + 1]
		var count := int(a.distance_to(c) / 8.0)
		for k: int in count:
			var p := a.lerp(c, float(k) / count)
			var s := maxi(2, 7 - n / 5)
			b.box(int(p.x) - s / 2, int(p.y), s, s, 125)
			b.box(int(p.x), int(p.y) - s + 1, 2, s - 1, 124)
			n += 1
	for i: int in 7:
		var x := 26 - i * 8
		var l: int = [16, 22, 25, 25, 22, 17, 11][i]
		b.box(x, 0, 3, l / 2, 125)
		b.box(x + 2, l / 2, 3, l / 3, 125)
		b.box(x + 4, l * 5 / 6, 3, l / 4, 124)
	# Hips and legs.
	b.disc(-44, 2, 10, 7, 125)
	for leg: Array in [[Vector2(-42, 4), Vector2(-24, 20), Vector2(-40, 38), 125], [Vector2(-48, 4), Vector2(-66, 20), Vector2(-78, 38), 124]]:
		b.line(leg[0], leg[1], 6, leg[3])
		b.line(leg[1], leg[2], 4, leg[3])
		b.box(int(leg[2].x) - 3, 38, 18, 3, leg[3])
		for k: int in 3: b.box(int(leg[2].x) + 2 + k * 6, 41, 3, 2, 107)
	# The arm was always this short. The cup was always this full.
	b.line(Vector2(34, 6), Vector2(42, 18), 4, 125)
	b.line(Vector2(42, 18), Vector2(58, 14), 3, 125)
	b.box(60, 7, 18, 3, 107)
	b.box(61, 10, 16, 7, 107)
	b.box(64, 17, 10, 2, 125)
	b.box(78, 9, 5, 2, 107)
	b.box(81, 11, 2, 4, 107)
	b.box(78, 14, 4, 2, 107)
	b.box(56, 20, 26, 2, 125)
	b.box(62, 7, 14, 2, 136)
	# Walkway, two dusters and their work light.
	Parts.slab(b, -140, 50, 280, "wood", 8)
	_person(b, 96, 50, 63, -1, 118)
	b.box(88, 36, 5, 2, 91)
	b.box(85, 35, 3, 4, 139)
	b.box(-101, 45, 9, 5, 53)
	b.box(-94, 38, 5, 7, 53)
	b.box(-91, 34, 4, 4, 87)
	b.box(-92, 32, 6, 2, 2)
	b.box(-89, 41, 8, 2, 53)
	b.box(-81, 39, 3, 5, 139)
	b.box(-118, 18, 2, 32, INK)
	b.box(-122, 14, 11, 6, INK)
	b.box(-112, 15, 3, 4, LAMP)
	b.box(20, 42, 9, 8, 182)
	b.box(20, 42, 9, 2, 194)


# --- Below the road ---------------------------------------------------------

## Below the road: a sump with a pump and a bath in it, a canteen, a laundry
## and the museum's back room. Three landlords, one ceiling.
static func _under(kit: Kit) -> void:
	_pump(kit.at("scripted", 1830, 800))
	for x: int in [1962, 2136, 2296, 2454]:
		var c := kit.at("scripted", x, 730)
		var top := high(x) - 730 + 16
		c.box(-8, top, 16, 170, INK)
		c.box(-7, top, 14, 170, 50)
		c.box(-7, top, 3, 170, 117)
		c.poly([Vector2(-20, top + 8), Vector2(20, top + 8), Vector2(8, top + 26), Vector2(-8, top + 26)], 50)
		c.box(-9, top + 26, 18, 3, 117)
	_canteen(kit.at("scripted", 2052, 730))
	_laundry(kit.at("scripted", 2216, 730))
	_museum(kit.at("scripted", 2378, 730))


static func _pump(b: Kit.Brush) -> void:
	b.box(-150, 74, 300, 40, 26)
	b.box(-150, 74, 300, 2, 117)
	Parts.pipe_run(b, [Vector2(-122, 74), Vector2(-122, -56), Vector2(140, -56)], 9, "orange")
	# Flywheel, rod, copper barrel, brass cap.
	b.step = 3
	b.arc(-30, 14, 40, 40, 9, INK)
	b.arc(-30, 14, 38, 38, 6, 48)
	b.arc(-30, 14, 38, 38, 2, 104, -1.0, -0.3)
	for d: Vector2 in [Vector2(33, 0), Vector2(17, 28), Vector2(-17, 28)]: b.line(Vector2(-30, 14) - d, Vector2(-30, 14) + d, 3, 48)
	b.step = 2
	b.box(-41, 14, 22, 62, INK)
	b.box(-40, 14, 20, 60, 50)
	b.box(-40, 14, 3, 60, 117)
	_roller(b, -30, 14, 8, INK, 2)
	b.box(37, -10, 34, 84, INK)
	b.tube(38, -10, 32, 84, [85, 53, 104])
	for y: int in [-14, 18, 58]:
		b.box(34, y, 40, 6, 136)
		b.box(34, y, 40, 2, 2)
	b.box(52, -34, 4, 20, 113)
	b.line(Vector2(-14, 2), Vector2(54, -32), 5, 113)
	b.box(50, -52, 8, 20, 136)
	# The pump leaks. He has stopped minding, and bought a duck.
	b.box(-113, -36, 14, 4, 53)
	b.box(-101, -34, 6, 5, 136)
	for k: int in 6: b.box(-99 + k % 2, -26 + k * 12, 2, 7, 145)
	b.box(-116, 54, 46, 18, INK)
	b.box(-115, 55, 44, 15, 138)
	b.box(-115, 55, 44, 3, 107)
	b.box(-115, 63, 44, 1, 134)
	for x: int in [-111, -79]: b.box(x, 70, 5, 4, 136)
	b.box(-106, 44, 8, 11, 87)
	b.box(-105, 36, 6, 8, 87)
	b.box(-106, 34, 8, 3, 182)
	b.box(-98, 49, 9, 3, 87)
	for k: int in 4: b.box(-112 + k * 11, 50 + k % 2 * 2, 8, 5, 105)
	b.box(-84, 48, 7, 4, 2)
	b.box(-79, 44, 4, 5, 2)
	b.box(-75, 46, 2, 2, 135)


## The urn is as cold as the city's kettle. The queue has not been told.
static func _canteen(b: Kit.Brush) -> void:
	b.box(-84, 46, 166, 8, INK)
	Parts.slab(b, -84, 46, 166, "wood", 8)
	for x: int in [-74, -34, 6, 46]:
		b.box(x, 54, 5, 60, 84)
		b.box(x, 54, 2, 60, 7)
	b.box(-84, 72, 90, 3, 84)
	# Two pendants in tin shades.
	for p: Array in [[-40, 3], [32, -12]]:
		b.box(p[0], p[1] - 40, 1, 34, INK)
		b.poly([Vector2(p[0] - 3, p[1] - 6), Vector2(p[0] + 4, p[1] - 6), Vector2(p[0] + 10, p[1]), Vector2(p[0] - 9, p[1])], 182)
		b.box(p[0] - 5, p[1], 11, 2, LAMP)
	# Counter, urn, cook.
	_person(b, 24, 36, 107, -1, 107)
	b.box(23, 17, 7, 4, 107)
	b.box(8, 31, 66, 15, INK)
	b.box(9, 33, 64, 13, 186)
	for k: int in 4: b.box(12 + k * 16, 36, 12, 8, 85)
	b.box(5, 29, 72, 4, 87)
	b.box(5, 29, 72, 1, 125)
	b.box(41, -1, 26, 30, INK)
	b.tube(42, 0, 24, 28, [89, 53, 125])
	b.arc(54, 0, 12, 8, 0, 104, -1.0, 0.0)
	b.box(52, -11, 4, 4, 2)
	b.box(41, 8, 26, 2, 136)
	b.box(37, 18, 5, 3, 2)
	b.box(37, 21, 2, 3, 2)
	b.disc(54, 15, 5, 5, 107)
	b.box(53, 11, 1, 5, 182)
	for k: int in 3: b.box(11 + k * 7, 25, 5, 4, 107)
	# The queue, mugs out.
	for p: Array in [[-7, 53, 2], [-21, 148, 118], [-35, 63, 182]]:
		_person(b, p[0], 46, p[1], 1, p[2])
		b.box(p[0] + 9, 32, 4, 5, 107)
	# Lunch was so long ago that this one has gone home, in a sense.
	b.box(-76, 34, 28, 3, 87)
	for x: int in [-73, -53]: b.box(x, 37, 3, 9, 84)
	b.box(-68, 30, 12, 4, 54)
	b.box(-62, 27, 5, 4, 87)
	b.box(-63, 25, 6, 3, 2)
	b.box(-50, 30, 4, 4, 107)
	# Pans on hooks, in order of ambition.
	b.box(-20, -6, 40, 2, INK)
	for k: int in 4:
		var s := 4 + k * 2
		b.box(-16 + k * 10, -4, 1, 6, INK)
		_roller(b, -15 + k * 10, 4 + k, s / 2 + 2, INK, 53 if k % 2 else 113)


## Washing day. The knitter upstairs has started on socks.
static func _laundry(b: Kit.Brush) -> void:
	b.box(-76, 48, 152, 26, INK)
	b.box(-76, 48, 152, 3, 138)
	for k: int in 10: b.box(-76 + k * 16, 51, 8, 5, 134)
	b.box(-76, 56, 152, 14, 50)
	# Three machines. The middle one was given too much soap.
	for i: int in 3:
		var x := -66 + i * 32
		b.box(x, 16, 29, 32, INK)
		b.box(x + 1, 17, 27, 30, 138)
		b.box(x + 1, 17, 27, 3, 107)
		b.box(x + 24, 20, 4, 27, 134)
		_roller(b, x + 14, 35, 10, INK, 113)
		_roller(b, x + 14, 35, 7, INK, [146, 182, 54][i])
		b.box(x + 9, 33, 8, 3, [145, 107, 2][i])
		b.box(x + 4, 21, 5, 2, 182 if i == 1 else 54)
		b.box(x + 13, 21, 9, 2, 50)
	for f: Array in [[-32, 40, 9], [-26, 34, 8], [-38, 43, 6], [-20, 43, 8], [-10, 45, 5], [-28, 45, 10]]: _roller(b, f[0] + 8, f[1] + 2, f[2] / 2 + 2, 134, 105)
	# Pipes up from the main, and the line.
	b.box(-72, 7, 100, 4, 85)
	b.box(-72, 7, 100, 2, 53)
	for i: int in 3: b.box(-53 + i * 32, 10, 4, 7, 53)
	b.box(-74, -17, 148, 1, INK)
	for i: int in 5:
		var ink: int = [182, 54, 2, 148, 107][i]
		b.box(-66 + i * 15, -16, 5, 11, ink)
		b.box(-66 + i * 15, -8, 10, 4, ink)
	# One sock, to go with the scarf.
	for i: int in 9:
		b.box(30, -16 + i * 5, 17, 5, [182, 107, 2][i % 3])
		b.box(43, -16 + i * 5, 4, 5, [85, 134, 136][i % 3])
	b.box(30, 25, 33, 6, 182)
	b.box(32, 31, 33, 5, 107)
	b.box(58, 25, 8, 9, 2)
	for x: int in [31, 43]: b.box(x, -19, 3, 5, 87)
	_person(b, 66, 48, 63, -1, 118)
	b.box(50, 39, 14, 9, 91)
	b.box(50, 39, 14, 2, 87)
	b.box(52, 36, 9, 3, 107)


## They have every bone and no instructions.
static func _museum(b: Kit.Brush) -> void:
	b.box(-76, 48, 152, 24, INK)
	Parts.slab(b, -76, 48, 152, "concrete", 9)
	Parts.slab(b, -76, -24, 126, "wood", 7)
	Parts.rail(b, 4, -24, 34)
	Parts.ladder(b, 39, -34, 82)
	# The tea service the big fellow downstairs belongs to. One cup is out.
	b.box(-72, -44, 116, 3, 7)
	b.box(-72, -44, 116, 1, 87)
	for x: int in [-70, -14, 40]: b.box(x, -68, 3, 44, 84)
	b.box(-72, -68, 116, 3, 7)
	for k: int in [0, 1, 3]: _cup(b, -64 + k * 27, -58)
	b.box(-10, -46, 20, 2, 20)
	_teapot(b, -40, -26)
	for k: int in 3: b.box(4 + k * 3, -28 - k * 3, 24 - k * 6, 3, [107, 182, 107][k])
	# The plan on the wall says dinosaur.
	b.box(-70, -10, 44, 30, 84)
	b.box(-69, -9, 42, 28, 23)
	b.line(Vector2(-66, 6), Vector2(-48, 0), 2, 50)
	b.box(-50, -2, 9, 8, 50)
	b.box(-42, -5, 10, 6, 50)
	b.box(-58, 4, 2, 9, 50)
	b.box(-47, 6, 2, 7, 50)
	b.box(-32, 14, 4, 4, 182)
	# The result says otherwise.
	b.box(-36, 40, 64, 3, 87)
	for x: int in [-32, 20]: b.box(x, 43, 4, 5, 84)
	for x: int in [-20, 14]:
		b.arc(x, 28, 12, 12, 3, 125)
		b.line(Vector2(x - 9, 28), Vector2(x + 9, 28), 1, 124)
		b.box(x, 18, 1, 20, 124)
		b.box(x - 2, 26, 5, 5, 107)
	b.line(Vector2(-20, 28), Vector2(-10, 13), 3, 125)
	b.line(Vector2(-10, 14), Vector2(10, 14), 3, 125)
	b.line(Vector2(-4, 28), Vector2(9, 14), 3, 125)
	b.line(Vector2(-12, 12), Vector2(-4, 28), 3, 125)
	b.line(Vector2(8, 8), Vector2(14, 28), 3, 125)
	b.box(-16, 9, 11, 3, 107)
	b.box(3, 6, 12, 3, 107)
	b.box(13, 4, 3, 7, 107)
	b.box(-12, -17, 1, 8, INK)
	b.poly([Vector2(-15, -11), Vector2(-8, -11), Vector2(-3, -5), Vector2(-20, -5)], 54)
	b.box(-17, -5, 11, 2, LAMP)
	_person(b, 31, 48, 53, -1, 118)
	b.box(24, 36, 4, 2, 125)
	_person(b, -52, 48, 146, 1, 107)
	b.box(-43, 32, 4, 6, 23)


static func _cup(b: Kit.Brush, x: int, y: int) -> void:
	b.box(x, y, 18, 3, 107)
	b.box(x + 1, y + 3, 16, 7, 107)
	b.box(x + 13, y + 1, 4, 9, 134)
	b.box(x + 4, y + 10, 10, 2, 134)
	b.box(x + 18, y + 2, 4, 2, 107)
	b.box(x + 20, y + 4, 2, 4, 107)
	b.box(x + 18, y + 7, 3, 2, 107)
	b.box(x + 2, y + 5, 11, 1, 182)


static func _teapot(b: Kit.Brush, x: int, foot: int) -> void:
	b.disc(x, foot - 7, 13, 8, 134)
	b.disc(x - 1, foot - 8, 11, 6, 107)
	b.box(x - 4, foot - 16, 8, 2, 182)
	b.box(x - 1, foot - 18, 3, 3, 107)
	b.box(x - 12, foot - 7, 23, 1, 182)
	b.line(Vector2(x + 10, foot - 4), Vector2(x + 20, foot - 12), 3, 107)
	b.frame(x - 19, foot - 12, 8, 9, 2, 107)


## Haulage tunnel: timber sets between the lamps the drivers follow.
static func _tunnel(kit: Kit) -> void:
	for i: int in 8:
		var x := 1134 + i * 80
		var b := kit.at("scripted", x, low(x) - 33)
		b.box(-5, -50, 10, 100, 84)
		b.box(-5, -50, 3, 100, 91)
		b.box(-22, -34, 44, 7, 7)
		b.box(-22, -34, 44, 2, 87)
		b.box(7, -27, 8, 5, 84)
	_tub(kit.at("scripted", 1396, 751))
	# A canary, off duty; a cat, on it; timber for the next bay but one.
	var c := kit.at("scripted", 1256, low(1256) - 33)
	c.box(-1, -36, 1, 12, INK)
	c.frame(-6, -24, 12, 13, 1, 2)
	c.box(-1, -24, 1, 12, 136)
	c.box(-4, -17, 5, 4, 139)
	c = kit.at("scripted", 1500, low(1500) - 33)
	Parts.crate(c, -12, 28, 16, 13, "wood")
	c.box(-11, 10, 12, 5, INK)
	c.box(-13, 7, 6, 5, INK)
	c.box(-13, 5, 2, 2, INK)
	c.box(-9, 5, 2, 2, INK)
	c.box(1, 12, 3, 9, INK)
	c = kit.at("scripted", 1620, low(1620) - 33)
	for k: int in 3: c.pipe(-22 + k * 4, 25 - k * 5, 34, 5, [84, 7, 91])


## A tub that got away, and the man who is not going to mention it.
static func _tub(b: Kit.Brush) -> void:
	b.box(-20, 0, 34, 16, INK)
	b.box(-19, 1, 32, 14, 186)
	b.box(-19, 1, 32, 3, 53)
	b.box(-15, -4, 24, 5, 134)
	_roller(b, -11, 17, 5, INK, 113)
	_roller(b, 6, 19, 5, INK, 113)
	_person(b, 28, 30, 63, -1)


# --- The excavator ----------------------------------------------------------

static func _excavator(kit: Kit) -> void:
	var b := kit.at("scripted", 2150, 540)
	_floor(b)
	_carriage(b)
	_counter(b)
	# Pylon and back strut.
	b.step = 4
	Parts.mast(b, -14, -236, 30, 170, "yellow", 34)
	b.line(Vector2(12, -220), Vector2(86, -66), 7, 136)
	b.line(Vector2(9, -220), Vector2(83, -66), 3, 2)
	b.step = 4
	for s: Array in [[Vector2(-2, -232), Vector2(-186, -82)], [Vector2(-2, -222), Vector2(-120, -74)], [Vector2(4, -232), Vector2(262, -66)]]:
		b.line(s[0], s[1], 4, INK)
	b.step = 2
	b.plate(-24, -248, 50, 16, [136, 147, 2])
	for x: int in [-14, 14]: _roller(b, x, -250, 8, INK, 113)
	b.box(1, -282, 2, 26, INK)
	b.box(0, -285, 4, 4, Parts.LAMP_RED)
	_house(b)
	_wheel(b.moved(-278, -90))
	_boom(b)
	_cabin(b)


## Tracks, slew ring, deck.
static func _carriage(b: Kit.Brush) -> void:
	for x: int in [-96, 20]:
		b.box(x + 6, 58, 112, 54, INK)
		b.box(x, 66, 124, 38, INK)
		b.box(x + 8, 62, 108, 46, 50)
		b.box(x + 14, 72, 96, 26, INK)
		b.box(x + 9, 58, 105, 1, 113)
		for k: int in 6:
			b.box(x + 9 + k * 18, 59, 14, 4, 117)
			b.box(x + 9 + k * 18, 107, 14, 4, 117)
		for k: int in 4:
			_roller(b, x + 24 + k * 25, 87, 12, 117, 186)
			b.box(x + 21 + k * 25, 84, 6, 6, INK)
			b.box(x + 22 + k * 25, 85, 4, 4, 2)
	b.plate(-70, 40, 190, 22, [136, 147, 2])
	b.box(-60, 47, 60, 8, 76)
	b.box(50, 47, 60, 8, 76)
	b.box(-40, 28, 130, 12, INK)
	for k: int in 7: b.box(-34 + k * 18, 30, 10, 8, 113 if k < 3 else 117)
	Parts.slab(b, -104, 16, 260, "yellow", 12)


## Two floors: engine room below, winches and a tin roof above.
static func _house(b: Kit.Brush) -> void:
	b.box(-72, -72, 206, 88, INK)
	b.box(-70, -70, 202, 86, 186)
	b.box(-70, -70, 202, 3, 104)
	b.box(-70, -67, 202, 3, 53)
	b.box(126, -64, 6, 80, 85)
	for x: int in range(-56, 126, 14): b.box(x, -64, 2, 34, 85)
	# Engine room, open to the night.
	var room := Rect2i(-52, -30, 168, 44)
	b.box(-54, -32, 172, 46, INK)
	b.box(-52, -30, 168, 44, 26)
	for x: int in [-18, 40, 96]:
		_pool(b, room, x, -20, 34, 38, GLOW, 7)
		_lamp(b, x, -26, 4)
	for y: int in [-14, -4]: b.pipe(-52, y - 10, 168, 3, [85, 53, 104])
	b.box(-46, -6, 46, 20, INK) # dynamo
	b.box(-45, -5, 44, 18, 54)
	b.box(-45, -5, 44, 3, 145)
	b.box(-45, 6, 44, 7, 63)
	for k: int in 4: b.box(-40 + k * 10, -2, 3, 12, 63)
	_roller(b, 24, -2, 16, INK, 48) # flywheel and belt
	_roller(b, 24, -2, 8, INK, 113)
	_roller(b, 62, 4, 9, INK, 113)
	b.box(24, -17, 38, 2, INK)
	b.box(24, 12, 38, 2, INK)
	b.box(86, -10, 24, 24, INK)
	b.box(87, -9, 22, 22, 117)
	b.box(87, -9, 22, 2, 113)
	b.box(91, -5, 5, 4, 2)
	b.box(99, -5, 5, 4, 182)
	_person(b, 76, 14, 63, 1, 118)
	# Louvres, windows, roof clutter.
	for x: int in [-44, 2]:
		b.box(x, -60, 34, 20, INK)
		for k: int in 4: b.box(x + 2, -58 + k * 5, 30, 2, 53)
	for x: int in [52, 76, 100]:
		b.box(x, -59, 18, 18, INK)
		b.box(x + 1, -58, 16, 16, 2)
		b.box(x + 1, -58, 16, 5, 125)
		b.box(x + 8, -58, 2, 16, 84)
	b.box(-76, -76, 214, 5, 50)
	b.box(-76, -76, 214, 1, 113)
	Parts.rail(b, -70, -76, 48)
	for x: int in [104, 118]:
		b.box(x, -104, 9, 28, INK)
		b.box(x + 1, -103, 3, 27, 117)
		b.box(x - 2, -107, 13, 4, 186)


## Nine big scoops round a deep drum, chewing upward.
static func _wheel(b: Kit.Brush) -> void:
	b.step = 5
	for i: int in 9:
		var a := i * TAU / 9.0 + 0.1
		var out := Vector2(cos(a), sin(a))
		var on := out.orthogonal()
		var p := out * 76.0
		# Deep heel, open mouth, steel lip.
		b.poly([p - on * 24, p + on * 14, p + on * 21 + out * 31, p - on * 13 + out * 35], INK)
		b.poly([p - on * 18, p + on * 11, p + on * 17 + out * 26, p - on * 10 + out * 30], 186 if out.y > 0.1 else 53)
		b.line(p + on * 20 + out * 27, p - on * 12 + out * 32, 5, 113 if out.y < 0.5 else 117)
	b.step = 4
	b.arc(0, 0, 86, 86, 19, 84)
	b.arc(0, 0, 83, 83, 13, 147)
	b.arc(0, 0, 83, 83, 4, 139, -1.0, -0.2)
	b.arc(0, 0, 83, 83, 5, 136, 0.4, 1.0)
	b.step = 4
	for i: int in 4:
		var d := Vector2.from_angle(i * PI / 4.0 + 0.2) * 69.0
		b.line(-d, d, 8, 147)
	b.step = 3
	b.disc(0, 0, 30, 30, 84)
	b.disc(0, 0, 27, 27, 147)
	b.disc(-2, -3, 22, 22, 2)
	b.step = 2


## Box boom with a belt on its back and a man with an oil can.
static func _boom(b: Kit.Brush) -> void:
	b.step = 3
	var a := Vector2(-284, -92)
	var c := Vector2(-66, -40)
	b.poly([a + Vector2(0, -9), c + Vector2(0, -22), c + Vector2(0, 26), a + Vector2(0, 11)], 84)
	for i: int in 6:
		var u := (i + 0.7) / 7.0
		var v := (i + 1.7) / 7.0
		var top := a.lerp(c, u if i % 2 else v) + Vector2(0, -8 - 12 * u)
		var foot := a.lerp(c, v if i % 2 else u) + Vector2(0, 9 + 12 * v)
		b.line(top, foot, 4, 136)
	b.line(a + Vector2(0, -9), c + Vector2(0, -22), 7, 147)
	b.line(a + Vector2(0, -12), c + Vector2(0, -25), 3, 139)
	b.line(a + Vector2(0, 10), c + Vector2(0, 24), 7, 147)
	b.step = 2
	for i: int in 5: b.box(-226 + i * 27, -97 + i * 6, 15, 8, [134, 187, 117][i % 3])
	b.disc(-278, -90, 14, 14, INK)
	b.disc(-279, -91, 11, 11, 113)
	b.disc(-278, -90, 5, 5, 50)
	_person(b, -96, -70, 63, -1)


## Long tail, heavy end.
static func _counter(b: Kit.Brush) -> void:
	b.step = 3
	b.truss(120, -66, 176, 30, 30, 147, 136, 5)
	b.step = 2
	b.box(120, -66, 176, 1, 139)
	Parts.rail(b, 136, -66, 96)
	b.box(224, -40, 74, 66, INK)
	b.box(225, -39, 72, 64, 31)
	b.box(225, -39, 72, 2, 138)
	b.box(225, -39, 3, 64, 58)
	b.box(290, -37, 7, 62, 50)
	for y: int in [-14, 6]:
		b.box(225, y, 72, 1, INK)
		b.box(225, y + 1, 66, 1, 58)
	b.box(228, -30, 62, 9, 76)
	b.box(220, -46, 82, 7, 147)
	b.box(220, -46, 82, 2, 139)
	b.plate(236, -92, 40, 26, [85, 186, 53])
	b.box(244, -86, 11, 10, 2)
	b.box(244, -86, 11, 3, 125)


## The driver, the armchair, and forty feet of scarf.
static func _cabin(b: Kit.Brush) -> void:
	b.poly([Vector2(-104, 26), Vector2(-64, 26), Vector2(-64, 48)], 136)
	b.box(-142, -32, 74, 62, INK)
	b.box(-140, -30, 70, 58, 147)
	b.box(-140, -30, 70, 3, 139)
	b.box(-74, -27, 4, 55, 136)
	b.box(-146, -36, 80, 5, 50)
	b.box(-146, -36, 80, 1, 113)
	b.box(-137, -24, 58, 42, INK)
	b.box(-135, -22, 54, 38, 2)
	b.box(-135, -22, 54, 12, 125)
	b.box(-108, -22, 2, 38, 84)
	b.box(-122, -22, 1, 5, INK)
	b.box(-125, -18, 7, 3, LAMP)
	# Armchair, driver, needles.
	b.box(-101, -6, 15, 20, 85)
	b.box(-101, 5, 18, 9, 148)
	b.box(-101, -6, 13, 3, 182)
	b.box(-111, 5, 14, 4, INK)
	b.box(-111, 8, 3, 8, INK)
	b.box(-104, -4, 9, 10, 63)
	b.box(-105, -11, 7, 7, 87)
	b.box(-105, -14, 8, 4, 107)
	b.box(-113, 0, 10, 3, 63)
	b.line(Vector2(-118, -6), Vector2(-110, 2), 1, 113)
	b.line(Vector2(-108, -6), Vector2(-114, 2), 1, 113)
	# It started as a scarf.
	b.box(-134, 2, 22, 5, 182)
	for i: int in 13:
		var sway := int(sin(i * 0.55) * 3.0)
		b.box(-143 + sway, 2 + i * 7, 10, 7, [182, 107, 2][i % 3])
		b.box(-135 + sway, 2 + i * 7, 2, 7, [85, 134, 136][i % 3])
	for k: int in 3: b.box(-142 + k * 4, 93, 2, 4, 107)


# --- Play: real geology -----------------------------------------------------

static func _ground(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	var random := Parts.rng(22)
	# Quiet body, then the beds, clipped to solid ground on both sides.
	for i: int in 80:
		var x := 1060 + i * 8
		p.box(x, 572 + i * 2, 8, 64, 50)
		p.box(x, 704 + i * 2, 8, 308 - i * 2, 50)
	for i: int in 50: p.box(1760 + i * 8, 888 - i * 2, 8, 124 + i * 2, 50)
	p.box(1700, 882, 60, 130, 50)
	p.box(2160, 790, 300, 222, 50)
	for bed: Array in [[612, 7, 117], [640, 22, 100], [684, 5, 31], [736, 30, 100], [778, 8, 117], [822, 5, 85], [846, 38, 100],
			[904, 10, 117], [918, 3, 31], [952, 44, 100]]:
		var x := 1060
		var drift := 0
		while x < 2460:
			var w := mini(random.randi_range(14, 40), 2460 - x)
			drift = clampi(drift + random.randi_range(-3, 3), -9, 9)
			var y0: int = bed[0] + drift + int(sin(x * 0.006) * 14.0)
			_solid(p, x, y0, w, bed[1] + random.randi_range(-2, 2), bed[2])
			x += w
	# Rims: under the road, round the tunnel, along the low road.
	for i: int in 80:
		var x := 1060 + i * 8
		var j := random.randi_range(0, 5)
		p.box(x, 572 + i * 2, 8, 3, 117)
		p.box(x, 575 + i * 2, 8, 2, 50)
		p.box(x, 632 + i * 2 - j, 8, 4 + j, 117)
		p.box(x, 634 + i * 2, 8, 2, 31)
		p.box(x, 704 + i * 2, 8, 3 + j, 117)
	for i: int in 50: p.box(1760 + i * 8, 888 - i * 2, 8, 3 + random.randi_range(0, 5), 117)
	for i: int in 30: p.box(2160 + i * 10, 790, 10, 3 + random.randi_range(0, 5), 117)
	p.box(1694, 794, 6, 66, 117)
	p.box(1698, 794, 2, 66, 113)
	_beams(p)


## Paint a bed only where ground is already solid.
static func _solid(p: Kit.Brush, x: int, y: int, w: int, h: int, ink: int) -> void:
	var spans: Array = []
	var ends := [x, x + w - 1]
	if x < 1700: spans.append([maxi(high(ends[0]), high(ends[1])) + 14, mini(high(ends[0]), high(ends[1])) + 68])
	spans.append([maxi(low(ends[0]), low(ends[1])) + 14, 1012])
	for s: Array in spans:
		var a := maxi(y, s[0])
		var c := mini(y + h, s[1])
		if c > a: p.box(x, a, w, c - a, ink)


## Steel under the climb. The old posts stood in the low road, so they are
## cut back to brackets and the columns behind carry the load.
static func _beams(p: Kit.Brush) -> void:
	for x: int in [1712, 1790, 1868, 1946]: _bracket(p, x, 734, 128, 6)
	for i: int in 5: _bracket(p, 2000 + i * 96, 730 - i * 19, 60 + i * 2, 8)
	for i: int in 50:
		p.box(1960 + i * 10, 728 - i * 2, 10, 6, 50)
		p.box(1960 + i * 10, 728 - i * 2, 10, 1, 113)


static func _bracket(p: Kit.Brush, x: int, y: int, h: int, w: int) -> void:
	var stop := mini(y + h, mini(low(x), low(x + w)))
	p.box(x, y, w, stop - y, 0)
	var top := high(x) + 10
	p.box(x - 6, top, w + 12, 8, 51)
	p.box(x - 2, top + 8, w + 4, 6, 117)


# --- Play: loose ends -------------------------------------------------------

## A sand hopper on its own gantry. Solid shell, real sand, nothing leaks
## until somebody shoots it. A perch on the digger's mast for anyone who flies.
static func _loose(kit: Kit) -> void:
	var p := kit.at("play", 1600, 326)
	Parts.girder(p, -58, 0, 116, 14, "play_steel", 29)
	Parts.rail(p, 18, 0, 38, "play_yellow", 9)
	for x: int in [-20, 18]: p.box(x, 14, 2, 14, 50)
	p.box(-28, 26, 6, 34, 51)
	p.box(22, 26, 6, 34, 51)
	p.box(-28, 26, 56, 2, 118)
	p.box(-22, 26, 44, 2, 0)
	for i: int in 6:
		p.box(-28 + i * 3, 60 + i * 4, 7, 4, 51)
		p.box(21 - i * 3, 60 + i * 4, 7, 4, 51)
		p.box(-21 + i * 3, 60 + i * 4, 42 - i * 6, 4, 2)
	p.box(-22, 32, 44, 28, 2)
	for x: int in [-28, 22]:
		p.box(x, 38, 6, 3, 119)
		p.box(x, 54, 6, 3, 119)
	p.box(-13, 84, 26, 5, 119)
	p.box(-13, 84, 26, 1, 118)
	var b := kit.at("scripted", 1600, 390)
	for x: int in [-52, 42]:
		b.tube(x, -52, 9, 118, [50, 117, 113])
		b.box(x - 5, 58, 19, 8, 50)
		b.box(x - 5, 58, 19, 2, 113)
	var t := kit.at("play", 2150, 284)
	Parts.slab(t, -36, 0, 72, "play_steel", 8)
	Parts.rail(t, 8, 0, 28, "play_yellow", 9)


## The pit floor the machine stands on, down to the back of the road.
static func _floor(b: Kit.Brush) -> void:
	var random := Parts.rng(3)
	var x := -356
	while x < 156:
		var w := random.randi_range(20, 40) if x > -190 else random.randi_range(6, 12)
		var y := 111 + int(44.0 * clampf(-(x + 190) / 130.0, 0.0, 1.0)) + random.randi_range(-2, 2)
		b.box(x, y, w, maxi(8, high(2150 + x) - 542 - y), 26)
		b.box(x, y, w, 2, 124)
		b.box(x, y + 2, w, random.randi_range(4, 9), 187)
		x += w


## Things the quarry has already lost: a water main, an older digger's wheel,
## one enormous snail, and the mole who owns the only warm kettle in town.
static func _buried(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	var run := [Vector2i(1060, 976), Vector2i(1660, 976), Vector2i(1660, 996), Vector2i(2210, 996), Vector2i(2210, 862), Vector2i(2262, 862), Vector2i(2262, 796)]
	for i: int in run.size() - 1:
		var a: Vector2i = run[i].min(run[i + 1])
		var size: Vector2i = (run[i] - run[i + 1]).abs()
		p.box(maxi(1060, a.x - 5), a.y - 5, size.x + 11, size.y + 11, 85)
		if size.x: p.box(maxi(1060, a.x - 4), a.y - 3, size.x + 6, 3, 53)
		else: p.box(a.x - 3, a.y - 3, 3, size.y + 4, 53)
		for k: int in range(30, maxi(size.x, size.y) - 20, 74):
			if size.x: p.box(a.x + k, a.y - 7, 5, 15, 52)
			else: p.box(a.x - 7, a.y + k, 15, 5, 52)
	var w := p.moved(2030, 930)
	w.step = 4
	w.arc(0, 0, 60, 60, 13, 85, -1.0, 0.5)
	w.arc(0, 0, 59, 59, 4, 53, -1.0, -0.2)
	for d: Vector2 in [Vector2(46, -8), Vector2(8, -46), Vector2(-34, -32)]: w.line(Vector2.ZERO, d, 6, 85)
	for q: Array in [[-62, 20, 9, 12, 50], [-53, 25, 7, 7, 100], [36, 24, 10, 8, 50], [46, 17, 14, 15, 100]]: w.box(q[0], q[1], q[2], q[3], q[4])
	w.disc(0, 0, 14, 14, 117)
	w.disc(0, 0, 6, 6, 100)
	for q: Array in [[-74, -14], [-54, -56], [-8, -76], [44, -58], [62, -12]]:
		w.box(q[0], q[1], 16, 14, 85)
		w.box(q[0], q[1], 16, 3, 53)
	# Snail: one ribbed chamber after another, wound outwards.
	var s := p.moved(1580, 912)
	var turn := 0.8
	while turn < 16.6:
		var size := int(3.0 + turn * 0.75)
		var c := Vector2(cos(turn), sin(turn)) * (2.0 + turn * turn * 0.13 + turn * 0.4)
		var at := Vector2i(int(c.x) - size / 2, int(c.y) - size / 2)
		s.box(at.x - 1, at.y - 1, size + 2, size + 2, 100)
		s.box(at.x, at.y, size, size, 31)
		s.box(at.x, at.y, size, 2, 113)
		turn += (size + 1.0) / maxf(5.0, c.length())
	# The burrow.
	var m := p.moved(1312, 902)
	for y: int in range(-36, 28, 4):
		var half := 70 if y > 4 else int(70 * sqrt(1.0 - pow((y - 4) / 42.0, 2.0)))
		half += absi(y * 7) % 5
		m.box(-half - 4, y, half * 2 + 8, 4, 117)
		m.box(-half, y, half * 2, 4, 0)
	m.box(-74, 28, 148, 3, 113)
	m.box(-74, 31, 148, 4, 117)
	_mole(kit.at("scripted", 1312, 902))
	# A lump of amber the size of a bus, and what was having a drink there.
	var g := p.moved(2366, 916)
	for y: int in range(-40, 36, 4):
		var half := int(66 * sqrt(1.0 - pow((y + 2) / 40.0, 2.0))) + absi(y * 5) % 7 - 3
		g.box(-half - 4, y, half * 2 + 8, 4, 117)
		g.box(-half, y, half * 2, 4, 0)
	_amber(kit.at("scripted", 2366, 916))


## Same picture, fewer rectangles: join stacked rows of equal width, then
## drop whatever later rectangles cover completely.
static func _tidy(kit: Kit, plane: String, from: int) -> void:
	var all: Array = kit.rows[plane]
	var joined: Array = []
	for i: int in range(from, all.size()):
		var row: Array = all[i]
		var done := false
		for back: int in range(1, mini(3, joined.size() + 1)):
			var last: Array = joined[-back]
			if last[0] == row[0] and last[2] == row[2] and last[4] == row[4] and last[1] + last[3] == row[1]:
				# Safe only when nothing drawn in between touches the new part.
				var clear := true
				for k: int in range(1, back):
					if Rect2i(joined[-k][0], joined[-k][1], joined[-k][2], joined[-k][3]).intersects(Rect2i(row[0], row[1], row[2], row[3])): clear = false
				if clear:
					last[3] += row[3]
					done = true
				break
		if not done: joined.append(row.duplicate())
	# Front to back: a mask remembers what later rows already cover.
	var kept: Array = []
	var mask := Image.create(kit.extent.x, kit.extent.y, false, Image.FORMAT_L8)
	for i: int in range(joined.size() - 1, -1, -1):
		var row: Array = joined[i]
		var rect := Rect2i(row[0], row[1], row[2], row[3])
		if mask.get_region(rect).get_data().count(255) == rect.get_area(): continue
		kept.append(row)
		mask.fill_rect(rect, Color.WHITE)
	kept.reverse()
	kit.rows[plane] = all.slice(0, from) + kept


## The wash below a shaded lamp: three nested trapezoids, ragged at the end.
static func _cone(b: Kit.Brush, x: int, y: int, reach: int, inks := GLOW, tall := 7) -> void:
	for i: int in inks.size():
		var length := reach * (inks.size() - i) / inks.size()
		for row: int in range(0, length, tall):
			var half := int((9.0 + row * 0.62) * (1.0 - 0.17 * i))
			if length - row <= tall and i == 0: half -= 6
			b.box(x - half, y + row, half * 2, tall, inks[i])


static func _amber(b: Kit.Brush) -> void:
	b.box(-84, -56, 168, 108, 136)
	b.step = 6
	b.disc(-8, -6, 58, 36, 147)
	b.disc(-18, -12, 40, 24, 2)
	b.step = 2
	for q: Array in [[-52, 14, 4], [44, -18, 3], [36, 18, 5], [-40, -26, 3]]: b.box(q[0], q[1], q[2], q[2], 139)
	b.line(Vector2(-46, -14), Vector2(-24, -30), 2, 139)
	b = b.moved(8, 10)
	# One dragonfly, mid-remark.
	for w: Array in [[Vector2(-4, -8), Vector2(-26, -30)], [Vector2(2, -8), Vector2(-6, -34)], [Vector2(4, -8), Vector2(24, -32)], [Vector2(8, -8), Vector2(42, -22)]]:
		b.line(w[0], w[1], 6, 125)
	b.box(-40, 0, 36, 3, 84)
	for k: int in 4: b.box(-37 + k * 8, 0, 2, 3, 2)
	b.box(-6, -6, 16, 9, 84)
	b.box(-5, -5, 12, 2, 186)
	b.box(10, -6, 9, 9, 84)
	b.box(12, -5, 4, 4, 182)
	for k: int in 3: b.line(Vector2(-2 + k * 5, 3), Vector2(-6 + k * 8, 13), 2, 84)


## Home, sweet hole: stove, kettle, armchair, a good book.
static func _mole(b: Kit.Brush) -> void:
	b.box(-92, -50, 184, 76, 20)
	b.box(-92, 26, 184, 18, 84)
	_pool(b, Rect2i(-80, -44, 160, 70), 34, -8, 60, 46, [189, 147], 8)
	b.box(-30, 21, 80, 5, 182) # rug
	b.box(-30, 21, 80, 1, 194)
	b.box(-20, -10, 11, 32, 63) # chair
	b.box(-20, 8, 36, 14, 63)
	b.box(-20, -10, 11, 3, 54)
	var art := [
		"....KKKKKK......",
		"..KKggggggKK....",
		".KgggggggwKwK...",
		".KgggggggwwwKpp.",
		".Kggggggggggppp.",
		".KKggggggggKKp..",
		".rrrrrrrrrrr....",
		"KrrrggggggKK....",
		"KggggggggppKWWWW",
		"KgggggggggKKWoWW",
		"KggggggggggKWWoW",
		".KgggggggggggKK.",
		"..KKKKKKKKKKKpp.",
	]
	b.sprite(-12, -14, art, {"K":INK, "g":117, "w":107, "p":194, "r":182, "W":107, "o":146}, 2)
	b.box(46, -14, 2, 36, 84) # lamp
	b.poly([Vector2(41, -26), Vector2(53, -26), Vector2(58, -14), Vector2(36, -14)], 182)
	b.box(42, -14, 10, 2, LAMP)
	b.box(-58, 6, 22, 20, INK) # stove, with the kettle on
	b.box(-55, 11, 16, 9, 53)
	b.box(-52, 13, 10, 5, LAMP)
	b.box(-55, -40, 5, 46, INK)
	b.box(-47, -3, 11, 8, 2)
	b.box(-47, -3, 11, 2, 139)
	b.box(-43, -6, 4, 3, 136)
	b.box(-36, -1, 4, 3, 2)
