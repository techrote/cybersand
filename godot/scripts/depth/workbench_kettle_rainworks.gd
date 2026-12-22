extends RefCounted
## The Rainworks. All the city's weather is kept here, in a jar. The cistern
## is built like a cathedral: domes above, lead legs for piers, and a nave
## where the larger weathers stand on racks. Keepers wear yellow. Under the
## canal the great wheel turns, and somebody has made tea off the casing.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const Court = preload("res://scripts/depth/workbench_kettle_crane_court.gd")
const M = preload("res://scripts/workbench_kettle.gd")
const DARK := 27
const COAT := 2
const QUAY := 610
const VERD := [27, 63, 54, 192, 121]
const RED := [84, 186, 53, 194, 125]
const BRASS := [84, 136, 2, 139, 107]


static func furnish(kit: Kit) -> void:
	for part: Callable in [_beyond, _aqueduct, _nave, _halls, _crown, _campanile, _cloud_pier, _quay, _storm, _snow, _sunset, _turbine, _pumps, _solid]:
		Court.thrifty(kit, part)


static func air() -> Array:
	return []


static func view(kit: Kit, plane: String, x: float, y: float) -> Kit.Brush:
	return Court.view(kit, plane, x, y)


static func pts(flat: Array) -> Array:
	return Court.pts(flat)


static func dot(b: Kit.Brush, x: int, y: int, rx: int, ry: int, ink: int) -> void:
	Court.dot(b, x, y, rx, ry, ink)


## Tidy what has been drawn since `from`, before something goes over it.
static func done(kit: Kit, from: int) -> int:
	Court.settle(kit, "scripted", from)
	return kit.rows["scripted"].size()


## Yellow oilskins. pose as in Crane Court, 3 holds an umbrella.
static func keeper(b: Kit.Brush, x: int, foot: int, pose := 0, coat := COAT) -> void:
	Court.person(b, x, foot, coat, 2 if pose == 3 else pose, coat)
	if pose == 3:
		b.box(x + 5, foot - 24, 1, 14, DARK)
		b.box(x - 3, foot - 24, 17, 2, 182)
		b.box(x, foot - 26, 11, 2, 182)
		b.box(x + 4, foot - 28, 3, 2, 182)


## A dial with no figures on it. angle in turns, 0 points right.
static func gauge(b: Kit.Brush, x: int, y: int, r: int, angle: float, solid := false) -> void:
	if r < 18 and not solid:
		dot(b, x, y, r, r, 84)
		dot(b, x, y, r - 2, r - 2, 2)
		dot(b, x, y, r - 4, r - 4, 125)
		var end := Vector2.from_angle(angle * TAU) * (r - 6)
		for k: int in 3: b.box(x - 1 + int(end.x * k / 2.0), y - 1 + int(end.y * k / 2.0), 2, 2, 182 if k == 0 else DARK)
		return
	dot(b, x, y, r, r, 84)
	dot(b, x, y, r - 1, r - 1, 52 if solid else 136)
	dot(b, x - 1, y - 1, r - 2, r - 2, 119 if solid else 2)
	dot(b, x, y, r - 4, r - 4, 125)
	for i: int in 7:
		var d := Vector2.from_angle(PI * (0.8 + i * 0.233)) * (r - 6)
		b.box(int(x + d.x) - 1, int(y + d.y) - 1, 2, 2, 65 if i > 4 else 50)
	var tip := Vector2.from_angle(angle * TAU) * (r - 7)
	b.step = 1
	b.line(Vector2(x, y), Vector2(x, y) + tip, 2, 65 if solid else 182)
	b.step = 2
	b.box(x - 2, y - 2, 4, 4, 50)


static func wheel(b: Kit.Brush, x: int, y: int, r: int, tones: Array) -> void:
	b.step = 3
	for i: int in 3:
		var d := Vector2.from_angle(i * PI / 3.0 + 0.26) * (r - 2)
		b.line(Vector2(x, y) - d, Vector2(x, y) + d, 3, tones[1])
	b.arc(x, y, r, r, 5, tones[0])
	b.arc(x, y, r - 1, r - 1, 3, tones[2])
	b.arc(x - 1, y - 1, r - 1, r - 1, 2, tones[3], -1.0, -0.4)
	b.box(x - 4, y - 4, 8, 8, tones[0])
	b.box(x - 3, y - 3, 6, 6, tones[3])
	b.step = 2


## A ribbed dome standing on y, lit from the upper left.
static func dome(b: Kit.Brush, x: int, y: int, half: int, rise: int, t: Array, rib: Array, ribs: Array, pitch := 4) -> void:
	var i := 0
	while i < rise:
		var u := (i + pitch * 0.5) / rise
		var w := half * sqrt(maxf(0.0, 1.0 - u * u))
		var top := y - i - pitch
		for s: Array in [[-1.0, 1.0, t[0]], [-0.97, 0.94, t[1]], [-0.97, 0.52, t[2]], [-0.84, -0.6, t[4]]]:
			b.box(x + roundi(w * s[0]), top, roundi(w * (s[1] - s[0])), pitch, s[2])
		for f: float in ribs:
			b.box(x + roundi(w * f) - 2, top, 4, pitch, rib[2] if f < 0.3 else rib[1])
		i += pitch


# ------------------------------------------------------------------ distance

## Far: rain clouds nobody has collected yet, lit towers under them.
static func _beyond(kit: Kit) -> void:
	var b := view(kit, "background", 3700, 460)
	b.step = 6
	Court.mist(b, 3690, 470, 250, 150, [21, 145])
	b = view(kit, "background", 4060, 300)
	b.step = 4
	for c: Array in [[3990, 236, 92, 40, 140, 146], [4120, 210, 70, 34, 146, 155]]:
		b.arc(c[0], c[1], c[2], c[3], 0, c[5], -1.0, 0.2)
		b.arc(c[0] - 40, c[1] + 4, c[2] * 2 / 3, c[3] * 2 / 3, 0, c[5], -1.0, 0.3)
		b.arc(c[0] + 6, c[1] + 6, c[2] - 8, c[3] - 4, 0, c[4], -1.0, 0.1)
		for i: int in 7: b.box(c[0] - c[2] + 14 + i * c[2] / 4, c[1] + 12, 3, 60 + (i * 37) % 50, c[5])
	b = view(kit, "background", 4060, 520)
	Parts.silhouette(b.moved(3950, 640), 5, 120, 200, 146, 155)
	Parts.silhouette(b.moved(4110, 640), 2, 110, 230, 146, 155)


## Middle: an aqueduct carries tomorrow's drizzle east on tall thin arches.
static func _aqueduct(kit: Kit) -> void:
	var b := view(kit, "effects", 4080, 480)
	b.step = 4
	b.box(3860, 452, 420, 13, 50)
	b.box(3860, 450, 420, 2, 145)
	b.box(3860, 465, 420, 3, DARK)
	for i: int in 6:
		var x := 3872 + i * 68
		b.box(x, 466, 14, 180, 50)
		b.box(x, 466, 2, 180, 140)
		b.box(x - 3, 540, 20, 4, DARK)
		# Spandrels: what is left of the bay once the arch is cut out.
		for k: int in 8:
			var u := (k + 0.5) / 8.0
			var w := 27 - int(27.0 * sqrt(1.0 - (1.0 - u) * (1.0 - u)))
			b.box(x + 14, 468 + k * 4, w, 4, 50)
			b.box(x + 68 - w, 468 + k * 4, w, 4, 50)
		b.box(x + 5, 442, 3, 10, 50)
	b.box(3860, 442, 420, 1, 50)
	# It leaks. It has always leaked.
	b.box(4031, 468, 3, 150, 145)
	b.box(4030, 468, 1, 120, 121)
	# Two small sheds at its feet, and someone's late supper.
	for s: Array in [[3950, 60, 46], [4120, 74, 62]]:
		b.box(s[0], 640 - s[2], s[1], s[2] + 10, DARK)
		b.poly(pts([s[0] - 6, 640 - s[2], s[0] + s[1] + 6, 640 - s[2], s[0] + s[1] - 14, 622 - s[2], s[0] + 14, 622 - s[2]]), 50)
		b.box(s[0] + 12, 654 - s[2], 9, 11, 136)
		b.box(s[0] + 28, 654 - s[2], 9, 11, 2 if s[0] > 4000 else 84)


## Middle: the nave. Dark, quiet, and shelved to the roof with small weathers.
static func _nave(kit: Kit) -> void:
	var b := view(kit, "effects", 3680, 470)
	b.box(3444, 236, 472, 420, DARK)
	b.box(3448, 236, 464, 420, 50)
	for x: int in [3448, 3594, 3742, 3888]:
		b.box(x, 236, 24, 420, DARK)
		b.box(x + 3, 236, 15, 420, 49)
		b.box(x + 3, 236, 3, 420, 140)
		for y: int in [360, 520]:
			b.box(x - 4, y, 32, 5, DARK)
			b.box(x - 4, y, 32, 1, 117)
	# One tall window behind the throat, so falling water has light in it.
	b.step = 4
	for r: Array in [[62, DARK], [56, 146], [44, 21], [24, 145]]:
		var top: int = 330 + (62 - r[0])
		b.poly(pts([3680 - r[0], 420, 3680 - r[0] * 0.72, 370, 3680, top, 3680 + r[0] * 0.72, 370, 3680 + r[0], 420]), r[1])
		b.box(3680 - r[0], 420, r[0] * 2, 210 - (62 - r[0]), r[1])
	for x: int in [3652, 3678, 3706]: b.box(x, 348, 3, 280, DARK)
	for y: int in range(400, 620, 44): b.box(3622, y, 116, 2, DARK)
	# Shelves. Fog, hail, a decent breeze, last Thursday.
	var random := Parts.rng(64)
	for side: int in 2:
		var left := [3474, 3768][side] as int
		for r: int in 7:
			var foot := 338 + r * 42
			b.box(left, foot, 120, 3, DARK)
			b.box(left, foot, 120, 1, 117)
			var x := left + random.randi_range(2, 8)
			while x < left + 104:
				var w := random.randi_range(10, 17)
				var h := random.randi_range(14, 26)
				if random.randf() < 0.86:
					var ink: int = [146, 63, 140, 148, 146, 185, 84, 136, 21][random.randi() % 9]
					b.box(x, foot - h, w, h, DARK)
					b.box(x + 1, foot - h + 3, w - 2, h - 4, 146 if ink != 146 else 140)
					b.box(x + 1, foot - h / 2, w - 2, h / 2 - 1, ink)
					b.box(x + 2, foot - h - 2, w - 4, 3, 84)
				x += w + random.randi_range(2, 7)
	for x: int in [3500, 3850]:
		b.box(x, 300, 2, 336, 84)
		b.box(x + 9, 300, 2, 336, 84)
		b.row(32, 0, 10, x + 2, 306, 7, 1, 7)
	b.box(3444, 632, 472, 24, DARK)


## Middle: brick halls under the canal, warmed by their own machinery. The
## first forty cells stay dark: from the towpath they stand above the bed.
static func _halls(kit: Kit) -> void:
	for hall: Array in [[3680, 3428, 560, 4], [4060, 3836, 448, 3]]:
		var b := view(kit, "effects", hall[0], 788)
		var x: int = hall[1]
		var w: int = hall[2]
		b.box(x, 672, w, 304, 57)
		b.box(x, 672, w, 28, 26)
		b.box(x, 700, w, 3, DARK)
		b.box(x, 930, w, 50, 84)
		b.box(x, 928, w, 2, 48)
		b.step = 4
		var pitch: int = w / hall[3]
		for i: int in hall[3]:
			var c := x + pitch * i + pitch / 2
			# Blind arch, its reveal, a warm lamp hung in the middle of it.
			b.arc(c, 790, pitch / 2 - 14, 54, 0, 84, -1.0, 0.0)
			b.box(c - pitch / 2 + 14, 789, pitch - 28, 140, 84)
			b.arc(c, 794, pitch / 2 - 22, 48, 0, 26, -1.0, 0.0)
			b.box(c - pitch / 2 + 22, 793, pitch - 44, 136, 26)
			b.light(c, 800, pitch / 2 - 20, 92, {26:84, 84:7, 57:48}, 2, 0.0, 6)
			b.box(c, 716, 1, 60, DARK)
			b.poly(pts([c - 5, 776, c + 5, 776, c + 13, 786, c - 13, 786]), 63)
			b.box(c - 7, 786, 14, 3, 107)
			b.box(c - 5, 789, 10, 3, Parts.LAMP_WARM)
		for i: int in hall[3] + 1:
			var px := x + pitch * i
			b.box(px - 9, 700, 18, 274, DARK)
			b.box(px - 7, 700, 13, 274, 85)
			b.box(px - 7, 700, 3, 274, 48)
			b.box(px - 12, 768, 24, 5, 26)
		Parts.pipe_run(b, [Vector2(x, 744), Vector2(x + w, 744)], 9, "teal")
		Parts.pipe_run(b, [Vector2(x, 900), Vector2(x + w, 900)], 6, "copper")


# ------------------------------------------------------------------ overhead

## The crown: one great dome, two lesser ones, and an umbrella for a cross.
static func _crown(kit: Kit) -> void:
	# Lesser domes stand well back behind the parapet.
	var far := view(kit, "effects", 3680, 236)
	for x: int in [3526, 3834]:
		far.box(x - 38, 84, 76, 60, DARK)
		far.box(x - 36, 86, 72, 58, 49)
		far.box(x - 41, 82, 82, 5, 186)
		far.box(x - 41, 82, 82, 1, 53)
		dome(far, x, 82, 37, 40, [27, 84, 186, 53, 53], [84, 27, 84, 84], [-0.5, 0.05, 0.6])
		far.box(x - 4, 34, 8, 9, 136)
		far.box(x - 1, 20, 2, 14, DARK)
		dot(far, x, 22, 4, 4, 136)
	var b := view(kit, "scripted", 3680, 236)
	# The great dome, its drum, its lantern.
	dome(b, 3680, 88, 104, 56, VERD, RED, [-0.5, -0.12, 0.28, 0.66, 0.88])
	b.box(3572, 86, 216, 6, 84)
	b.box(3572, 86, 216, 2, 125)
	b.box(3572, 88, 216, 2, 53)
	b.box(3662, 26, 36, 10, 53)
	b.box(3660, 30, 40, 4, 84)
	b.box(3660, 30, 40, 1, 125)
	b.box(3664, 16, 32, 14, 84)
	b.box(3666, 18, 28, 12, 2)
	b.box(3676, 18, 8, 12, 107)
	for x: int in [3672, 3686]: b.box(x, 17, 2, 13, 84)
	b.poly(pts([3660, 17, 3700, 17, 3690, 9, 3670, 9]), 63)
	b.box(3666, 9, 14, 2, 121)
	# A copper sheet going on, brighter than the rest will be for years.
	b.step = 4
	b.poly(pts([3713, 86, 3744, 86, 3733, 58, 3707, 58]), 53)
	b.poly(pts([3715, 86, 3723, 86, 3715, 58, 3709, 58]), 125)
	b.step = 3
	for x: int in [3744, 3780]: b.box(x, 34, 2, 54, 147)
	for y: int in [44, 66]: b.box(3740, y, 44, 3, 87)
	b.line(Vector2(3745, 86), Vector2(3780, 47), 2, 147)
	keeper(b, 3748, 66, -1)
	keeper(b, 3764, 44, 1)
	# Parapet: a lit arcade, a rail, and a place to walk.
	b.box(3484, 96, 392, 44, DARK)
	b.box(3485, 97, 390, 42, 49)
	b.box(3480, 92, 400, 5, 53)
	b.box(3480, 92, 400, 2, 125)
	b.box(3480, 96, 400, 1, 84)
	for i: int in 16:
		var x := 3492 + i * 24
		b.box(x + 3, 104, 10, 30, 136 if i % 5 != 2 else 84)
		if i % 5 != 2: b.box(x + 5, 109, 6, 24, 2)
	for i: int in 17: b.box(3482 + i * 24, 82, 2, 10, 147)
	b.box(3482, 81, 386, 2, 2)
	keeper(b, 3596, 92, 0)
	keeper(b, 3648, 92, 3)
	# One keeper fishes. Nobody has asked what for.
	keeper(b, 3776, 92, 1)
	b.box(3786, 78, 8, 2, 87)
	b.box(3793, 74, 14, 2, 87)
	b.box(3806, 74, 1, 52, 107)


## East tower: the big dial, the big wheel, and a keeper for each.
static func _campanile(kit: Kit) -> void:
	var b := view(kit, "scripted", 3940, 236)
	var x := 3910
	b.box(x, 92, 90, 252, DARK)
	b.box(x + 1, 93, 88, 250, 49)
	b.box(x + 1, 93, 12, 250, 140)
	b.box(x + 70, 93, 19, 250, 50)
	for y: int in [92, 180, 262, 326]:
		b.box(x - 5, y, 100, 8, 84)
		b.box(x - 5, y, 100, 2, 125)
		b.box(x - 5, y + 2, 100, 3, 53)
	# Corbel, folding the tower back on to the leg.
	for i: int in 5:
		b.box(x + 3, 344 + i * 11, 84 - i * 14, 11, DARK)
		b.box(x + 5, 344 + i * 11, 80 - i * 14, 9, 50)
		b.box(x + 5, 344 + i * 11, 80 - i * 14, 2, 53)
	# Onion.
	for i: int in 14:
		var u := (i + 0.5) / 14.0
		var w := int(44.0 * (0.86 + 0.34 * sin(u * 4.4)) * (1.0 - pow(u, 2.6)) + 3)
		var y := 87 - i * 5
		for s: Array in [[-1.0, 1.0, 27], [-0.93, 0.9, 63], [-0.93, 0.4, 54], [-0.72, -0.48, 121]]:
			b.box(x + 45 + int(w * s[0]), y, int(w * (s[1] - s[0])), 5, s[2])
		for f: float in [-0.35, 0.22]: b.box(x + 44 + int(w * f), y, 3, 5, 53)
	b.box(x + 44, 10, 3, 14, 2)
	dot(b, x + 45, 14, 4, 4, 139)
	gauge(b, x + 45, 140, 34, 0.66)
	# The wheel room, open on the side where the wheel would not fit.
	b.box(x + 14, 194, 62, 68, DARK)
	b.box(x + 16, 196, 58, 66, 84)
	b.box(x + 30, 196, 30, 66, 7)
	b.box(x + 34, 196, 22, 2, Parts.LAMP_WARM)
	b.tube(x + 41, 198, 9, 64, [186, 53, 125])
	wheel(b, x + 45, 230, 22, BRASS)
	keeper(b, x + 68, 262, -1)
	keeper(b, x + 15, 262, 1)
	for w: Array in [[x + 22, 282], [x + 52, 282]]:
		b.box(w[0], w[1], 14, 26, DARK)
		b.box(w[0] + 2, w[1] + 2, 10, 22, 136)
		b.box(w[0] + 2, w[1] + 2, 10, 9, 2)


## Clouds come in on ropes like boats and wait their turn for the horn.
static func _cloud_pier(kit: Kit) -> void:
	var b := view(kit, "scripted", 4060, 236)
	# The horn: a gramophone run backwards. In goes sky, out comes water.
	b.step = 4
	b.poly(pts([4010, 222, 4060, 178, 4060, 256, 4010, 238]), 84)
	b.poly(pts([4010, 224, 4058, 182, 4058, 252, 4010, 236]), 53)
	b.poly(pts([4010, 224, 4058, 182, 4058, 189, 4010, 226]), 125)
	b.poly(pts([4010, 233, 4058, 234, 4058, 252, 4010, 236]), 186)
	dot(b, 4060, 217, 9, 41, 84)
	dot(b, 4060, 217, 7, 38, 2)
	dot(b, 4062, 217, 5, 33, 26)
	Parts.pipe_run(b, [Vector2(4014, 230), Vector2(4008, 230), Vector2(4008, 298)], 11, "copper")
	b.line(Vector2(4036, 250), Vector2(4030, 292), 4, 84)
	b.line(Vector2(4040, 250), Vector2(4050, 292), 4, 84)
	# Three clouds: one going in, one waiting, one being difficult.
	_cloud(b, 4100, 212, 34, 0)
	b.step = 3
	b.poly(pts([4062, 212, 4080, 204, 4080, 226, 4062, 222]), 107)
	_cloud(b, 4152, 140, 42, 1)
	_cloud(b, 4040, 116, 30, 2)
	for r: Array in [[4140, 154, 4128, 292], [4030, 130, 4022, 292]]:
		b.step = 12
		b.line(Vector2(r[0], r[1]), Vector2(r[2], r[3]), 2, 87)
	keeper(b, 4120, 292, 2)
	keeper(b, 4014, 292, 2)
	# Where the difficult one has been raining, a keeper has come prepared.
	for i: int in 6: b.box(4026 + (i * 13) % 34, 136 + (i * 23) % 60, 1, 7, 145)


static func _cloud(b: Kit.Brush, x: int, y: int, r: int, mood: int) -> void:
	var t: Array = [[138, 121, 107], [138, 121, 107], [50, 117, 134]][mood]
	b.step = 4
	for k: int in 3:
		for p: Array in [[-0.62, 0.18, 0.5], [-0.12, -0.04, 0.74], [0.46, 0.08, 0.6], [0.92, 0.26, 0.34]]:
			var q := r * float(p[2])
			b.arc(x + int(r * p[0]) - k * 3, y + int(r * p[1]) - k * 4, int(q * 1.1) - k * 3, int(q) - k * 2, 0, t[k], -1.0, 0.3)
	# Asleep, or not.
	if mood == 1:
		b.box(x - 12, y + 2, 7, 2, DARK)
		b.box(x + 4, y + 2, 7, 2, DARK)
		b.box(x - 4, y + 7, 5, 2, 194)
	elif mood == 2:
		b.box(x - 10, y, 5, 4, DARK)
		b.box(x + 5, y, 5, 4, DARK)
		b.box(x - 12, y - 4, 7, 2, DARK)
		b.box(x + 6, y - 5, 7, 2, DARK)


# ---------------------------------------------------------------- the vessels

## A brush that only paints inside a glass. `half` is the width of the glass
## at each height, so a whole landscape can be drawn and stays in its jar.
class Vessel extends Kit.Brush:
	var half := PackedInt32Array()
	var grow := 0

	func box(x: int, y: int, w: int, h: int, material: int) -> Kit.Brush:
		var from := maxi(y, -grow)
		var end := mini(y + h, half.size() + grow)
		while from < end:
			var reach := half[clampi(from, 0, half.size() - 1)] + grow
			var tall := 1
			while from + tall < end and half[clampi(from + tall, 0, half.size() - 1)] + grow == reach: tall += 1
			var a := maxi(x, -reach)
			var c := mini(x + w, reach)
			if c > a: super.box(a, from, c - a, tall, material)
			from += tall
		return self


## kind 0 carboy with shoulders, 1 globe, 2 bell.
static func vessel(b: Kit.Brush, x: int, top: int, w: int, h: int, kind: int) -> Vessel:
	var v := Vessel.new()
	v.kit = b.kit
	v.plane = b.plane
	v.origin = b.origin + Vector2i(x, top)
	v.half.resize(h)
	for y: int in h:
		var at := y / 4 * 4 + 2.0
		var half := float(w)
		match kind:
			0:
				var neck := w * 0.46
				var rise := w * 0.62
				if at < 14: half = neck
				elif at < 14 + rise: half = neck + (w - neck) * sqrt(1.0 - pow(1.0 - (at - 14) / rise, 2.0))
			1:
				var u := (at - h * 0.5) / (h * 0.5)
				half = maxf(w * 0.34, w * sqrt(maxf(0.0, 1.0 - u * u)))
			_:
				if at < w: half = w * sqrt(1.0 - pow(1.0 - at / w, 2.0))
		if kind != 1 and h - at < 9: half -= (9 - (h - at)) * 0.8
		v.half[y] = int(half)
	# Glass thickness first, then whatever lives inside it.
	var from: int = b.kit.rows["scripted"].size()
	v.grow = 4
	v.box(-w - 4, -4, w * 2 + 8, h + 8, DARK)
	v.grow = 3
	v.box(-w - 4, -4, w * 2 + 8, h + 8, 145)
	v.grow = 0
	done(b.kit, from)
	return v


## Reflections, drawn last: a long one on the left, a thin one on the right.
static func shine(v: Vessel, from: int, to: int) -> void:
	for y: int in range(from / 4 * 4, to, 4):
		var r := v.half[y]
		v.box(-r + 5, y, 4 if y < (from + to) / 2 else 2, 4, 107)
		if y > from + 20: v.box(r - 5, y, 2, 4, 121)


## Lid, dial and feed pipe above; ring and legs below.
static func mount(b: Kit.Brush, x: int, top: int, neck: int, foot: int, half: int, t: Array, angle: float) -> void:
	b.box(x - neck - 6, top - 12, neck * 2 + 12, 14, t[0])
	b.box(x - neck - 5, top - 11, neck * 2 + 10, 12, t[2])
	b.box(x - neck - 5, top - 11, neck * 2 + 10, 2, t[4])
	b.box(x + neck - 6, top - 9, 11, 10, t[1])
	b.box(x - neck + 2, top - 18, neck * 2 - 4, 7, t[1])
	gauge(b, x + neck + 14, top - 8, 10, angle)
	# Ring, splayed legs, a tie between them.
	for s: int in [-1, 1]:
		b.step = 4
		b.line(Vector2(x + s * (half - 12), foot + 6), Vector2(x + s * (half - 2), QUAY), 9, DARK)
		b.line(Vector2(x + s * (half - 12), foot + 6), Vector2(x + s * (half - 2), QUAY), 6, t[2])
		b.box(x + s * (half - 2) - 9, QUAY - 5, 18, 5, DARK)
	b.box(x - half + 8, (foot + QUAY) / 2 + 6, half * 2 - 16, 5, DARK)
	b.box(x - half + 8, (foot + QUAY) / 2 + 6, half * 2 - 16, 3, t[1])
	b.box(x - half - 6, foot, half * 2 + 12, 12, DARK)
	b.box(x - half - 5, foot + 1, half * 2 + 10, 10, t[2])
	b.box(x - half - 5, foot + 1, half * 2 + 10, 2, t[4])
	b.box(x - half - 5, foot + 8, half * 2 + 10, 3, t[1])


## A thunderstorm, second class. Contents may have shifted at sea.
static func _storm(kit: Kit) -> void:
	var b := view(kit, "scripted", 3680, 470)
	Parts.pipe_run(b, [Vector2(3553, 296), Vector2(3553, 366)], 14, "copper")
	mount(b, 3553, 376, 27, 546, 58, VERD, 0.93)
	var v := vessel(b, 3553, 376, 58, 170, 0)
	var from: int = kit.rows["scripted"].size()
	v.box(-60, 0, 120, 170, 146)
	v.box(-60, 0, 120, 52, 101)
	v.box(-60, 118, 120, 20, 21)
	from = done(kit, from)
	v.step = 4
	# Anvil cloud: black on top, bruised below, lit by its own temper.
	for c: Array in [[-34, 56, 32, 20, 27], [28, 50, 38, 24, 27], [-4, 42, 30, 22, 27], [-36, 64, 26, 14, 133], [30, 62, 32, 15, 133], [-2, 58, 26, 18, 133],
			[-16, 68, 24, 9, 149], [26, 70, 22, 8, 149], [-10, 71, 15, 5, 156]]:
		dot(v, c[0], c[1], c[2], c[3], c[4])
	v.poly(pts([-10, 70, 6, 70, -2, 92, 10, 92, -14, 128, -6, 100, -18, 100]), 139)
	v.poly(pts([-6, 70, 3, 70, -5, 95, 5, 95, -11, 121, -3, 97, -14, 97]), 107)
	v.box(-6, 88, 4, 8, Parts.LAMP_WARM)
	v.poly(pts([30, 74, 35, 74, 29, 88, 35, 88, 24, 106, 27, 92, 23, 92]), 156)
	from = done(kit, from)
	# A sea to go with it, and a ship that did not read the label.
	for w: Array in [[0, 134, 24], [1, 146, 3], [0, 158, 24]]:
		v.box(-60, w[1] + 5, 120, 40, w[2])
		for i: int in 6:
			var x := -62 + i * 22 + int(w[0]) * 11
			v.box(x, w[1] + 2, 14, 4, w[2])
			v.box(x + 3, w[1], 8, 3, w[2])
			v.box(x + 4, w[1], 6, 1, 121)
		if w[1] == 134:
			v.poly(pts([16, 128, 46, 136, 40, 145, 20, 140]), 84)
			v.poly(pts([16, 128, 46, 136, 45, 138, 17, 131]), 87)
			v.line(Vector2(31, 134), Vector2(37, 110), 2, 84)
			v.poly(pts([36, 112, 48, 129, 33, 126]), 107)
			v.box(20, 128, 3, 4, Parts.LAMP_WARM)
	for i: int in 11: v.box([-50, -38, -26, 6, 18, 40, 50, -44][i % 8] + i / 8 * 5, 82 + (i * 17) % 40, 1, 9, 145)
	shine(v, 34, 120)


## Snow. One cabin, three trees, no neighbours.
static func _snow(kit: Kit) -> void:
	var b := view(kit, "scripted", 3680, 470)
	Parts.pipe_run(b, [Vector2(3807, 296), Vector2(3807, 390)], 14, "teal")
	mount(b, 3807, 404, 24, 540, 50, RED, 0.62)
	var v := vessel(b, 3807, 404, 68, 136, 1)
	var from: int = kit.rows["scripted"].size()
	v.box(-70, 0, 140, 140, 197)
	v.box(-70, 0, 140, 34, 146)
	v.box(-70, 66, 140, 30, 121)
	from = done(kit, from)
	v.step = 4
	for c: Array in [[-26, 26, 26, 8, 138], [-22, 23, 22, 6, 107], [34, 36, 22, 6, 138], [36, 34, 18, 4, 107]]: dot(v, c[0], c[1], c[2], c[3], c[4])
	from = done(kit, from)
	# Mountains, then hills, each a little whiter.
	v.poly(pts([-74, 96, -44, 52, -28, 72, -10, 46, 20, 90, 20, 100, -74, 100]), 146)
	v.poly(pts([-44, 52, -34, 66, -40, 70, -46, 64, -54, 68]), 107)
	v.poly(pts([-10, 46, 2, 62, -6, 68, -12, 61, -22, 65]), 107)
	dot(v, 40, 116, 60, 34, 138)
	dot(v, 42, 119, 58, 34, 105)
	dot(v, -34, 126, 62, 32, 121)
	dot(v, -36, 129, 60, 32, 105)
	from = done(kit, from)
	for t: Array in [[-46, 98, 13], [-30, 104, 10], [54, 88, 9]]:
		v.box(t[0] - 1, t[1] - 2, 3, 7, 84)
		for k: int in 3:
			v.poly(pts([t[0] - t[2] + k * 3, t[1] - k * 9, t[0] + t[2] - k * 3, t[1] - k * 9, t[0], t[1] - 14 - k * 9]), 153)
			v.box(t[0] - t[2] + 3 + k * 3, t[1] - 4 - k * 9, t[2] - k * 2, 2, 107)
	v.box(8, 78, 30, 18, 84)
	v.box(9, 79, 28, 16, 85)
	v.poly(pts([3, 79, 43, 79, 35, 66, 12, 66]), 107)
	v.box(30, 60, 5, 8, 48)
	v.box(14, 84, 8, 7, Parts.LAMP_WARM)
	v.box(27, 83, 6, 13, DARK)
	dot(v, 32, 54, 4, 3, 107)
	dot(v, 37, 48, 5, 3, 107)
	# Snowman, with a bucket.
	dot(v, -4, 111, 7, 6, 107)
	dot(v, -4, 101, 5, 5, 107)
	v.box(-7, 92, 6, 5, 182)
	v.box(-1, 101, 4, 1, 135)
	var random := Parts.rng(8)
	for i: int in 8: v.box(random.randi_range(-60, 60), random.randi_range(12, 74), 2, 2, 105)
	shine(v, 34, 84)


## A small sunset, kept for people on nights. It never quite goes down.
static func _sunset(kit: Kit) -> void:
	var b := view(kit, "scripted", 4060, 470)
	Parts.pipe_run(b, [Vector2(4060, 312), Vector2(4060, 352)], 14, "copper")
	mount(b, 4060, 362, 20, 546, 80, BRASS, 0.75)
	var v := vessel(b, 4060, 362, 80, 184, 2)
	var from: int = kit.rows["scripted"].size()
	for band: Array in [[0, 148], [44, 182], [74, 194], [102, 125]]:
		v.box(-82, band[0], 164, 190 - band[0], band[1])
		# Ragged joins keep the bands from looking like a flag.
		for i: int in 4: v.box(-70 + (i * 53 + band[0]) % 100, band[0] - 5, 34 - i * 4, 3, band[1])
	from = done(kit, from)
	v.step = 4
	dot(v, 12, 112, 36, 36, 139)
	dot(v, 12, 112, 31, 31, 107)
	for c: Array in [[-42, 58, 34, 156], [30, 48, 40, 156], [48, 84, 26, 182], [-30, 90, 22, 182]]:
		v.box(c[0] - c[2], c[1], c[2] * 2, 4, c[3])
		v.box(c[0] - c[2] / 2, c[1] - 3, c[2], 3, c[3])
	# Sea, with the sun laid across it in slats.
	v.box(-82, 122, 164, 66, 148)
	v.box(-82, 122, 164, 2, 156)
	for i: int in 7: v.box(12 - 34 + i * 3, 126 + i * 5, 68 - i * 6 + (i % 2) * 8, 2, [139, 194][i % 2])
	for i: int in 3: v.box(-72 + i * 13, 130 + i * 9, 24, 2, 182)
	# An island the size of a deckchair. It has one deckchair.
	dot(v, -44, 186, 50, 26, 84)
	dot(v, -44, 188, 46, 24, 136)
	for i: int in 9:
		var y := 104 + i * 7
		v.box(-58 + int(i * i * 0.18) - i, y, 5, 8, DARK)
	for l: Array in [[-84, 112], [-76, 96], [-38, 94], [-28, 110], [-62, 86]]: v.line(Vector2(-56, 104), Vector2(l[0], l[1]), 5, DARK)
	for l: Array in [[-88, 120], [-24, 118]]: v.line(Vector2([-84, -28][0 if l[0] < -50 else 1], 111), Vector2(l[0], l[1]), 4, DARK)
	v.line(Vector2(-34, 166), Vector2(-18, 156), 2, DARK)
	v.line(Vector2(-34, 158), Vector2(-20, 168), 2, DARK)
	v.box(-30, 153, 5, 8, 182)
	v.box(-28, 149, 4, 4, DARK)
	v.box(-31, 147, 10, 2, DARK)
	# One gull. It is very good.
	for g: Array in [[50, 66]]:
		v.box(g[0], g[1], 4, 2, DARK)
		v.box(g[0] + 6, g[1], 4, 2, DARK)
		v.box(g[0] + 4, g[1] + 2, 2, 2, DARK)
	shine(v, 26, 130)


# ----------------------------------------------------------------- waterside

## The towpath: wet stone, cyan lamps, and a queue of people with umbrellas.
static func _quay(kit: Kit) -> void:
	var b := view(kit, "scripted", 3850, 560)
	b.box(3470, QUAY, 740, 66, DARK)
	b.box(3470, QUAY + 1, 740, 64, 49)
	b.box(3466, QUAY, 744, 6, 51)
	b.box(3466, QUAY, 744, 2, 121)
	b.box(3466, QUAY + 6, 744, 2, DARK)
	for i: int in 10:
		var x := 3484 + i * 74
		b.box(x, QUAY + 8, 10, 60, 61)
		b.box(x, QUAY + 8, 2, 60, 117)
		if i % 3 == 1:
			dot(b, x + 40, QUAY + 20, 9, 9, 53)
			dot(b, x + 40, QUAY + 20, 7, 7, DARK)
			b.box(x + 36, QUAY + 20, 8, 26, 21)
			b.box(x + 37, QUAY + 20, 2, 26, 121)
	# Lamp standards: cyan means water, all the way to the kettle.
	for x: int in [3482, 3954, 4164]:
		b.box(x - 4, QUAY - 6, 10, 6, 50)
		b.box(x, QUAY - 62, 3, 58, 63)
		b.box(x, QUAY - 62, 1, 58, 121)
		b.box(x - 5, QUAY - 74, 13, 12, DARK)
		b.box(x - 3, QUAY - 72, 9, 9, 145)
		b.box(x - 1, QUAY - 70, 5, 5, M.CYAN)
		b.poly(pts([x - 7, QUAY - 74, x + 10, QUAY - 74, x + 4, QUAY - 79, x - 1, QUAY - 79]), 53)
	# Catwalk between the racks, crossing in front of the throat.
	for w: Array in [[3618, 124]]:
		b.box(w[0], 566, w[1], 7, DARK)
		b.box(w[0], 566, w[1], 2, 104)
		b.box(w[0], 568, w[1], 2, 89)
		for i: int in 6: b.box(w[0] + i * 24, 554, 2, 12, 147)
		b.box(w[0], 553, w[1], 2, 2)
	keeper(b, 3648, 566, 1)
	keeper(b, 3700, 566, 0)
	b.box(3696, 557, 4, 6, 107)
	keeper(b, 3516, QUAY, 0)
	keeper(b, 3860, QUAY, 2)
	# Tickets for the sunset. The queue is long and perfectly happy.
	for q: Array in [[4146, 63], [4156, 148], [4178, 53]]: Court.person(b, q[0], QUAY, q[1], 0, 84)
	b.box(4137, QUAY - 14, 3, 14, 2)
	b.cable(Vector2(4138, QUAY - 12), Vector2(4166, QUAY - 12), 3, 2, 182)
	Court.person(b, 4124, QUAY, COAT, 1, COAT)
	# A bucket under the drip.
	b.box(4022, QUAY - 8, 9, 8, 113)
	b.box(4021, QUAY - 9, 11, 2, 121)


# ---------------------------------------------------------------- downstairs

## The great wheel. A snail of copper wound round one green eye.
static func _turbine(kit: Kit) -> void:
	var b := view(kit, "scripted", 3680, 788)
	var c := Vector2i(3680, 866)
	var from: int = kit.rows["scripted"].size()
	b.step = 3
	# Penstock from the canal bed, straight down into the shoulder.
	b.box(3582, 676, 50, 192, DARK)
	b.box(3584, 676, 46, 192, 186)
	b.box(3588, 676, 32, 192, 53)
	b.box(3592, 676, 14, 192, 194)
	b.box(3594, 676, 5, 192, 125)
	for y: int in [716, 772]:
		b.box(3576, y, 62, 11, DARK)
		b.box(3577, y + 1, 60, 9, 63)
		b.box(3577, y + 1, 60, 2, 121)
		b.box(3582, y + 2, 26, 6, 54)
	from = done(kit, from)
	# Casing, as nested rings nudged towards the light. The far lower side
	# never sees the lamp.
	b.step = 4
	b.disc(c.x, c.y, 100, 100, DARK)
	b.disc(c.x, c.y, 98, 98, 85)
	for r: Array in [[94, -3, 186], [90, -6, 53]]: b.disc(c.x + r[1], c.y + r[1], r[0], r[0], r[2])
	b.arc(c.x - 5, c.y - 5, 82, 82, 16, 194, -1.0, 0.3)
	b.arc(c.x - 5, c.y - 5, 78, 78, 7, 125, -1.0, 0.0)
	from = done(kit, from)
	for i: int in 8:
		var d := Vector2.from_angle(-2.75 + i * PI / 4.0)
		b.step = 6
		b.line(Vector2(c) + d * 54, Vector2(c) + d * 99, 13, DARK)
		b.line(Vector2(c) + d * 54, Vector2(c) + d * 97, 9, 63 if d.x + d.y > 0.2 else 54)
	from = done(kit, from)
	# Face plate, bolts, guide vanes, and the eye.
	b.step = 4
	b.disc(c.x, c.y, 57, 57, DARK)
	b.disc(c.x, c.y, 55, 55, 63)
	b.disc(c.x - 2, c.y - 2, 52, 52, 54)
	b.arc(c.x - 1, c.y - 1, 54, 54, 4, 121, -1.0, -0.4)
	from = done(kit, from)
	for i: int in 8:
		var d := Vector2.from_angle((i + 0.5) * TAU / 8.0) * 46
		b.box(c.x + int(d.x) - 2, c.y + int(d.y) - 2, 5, 5, DARK)
		b.box(c.x + int(d.x) - 2, c.y + int(d.y) - 2, 3, 3, 139)
	from = done(kit, from)
	b.disc(c.x, c.y, 39, 39, DARK)
	b.disc(c.x, c.y, 37, 37, 146)
	for i: int in 7:
		var d := Vector2.from_angle(i * TAU / 7.0 + 0.2)
		b.line(Vector2(c) + d * 12, Vector2(c) + d.rotated(0.5) * 35, 6, 145 if i in [3, 4, 5] else 21)
	dot(b, c.x, c.y, 13, 13, DARK)
	dot(b, c.x, c.y, 11, 11, 2)
	dot(b, c.x - 2, c.y - 2, 6, 6, 107)
	from = done(kit, from)
	# Cradle.
	for s: int in [-1, 1]:
		b.poly(pts([c.x + s * 50, 972, c.x + s * 108, 972, c.x + s * 100, 930, c.x + s * 88, 916, c.x + s * 66, 944]), DARK)
		b.poly(pts([c.x + s * 54, 972, c.x + s * 105, 972, c.x + s * 98, 932, c.x + s * 88, 920, c.x + s * 68, 946]), 117)
		b.box(c.x + s * 80 - 26, 960, 52, 8, 76)
	# Service walk at eye level, with an oil can going about its work.
	b.box(3778, 836, 106, 7, DARK)
	b.box(3778, 836, 106, 2, 113)
	b.box(3778, 838, 106, 2, 117)
	b.row(5, 25, 0, 3780, 824, 2, 12, 147)
	b.box(3780, 823, 104, 2, 2)
	b.box(3860, 843, 5, 130, 50)
	Court._rungs(b, 3866, 843, 129)
	keeper(b, 3788, 836, -1)
	b.box(3778, 824, 6, 4, 113)
	# Control wall: more dials than there are things to measure.
	b.box(3476, 806, 88, 92, DARK)
	b.box(3478, 808, 84, 88, 63)
	b.box(3478, 808, 84, 2, 121)
	b.box(3478, 890, 84, 6, 50)
	gauge(b, 3500, 830, 17, 0.7)
	gauge(b, 3539, 826, 13, 0.9)
	gauge(b, 3531, 854, 11, 0.55)
	gauge(b, 3551, 853, 8, 0.8)
	b.box(3486, 858, 30, 22, DARK)
	b.box(3487, 859, 28, 20, 146)
	for i: int in 5: b.box(3489 + i * 5, 875 - [4, 9, 14, 8, 11][i], 3, [4, 9, 14, 8, 11][i], 154)
	for i: int in 3: b.box(3524 + i * 12, 876, 6, 8, [182, 2, 107][i])
	b.poly(pts([3476, 924, 3560, 924, 3566, 936, 3476, 936]), 117)
	b.box(3476, 924, 84, 2, 113)
	b.box(3480, 936, 78, 36, 50)
	for i: int in 3: b.box(3490 + i * 24, 912 + (i % 2) * 4, 3, 12, 2)
	keeper(b, 3568, 972, -1)
	# Tea, off the casing. The urn is regulation, the cat is not.
	b.box(3798, 944, 58, 4, 87)
	b.box(3798, 948, 58, 1, 84)
	for x: int in [3802, 3848]: b.box(x, 948, 4, 24, 84)
	b.box(3804, 922, 18, 22, 84)
	b.box(3805, 923, 16, 20, 53)
	b.box(3807, 923, 4, 20, 125)
	b.box(3802, 919, 22, 4, 2)
	b.box(3811, 914, 4, 5, 2)
	b.box(3822, 936, 6, 3, 2)
	for x: int in [3832, 3842]: b.box(x, 939, 6, 5, 107)
	keeper(b, 3786, 972, 1, 53)
	dot(b, 3700, 763, 14, 7, 135)
	b.box(3710, 751, 10, 9, 135)
	b.box(3710, 748, 3, 3, 135)
	b.box(3717, 748, 3, 3, 135)
	b.box(3713, 754, 5, 1, DARK)
	b.box(3685, 764, 3, 18, 135)
	b.row(3, 6, 0, 3694, 757, 2, 6, 136)


## Two quiet sisters who do the pumping while the big one is admired.
static func _pumps(kit: Kit) -> void:
	var b := view(kit, "scripted", 4060, 788)
	# The far bay is walled off nearer to us, with an alcove for the second.
	b.box(4062, 676, 190, 300, DARK)
	b.box(4064, 676, 188, 300, 57)
	b.row(5, 0, 60, 4064, 712, 12, 30, 48)
	b.step = 4
	b.arc(4122, 830, 50, 44, 0, DARK, -1.0, 0.0)
	b.box(4072, 829, 100, 146, DARK)
	b.arc(4122, 832, 47, 41, 0, 84, -1.0, 0.0)
	b.box(4075, 831, 94, 144, 84)
	b.box(4092, 836, 60, 138, 7)
	b.box(4100, 840, 44, 132, 91)
	b.box(4064, 700, 148, 3, 48)
	# Main: along the roof, down to each machine.
	for p: Array in [[752, 26, 60]]:
		b.pipe(3920, p[0], 290, p[1], [63, 54, 121])
		b.box(3920, p[0] - 1, 290, 1, DARK)
		b.box(3920, p[0] + p[1], 290, 1, DARK)
		for i: int in 5:
			b.box(3938 + i * p[2], p[0] - 4, 8, p[1] + 8, DARK)
			b.box(3939 + i * p[2], p[0] - 3, 6, p[1] + 6, 53)
			b.box(3939 + i * p[2], p[0] - 3, 2, p[1] + 6, 125)
			b.box(3941 + i * p[2], 676, 2, 74, DARK)
	b.step = 3
	for k: int in 2:
		var x := 3996 + k * 126
		var t: Array = RED if k == 0 else BRASS
		b.tube(x - 9, 778, 18, 62, [50, 117, 113])
		b.box(x - 16, 800, 32, 12, DARK)
		b.box(x - 15, 801, 30, 10, t[2])
		b.box(x - 15, 801, 30, 2, t[4])
		dome(b, x, 868, 38, 36, t, [84, 84, 84, 84], [-0.4, 0.15, 0.6])
		b.box(x - 44, 868, 88, 10, DARK)
		b.box(x - 43, 869, 86, 8, t[1])
		b.box(x - 43, 869, 86, 2, t[4])
		# Stator drum with copper windings behind its slots.
		b.box(x - 40, 878, 80, 50, DARK)
		for s: Array in [[-39, 78, 63], [-39, 54, 54], [-32, 12, 121]]: b.box(x + s[0], 878, s[1], 50, s[2])
		for i: int in 4:
			b.box(x - 33 + i * 18, 886, 12, 32, DARK)
			b.box(x - 32 + i * 18, 888, 10, 28, 53 if i < 2 else 186)
		b.box(x - 50, 928, 100, 44, DARK)
		b.box(x - 49, 929, 98, 43, 31)
		b.box(x - 49, 929, 98, 3, 138)
		b.box(x - 49, 932, 4, 40, 58)
		b.box(x - 40, 950, 80, 8, 76)
		b.row(4, 30, 0, x - 48, 917, 2, 11, 147)
		b.box(x - 48, 916, 92, 2, 2)
	gauge(b, 4059, 830, 16, 0.6)
	b.box(4057, 846, 4, 126, 50)
	wheel(b, 4059, 884, 15, BRASS)
	keeper(b, 4070, 972, -1)
	keeper(b, 3982, 868, 0)
	# Lost property.
	b.box(4174, 952, 18, 20, DARK)
	b.box(4175, 953, 16, 18, 113)
	for i: int in 4: b.box(4176 + i * 4, 936 + (i % 2) * 4, 3, 16 - (i % 2) * 4, [182, 145, 2, 156][i])
	Parts.door(b, 3932, 972, 2, 24, 34)


# --------------------------------------------------------------------- solid

## Half-open pointed vault: solid between y and the curve.
static func _vault(p: Kit.Brush, left: int, right: int, y: int, rise: int, crown: int, pitch: int, fill: int, lip: Array) -> void:
	var mid := (left + right) / 2
	var wide := func(i: int) -> int:
		var u := 1.0 - clampf((i + pitch * 0.5) / rise, 0.0, 1.0)
		return mid - left - int((mid - left) * sqrt(1.0 - u * u))
	for i: int in range(0, rise, pitch):
		var w: int = wide.call(i)
		var inner: int = maxi(0, wide.call(i + pitch) - 2)
		var top := y + crown + i
		p.box(left, top, w, pitch, fill)
		p.box(right - w, top, w, pitch, fill)
		# The lip covers every step, so the arch reads as one line.
		for k: Array in [[5, lip[0]], [2, lip[1]]]:
			var from := maxi(0, inner - k[0] + 2)
			p.box(left + from, top, w - from, pitch, k[1])
			p.box(right - w, top, w - from, pitch, k[1])
	p.box(left, y, right - left, crown, fill)
	p.box(left + int(wide.call(0)) - 2, y + crown - 2, right - left - 2 * int(wide.call(0)) + 4, 2, lip[1])


static func _solid(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	p.step = 2
	# Under the tank: two bays of vaulting on the lead legs. The glass throat
	# keeps the middle to itself.
	p.box(3468, 300, 162, 10, M.TEAL)
	p.box(3730, 300, 162, 10, M.TEAL)
	_vault(p, 3476, 3630, 310, 74, 6, 3, M.QUAY, [M.TEAL, M.COPPER])
	_vault(p, 3730, 3884, 310, 74, 6, 3, M.QUAY, [M.TEAL, M.COPPER])
	for x: int in [3468, 3730]:
		p.box(x, 300, 162, 2, M.GOLD)
		p.row(10, 16, 0, x + 6, 304, 3, 3, M.GOLD)
	for g: Array in [[3494, 0.7], [3612, 0.85], [3748, 0.62], [3866, 0.95]]: gauge(p, g[0], 330, 13, g[1], true)
	# Bands on the legs and the throat.
	for y: int in [400, 480]:
		p.box(3433, y, 46, 8, M.COPPER)
		p.box(3433, y, 46, 2, M.GOLD)
		p.box(3881, y, 46, 8, M.COPPER)
		p.box(3881, y, 46, 2, M.GOLD)
	for y: int in [398, 440, 482]:
		p.box(3624, y, 6, 8, M.COPPER)
		p.box(3730, y, 6, 8, M.COPPER)
	p.box(3622, 500, 8, 5, M.COPPER)
	p.box(3730, 500, 8, 5, M.COPPER)
	# Tank walls get their pilasters on the dry side only, and to the west
	# they stop short of the crown landing.
	for y: int in range(210, 288, 38):
		p.box(3460, y, 8, 30, M.TEAL)
		p.box(3460, y, 3, 30, M.QUAY)
		p.box(3458, y + 30, 10, 8, M.GOLD)
	for y: int in range(112, 288, 44):
		p.box(3892, y, 10, 36, M.TEAL)
		p.box(3897, y, 5, 36, M.QUAY)
		p.box(3892, y + 36, 14, 8, M.GOLD)
	p.box(3888, 100, 18, 12, M.COPPER)
	p.box(3888, 100, 18, 2, M.GOLD)
	# Cloud pier: a cantilever off the east leg, good for one landing.
	Parts.girder(p, 3924, 292, 216, 14, "play_steel", 36)
	p.box(3924, 290, 216, 2, M.ROAD)
	p.box(4136, 292, 4, 8, M.CYAN)
	p.box(4112, 306, 20, 2, M.CYAN)
	for t: Array in [[14, M.IRON], [8, M.COPPER]]: p.line(Vector2(3926, 392), Vector2(4040, 306), t[0], t[1])
	p.box(3924, 376, 10, 34, M.COPPER)
	_samples(p, 4076, 290)
	# Underworld: a crypt for the wheel, a lower one for the pumps.
	_vault(p, 3476, 3884, 680, 84, 14, 4, M.BRICK, [M.COPPER, 104])
	_vault(p, 3924, 4192, 680, 58, 14, 4, M.BRICK, [M.COPPER, 104])
	for f: Array in [[3476, 408], [3924, 268]]:
		Parts.slab(p, f[0], 972, f[1], "play_concrete", 9)
		p.box(f[0], 981, f[1], 31, M.BASALT)
		p.box(f[0], 990, f[1], 3, M.IRON)
		p.row(f[1] / 34, 34, 0, f[0] + 10, 981, 14, 9, M.IRON)
	Parts.mass(p, 4192, 680, 38, 332, "play_concrete", 5, 60)
	for x: int in [3436, 3884]:
		for y: int in [772, 880]:
			p.box(x - 1, y, 42, 9, M.COPPER)
			p.box(x - 1, y, 42, 2, M.GOLD)
	for l: Array in [[3476, 1], [3878, -1], [3924, 1], [4186, -1]]:
		p.box(l[0], 786, 6, 3, M.IRON)
		p.box(l[0] + (4 if l[1] > 0 else 0), 789, 2, 8, M.AMBER)


## The toy: samples. Rain, snow and a sandstorm, corked, one shelf, no lid on
## what happens if a shell finds them.
static func _samples(p: Kit.Brush, x: int, foot: int) -> void:
	p.box(x - 4, foot - 4, 62, 4, M.WALNUT)
	for i: int in 3:
		var left := x + i * 19
		p.box(left, foot - 26, 16, 22, M.GLASS)
		p.box(left + 2, foot - 24, 12, 18, 0)
		p.box(left + 4, foot - 32, 8, 6, M.GLASS)
		p.box(left + 6, foot - 32, 4, 8, 0)
		p.box(left + 4, foot - 35, 8, 3, 91)
		p.box(left + 2, foot - 24 + [2, 7, 5][i], 12, 18 - [2, 7, 5][i], [M.WATER, 23, 2][i])
	p.box(x - 4, foot - 30, 2, 26, M.WALNUT)
	p.box(x + 56, foot - 30, 2, 26, M.WALNUT)
