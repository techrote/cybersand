extends RefCounted
## The Cut. A quarry the city keeps digging because nobody told it to stop.
## One bucket-wheel excavator chews the last cliff, its driver knits, and the
## road dives underneath. Below: a haulage tunnel, an undercroft and a mole.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const Air = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const M = preload("res://scripts/workbench_kettle.gd")
const INK := 27
const LAMP := 79

## Rock reads [line, shade, body, light, edge], like Parts.ROLES.
const LOAM := [27, 26, 20, 187, 124]
const GREY := [27, 50, 140, 30, 134]
const DIM := [27, 27, 26, 20, 187]
const GLOW := [20, 189, 147]
const YELLOW := [84, 136, 147, 2, 139]
const RUST := [26, 85, 186, 53, 104]


static func furnish(kit: Kit) -> void:
	var from := {}
	for id: String in Kit.PLANES: from[id] = kit.rows[id].size()
	for step: Callable in [_far, _middle, _upper, _ropeway, _walls, _under, _tunnel, _face, _fossil, _excavator, _ground, _buried, _loose]:
		var was := [kit.rows.play.size(), kit.rows.scripted.size(), kit.rows.effects.size()]
		step.call(kit)
		print("WW22 cut ", step.get_method(), " ", kit.rows.play.size() - was[0], " ", kit.rows.scripted.size() - was[1], " ", kit.rows.effects.size() - was[2])
	for id: String in Kit.PLANES:
		_tidy(kit, id, from[id])
		print("WW22 cut total ", id, " ", kit.rows[id].size() - from[id])


## Dust off the working face, and a cup of tea that is still hot.
static func air() -> Array:
	var tea := Air.make_effect("vent_steam", "scripted", Rect2i(1708, 508, 22, 42), 7, "cut_tea")
	tea.count = 5
	tea.speed = 7.0
	var dust := Air.make_effect("suspended_dust", "scripted", Rect2i(1930, 330, 150, 260), 9, "cut_dust")
	dust.count = 22
	return [tea, dust]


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


## A cliff in big blocks: lit left face, stepped shade on the right, and one
## broken ledge. `floor` is a depth, or a Callable giving one for each block.
static func _crag(b: Kit.Brush, x0: int, x1: int, top: int, floor: Variant, t: Array, seed: int, small := 26, big := 64) -> void:
	var random := Parts.rng(seed)
	var x := x0
	while x < x1:
		var w := random.randi_range(small, big)
		if x1 - x - w < small: w = x1 - x
		var y := top + random.randi_range(-4, 4)
		var h: int = (floor.call(x + w) if floor is Callable else floor) - y
		if h < 16:
			x += w
			continue
		var ledge := random.randi_range(h * 3 / 10, h * 6 / 10)
		var lit := random.randi_range(w / 4, w / 2)
		var dim := random.randi_range(w / 6, w / 3)
		b.box(x, y, w, h, t[2])
		b.box(x, y + 3, lit, ledge - 6, t[3])
		b.box(x + lit, y + 3, lit / 2, ledge / 2, t[3])
		b.box(x + w - dim, y + 3 + ledge / 3, dim, h, t[1])
		b.box(x + w - dim * 2, y + ledge + 5, dim, h - ledge - 5, t[1])
		b.box(x + 2, y + h - 9, w - dim, 9, t[1])
		b.box(x + lit / 2, y + ledge, w - dim - lit / 2 - 3, 3, t[3])
		b.box(x, y, w - 2, 3, t[4])
		b.box(x + w - 1, y + 2, 1, h - 2, t[0])
		x += w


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
	_pool(b, Rect2i(x, foot - h + 4, w, h - 4), x + w / 2, foot - h + 12, w * 6 / 10, h, GLOW, 5)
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

## Older cuts beyond this one: flat hazy tones, small diggers, late windows.
static func _far(kit: Kit) -> void:
	var b := kit.at("background", 1900, 640)
	var random := Parts.rng(5)
	Parts.silhouette(b.moved(150, -196), 0, 130, 96, 146, 145)
	Parts.silhouette(b.moved(-190, -128), 1, 150, 70, 140, 146)
	for s: Array in [[-60, 420, -200, 146, 145, 140], [-330, 330, -136, 140, 146, 50], [40, 330, -150, 140, 146, 50], [-420, 820, -92, 146, 145, 140], [-460, 880, -48, 140, 146, 50]]:
		var x: int = s[0]
		var y: int = s[2] + 14
		while x < s[0] + s[1]:
			var w := random.randi_range(26, 74)
			y = clampi(y + random.randi_range(-12, 11), s[2] - 12, s[2] + 16)
			b.box(x, y, w, 200, s[3])
			b.box(x + w * 2 / 3, y + random.randi_range(8, 20), w / 3, 180, s[5])
			b.box(x, y, w, 3, s[4])
			if random.randf() < 0.4:
				for k: int in random.randi_range(1, 4): b.box(x + 8 + k * 8, y + 16, 3, 4, 2 if k % 3 else 125)
			x += w
	# Haul road, zigzagging up the far wall with one late truck on it.
	for z: Array in [[-60, -46, 130, -90], [130, -90, 20, -136], [20, -136, 150, -196]]:
		b.line(Vector2(z[0], z[1]), Vector2(z[2], z[3]), 5, 145)
	b.box(60, -128, 14, 7, 50)
	b.box(56, -125, 4, 3, 125)


## The opposite wall of the pit: three dark lifts and the night shift's windows.
static func _middle(kit: Kit) -> void:
	var b := kit.at("effects", 2100, 600)
	var dark := [27, 27, 50, 50, 117]
	for s: Array in [[150, 480, -78, 3], [-10, 640, -34, 4], [-420, 1050, 14, 5]]:
		_crag(b, s[0], s[0] + s[1], s[2], 160, dark, s[3], 40, 96)
		_seam(b, s[0], s[0] + s[1], s[2] + 24, 4, 26, s[3] + 20)
	for w: Array in [[200, -56, 3], [306, -52, 4], [30, -12, 4], [150, -8, 6], [-330, 40, 5], [-240, 36, 3], [-120, 42, 4]]:
		for k: int in w[2]: b.box(w[0] + k * 9, w[1], 5, 7, 136 if (k * 5 + w[0]) % 3 else 2)


## The upper lift, set back, with the old headframe on top of it.
static func _upper(kit: Kit) -> void:
	var b := kit.at("effects", 1430, 560)
	Parts.mast(b, 96, -312, 24, 140, "dark")
	b.line(Vector2(118, -300), Vector2(180, -172), 7, 50)
	b.disc(108, -314, 18, 18, 50)
	b.disc(108, -314, 14, 14, INK)
	b.disc(108, -314, 4, 4, 117)
	b.plate(60, -204, 70, 34, [27, 26, 117])
	for k: int in 3: b.box(70 + k * 18, -194, 8, 10, 2 if k == 1 else 136)
	_crag(b, -262, 380, -172, -112, DIM, 11, 30, 66)
	_crag(b, -276, 388, -116, 0, DIM, 31, 34, 76)
	_seam(b, -262, 380, -138, 5, 27, 12)
	_seam(b, -262, 380, -92, 3, 187, 13)
	for r: Array in [[-250, 130], [200, 90]]: Parts.rail(b, r[0], -172, r[1])
	Parts.ladder(b, -160, -172, 58)
	_gallery(b, -92, -114, 66, 36, 0)
	_gallery(b, 196, -114, 52, 34, 2)
	_person(b, -200, -172, 53, 1)
	_person(b, 236, -172, 54)


## Back walls of everything under the road, with the lamps that light them.
static func _walls(kit: Kit) -> void:
	for i: int in 8:
		var x := 1094 + i * 80
		var b := kit.at("scripted", x, low(x) - 33)
		b.box(-42, -58, 84, 116, 26)
		b.box(-36 + i * 23 % 40, 14, 34, 8, INK)
		_pool(b, Rect2i(-37, -50, 74, 104), 0, -26, 38, 46, GLOW, 7)
	# Three brick arches in the sump.
	var p := kit.at("scripted", 1830, 800)
	p.box(-150, -72, 270, 158, 84)
	for i: int in 3:
		var x := -90 + i * 78
		p.box(x - 31, -30, 62, 116, INK)
		p.box(x - 27, -40, 54, 10, INK)
		p.box(x - 17, -46, 34, 6, INK)
		p.box(x - 27, -28, 54, 114, 26)
		p.box(x - 23, -36, 46, 8, 26)
		p.box(x - 14, -42, 28, 6, 26)
		_cone(p, x, -20, 78)
		_lamp(p, x, -25, 18)
	var c := kit.at("scripted", 2220, 732)
	for i: int in 12:
		var x := -252 + i * 43
		var top := high(2220 + x) - 732 + 14
		c.box(x, top, 43, 70 - top, 26)
	_seam(c, -250, 260, 22, 5, INK, 3)
	for i: int in 4:
		var x := -178 + i * 104
		var y := high(2220 + x) - 732 + 36
		_cone(c, x, y + 5, 74 - i * 2)
		_lamp(c, x, y, 20)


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
	# Two lifts, the lower standing out from the upper in two courses.
	_crag(b, -330, 384, -104, -36, LOAM, 14, 34, 74)
	_seam(b, -330, 384, -74, 5, 186, 15)
	_seam(b, -330, 384, -60, 4, 26, 16)
	_crag(b, -368, 396, -48, func(x: int) -> int: return mini(32, floor.call(x)), GREY, 17, 38, 84)
	_crag(b, -120, 404, 26, floor, GREY, 23, 38, 84)
	_seam(b, -368, 396, -14, 4, 50, 21)
	_seam(b, 40, 400, 66, 5, 26, 19)
	# Bite mark: the wheel has been here all week. Fresh rock, then air.
	for y: int in range(-96, 72, 5):
		var x := 442 - int(sqrt(float(96 * 96 - y * y)))
		b.box(x - 8, -108 + y, 8, 5, 187 if y > 0 else 26)
		b.box(x, -108 + y, 420 - x, 5, 0)
	for r: Array in [[-320, -104, 74], [60, -104, 74], [-300, -48, 90]]: Parts.rail(b, r[0], r[1], r[2])
	Parts.ladder(b, 20, -104, 56)
	_gallery(b, -246, -50, 58, 36, 1)
	_gallery(b, 190, 30, 78, 46, 9)


## Exhibit: one tyrant, extinct, mid-sip.
static func _fossil(kit: Kit) -> void:
	var b := kit.at("scripted", 1440, 550)
	b.box(-126, -40, 252, 96, INK)
	b.box(-122, -36, 244, 90, 20)
	_pool(b, Rect2i(-122, -36, 244, 90), 0, 14, 130, 62, [189], 5)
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

## Pump hall in the sump, canteen under the climb.
static func _under(kit: Kit) -> void:
	var b := kit.at("scripted", 1830, 800)
	Parts.pipe_run(b, [Vector2(-116, 70), Vector2(-116, -56), Vector2(140, -56)], 9, "orange")
	# The pump: flywheel, rod, copper barrel, brass cap.
	b.step = 3
	b.arc(-30, 14, 38, 38, 8, INK)
	b.arc(-30, 14, 36, 36, 5, 48)
	for d: Vector2 in [Vector2(33, 0), Vector2(17, 28), Vector2(-17, 28)]: b.line(Vector2(-30, 14) - d, Vector2(-30, 14) + d, 3, 48)
	b.step = 2
	b.box(-40, 14, 20, 60, 50)
	b.box(-40, 14, 3, 60, 117)
	_roller(b, -30, 14, 8, INK, 2)
	b.tube(38, -10, 32, 70, [85, 53, 104])
	for y: int in [-14, 18]:
		b.box(34, y, 40, 6, 136)
		b.box(34, y, 40, 2, 2)
	b.box(52, -34, 4, 20, 113)
	b.line(Vector2(-14, 2), Vector2(54, -32), 5, 113)
	b.box(50, -52, 8, 20, 136)
	_person(b, -80, 66, 63, 1, 118)
	b.box(-66, 50, 4, 5, 139)
	# Columns carry the high road down through the canteen.
	b = kit.at("scripted", 2220, 732)
	for i: int in 5:
		var x := -236 + i * 104
		var top := high(2220 + x) - 732 + 4
		b.box(x, top, 12, 150, 50)
		b.box(x, top, 3, 150, 117)
		b.box(x + 11, top, 2, 150, INK)
		b.line(Vector2(x + 12, top + 34), Vector2(x + 34, top + 6), 5, 50)
	Parts.stores(b, -214, 60, 60, 6, ["wood", "yellow"])
	for p: Array in [[-102, 148, 0], [-82, 63, 1], [-52, 53, -1]]: _person(b, p[0], 42, p[1], p[2])
	b.box(-110, 32, 74, 3, 87)
	for x: int in [-104, -44]: b.box(x, 35, 3, 14, 84)
	b.box(-68, 20, 10, 12, 2)
	b.box(-68, 20, 10, 2, 139)
	b.box(-58, 23, 4, 2, 2)
	# Washing day: mostly socks, one of them unfinished.
	b.box(-20, 2, 90, 1, 113)
	for i: int in 6:
		var ink: int = [182, 54, 2, 148, 107, 53][i]
		b.box(-13 + i * 14, 3, 5, 10, ink)
		b.box(-13 + i * 14, 10, 9, 4, ink)
	Parts.stores(b, 88, 48, 76, 12, ["wood", "white"])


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
	b.step = 5
	for s: Array in [[Vector2(-2, -232), Vector2(-186, -82)], [Vector2(-2, -222), Vector2(-120, -74)], [Vector2(4, -232), Vector2(262, -66)]]:
		b.line(s[0], s[1], 4, 117)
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
		for k: int in 9:
			b.box(x + 9 + k * 12, 59, 9, 4, 117)
			b.box(x + 9 + k * 12, 107, 9, 4, 117)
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
		_pool(b, room, x, -20, 34, 38, GLOW, 5)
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
	b.step = 3
	for i: int in 9:
		var a := i * TAU / 9.0 + 0.1
		var out := Vector2(cos(a), sin(a))
		var on := out.orthogonal()
		var p := out * 76.0
		# Deep heel, open mouth, steel lip.
		b.poly([p - on * 24, p + on * 14, p + on * 21 + out * 31, p - on * 13 + out * 35], INK)
		b.poly([p - on * 18, p + on * 11, p + on * 17 + out * 26, p - on * 10 + out * 30], 186 if out.y > 0.1 else 53)
		b.line(p + on * 20 + out * 27, p - on * 12 + out * 32, 5, 113 if out.y < 0.5 else 117)
	b.arc(0, 0, 86, 86, 19, 84)
	b.arc(0, 0, 83, 83, 13, 147)
	b.arc(0, 0, 83, 83, 4, 139, -1.0, -0.2)
	b.arc(0, 0, 83, 83, 5, 136, 0.4, 1.0)
	b.step = 4
	for i: int in 4:
		var d := Vector2.from_angle(i * PI / 4.0 + 0.2) * 69.0
		b.line(-d, d, 8, 147)
		b.line(-d + Vector2(0, 4), d + Vector2(0, 4), 3, 136)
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
		var w := random.randi_range(10, 34) if x > -190 else random.randi_range(6, 12)
		var y := 111 + int(44.0 * clampf(-(x + 190) / 130.0, 0.0, 1.0)) + random.randi_range(-2, 2)
		b.box(x, y, w, maxi(8, high(2150 + x + w) - 540 + 10 - y), 26)
		b.box(x, y, w, 2, 124)
		b.box(x, y + 2, w, random.randi_range(4, 9), 187)
		x += w


## Things the quarry has already lost: a water main, an older digger's wheel,
## one enormous snail, and the mole who owns the only warm kettle in town.
static func _buried(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	var run := [Vector2i(1060, 976), Vector2i(1660, 976), Vector2i(1660, 996), Vector2i(2210, 996), Vector2i(2210, 862), Vector2i(2390, 862), Vector2i(2390, 796)]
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


## Same picture, fewer rectangles: join stacked rows of equal width, then
## drop whatever a later rectangle covers completely.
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
	var kept: Array = []
	var covers: Array[Rect2i] = []
	for i: int in range(joined.size() - 1, -1, -1):
		var row: Array = joined[i]
		var rect := Rect2i(row[0], row[1], row[2], row[3])
		var hidden := false
		for cover: Rect2i in covers:
			if cover.encloses(rect):
				hidden = true
				break
		if hidden: continue
		kept.append(row)
		if rect.get_area() >= 160: covers.append(rect)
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


## Home, sweet hole: stove, kettle, armchair, a good book.
static func _mole(b: Kit.Brush) -> void:
	b.box(-92, -50, 184, 76, 20)
	b.box(-92, 26, 184, 18, 84)
	_pool(b, Rect2i(-80, -44, 160, 70), 34, -8, 60, 46, [189, 147], 6)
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
