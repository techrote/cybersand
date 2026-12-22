extends RefCounted
## Dawn Quay. The end of the line: one great cup, one grand cafe, one sunrise.
## A cow of an airship has come in with the milk, the biscuits are arriving by
## sea, and the whole town is queueing with a cup in its hand.
##
## Everything here is placed as seen from EYE, the lowest view on the last
## screen, so the sun, the cup and the terrace compose there exactly.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const Air = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const Kettle = preload("res://scripts/depth/workbench_kettle_kettle.gd")
const EYE := Vector2(7774, 788)
const SUN := Vector2i(7846, 716)
const HORIZON := 800
const DECK := 896
const CUP := 7666
const DARK := 27
## Openings in the sea wall: [left, width].
const ARCHES := [[7418, 94], [7530, 116], [7664, 116], [7798, 116], [7932, 236]]


static func furnish(kit: Kit) -> void:
	var marks := {}
	for plane: String in Kit.PLANES: marks[plane] = kit.rows[plane].size()
	_far(kit)
	var e := _seen(kit, "effects")
	_sky(e)
	_sea(e)
	_harbour(e)
	_barge(e)
	_gulls(e)
	var s := _seen(kit, "scripted")
	_crane(s)
	_cafe(s)
	_cup_inside(s)
	_spoon(s)
	_terrace(s)
	_airship(s)
	_scullery(s)
	_boats(s)
	_bakery(s)
	_solid(kit.at("play", 0, 0))
	for plane: String in Kit.PLANES: Kettle.tidy(kit, plane, marks[plane])


static func air() -> Array:
	var steam := Air.make_effect("vent_steam", "scripted", Rect2i(7866, 790, 16, 34), 5, "quay_espresso")
	steam.count = 4
	steam.speed = 7.0
	return [steam]


## A brush in map coordinates, true when the camera stands at EYE.
static func _seen(kit: Kit, plane: String) -> Kit.Brush:
	var b := kit.at(plane, EYE.x, EYE.y)
	b.origin -= Vector2i(EYE)
	return b


# --- far --------------------------------------------------------------------

## The city stops here: nothing but open sky, and one long gilded cloud.
static func _far(kit: Kit) -> void:
	Kettle.dawn(kit, 5836, 6700, 276, 560)
	var clouds: Script = load("res://scripts/depth/workbench_kettle_scenery.gd")
	clouds.cloud(kit.at("background", 7560, 214), 300, 194, 125, 156, 12)


## Glow around a sun that has just cleared the water.
static func _sky(b: Kit.Brush) -> void:
	for y: int in range(-264, HORIZON - SUN.y, 4):
		var row := absi(y / 4)
		var over := 1.0 + (0.03 if row % 2 == 0 else 0.0) + (0.025 if row % 4 == 0 else 0.0)
		var spans: Array = []
		for ring: Array in [[474, 252, 194], [366, 188, 125]]:
			var u := (y + 2) / float(ring[1] * over)
			if absf(u) < 1.0: spans.append([int(ring[0] * over * sqrt(1.0 - u * u)), ring[2]])
		for i: int in spans.size():
			var half: int = spans[i][0]
			b.box(SUN.x - half, SUN.y + y, half * 2, 4, spans[i][1])
	b.step = 4
	b.disc(SUN.x, SUN.y, 128, 128, 194)
	b.disc(SUN.x, SUN.y, 122, 122, 157)
	b.disc(SUN.x, SUN.y, 108, 108, 159)
	b.step = 2


## Rose water in long flat bands, with the sun's road broken across it.
static func _sea(b: Kit.Brush) -> void:
	var random := Parts.rng(61)
	var bands := [[HORIZON, 6, 194], [806, 12, 148], [818, 22, 19], [840, 60, 156], [900, 46, 148], [946, 66, 133]]
	for band: Array in bands: b.box(7352, band[0], 960, band[1], band[2])
	for i: int in range(1, bands.size()):
		# Broken rows either side of each change of tone.
		for k: int in 9:
			var x := 7352 + k * 104 + random.randi_range(0, 60)
			b.box(x, bands[i][0], random.randi_range(24, 70), 3, bands[i - 1][2])
			b.box(x + 50, bands[i][0] - 4, random.randi_range(20, 50), 3, bands[i][2])
	var y := HORIZON + 2
	while y < 1000:
		var depth := (y - HORIZON) / 200.0
		var wide := 124 - int(60 * sin(minf(1.0, depth * 2.4) * PI * 0.5)) + int(depth * 60)
		for k: int in 3:
			var x := SUN.x + random.randi_range(-wide, wide)
			var w := random.randi_range(10, 34) + int(depth * 20)
			b.box(x - w / 2, y, w, 3, [125, 159, 194][k] if y < 900 else [194, 182, 194][k])
		b.box(SUN.x - wide / 3 + random.randi_range(-8, 8), y, wide * 2 / 3, 3, 159 if y < 900 else 194)
		y += 6 + int(depth * 8)


## Where the city meets the sea: a mole, two sleepy cranes, small sails.
static func _harbour(b: Kit.Brush) -> void:
	b.step = 4
	b.poly([Vector2(7340, 690), Vector2(7392, 690), Vector2(7404, 724), Vector2(7452, 732), Vector2(7470, 768), Vector2(7540, 780), Vector2(7580, 804), Vector2(7340, 804)], 182)
	for s: Array in [[7346, 2, 70, 120], [7430, 4, 60, 76]]: Parts.silhouette(b.moved(s[0], 800), s[1], s[2], s[3], 148, 182)
	b.step = 2
	b.box(7340, 792, 262, 14, 148)
	b.box(7340, 792, 262, 2, 194)
	for i: int in 6: b.box(7352 + i * 42, 806, 8, 12, 148)
	# Little teacups under sail.
	for s: Array in [[7566, 822, 1.0]]:
		var k: float = s[2]
		var o := b.moved(s[0], s[1])
		o.poly([Vector2(-12 * k, -6 * k), Vector2(12 * k, -6 * k), Vector2(7 * k, 5 * k), Vector2(-7 * k, 5 * k)], 148)
		o.box(-1, int(-36 * k), 2, int(32 * k), 148)
		o.poly([Vector2(2, -36 * k), Vector2(18 * k, -10 * k), Vector2(2, -10 * k)], 182)
		o.poly([Vector2(-3, -30 * k), Vector2(-3, -10 * k), Vector2(-13 * k, -10 * k)], 156)


## One biscuit, big as a bus: two bakes and a filling.
static func _biscuit(b: Kit.Brush, x: int, y: int, w: int, dark: bool) -> void:
	var t := [84, 85, 186] if dark else [136, 194, 125]
	b.box(x, y, w, 22, 84)
	b.box(x + 1, y + 1, w - 2, 7, t[1])
	b.box(x + 1, y + 1, w - 2, 2, t[2])
	b.box(x + 3, y + 8, w - 6, 5, 156 if dark else 107)
	b.box(x + 1, y + 13, w - 2, 8, t[1])
	b.box(x + 1, y + 18, w - 2, 3, t[0])
	for i: int in range(8, w - 8, 12): b.box(x + i, y + 4, 3, 2, t[0])


## The biscuit barge, bows on to the terrace.
static func _barge(b: Kit.Brush) -> void:
	b.poly([Vector2(7886, 800), Vector2(7924, 812), Vector2(8260, 812), Vector2(8260, 866), Vector2(7940, 866), Vector2(7914, 846)], 84)
	b.poly([Vector2(7891, 804), Vector2(7924, 815), Vector2(8260, 815), Vector2(8260, 852), Vector2(7928, 852), Vector2(7915, 840)], 186)
	b.poly([Vector2(7891, 804), Vector2(7924, 815), Vector2(8260, 815), Vector2(8260, 820), Vector2(7922, 820), Vector2(7897, 811)], 125)
	b.box(7932, 846, 328, 3, 194)
	b.box(7938, 856, 322, 8, 148)
	for i: int in 12:
		b.disc(7950 + i * 24, 833, 5, 5, 84)
		b.box(7948 + i * 24, 831, 4, 4, 157 if i % 3 != 1 else 85)
	b.line(Vector2(7904, 824), Vector2(7910, 842), 3, 84)
	b.box(7904, 840, 12, 4, 84)
	# Foam at the waterline, and its shadow on the pink.
	for i: int in 9: b.box(7930 + i * 34 + (i * 7) % 11, 865 + (i % 2) * 3, 22, 2, 125)
	for i: int in 5: b.box(7950 + i * 60, 872 + (i % 3) * 3, 34, 2, 148)
	# Cargo, stacked with care and lashed with liquorice.
	for r: int in 4:
		for c: int in 5 - r: _biscuit(b, 7956 + r * 27 + c * 54, 790 - r * 22, 53, (r + c * 2) % 5 == 2)
	for x: int in [8010, 8118]: b.line(Vector2(x, 812), Vector2(x + (28 if x < 8100 else -14), 724), 3, 84)
	# The top one is a jam ring, and serves as a crow's nest.
	b.disc(8078, 704, 21, 21, 84)
	b.disc(8078, 704, 19, 19, 104)
	b.arc(8078, 704, 17, 17, 3, 125, -1.0, -0.1)
	b.disc(8078, 705, 8, 8, 182)
	# Foremast and pennant.
	b.box(7938, 728, 4, 84, 84)
	b.poly([Vector2(7936, 730), Vector2(7936, 744), Vector2(7912, 737)], 182)
	b.line(Vector2(7940, 732), Vector2(7896, 802), 1, 84)
	b.line(Vector2(7940, 732), Vector2(7984, 808), 1, 84)


static func _gulls(b: Kit.Brush) -> void:
	for g: Array in [[7592, 540, 10, 148], [7624, 522, 8, 148], [7654, 548, 6, 148], [7660, 470, 13, 107]]:
		var w: int = g[2]
		for side: int in [-1, 1]:
			b.poly([Vector2(g[0], g[1]), Vector2(g[0] + side * w * 0.6, g[1] - w * 0.6), Vector2(g[0] + side * w * 1.5, g[1] - w * 0.3), Vector2(g[0] + side * w * 0.6, g[1] - w * 0.2), Vector2(g[0], g[1] + 4)], g[3])
	# One of them has already been to the bakery.
	b.box(7652, 470, 14, 5, 107)
	b.box(7648, 470, 4, 2, 53)
	b.arc(7646, 480, 10, 8, 0, 136, -1.0, 0.0)
	b.arc(7646, 481, 5, 4, 0, 125, -1.0, 0.0)


# --- near: crane, cafe, cup -------------------------------------------------

## The spoon crane rides on the cafe roof; its counterweight is the sugar.
static func _crane(b: Kit.Brush) -> void:
	b.step = 4
	Parts.mast(b, 8092, 470, 30, 210, "yellow", 30)
	b.step = 2
	b.box(8086, 676, 42, 10, DARK)
	b.poly([Vector2(8096, 470), Vector2(8118, 470), Vector2(8110, 432), Vector2(8104, 432)], 147)
	b.box(8106, 424, 2, 10, DARK)
	b.box(8105, 421, 4, 4, Parts.LAMP_RED)
	for q: Array in [[7936, 556], [7800, 558]]: b.line(Vector2(8106, 436), Vector2(q[0], q[1]), 2, 84)
	Parts.girder(b, 7736, 558, 456, 16, "yellow", 38)
	b.box(7744, 563, 34, 7, 76)
	b.box(8008, 563, 34, 7, 76)
	Kettle.rail(b, 7876, 558, 204)
	# Driver, enjoying the best seat on the quay.
	b.box(8052, 574, 38, 34, DARK)
	b.box(8053, 575, 36, 32, 147)
	b.box(8053, 575, 36, 2, 139)
	b.box(8056, 580, 25, 18, DARK)
	b.box(8057, 581, 23, 16, 194)
	b.box(8057, 581, 23, 5, 125)
	Kettle.folk(b, 8064, 602, 63, 0, -1)
	b.box(8053, 598, 36, 9, 147)
	# Tank on the walk, where the morning's milk comes down.
	b.box(8036, 526, 34, 32, DARK)
	b.box(8037, 527, 32, 28, 195)
	b.box(8037, 527, 8, 28, 107)
	b.box(8063, 527, 6, 28, 51)
	b.box(8048, 533, 11, 9, 84)
	b.box(8040, 545, 9, 7, 84)
	b.box(8047, 520, 12, 7, 2)
	for x: int in [8039, 8062]: b.box(x, 554, 5, 5, DARK)
	# Trolley and falls.
	b.plate(7778, 550, 34, 30, [136, 147, 139])
	b.box(7784, 556, 10, 8, DARK)


## Mullioned window with somebody's breakfast behind it.
static func _pane(b: Kit.Brush, x: int, y: int, w: int, h: int, ink := 2) -> void:
	b.box(x - 2, y - 2, w + 4, h + 4, 125)
	b.box(x, y, w, h, 84)
	b.box(x + 1, y + 1, w - 2, h - 1, ink)
	b.box(x + 1, y + 1, w - 2, h / 3, 125 if ink == 2 else 2)
	b.box(x + w / 2, y, 1, h, 84)
	b.box(x - 4, y + h + 2, w + 8, 3, 125)
	b.box(x - 4, y + h + 5, w + 8, 1, 84)


static func _cafe(b: Kit.Brush) -> void:
	# Shell: three floors, west wall just catching the light off the sea.
	b.box(8056, 690, 150, 216, DARK)
	b.box(8058, 692, 148, 214, 186)
	b.box(8058, 692, 5, 214, 194)
	b.box(8063, 692, 6, 214, 103)
	for y: int in [762, 828]:
		b.box(8050, y, 156, 8, DARK)
		b.box(8050, y, 156, 5, 125)
		b.box(8050, y + 5, 156, 2, 103)
		b.box(8060, y + 8, 146, 4, 168)
	# Mansard of copper scales, a round window, two pots.
	b.poly([Vector2(8074, 640), Vector2(8206, 640), Vector2(8206, 692), Vector2(8048, 692), Vector2(8054, 676)], DARK)
	b.poly([Vector2(8076, 642), Vector2(8206, 642), Vector2(8206, 688), Vector2(8052, 688), Vector2(8058, 676)], 53)
	for y: int in [652, 664, 676]: b.box(8066, y, 140, 1, 84)
	b.poly([Vector2(8076, 642), Vector2(8082, 642), Vector2(8064, 676), Vector2(8058, 688), Vector2(8052, 688), Vector2(8058, 676)], 194)
	b.box(8044, 688, 162, 5, 125)
	b.box(8044, 693, 162, 2, 84)
	b.disc(8146, 668, 15, 15, 84)
	b.disc(8146, 668, 13, 13, 125)
	b.disc(8146, 668, 10, 10, 2)
	b.box(8145, 658, 2, 20, 84)
	b.box(8136, 667, 20, 2, 84)
	# Second floor, with somebody shaking out the tablecloth.
	_pane(b, 8080, 710, 22, 36)
	_pane(b, 8124, 710, 22, 36, 194)
	_pane(b, 8166, 710, 22, 36)
	Kettle.folk(b, 8088, 752, 182, 2)
	b.box(8078, 738, 26, 5, 107)
	b.poly([Vector2(8066, 742), Vector2(8082, 740), Vector2(8080, 768), Vector2(8070, 762)], 107)
	b.poly([Vector2(8066, 742), Vector2(8071, 741), Vector2(8074, 765), Vector2(8070, 762)], 182)
	# First floor: the tea room, one long window of heads and hats.
	b.box(8078, 780, 124, 44, 125)
	b.box(8080, 782, 122, 42, 84)
	b.box(8081, 783, 121, 41, 2)
	b.box(8081, 783, 121, 12, 125)
	for x: int in [8104, 8136, 8168]:
		b.box(x, 782, 2, 42, 84)
		b.box(x + 8, 783, 1, 7, DARK)
		b.box(x + 4, 790, 9, 3, 182)
	for g: Array in [[8084, 85, 1], [8094, 54, 2], [8112, 63, 0], [8124, 182, 3], [8148, 146, 1], [8157, 84, 2]]: Kettle.folk(b, g[0], 823, g[1], g[2])
	b.box(8080, 816, 122, 3, 107)
	b.box(8080, 819, 122, 5, 186)
	# Balcony for the serious sunrise people.
	b.box(8022, 828, 40, 4, 125)
	b.box(8022, 832, 40, 4, 84)
	b.poly([Vector2(8040, 836), Vector2(8060, 836), Vector2(8060, 852)], 84)
	Kettle.folk(b, 8030, 828, 85, 1, -1, true)
	Kettle.folk(b, 8044, 828, 54, 2, -1, true)
	Kettle.rail(b, 8022, 828, 38)
	# Ground floor: open bar under a striped awning.
	b.box(8074, 856, 132, 50, DARK)
	b.box(8076, 858, 130, 47, 189)
	b.box(8076, 858, 130, 14, 147)
	b.box(8080, 868, 60, 2, 84)
	for i: int in 7: b.box(8082 + i * 8, 863, 5, 5, [107, 182, 107, 107, 54, 107, 2][i])
	# Espresso engine: boiler, eagle, three levers, one robot who loves it.
	b.disc(8168, 876, 14, 16, 84)
	b.disc(8167, 876, 12, 14, 53)
	b.disc(8164, 872, 5, 8, 194)
	b.box(8156, 890, 26, 6, 84)
	b.arc(8168, 860, 9, 7, 0, 2, -1.0, 0.0)
	b.box(8165, 848, 6, 6, 2)
	for i: int in 3: b.line(Vector2(8154, 878 + i * 5), Vector2(8146, 872 + i * 5), 2, 139)
	_robot(b, 8128, 904, 63, 1)
	b.box(8074, 890, 72, 4, 125)
	b.box(8074, 894, 72, 12, 84)
	for i: int in 5: b.box(8078 + i * 14, 896, 11, 10, 85)
	for i: int in 13:
		var ink: int = [182, 125][i % 2]
		b.poly([Vector2(8056 + i * 12, 840), Vector2(8068 + i * 12, 840), Vector2(8060 + i * 12, 856), Vector2(8048 + i * 12, 856)], ink)
		b.box(8048 + i * 12, 856, 12, 4, ink)
	b.box(8046, 860, 160, 1, 84)


## Half width of the cup's outside at height y.
static func _cup(y: float) -> int:
	var t := clampf((y - 764.0) / 120.0, 0.0, 1.0)
	return int(170 - 60 * t * t)


## The far half of the bowl: shaded porcelain, a gilt lip, painted roses.
static func _cup_inside(b: Kit.Brush) -> void:
	# Stand half way between the two views that show it best.
	b = b.moved(10, 0)
	b.step = 4
	# Handle, tucked behind the wall.
	for ply: Array in [[0, 18, DARK], [2, 14, 107], [8, 8, 195], [12, 3, 19]]:
		b.arc(CUP + 166, 822, 56 - ply[0], 42 - ply[0], ply[1], ply[2])
	b.step = 2
	b.arc(CUP, 768, 168, 18, 0, 84, -1.0, 0.0)
	b.arc(CUP, 768, 167, 17, 0, 2, -1.0, 0.0)
	b.arc(CUP, 768, 165, 14, 0, 125, -1.0, 0.0)
	b.arc(CUP, 768, 160, 10, 0, 148, -1.0, 0.0)
	for tone: Array in [[-1.0, 1.0, 148], [-0.97, 0.62, 19], [-0.92, 0.1, 156], [-0.8, -0.42, 195]]:
		Kettle.spans(b, 766, 886, 4, tone[2], func(y: int) -> Vector2i:
			var half := _cup(y) - 1
			return Vector2i(CUP + int(half * tone[0]), CUP + int(half * tone[1])))
	# A garland of roses, following the bowl round.
	b.box(CUP - 164, 782, 328, 2, 2)
	b.box(CUP - 158, 812, 316, 2, 2)
	for i: int in 7:
		var u := (i - 3) / 3.4
		var x := CUP + int(sin(u * 1.2) * 158)
		var w := maxi(3, int(9 * cos(u * 1.2)))
		b.disc(x, 798, w, 8, 85)
		b.disc(x, 797, maxi(2, w - 2), 6, 182)
		b.box(x - w / 3, 795, maxi(2, w / 2), 3, 156)
		if i < 6:
			b.box(x + w + 3, 801, 9, 3, 63)
			b.box(x + w + 6, 796, 7, 3, 54)
	# Yesterday's tea.
	b.box(CUP - 126, 852, 252, 2, 87)
	b.box(CUP - 112, 872, 224, 12, 189)
	b.box(CUP - 116, 868, 232, 4, 87)


## Twelve metres of silver plate, on its way to stir the morning.
static func _spoon(b: Kit.Brush) -> void:
	b.step = 3
	var top := Vector2(7799, 614)
	var neck := Vector2(7728, 806)
	var hook := Vector2(7795, 596)
	b.box(7788, 580, 2, 14, DARK)
	b.box(7800, 580, 2, 14, DARK)
	b.plate(7784, 590, 22, 11, [136, 147, 139])
	b.line(hook + Vector2(0, 8), top, 2, DARK)
	b.line(hook + Vector2(0, 8), Vector2(7769, 700), 2, DARK)
	var d := (neck - top).normalized()
	var n := d.orthogonal()
	for ply: Array in [[1.0, 27, 0.0], [0.74, 62, 0.0], [0.34, 107, 0.7]]:
		var k: float = ply[0]
		var o: Vector2 = -n * float(ply[2]) * 2.0
		var at := func(along: float, half: float) -> Array: return [top + d * along + n * half * k + o, top + d * along - n * half * k + o]
		var left: Array = []
		var right: Array = []
		for p: Array in [[-10, 5], [0, 11], [22, 12], [52, 6], [120, 4], [198, 6], [208, 14], [226, 21], [246, 22], [262, 16], [272, 7]]:
			var pair: Array = at.call(float(p[0]) - (0.0 if k == 1.0 else (3.0 if p[0] > 200 else -3.0)), float(p[1]))
			left.append(pair[0])
			right.push_front(pair[1])
		b.poly(left + right, ply[1])
	b.line(top + d * 216 - n * 4, top + d * 252 - n * 3, 15, 51)
	b.line(top + d * 218 - n * 8, top + d * 240 - n * 8, 4, 107)
	b.disc(int(top.x + d.x * 10), int(top.y + d.y * 10), 5, 5, 2)
	b.step = 2


# --- the crowd --------------------------------------------------------------

## kind 0 box on legs, 1 tall with one eye, 2 kettle on a wheel. All with cups.
static func _robot(b: Kit.Brush, x: int, foot: int, coat: int, kind := 0, cup := true) -> void:
	match kind:
		0:
			for k: int in [1, 7]: b.box(x + k, foot - 5, 2, 5, 51)
			b.box(x, foot - 13, 10, 8, DARK)
			b.box(x + 1, foot - 12, 8, 6, coat)
			b.box(x + 1, foot - 19, 8, 6, 113)
			b.box(x + 2, foot - 17, 2, 2, DARK)
			b.box(x + 6, foot - 17, 2, 2, DARK)
			b.box(x + 4, foot - 22, 1, 3, DARK)
		1:
			b.box(x + 3, foot - 8, 3, 8, 51)
			b.box(x, foot - 2, 9, 2, DARK)
			b.box(x + 1, foot - 18, 7, 11, coat)
			b.box(x + 1, foot - 18, 2, 11, 113)
			b.box(x + 1, foot - 25, 7, 6, 51)
			b.box(x + 3, foot - 23, 4, 3, 154)
		_:
			b.disc(x + 5, foot - 3, 3, 3, DARK)
			b.disc(x + 5, foot - 10, 7, 6, 84)
			b.disc(x + 5, foot - 10, 6, 5, coat)
			b.box(x + 2, foot - 17, 6, 2, 2)
			b.box(x + 4, foot - 19, 2, 2, 84)
			b.box(x + 1, foot - 12, 2, 2, DARK)
			b.box(x + 5, foot - 12, 2, 2, DARK)
	if cup:
		b.box(x - 6, foot - 12, 7, 1, 51)
		b.box(x - 7, foot - 16, 5, 4, 107)
		b.box(x - 8, foot - 15, 1, 2, 107)


static func _lamp(b: Kit.Brush, x: int, lit: bool) -> void:
	b.box(x - 1, DECK - 62, 3, 72, DARK)
	b.box(x - 4, DECK - 8, 9, 18, DARK)
	b.box(x - 3, DECK - 40, 7, 2, 2)
	b.poly([Vector2(x - 6, DECK - 76), Vector2(x + 7, DECK - 76), Vector2(x + 4, DECK - 62), Vector2(x - 3, DECK - 62)], DARK)
	b.poly([Vector2(x - 4, DECK - 74), Vector2(x + 5, DECK - 74), Vector2(x + 3, DECK - 64), Vector2(x - 2, DECK - 64)], 2 if lit else 51)
	if lit: b.box(x - 1, DECK - 72, 3, 6, Parts.LAMP_WARM)
	b.box(x - 7, DECK - 78, 15, 2, 2)
	b.poly([Vector2(x - 6, DECK - 78), Vector2(x + 7, DECK - 78), Vector2(x + 1, DECK - 84)], DARK)


static func _terrace(b: Kit.Brush) -> void:
	var foot := DECK + 1
	# Sea rail, both sides of the cup.
	for r: Array in [[7392, 60], [7884, 166]]:
		for x: int in range(r[0], r[0] + r[1], 20): b.box(x, foot - 15, 2, 16, DARK)
		b.box(r[0], foot - 16, r[1], 2, 84)
		b.box(r[0], foot - 9, r[1], 1, 84)
	_lamp(b, 7906, false)
	_lamp(b, 8014, true)
	# The lamplighter works backwards at this hour.
	b.line(Vector2(7922, foot), Vector2(7911, foot - 46), 2, 84)
	b.line(Vector2(7928, foot), Vector2(7916, foot - 46), 2, 84)
	for i: int in 6: b.box(7913 + i * 2, foot - 40 + i * 7, 7, 1, 84)
	Kettle.folk(b, 7916, foot - 24, 63, 0)
	b.line(Vector2(7918, foot - 34), Vector2(7909, foot - 58), 1, 84)
	Kettle.garland(b, Vector2(7908, DECK - 78), Vector2(8014, DECK - 78), 12, [182, 125, 2, 54], 18, true)
	Kettle.garland(b, Vector2(8014, DECK - 78), Vector2(8060, 760), 8, [125, 2, 182, 54], 18, true)
	# The queue. It is orderly, it is long, and it begins at a very small dog.
	Kettle.folk(b, 7890, foot, 85, 1, -1, true)
	Kettle.folk(b, 7934, foot, 182, 2, -1)
	_robot(b, 7952, foot, 54, 0)
	Kettle.folk(b, 7970, foot, 146, 3, -1)
	Kettle.folk(b, 7985, foot, 136, 0, -1, true)
	_robot(b, 8002, foot, 53, 2)
	Kettle.folk(b, 8022, foot, 63, 2, -1, true, 91)
	_robot(b, 8040, foot, 182, 1)
	Kettle.folk(b, 8056, foot, 125, 1, 1)
	_dog(b, 7874, foot)
	# Tea chests, landed and not yet missed.
	for c: Array in [[7352, 0, 30, 28], [7383, 0, 26, 24], [7356, 28, 28, 26], [7385, 24, 20, 18], [7362, 54, 20, 18]]:
		Parts.crate(b, c[0], foot - c[1], c[2], c[3], "wood")
	# West of the cup: two regulars who always get the table.
	b.box(7424, foot - 12, 22, 2, 107)
	b.box(7434, foot - 10, 2, 11, DARK)
	b.box(7428, foot - 16, 5, 4, 107)
	b.box(7438, foot - 16, 5, 4, 107)
	b.box(7434, foot - 40, 1, 28, DARK)
	b.poly([Vector2(7434, foot - 50), Vector2(7436, foot - 50), Vector2(7462, foot - 38), Vector2(7408, foot - 38)], 182)
	b.poly([Vector2(7434, foot - 50), Vector2(7436, foot - 50), Vector2(7444, foot - 38), Vector2(7426, foot - 38)], 125)
	Kettle.folk(b, 7412, foot, 54, 1, 0, true)
	_robot(b, 7450, foot, 2, 0, false)


## Six cells of dog, one of hope. The cup is on its head.
static func _dog(b: Kit.Brush, x: int, foot: int) -> void:
	b.box(x, foot - 5, 7, 3, 84)
	for k: int in [0, 5]: b.box(x + k, foot - 2, 1, 2, 84)
	b.box(x - 3, foot - 8, 4, 4, 84)
	b.box(x - 4, foot - 6, 1, 1, DARK)
	b.box(x + 7, foot - 8, 1, 3, 84)
	b.box(x - 3, foot - 12, 4, 4, 107)
	b.box(x + 1, foot - 11, 1, 2, 107)


# --- above ------------------------------------------------------------------

## Part of a blob that lies inside the hull.
static func _patch(b: Kit.Brush, c: Vector2i, r: Vector2i, p: Rect2i, ink: int) -> void:
	for y: int in range(p.position.y - p.size.y, p.position.y + p.size.y, 4):
		var u := (y + 2) / float(r.y)
		var v := (y + 2 - p.position.y) / float(p.size.y)
		if absf(u) >= 1.0 or absf(v) >= 1.0: continue
		var hull := r.x * sqrt(1.0 - u * u)
		var half := p.size.x * sqrt(1.0 - v * v)
		var a := int(maxf(-hull, p.position.x - half))
		var z := int(minf(hull, p.position.x + half))
		if z > a: b.box(c.x + a, c.y + y, z - a, 4, ink)


## The morning milk, moored by the nose and still asleep.
static func _airship(b: Kit.Brush) -> void:
	var c := Vector2i(7842, 292)
	var r := Vector2i(204, 62)
	b.step = 4
	# Fins and a tail with a tuft.
	for k: int in [-1, 1]:
		b.poly([Vector2(c.x + 130, c.y + k * 40), Vector2(c.x + 176, c.y + k * 84), Vector2(c.x + 218, c.y + k * 84), Vector2(c.x + 196, c.y + k * 14)], DARK)
		b.poly([Vector2(c.x + 136, c.y + k * 40), Vector2(c.x + 178, c.y + k * 80), Vector2(c.x + 212, c.y + k * 80), Vector2(c.x + 192, c.y + k * 14)], 148 if k < 0 else 182)
	b.cable(Vector2(c.x + 200, c.y + 4), Vector2(c.x + 246, c.y + 46), 14, 3, 84)
	b.disc(c.x + 248, c.y + 54, 7, 11, 84)
	b.disc(c.x, c.y, r.x + 4, r.y + 4, DARK)
	b.disc(c.x, c.y, r.x, r.y, 195)
	_patch(b, c, r, Rect2i(0, 24, 210, 52), 125)
	# The sun is below the horizon of everybody but the belly.
	_patch(b, c, r, Rect2i(10, 70, 190, 38), 194)
	for p: Array in [[-86, -30, 44, 34], [-58, 2, 26, 24], [26, 30, 52, 30], [58, 8, 30, 26], [112, -42, 46, 30], [152, 22, 24, 22]]:
		_patch(b, c, r, Rect2i(p[0], p[1], p[2], p[3]), 84)
		_patch(b, c, r, Rect2i(p[0] - 4, p[1] - 6, int(p[2] * 0.7), int(p[3] * 0.6)), 26)
	# Face: muzzle, one shut eye, ear, horn; then the collar and its bell.
	b.disc(c.x - 180, c.y + 10, 30, 28, 85)
	b.disc(c.x - 180, c.y + 10, 28, 26, 156)
	b.arc(c.x - 180, c.y + 10, 28, 26, 7, 182, 0.2, 1.0)
	for x: int in [-198, -182]: b.box(c.x + x, c.y + 2, 5, 7, 148)
	b.box(c.x - 196, c.y + 22, 22, 2, 148)
	b.step = 2
	b.arc(c.x - 146, c.y - 10, 9, 7, 3, DARK, 0.0, 1.0)
	for x: int in [-156, -147, -138]: b.box(c.x + x, c.y - 4, 2, 4, DARK)
	b.poly([Vector2(c.x - 142, c.y - 44), Vector2(c.x - 122, c.y - 70), Vector2(c.x - 108, c.y - 62), Vector2(c.x - 124, c.y - 34)], 84)
	b.poly([Vector2(c.x - 137, c.y - 44), Vector2(c.x - 121, c.y - 65), Vector2(c.x - 113, c.y - 60), Vector2(c.x - 126, c.y - 39)], 156)
	b.poly([Vector2(c.x - 160, c.y - 38), Vector2(c.x - 146, c.y - 46), Vector2(c.x - 156, c.y - 74)], DARK)
	b.poly([Vector2(c.x - 157, c.y - 40), Vector2(c.x - 149, c.y - 45), Vector2(c.x - 155, c.y - 68)], 107)
	var k := c.x - 90
	b.box(k, c.y - 58, 11, 116, 85)
	b.box(k + 1, c.y - 58, 5, 116, 182)
	b.box(k + 4, c.y + 58, 4, 6, DARK)
	b.poly([Vector2(k, c.y + 64), Vector2(k + 12, c.y + 64), Vector2(k + 18, c.y + 86), Vector2(k - 6, c.y + 86)], 84)
	b.poly([Vector2(k + 1, c.y + 65), Vector2(k + 10, c.y + 65), Vector2(k + 14, c.y + 84), Vector2(k - 4, c.y + 84)], 2)
	b.box(k + 1, c.y + 66, 3, 17, 125)
	b.disc(k + 6, c.y + 88, 4, 4, 84)
	# Gondola: copper, lamplit, with churns slung along its side.
	for x: int in [-52, -20, 20, 48]: b.line(Vector2(c.x + x, c.y + 58), Vector2(c.x + x * 0.86, c.y + 80), 3, DARK)
	b.poly([Vector2(c.x - 66, c.y + 78), Vector2(c.x + 62, c.y + 78), Vector2(c.x + 54, c.y + 106), Vector2(c.x - 50, c.y + 106)], DARK)
	b.poly([Vector2(c.x - 64, c.y + 80), Vector2(c.x + 60, c.y + 80), Vector2(c.x + 53, c.y + 104), Vector2(c.x - 49, c.y + 104)], 53)
	b.box(c.x - 64, c.y + 80, 124, 2, 125)
	b.box(c.x - 52, c.y + 99, 105, 5, 89)
	for i: int in 5:
		b.box(c.x - 50 + i * 20, c.y + 85, 13, 11, 84)
		b.box(c.x - 49 + i * 20, c.y + 86, 11, 9, 2 if i != 3 else 146)
	for i: int in 4:
		b.box(c.x - 40 + i * 18, c.y + 106, 1, 5, DARK)
		b.box(c.x - 44 + i * 18, c.y + 111, 10, 13, 51)
		b.box(c.x - 43 + i * 18, c.y + 111, 3, 13, 107)
		b.box(c.x - 42 + i * 18, c.y + 108, 6, 3, 113)
	# Delivery end. Well, where else would it be?
	b.arc(c.x + 98, c.y + 48, 30, 32, 0, 85, 0.0, 1.0)
	b.arc(c.x + 98, c.y + 48, 28, 30, 0, 156, 0.0, 1.0)
	b.arc(c.x + 98, c.y + 48, 28, 30, 6, 182, 0.4, 1.0)
	for x: int in [80, 94, 108]: b.box(c.x + x, c.y + 72, 6, 12, 182)
	var hose := [Vector2(97, 82), Vector2(100, 130), Vector2(116, 172), Vector2(146, 204), Vector2(180, 214), Vector2(204, 212), Vector2(211, 230)]
	for i: int in hose.size() - 1: b.line(Vector2(c) + hose[i], Vector2(c) + hose[i + 1], 4, 182)
	# Rope ladder to the crane walk, and the first pint on its way down.
	for x: int in [36, 46]: b.box(c.x + x, c.y + 104, 1, 154, 84)
	for y: int in range(c.y + 108, 556, 7): b.box(c.x + 36, y, 11, 1, 107)
	Kettle.folk(b, c.x + 38, 470, 107, 0)
	b.box(c.x + 46, 460, 6, 9, 113)


# --- below the road ---------------------------------------------------------

## The far wall of a vaulted room, warm in the middle.
static func _vault(b: Kit.Brush, x: int, w: int, wall: int, warm: int, left := 14) -> void:
	b.box(x - left, 908, w + left + 14, 110, 84)
	b.box(x - left / 2, 920, w + left / 2 + 8, 98, wall)
	b.disc(x + w / 2, 966, w * 2 / 5, 44, warm)
	b.box(x - left / 2, 1000, w + left / 2 + 8, 18, 26)
	b.box(x - left / 2, 1000, w + left / 2 + 8, 2, 194)


## Washing-up. There is, it turns out, only one other cup.
static func _scullery(b: Kit.Brush) -> void:
	# Hung close to its west wall, or it would show inside the burner hall.
	_vault(b, 7418, 94, 189, 103, 0)
	b = b.moved(10, 0)
	b.box(7406, 930, 96, 3, 84)
	for i: int in 9:
		b.box(7407 + i * 11, 933, 1, 3, DARK)
		b.box(7405 + i * 11, 936, 6, 6, [107, 182, 107, 54, 107, 2, 107, 156, 107][i])
	b.box(7452, 918, 2, 12, DARK)
	b.box(7446, 944, 14, 3, 2)
	# Copper sink, a mountain of suds, a leaning tower of saucers.
	b.poly([Vector2(7430, 976), Vector2(7484, 976), Vector2(7478, 1000), Vector2(7436, 1000)], 84)
	b.poly([Vector2(7432, 977), Vector2(7482, 977), Vector2(7476, 998), Vector2(7438, 998)], 53)
	b.box(7432, 977, 50, 2, 125)
	for f: Array in [[7440, 973, 9], [7454, 969, 13], [7470, 973, 9], [7462, 960, 8], [7447, 962, 6]]:
		b.disc(f[0], f[1], f[2], f[2] * 4 / 5, 195)
		b.disc(f[0] - 1, f[1] - 1, f[2] - 2, f[2] * 3 / 5, 107)
	for i: int in 10: b.box(7488 + (i * 5) % 4, 997 - i * 4, 18, 3, [107, 156, 107, 54][i % 4])
	_robot(b, 7414, 1000, 54, 0, false)
	b.box(7424, 986, 14, 2, 113)
	b.box(7436, 968, 2, 18, 113)
	b.disc(7437, 966, 4, 5, 107)


## Three arches on the water, one long milk boat passing behind the piers.
static func _boats(b: Kit.Brush) -> void:
	b.poly([Vector2(7520, 962), Vector2(7886, 962), Vector2(7904, 954), Vector2(7892, 984), Vector2(7530, 984)], DARK)
	b.poly([Vector2(7522, 964), Vector2(7886, 964), Vector2(7899, 958), Vector2(7890, 976), Vector2(7526, 976)], 63)
	b.box(7522, 964, 366, 2, 125)
	b.box(7526, 974, 366, 3, 182)
	b.box(7540, 940, 70, 24, 84)
	b.box(7542, 942, 66, 22, 85)
	b.box(7538, 938, 74, 4, 125)
	for i: int in 3:
		b.box(7549 + i * 20, 947, 12, 10, 84)
		b.box(7550 + i * 20, 948, 10, 8, 2)
	b.box(7596, 926, 4, 12, DARK)
	for i: int in 13:
		if i in [4, 5]: continue
		var x := 7630 + i * 15
		b.box(x, 948, 12, 16, DARK)
		b.box(x + 1, 949, 10, 15, 51)
		b.box(x + 2, 949, 3, 15, 107)
		b.box(x + 3, 944, 6, 4, 113)
	Kettle.folk(b, 7850, 964, 182, 0, 1)
	b.line(Vector2(7862, 962), Vector2(7884, 944), 2, 84)
	# Light off the water, on the vaults and along the boat.
	for i: int in 14:
		var x := 7534 + i * 28 + (i * 11) % 9
		if i % 3 != 2: b.box(x, 924 + (i * 5) % 9, 12 + (i * 7) % 10, 2, 156)
		b.box(x, 984 + (i * 3) % 7, 16 + (i * 5) % 12, 2, [194, 182, 156][i % 3])
	# Ducks have right of way.
	for d: Array in [[7690, 8], [7712, 5], [7724, 5], [7736, 5]]:
		var k: int = d[1]
		b.disc(d[0], 990, k + 2, k, 157 if k < 8 else 2)
		b.disc(d[0] - k, 990 - k, k / 2 + 1, k / 2 + 1, 157 if k < 8 else 2)
		b.box(d[0] - k - k / 2 - 3, 990 - k, 3, 2, 53)
	# A rower who will wake up somewhere else.
	b.poly([Vector2(7800, 984), Vector2(7878, 984), Vector2(7866, 1000), Vector2(7812, 1000)], 84)
	b.poly([Vector2(7803, 986), Vector2(7875, 986), Vector2(7870, 992), Vector2(7808, 992)], 91)
	b.box(7822, 978, 22, 7, 54)
	b.box(7844, 977, 6, 6, 87)
	b.box(7842, 975, 9, 3, 2)
	b.line(Vector2(7830, 986), Vector2(7796, 998), 2, 87)


## Under the cafe: one oven, one baker, one croissant.
static func _bakery(b: Kit.Brush) -> void:
	_vault(b, 7932, 236, 189, 103)
	b.disc(7976, 968, 58, 48, 104)
	# Oven, with a fire you could park in.
	b.arc(7976, 1000, 46, 62, 0, 84, -1.0, 0.0)
	b.arc(7976, 1000, 43, 59, 0, 57, -1.0, 0.0)
	b.arc(7976, 1000, 30, 38, 0, 84, -1.0, 0.0)
	b.arc(7976, 1000, 27, 34, 0, 135, -1.0, 0.0)
	b.arc(7976, 1000, 18, 22, 0, 157, -1.0, 0.0)
	b.box(7970, 988, 13, 12, Parts.LAMP_WARM)
	b.box(7940, 986, 72, 4, 84)
	b.box(7966, 916, 20, 24, 84)
	b.box(7968, 916, 16, 24, 57)
	# The peel and the pastry.
	b.line(Vector2(8008, 984), Vector2(8062, 976), 3, 87)
	Kettle.folk(b, 8060, 1000, 107, 5)
	b.arc(8022, 984, 27, 24, 0, 84, -1.0, 0.0)
	b.arc(8022, 983, 25, 21, 0, 136, -1.0, 0.0)
	b.arc(8020, 981, 20, 16, 0, 194, -1.0, 0.0)
	for x: int in [8006, 8014, 8023, 8032]: b.line(Vector2(x, 984), Vector2(x + (8014 - x) / 6 + 3, 965), 2, 136)
	b.arc(8022, 987, 13, 8, 0, 84, -1.0, 0.0)
	# Pans, a table of small successes, the hatch up to the bar.
	b.box(8078, 928, 84, 2, DARK)
	for i: int in 5:
		b.box(8086 + i * 16, 930, 1, 6, DARK)
		b.disc(8086 + i * 16, 941, 6, 5, 84)
		b.disc(8085 + i * 16, 940, 5, 4, [53, 2, 53, 51, 53][i])
	b.box(8080, 978, 58, 4, 87)
	b.box(8080, 982, 58, 2, 84)
	for x: int in [8084, 8130]: b.box(x, 984, 4, 16, 84)
	for t: Array in [[8086, 182, 10], [8101, 125, 14], [8118, 156, 9]]:
		b.box(t[0], 978 - t[2], 13, t[2], 84)
		b.box(t[0] + 1, 979 - t[2], 11, t[2] - 1, 87)
		b.box(t[0] + 1, 979 - t[2], 11, 4, t[1])
		b.box(t[0] + 5, 975 - t[2], 3, 3, 182)
	Kettle.folk(b, 8142, 1000, 182, 2)
	b.box(8152, 948, 18, 52, DARK)
	b.box(8154, 950, 14, 48, 26)
	b.box(8154, 972, 14, 2, 113)
	b.box(8156, 964, 9, 8, 107)
	# The mouse has had longer to plan this than anybody.
	b.box(8104, 997, 6, 3, 51)
	b.box(8102, 996, 3, 3, 51)
	b.box(8110, 998, 5, 1, 156)
	b.box(8096, 996, 5, 4, 157)


# --- solid ------------------------------------------------------------------

static func _solid(p: Kit.Brush) -> void:
	# Sea wall: dressed stone piers around five openings.
	p.box(7382, 910, 800, 6, 100)
	p.box(7382, 916, 800, 90, 58)
	p.box(7382, 916, 800, 3, 113)
	for y: int in [936, 958, 980]: p.box(7382, y, 800, 1, 50)
	p.box(7382, 1004, 800, 3, 113)
	p.box(7382, 1007, 800, 5, 50)
	for a: Array in ARCHES:
		var x: int = a[0]
		var w: int = a[1]
		var mid := x + w / 2
		p.box(x - 5, 940, w + 10, 64, 100)
		p.arc(mid, 942, w / 2 + 5, 25, 0, 100, -1.0, 0.0)
		p.box(x - 4, 942, 4, 62, 104)
		p.box(x + w, 942, 4, 62, 103)
		p.arc(mid, 942, w / 2 + 4, 24, 0, 104, -1.0, 0.0)
		p.arc(mid, 942, w / 2, 20, 0, 0, -1.0, 0.0)
		p.box(x, 942, w, 62, 0)
		p.box(mid - 6, 915, 12, 12, 100)
		p.box(mid - 5, 916, 10, 10, 119)
		p.box(mid - 5, 916, 10, 2, 118)
	_porcelain(p)
	# The sugar: a glass jar of it, holding up the other end of the crane.
	Parts.girder(p, 8126, 588, 56, 10, "play_steel", 26)
	p.box(8134, 540, 42, 48, 0)
	p.box(8134, 540, 42, 48, 120)
	p.box(8137, 540, 36, 45, 0)
	p.box(8137, 552, 36, 33, 23)
	p.box(8132, 534, 46, 7, 119)
	p.box(8132, 534, 46, 2, 118)
	p.box(8146, 526, 18, 8, 119)
	p.box(8146, 526, 18, 2, 118)


## Glaze and gilding on the outside of the cup. Its inside stays bare.
static func _porcelain(p: Kit.Brush) -> void:
	for side: int in [-1, 1]:
		# Cells outward from the wall's outer face; the wall itself is 12 deep.
		for ply: Array in [[-6, 9, 100], [-6, 7, 107], [3, 7, 113 if side > 0 else 105]]:
			Kettle.spans(p, 764, 888, 4, ply[2], func(y: int) -> Vector2i:
				var half := _cup(y)
				return Vector2i(CUP + half + ply[0], CUP + half + ply[1]) if side > 0 else Vector2i(CUP - half - ply[1], CUP - half - ply[0]))
		for y: int in range(776, 876, 4):
			var x := CUP + side * (_cup(y) + 1)
			if y in [776, 868]: p.box(x - 6, y, 13, 4, 118)
			elif (y / 4) % 4 < 2: p.box(x - 2, y, 5, 4, 128)
		# Lip, rolled outwards and gilt.
		var lip := CUP + side * 170
		p.box(lip - 4 if side > 0 else lip - 11, 758, 15, 8, 100)
		p.box(lip - 4 if side > 0 else lip - 10, 759, 14, 6, 119)
		p.box(lip - 4 if side > 0 else lip - 10, 759, 14, 2, 118)
		# Foot ring, and a saucer you could land on.
		p.poly([Vector2(CUP + side * 108, 884), Vector2(CUP + side * 126, 884), Vector2(CUP + side * 118, 892), Vector2(CUP + side * 108, 892)], 107)
		p.poly([Vector2(CUP + side * 112, 890), Vector2(CUP + side * 172, 888), Vector2(CUP + side * 214, 876), Vector2(CUP + side * 218, 880), Vector2(CUP + side * 184, 896), Vector2(CUP + side * 112, 896)], 100)
		p.poly([Vector2(CUP + side * 112, 890), Vector2(CUP + side * 172, 889), Vector2(CUP + side * 213, 877), Vector2(CUP + side * 215, 880), Vector2(CUP + side * 182, 894), Vector2(CUP + side * 112, 894)], 107)
		p.poly([Vector2(CUP + side * 196, 882), Vector2(CUP + side * 214, 876), Vector2(CUP + side * 216, 880), Vector2(CUP + side * 200, 887)], 118)
	p.box(CUP - 118, 888, 236, 2, 118)
