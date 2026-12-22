extends RefCounted
## Cinder Stair. A foundry on a staircase, built around a blast furnace that
## was here first and is asleep. The night shift pours when it dribbles, casts
## teapots from the result, and toasts crumpets in the vaults underneath.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const Fen = preload("res://scripts/depth/workbench_kettle_glass_fen.gd")
const Air = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const DARK := 27
const LAVA := 8
const FLAME := 6
const ROCK := 100
## Boiler iron, dark to light; limbs make do with three.
const IRON := [27, 26, 50, 51, 113]
const LIMB := [27, 50, 51]
## One step towards a furnace mouth.
const EMBER := {27:84, 26:84, 84:85, 85:29, 29:48, 57:48, 48:53, 53:194, 89:186, 186:53, 50:89, 117:48, 51:91,
	91:87, 113:87, 87:124, 31:91, 58:87, 100:85, 104:125, 194:139, 20:91, 140:89, 63:89, 138:124, 7:91}
## Boiler plate over a fire: soot, dull red, bright red.
const HOT := {27:84, 26:85, 50:85, 117:85, 51:48, 113:53, 84:85, 85:29, 89:48, 29:48, 48:53, 53:194}
const PARTS := ["_beyond", "_middle", "_terrace", "_dragon", "_ladle", "_teapots", "_stacks", "_bridge", "_toast", "_hearths", "_baths", "_bunker", "_nursery", "_ground", "_urn"]


static func furnish(kit: Kit) -> void:
	var from := {}
	for id: String in Kit.PLANES: from[id] = kit.rows[id].size()
	_beyond(kit)
	_middle(kit)
	for part: Callable in [_terrace, _dragon, _ladle, _teapots, _stacks, _bridge, _toast, _hearths, _baths, _bunker]:
		var near: int = kit.rows.scripted.size()
		part.call(kit)
		Fen.settle(kit, "scripted", near)
	_nursery(kit)
	_ground(kit)
	_urn(kit)
	for id: String in Kit.PLANES: Fen.tidy(kit, id, from[id])


## Sparks over the ladle, in plane cells.
static func air() -> Array:
	var sparks := Air.make_effect("suspended_dust", "scripted", Rect2i(5612, 430, 96, 116), 22, "cinder_sparks")
	sparks.count = 16
	sparks.speed = 14.0
	sparks.strength = 0.8
	sparks.direction = [0.12, -1.0]
	sparks.colour = [1.0, 0.62, 0.2, 0.9]
	return [sparks]


static func toys() -> Array:
	return []


# ------------------------------------------------------------ small things

## Seated, feet dangling or on the floor. `y` is the seat.
static func seated(b: Kit.Brush, x: int, y: int, coat: int, dir := 1, hat := 87, boots := DARK) -> void:
	b.box(x, y - 8, 5, 8, coat)
	b.box(x + (2 if dir > 0 else -3), y - 2, 6, 2, boots)
	b.box(x + (6 if dir > 0 else -3), y, 2, 6, boots)
	b.box(x + 1, y - 11, 3, 3, 87)
	b.box(x + (1 if dir > 0 else -1), y - 12, 5, 1, hat)
	b.box(x + 1, y - 14, 3, 2, hat)


## A teapot of any size. tones run dark to light.
static func teapot(e: Fen.Easel, x: float, foot: float, r: float, tones: Array) -> void:
	e.stroke(Fen.bend(Vector2(x + r * 0.7, foot - r * 0.5), Vector2(x + r * 1.3, foot - r * 0.5), Vector2(x + r * 1.2, foot - r * 1.2), Vector2(x + r * 1.75, foot - r * 1.55), 8), r * 0.2, r * 0.14, tones[1])
	e.stroke(Fen.bend(Vector2(x - r * 0.8, foot - r * 1.3), Vector2(x - r * 1.8, foot - r * 1.5), Vector2(x - r * 1.7, foot - r * 0.3), Vector2(x - r * 0.8, foot - r * 0.4), 9), r * 0.12, r * 0.12, tones[0])
	e.form(x, foot - r * 0.82, r, r * 0.82, tones)
	e.box(x - r * 0.5, foot - r * 1.68, r, r * 0.16, tones[2])
	e.disc(x, foot - r * 1.85, r * 0.17, r * 0.17, tones[tones.size() - 1])


## Leaping fire in four flat inks, hottest last.
static func fire(e: Fen.Easel, x: float, foot: float, half: float, tall: float, seed: int) -> void:
	var random := Parts.rng(seed)
	for q: Array in [[1.0, 29], [0.82, 135], [0.6, LAVA], [0.36, FLAME]]:
		var k: float = q[0]
		var points: Array = [Vector2(x - half * k, foot)]
		for i: int in 7:
			var u := (i + 0.5) / 7.0
			var y: float = tall * k * (0.35 + 0.65 * sin(u * PI)) * (1.0 if i % 2 else 0.55) * random.randf_range(0.85, 1.1)
			points.append(Vector2(x + lerpf(-half, half, u) * k, foot - y))
		points.append(Vector2(x + half * k, foot))
		e.poly(points, q[1])


## A braced tower in long bays. Parts.mast is finer, and dearer.
static func _lattice(b: Kit.Brush, x: int, y: int, w: int, h: int, bays: int, role: String) -> void:
	var t := Parts.tones(role)
	var was := b.step
	b.step = 6
	for i: int in bays:
		var a := y + i * h / bays
		var c := y + (i + 1) * h / bays
		b.line(Vector2(x + 2 if i % 2 else x + w - 2, a), Vector2(x + w - 2 if i % 2 else x + 2, c), 3, t[1])
		b.box(x, a, w, 3, t[1])
	b.step = was
	for side: int in [x, x + w - 4]:
		b.box(side, y, 4, h, t[2])
		b.box(side, y, 1, h, t[4])


# ---------------------------------------------------------------- distance

## Far: the hill the foundry borrowed its fire from, in two hazy tones.
static func _beyond(kit: Kit) -> void:
	var b := kit.at("background", 6190, 640)
	b.step = 4
	var line := [Vector2(-330, 0), Vector2(-250, -44), Vector2(-150, -128), Vector2(-74, -222), Vector2(-44, -270)]
	var east := [Vector2(40, -262), Vector2(84, -206), Vector2(160, -120), Vector2(270, -46), Vector2(380, 0)]
	b.poly(line + [Vector2(-20, -258), Vector2(12, -270)] + east, 155)
	b.poly([Vector2(-20, -258), Vector2(12, -270)] + east + [Vector2(150, 0), Vector2(74, -96), Vector2(20, -180)], 19)
	b.box(-40, -262, 76, 5, 14)
	b.box(-24, -262, 36, 5, 194)


## Middle: the pouring sheds. Low behind the sleeper so its back stays on sky.
static func _middle(kit: Kit) -> void:
	# West shed: saw roof, tall arched windows with something hot behind them.
	var e := Fen.Easel.new(Rect2i(-190, -300, 312, 300), 3)
	e.box(-180, -210, 288, 210, 57)
	for i: int in 4:
		var x := -180 + i * 72
		e.poly([Vector2(x, -208), Vector2(x + 72, -208), Vector2(x + 72, -258)], 85)
		e.poly([Vector2(x + 44, -210), Vector2(x + 66, -210), Vector2(x + 66, -246)], 148)
		e.box(x + 69, -260, 4, 52, 48)
	e.box(-184, -212, 296, 6, 48)
	e.box(-184, -206, 296, 4, 84)
	for i: int in 4:
		var x := -180 + i * 72
		e.box(x - 3, -202, 9, 202, 85)
		e.box(x - 3, -202, 2, 202, 48)
		e.disc(x + 38, -140, 21, 26, 84, -1.0, 0.0)
		e.box(x + 17, -140, 42, 78, 84)
		e.disc(x + 38, -138, 18, 22, 85, -1.0, 0.0)
		e.box(x + 20, -138, 36, 74, 85)
	e.on = {85:true}
	e.glow(-40, -70, 150, 90, 2, {85:29, 29:48})
	e.on = {}
	# The pour lights this end of the shed.
	e.glow(128, -122, 120, 104, 2, {57:48, 48:53, 85:29, 84:85, 148:182})
	for i: int in 4:
		var x := -180 + i * 72
		e.box(x + 37, -160, 3, 96, 84)
		for y: int in [-138, -112, -88]: e.box(x + 20, y, 36, 3, 84)
	e.hang(kit.at("effects", 5620, 720))
	# Low sheds behind the sleeper, then a hopper house to the east.
	var b := kit.at("effects", 6130, 760)
	b.box(-330, -120, 640, 200, 57)
	b.box(-330, -122, 640, 3, 48)
	b.box(-330, -119, 640, 6, 85)
	for i: int in 9:
		b.box(-316 + i * 70, -96, 26, 40, 84)
		b.box(-314 + i * 70, -94, 22, 36, 29 if i % 3 else 85)
		b.box(-304 + i * 70, -94, 2, 36, 84)
		b.box(-314 + i * 70, -78, 22, 2, 84)
	# Second row of stacks, taller than the first.
	for s: Array in [[6330, 420, 26], [6402, 350, 20]]:
		var c := kit.at("effects", s[0], 700)
		var w: int = s[2]
		c.poly([Vector2(-w, 0), Vector2(w, 0), Vector2(w * 0.72, -s[1]), Vector2(-w * 0.72, -s[1])], 57)
		c.poly([Vector2(w * 0.35, 0), Vector2(w, 0), Vector2(w * 0.72, -s[1]), Vector2(w * 0.3, -s[1])], 85)
		c.box(-w, -s[1] - 4, w * 2, 10, 85)
		c.box(-w, -s[1] - 4, w * 2, 2, 182)
		for y: int in range(-s[1] + 40, -60, 70): c.box(-w, y, w * 2, 3, 84)
	# What the stacks have to say, drifting east.
	for q: Array in [[6330, 268, 1.0, 5], [6408, 342, 0.6, 3]]:
		var random := Parts.rng(q[3])
		var c := kit.at("effects", q[0], q[1])
		c.step = 4
		for lit: int in [156, 14]:
			random.seed = q[3]
			for i: int in 8:
				var r := int((9 + i * 5) * float(q[2]) * random.randf_range(0.8, 1.2))
				var up := Vector2(i * i * 2.6 + i * 6, -i * 15 - 4) * float(q[2])
				var off := 0 if lit == 156 else 5
				c.disc(int(up.x) - off, int(up.y) + off, r * 5 / 4, r, lit)


# ---------------------------------------------------------------- the hero

static func _terrace(kit: Kit) -> void:
	var b := kit.at("scripted", 6170, 700)
	# Stepped underneath, so it never shows through the vaults.
	for q: Array in [[-266, 170, 52], [-100, 164, 102], [60, 240, 132]]: Parts.mass(b, q[0], 0, q[1], q[2], "concrete", 12, 90)
	b.box(-272, -4, 578, 8, 27)
	b.box(-272, -4, 578, 2, 138)
	b.box(-272, -2, 578, 3, 58)
	b.step = 4
	# Flues under the bed, warmer the nearer they are to the belly.
	for q: Array in [[-66, 24, 26, 28], [10, 30, 30, 36], [98, 40, 32, 44], [190, 56, 34, 50]]:
		b.arc(q[0], q[1] + 16, q[2], 16, 0, 84, -1.0, 0.0)
		b.box(q[0] - q[2], q[1] + 16, q[2] * 2, q[3], 84)
		b.arc(q[0], q[1] + 18, q[2] - 5, 14, 0, 29, -1.0, 0.0)
		b.box(q[0] - q[2] + 5, q[1] + 18, q[2] * 2 - 10, q[3], 29)
		b.arc(q[0], q[1] + 32, q[2] - 10, 12, 0, 48, -1.0, 0.0)
		b.arc(q[0], q[1] + 40, q[2] - 14, 12, 0, 135, -1.0, 0.0)
		b.box(q[0] - q[2] + 14, q[1] + 40, q[2] * 2 - 28, q[3] - 20, LAVA)
		for k: int in 3: b.box(q[0] - q[2] / 2 - 1 + k * q[2] / 2, q[1] + 4, 3, q[3] + 12, 27)


static func _dragon(kit: Kit) -> void:
	var b := kit.at("scripted", 6100, 600)
	var e := Fen.Easel.new(Rect2i(-180, -264, 560, 368), 4)
	# Its spines are the furnace stacks, brick with a glowing lip.
	for q: Array in [[74, -70, 60, 12], [118, -84, 86, 15], [168, -84, 74, 14], [214, -66, 60, 12], [254, -36, 42, 10]]:
		var x: float = q[0]
		var top: float = q[1] - q[2]
		e.poly([Vector2(x - q[3], q[1] + 30), Vector2(x + q[3], q[1] + 30), Vector2(x + q[3] * 0.72, top), Vector2(x - q[3] * 0.72, top)], 57)
		e.poly([Vector2(x + q[3] * 0.2, q[1] + 30), Vector2(x + q[3], q[1] + 30), Vector2(x + q[3] * 0.72, top), Vector2(x + q[3] * 0.2, top)], 85)
		e.box(x - q[3] * 0.72 + 1, top, 3, q[2] + 20, 48)
		e.box(x - q[3], top - 3, q[3] * 2, 9, 85)
		e.box(x - q[3], top - 3, q[3] * 2, 3, 53)
		e.box(x - q[3] * 0.5, top - 6, q[3], 3, 135)
	# Tail: down off the bed, round, and up again with a lamp on the end.
	var tail := Fen.bend(Vector2(250, 60), Vector2(330, 130), Vector2(372, 60), Vector2(338, 8), DARK)
	e.limb(tail, 30, 7, LIMB)
	e.poly([Vector2(338, 14), Vector2(318, -8), Vector2(334, -34), Vector2(354, -10)], 85)
	e.poly([Vector2(336, 8), Vector2(323, -8), Vector2(334, -28)], 48)
	# Neck, then the great boiler of a body over its root.
	var neck := Fen.bend(Vector2(88, -44), Vector2(30, -300), Vector2(-92, -270), Vector2(-118, -150), 20)
	e.limb(neck, 46, 24, [27, 26, 50, 51])
	_rings(e, neck, 46, 24, Vector2(-30, -110))
	e.form(136, 2, 164, 102, IRON)
	# Plate seams follow the barrel.
	for k: float in [0.5]:
		var seam: Array = []
		for i: int in 13:
			var a := -PI * 0.5 + PI * i / 12.0
			seam.append(Vector2(136 + k * 160 + cos(a) * 18, 2 + sin(a) * 100 * sqrt(1.0 - k * k)))
		e.inside = true
		e.stroke(seam, 1.0, 1.0, DARK)
		for i: int in range(1, 12, 2):
			var p: Vector2 = seam[i]
			e.dot(floori((p.x + 6 - e.x0) / e.u), floori((p.y - e.y0) / e.u), 51 if p.x < 160 else 117)
		e.inside = false
	_belly(e)
	_haunch(e)
	_wing(e)
	_paw(e)
	e.outline(DARK, {LAVA:true, FLAME:true, 135:true})
	e.hang(b, DARK)
	var h := Fen.Easel.new(Rect2i(-300, -262, 240, 190), 3)
	_head(h)
	h.outline(DARK, {LAVA:true, FLAME:true, 135:true})
	h.hang(b, DARK)
	_bear(b)
	_bedside(b)


## Hoops across a limb, with copper scutes on the side facing `throat`.
static func _rings(e: Fen.Easel, points: Array, r0: float, r1: float, throat: Vector2) -> void:
	var count := points.size() - 1
	for i: int in range(1, count):
		var p: Vector2 = points[i]
		var along: Vector2 = (points[i + 1] - points[i - 1]).normalized()
		var side := along.orthogonal()
		if side.dot(throat - p) < 0: side = -side
		var r := lerpf(r0, r1, float(i) / count)
		var next: Vector2 = points[i + 1]
		e.inside = true
		e.poly([p + side * r * 0.52, p + side * r, next + side * r * 0.98, next + side * r * 0.52], [48, 53][i % 2])
		e.stroke([p + side * r * 0.52, p + side * r], 1.0, 1.0, 85)
		e.inside = false
		if i % 2 == 0: e.stroke([p - side * r * 0.94, p + side * r * 0.5], 1.0, 1.0, DARK)


static func _haunch(e: Fen.Easel) -> void:
	e.disc(232, 46, 74, 62, DARK)
	e.form(234, 46, 70, 58, IRON)
	e.limb([Vector2(268, 84), Vector2(222, 90), Vector2(176, 90)], 17, 14, LIMB)
	for i: int in 3: e.poly([Vector2(172, 78 + i * 8), Vector2(152, 84 + i * 7), Vector2(172, 86 + i * 8)], 125)
	for a: float in [0.7, 1.4, 2.1]: e.box(234 - cos(a) * 58, 46 - sin(a) * 47, 4, 4, 113)


## The tap hole and the fire it sleeps on.
static func _belly(e: Fen.Easel) -> void:
	e.on = {27:true, 26:true, 50:true, 117:true, 51:true, 113:true}
	e.glow(76, 44, 96, 84, 2, HOT)
	e.on = {}
	e.disc(76, 46, 52, 54, 84)
	e.disc(76, 46, 49, 51, 104)
	for i: int in 13:
		var a := TAU * i / 13.0
		e.stroke([Vector2(76 + cos(a) * 40, 46 + sin(a) * 42), Vector2(76 + cos(a) * 50, 46 + sin(a) * 52)], 1.0, 1.0, 84)
	e.disc(76, 46, 40, 42, 85)
	e.disc(76, 48, 37, 39, 29)
	e.disc(76, 54, 34, 32, 135)
	e.disc(76, 62, 32, 24, LAVA)
	e.disc(76, 66, 22, 14, FLAME)
	for x: int in [-24, -8, 8, 24]:
		var rib := Fen.bend(Vector2(76 + x, 6 + absi(x) * 0.4), Vector2(76 + x * 1.5, 34), Vector2(76 + x * 1.5, 60), Vector2(76 + x, 88 - absi(x) * 0.4), 8)
		e.stroke(rib, 3.0, 3.0, 84)
		e.stroke(rib, 1.0, 1.0, 29, Vector2(-1.2, 0))


## Folded sheet copper, patched, scalloped along the lower edge.
static func _wing(e: Fen.Easel) -> void:
	var root := Vector2(112, -66)
	var tips := [Vector2(292, 34), Vector2(236, 22), Vector2(190, 8), Vector2(150, -8)]
	var edge: Array = [root, Vector2(196, -104), Vector2(270, -62)]
	for i: int in tips.size():
		edge.append(tips[i])
		if i < tips.size() - 1: edge.append((tips[i] as Vector2).lerp(tips[i + 1], 0.5) + Vector2(4, -20))
	e.poly(edge, 85)
	e.poly([root, Vector2(196, -104), Vector2(270, -62), Vector2(278, -30), Vector2(200, -62)], 48)
	e.poly([root, Vector2(196, -104), Vector2(240, -78), Vector2(190, -84)], 53)
	for i: int in tips.size():
		var t: Vector2 = tips[i]
		e.stroke(Fen.bend(root, root.lerp(t, 0.4) - Vector2(-12, 26), root.lerp(t, 0.8) - Vector2(-10, 20), t, 10), 3.0, 1.0, DARK)
		e.stroke(Fen.bend(root, root.lerp(t, 0.4) - Vector2(-12, 28), root.lerp(t, 0.8) - Vector2(-10, 22), t, 10).slice(0, 8), 1.0, 1.0, 194)
	e.box(222, -48, 21, 15, 54)
	for q: Vector2 in [Vector2(222, -48), Vector2(240, -48), Vector2(222, -36), Vector2(240, -36)]: e.box(q.x, q.y, 3, 3, DARK)
	e.disc(112, -64, 11, 11, DARK)
	e.disc(111, -66, 8, 8, 51)


## One arm out over the edge of the bed, round a bear.
static func _paw(e: Fen.Easel) -> void:
	e.limb(Fen.bend(Vector2(28, 26), Vector2(-18, 40), Vector2(12, 88), Vector2(-34, 88), 10), 22, 13, LIMB)


static func _bear(b: Kit.Brush) -> void:
	var e := Fen.Easel.new(Rect2i(-84, 40, 60, 62), 2)
	for q: Array in [[-56, 82, 17, 17], [-68, 50, 6, 6], [-42, 50, 6, 6], [-55, 60, 15, 13], [-74, 80, 6, 8], [-68, 97, 8, 5], [-44, 97, 8, 5]]:
		e.disc(q[0], q[1], q[2], q[3], 84)
		e.disc(q[0], q[1], q[2] - 2, q[3] - 2, 91)
		e.disc(q[0] - 2, q[1] - 2, q[2] * 0.6, q[3] * 0.6, 87)
	e.disc(-56, 65, 6, 4, 125)
	for x: int in [-62, -50]: e.box(x, 57, 2, 3, DARK)
	e.box(-57, 62, 4, 2, DARK)
	e.poly([Vector2(-55, 73), Vector2(-66, 68), Vector2(-66, 79)], 182)
	e.poly([Vector2(-55, 73), Vector2(-44, 68), Vector2(-44, 79)], 182)
	for i: int in 3: e.poly([Vector2(-30, 78 + i * 7), Vector2(-48, 83 + i * 6), Vector2(-30, 85 + i * 7)], 125)
	e.hang(b, 84)


static func _head(e: Fen.Easel) -> void:
	# Lower jaw, the light between, then the long skull on top.
	e.poly([Vector2(-120, -122), Vector2(-256, -104), Vector2(-266, -96), Vector2(-250, -86), Vector2(-124, -86)], 26)
	e.poly([Vector2(-130, -95), Vector2(-256, -95), Vector2(-250, -86), Vector2(-130, -86)], 48)
	e.poly([Vector2(-150, -124), Vector2(-268, -116), Vector2(-266, -102), Vector2(-150, -110)], 29)
	e.poly([Vector2(-180, -120), Vector2(-268, -114), Vector2(-266, -103), Vector2(-180, -110)], 135)
	e.poly([Vector2(-222, -114), Vector2(-268, -110), Vector2(-266, -103), Vector2(-222, -107)], LAVA)
	e.form(-128, -152, 46, 44, IRON)
	e.poly([Vector2(-128, -194), Vector2(-176, -188), Vector2(-212, -160), Vector2(-250, -160), Vector2(-274, -146), Vector2(-277, -128), Vector2(-268, -116), Vector2(-128, -122)], 50)
	e.poly([Vector2(-128, -194), Vector2(-176, -188), Vector2(-212, -160), Vector2(-250, -160), Vector2(-274, -146), Vector2(-250, -148), Vector2(-208, -148), Vector2(-172, -168), Vector2(-128, -176)], 51)
	e.poly([Vector2(-134, -192), Vector2(-176, -186), Vector2(-212, -159), Vector2(-250, -159), Vector2(-210, -154), Vector2(-174, -179)], 113)
	e.poly([Vector2(-277, -130), Vector2(-268, -116), Vector2(-128, -122), Vector2(-128, -132), Vector2(-260, -126)], 26)
	# Riveted muzzle band and a warm nostril.
	e.box(-226, -158, 3, 36, 26)
	e.box(-222, -156, 3, 32, 117)
	for y: int in [-152, -142, -132]: e.box(-222, y, 3, 3, 113)
	e.form(-260, -152, 15, 12, IRON)
	e.disc(-265, -150, 5, 4, 135)
	for i: int in 6:
		var x := -258 + i * 17
		e.poly([Vector2(x - 5, -117), Vector2(x + 5, -118), Vector2(x, -104)], 125)
	# Lid down, lashes out.
	e.disc(-178, -154, 22, 18, 26)
	e.disc(-178, -158, 19, 14, 117, -1.0, 0.5)
	e.disc(-182, -163, 12, 7, 51)
	e.stroke(Fen.bend(Vector2(-202, -157), Vector2(-195, -138), Vector2(-161, -138), Vector2(-154, -157), 12), 1.0, 1.0, 125)
	for q: Array in [[-196, -146, -205, -137], [-178, -142, -178, -130], [-160, -146, -151, -137]]: e.stroke([Vector2(q[0], q[1]), Vector2(q[2], q[3])], 1.0, 1.0, 125)
	e.glow(-262, -92, 60, 40, 1, HOT)
	# Horns and a frill of an ear.
	for q: Array in [[-142, -188, -84, -236, 10], [-120, -182, -62, -208, 8]]:
		e.limb(Fen.bend(Vector2(q[0], q[1]), Vector2(q[0] + 8, q[1] - 28), Vector2(q[2] - 26, q[3] + 8), Vector2(q[2], q[3]), 9), q[4], 2, [84, 87, 124, 125])
	e.poly([Vector2(-128, -146), Vector2(-94, -174), Vector2(-98, -152), Vector2(-78, -146), Vector2(-98, -134), Vector2(-92, -112), Vector2(-124, -126)], 85)
	e.poly([Vector2(-126, -144), Vector2(-100, -166), Vector2(-104, -149), Vector2(-88, -145), Vector2(-106, -138)], 48)


## Pillow, prop, and the person with the feather.
static func _bedside(b: Kit.Brush) -> void:
	for x: int in [-186, -138]:
		_lattice(b, x, -62, 16, 160, 5, "yellow")
		b.plate(x - 5, 90, 26, 10, [84, 147, 2])
	b.step = 2
	Parts.girder(b, -204, -66, 104, 14, "yellow", 26)
	b.box(-206, -88, 104, 22, 51)
	b.box(-204, -89, 100, 20, 107)
	b.box(-198, -91, 86, 4, 107)
	b.box(-204, -76, 100, 7, 23)
	for i: int in 3: b.box(-186 + i * 32, -86, 4, 16, 182)
	for x: int in [-210, -106]: b.box(x, -86, 5, 14, 182)
	# Crumbs of coal, a shovel, and someone taking its temperature.
	Fen.person(b, 8, 100, 63, 1, 2, 2)
	b.line(Vector2(14, 90), Vector2(34, 82), 2, 87)
	b.box(32, 78, 8, 6, 113)


# ------------------------------------------------------------ pour and cast

static func _ladle(kit: Kit) -> void:
	var b := kit.at("scripted", 6100, 600)
	_lattice(b, -626, -206, 26, 330, 5, "steel")
	b.plate(-631, -212, 36, 10, [50, 117, 113])
	b.line(Vector2(-598, -150), Vector2(-556, -200), 7, 117)
	b.step = 2
	var hook := Parts.crane(b, -652, -226, 430, 329, 8)
	b.disc(hook.x, hook.y + 2, 6, 6, 147)
	b.disc(hook.x, hook.y + 2, 3, 3, DARK)
	b.step = 4
	for x: int in [-48, 48]:
		b.line(Vector2(hook.x, hook.y + 6), Vector2(hook.x + x, 0), 4, DARK)
	b.step = 2
	# Bucket: iron, hooped in brass, brim full.
	var e := Fen.Easel.new(Rect2i(-60, -118, 124, 130), 2)
	e.poly([Vector2(-46, -44), Vector2(46, -44), Vector2(36, 8), Vector2(-36, 8)], 50)
	e.poly([Vector2(-46, -44), Vector2(-22, -44), Vector2(-18, 8), Vector2(-36, 8)], 117)
	e.poly([Vector2(-42, -44), Vector2(-34, -44), Vector2(-28, 8), Vector2(-33, 8)], 113)
	e.poly([Vector2(26, -44), Vector2(46, -44), Vector2(36, 8), Vector2(20, 8)], 26)
	e.on = {50:true, 117:true, 113:true, 26:true}
	e.glow(4, -46, 60, 34, 1, HOT)
	e.on = {}
	for y: int in [-34, -6]:
		var half := 46 - (y + 44) * 10 / 52
		e.box(-half - 1, y, half * 2 + 2, 6, 136)
		e.box(-half - 1, y, half * 2 + 2, 2, 2)
	e.box(-50, -50, 100, 7, 136)
	e.box(-50, -50, 100, 2, 139)
	e.disc(0, -50, 45, 9, 135, -1.0, 0.0)
	e.disc(0, -50, 40, 7, LAVA, -1.0, 0.0)
	e.disc(8, -50, 20, 5, FLAME, -1.0, 0.0)
	# The pour itself, slightly unsteady, with a splash.
	e.box(26, -110, 12, 58, 135)
	e.box(28, -116, 8, 64, LAVA)
	e.box(30, -96, 4, 44, FLAME)
	for q: Array in [[14, -62], [44, -60], [20, -72]]: e.box(q[0], q[1], 3, 3, 135)
	for x: int in [-52, 48]:
		e.disc(x, -30, 6, 6, 84)
		e.disc(x, -30, 4, 4, 2)
	e.hang(b.moved(hook.x, 28))
	# A tickler on a bosun's chair, employed for the feather.
	b.box(-354, -206, 1, 50, DARK)
	b.box(-338, -206, 1, 50, DARK)
	b.box(-357, -156, 22, 3, 147)
	seated(b, -350, -156, 182, 1, 2)
	b.line(Vector2(-344, -162), Vector2(-306, -152), 1, 87)
	b.poly([Vector2(-310, -158), Vector2(-284, -150), Vector2(-278, -144), Vector2(-306, -148)], 107)


## Six teapots on a belt, white hot at the ladle, ready for tea at the far end.
static func _teapots(kit: Kit) -> void:
	var b := kit.at("scripted", 5580, 590)
	var e := Fen.Easel.new(Rect2i(-160, -51, 300, 54), 3)
	var heat := [[26, 50, 117, 113], [84, 26, 50, 117], [84, 85, 29, 48], [85, 29, 48, 53], [48, 53, 135, 2], [53, 135, 139, 125]]
	for i: int in 6: teapot(e, -112 + i * 43, 0, 14 + i % 2, heat[i])
	e.hang(b)
	Parts.girder(b, -148, 6, 284, 12, "steel", 32)
	b.box(-150, 0, 288, 6, DARK)
	b.box(-150, 0, 288, 2, 51)
	for i: int in 8:
		b.box(-143 + i * 38, 3, 8, 7, 117)
		b.box(-140 + i * 38, 5, 2, 2, DARK)
	for x: int in [-140, -46, 60, 124]:
		b.tube(x, 18, 8, 130, [50, 117, 113])
		b.box(x - 3, 18, 14, 4, 51)
	Parts.rail(b, -146, 62, 282, "yellow", 10)
	Parts.slab(b, -150, 62, 290, "dark", 7)
	Fen.person(b, 86, 62, 53, 1, 1, 2)
	b.line(Vector2(92, 47), Vector2(104, 8), 1, 113)
	Fen.person(b, -20, 62, 146, -1, 0)
	Fen.person(b, -120, 62, 63, 1, 0)
	# Quality control. It pours.
	seated(b, -147, 0, 53, 1, 182)
	b.box(-140, -9, 4, 4, 107)


# --------------------------------------------------------------- the stacks

static func _stacks(kit: Kit) -> void:
	var tall := 690
	var w := 27
	var b := kit.at("scripted", 6512, 501)
	var top := -tall / 2
	var e := Fen.Easel.new(Rect2i(-w - 12, top - 12, w * 2 + 24, tall + 14), 3)
	for k: Array in [[-1.0, 1.0, 57], [-0.92, -0.3, 48], [-0.8, -0.62, 53], [0.4, 1.0, 85], [0.8, 1.0, 84]]:
		e.poly([Vector2(k[0] * w * 0.74, top), Vector2(k[1] * w * 0.74, top), Vector2(k[1] * w, tall / 2), Vector2(k[0] * w, tall / 2)], k[2])
	for y: int in range(top + 60, tall / 2 - 30, 92):
		e.inside = true
		e.box(-w - 4, y, w * 2 + 8, 6, 50)
		e.box(-w - 4, y, w * 2 + 8, 2, 113)
		e.inside = false
	e.poly([Vector2(-w * 0.74, top + 26), Vector2(w * 0.74, top + 26), Vector2(w * 0.98, top + 10), Vector2(-w * 0.98, top + 10)], 85)
	e.box(-w, top, w * 2, 12, 57)
	e.box(-w, top, w * 0.7, 12, 48)
	e.box(-w - 2, top - 3, w * 2 + 4, 4, 194)
	e.hang(b)
	b.box(-w, tall / 2, w * 2, 36, 57)
	for x: int in [5, 13]: b.box(x, top + 12, 1, tall - 40, 113)
	for y: int in range(top + 18, tall / 2 - 30, 45): b.box(6, y, 7, 1, 113)
	# Firing door at the foot, and a bracket where the soot is counted.
	var c := kit.at("scripted", 6512, 790)
	c.arc(0, 14, 14, 16, 0, 84, -1.0, 0.0)
	c.box(-14, 14, 28, 24, 84)
	c.arc(0, 14, 10, 12, 0, 135, -1.0, 0.0)
	c.box(-10, 14, 20, 20, 135)
	c.box(-7, 16, 14, 12, LAVA)
	for k: int in 3: c.box(-8 + k * 7, 4, 2, 32, 84)
	c.line(Vector2(24, -96), Vector2(66, -124), 4, 50)
	Parts.slab(c, 20, -130, 56, "dark", 8)
	Parts.rail(c, 20, -130, 56)
	Fen.person(c, 48, -130, 53, -1, 0, DARK)
	c.line(Vector2(57, -122), Vector2(57, -160), 1, 87)
	c.box(51, -166, 13, 7, DARK)
	# Tops: one sweep up to the waist, one well earned rest.
	var t := kit.at("scripted", 6512, 156)
	t.box(-3, -14, 6, 12, 26)
	t.box(-2, -18, 4, 4, 87)
	t.box(-3, -20, 6, 2, DARK)
	t.line(Vector2(5, -8), Vector2(20, -52), 2, 87)
	t.disc(21, -62, 16, 13, 156)
	t.disc(17, -65, 11, 8, 107)
	t.disc(27, -56, 6, 5, 180)


## A second road for wings: a coal gantry whose crew is at lunch.
static func _bridge(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	p.truss(5716, 276, 776, 34, 48, 50, 117, 4)
	Parts.girder(p, 5712, 262, 784, 16, "play_steel", 48)
	p.box(5712, 260, 784, 2, 119)
	Parts.rail(p, 6310, 260, 184, "play_yellow", 10)
	# Towers behind it, with the near one shared by the ladle crane.
	var w := kit.at("scripted", 5726, 480)
	_lattice(w, -14, -206, 28, 420, 6, "steel")
	w.plate(-22, -210, 44, 12, [50, 117, 113])
	# Elevenses, at eleven degrees below comfortable.
	for i: int in 9:
		var x: int = 5880 + i * 21 + [0, 3, -2, 1, 4, 0, 3, -1, 2][i]
		seated(p, x, 260, [73, 84, 73, 57, 73, 85, 73, 84, 73][i], 1 if i % 3 else -1, [73, 73, 85, 73, 73, 73, 84, 73, 73][i], 95)
		if i % 2 == 0: p.box(x + 6, 250, 3, 3, 107)
	teapot_solid(p, 6090, 260)
	# Coal grab, on its way somewhere.
	p.plate(6236, 294, 34, 14, [52, 119, 118])
	for x: int in [6244, 6260]: p.box(x, 308, 2, 46, 73)
	p.plate(6238, 354, 30, 8, [52, 119, 118])
	p.poly([Vector2(6236, 362), Vector2(6270, 362), Vector2(6282, 380), Vector2(6266, 398), Vector2(6254, 384), Vector2(6242, 398), Vector2(6224, 380)], 50)
	p.poly([Vector2(6236, 362), Vector2(6246, 362), Vector2(6238, 384), Vector2(6230, 384), Vector2(6224, 380)], 113)


static func teapot_solid(p: Kit.Brush, x: int, foot: int) -> void:
	p.disc(x, foot - 7, 9, 8, 54)
	p.disc(x - 2, foot - 9, 5, 4, 127)
	p.box(x - 5, foot - 17, 10, 3, 54)
	p.box(x - 1, foot - 19, 3, 2, 118)
	p.line(Vector2(x + 7, foot - 6), Vector2(x + 15, foot - 14), 3, 54)
	p.box(x - 14, foot - 12, 6, 2, 54)
	p.box(x - 14, foot - 10, 2, 6, 54)


# ------------------------------------------------------------------- below

## [left, right, crown, floor, how much of the height is arch]
const HALLS := [[5466, 5698, 692, 806, 0.5], [5762, 6112, 768, 900, 0.42], [6176, 6474, 838, 950, 0.42], [6540, 6716, 878, 966, 0.45], [5508, 5664, 878, 952, 0.8]]


static func _surface(x: float) -> float:
	if x < 5600: return 652.0
	if x < 5880: return 652.0 + (x - 5600) * 0.25
	if x < 5980: return 722.0
	if x < 6260: return 722.0 + (x - 5980) * 0.25
	if x < 6360: return 792.0
	return minf(832.0, 792.0 + (x - 6360) * 0.25)


## Rock in place of the old brick fill, with vaults lined and floored.
static func _ground(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	for r: Array in HALLS: p.box(r[0], r[2], r[1] - r[0], r[3] - r[2], 0)
	for r: Array in [[5690, 764, 80, 42], [6104, 852, 90, 98], [6468, 902, 82, 66], [5530, 800, 22, 96]]: p.box(r[0], r[1], r[2], r[3], 0)
	var e := Fen.Easel.new(Rect2i(5440, 664, 1300, 348), 2)
	for px: int in e.w:
		var x := 5440 + px * 2
		var y := int((_surface(x) + 14 - 664) / 2)
		for py: int in range(y, e.h): e.ink[py * e.w + px] = ROCK
	for r: Array in HALLS:
		var mid: float = (r[0] + r[1]) * 0.5
		var arch: float = (r[3] - r[2]) * r[4]
		e.disc(mid, r[2] + arch, mid - r[0], arch, 0, -1.0, 0.0)
		e.box(r[0], r[2] + arch, r[1] - r[0], r[3] - r[2] - arch, 0)
	# Ways through: a stepped passage at each fall of the stair, one ladder.
	e.box(5690, 764, 80, 42, 0)
	for q: Array in [[6104, 852, 900]]:
		for i: int in 10: e.box(q[0] + i * 8, q[1] + i * 5, 8, 48, 0)
	for i: int in 9: e.box(6468 + i * 9, 902 + i * 2, 9, 46, 0)
	e.box(5530, 800, 22, 96, 0)
	e.rind(ROCK, [[9, 85], [7, 57], [2, 48]])
	# Seams of coal and quiet stones, well away from the vaults.
	var random := Parts.rng(41)
	for q: Array in [[5700, 958, 150], [5930, 972, 190], [6240, 990, 230], [5470, 1000, 120]]:
		for i: int in 5: e.box(q[0] + i * 7, q[1] - 6 + i * 3, q[2] - i * 16 + random.randi_range(-10, 10), 3, 95 if i % 2 else 50)
	# Kerbs, and joists where feet go.
	for r: Array in HALLS:
		e.box(r[0], r[3], r[1] - r[0], 4, 58)
		e.box(r[0], r[3], r[1] - r[0], 2, 113)
	e.box(5690, 806, 116, 8, 50)
	e.box(5690, 806, 116, 2, 113)
	e.box(5532, 806, 18, 10, 0)
	e.hang(p)
	Parts.rail(p, 5764, 806, 42, "play_yellow", 10)


## The staff urn. Lava on the inside, stone on the outside, tap for show.
static func _urn(kit: Kit) -> void:
	var p := kit.at("play", 6148, 838)
	p.disc(0, -20, 25, 22, 50)
	p.disc(0, -20, 23, 20, 104)
	p.disc(0, -20, 15, 12, LAVA)
	p.box(-10, -46, 20, 6, 104)
	p.box(-3, -50, 6, 4, 118)
	p.box(-16, 2, 32, 6, 50)


## Back wall with piers. Lit afterwards by whatever burns in front of it.
static func _back(half: int, tall: int, ink: int, seam: int, pier: int) -> Fen.Easel:
	var e := Fen.Easel.new(Rect2i(-half, -tall, half * 2, tall + 48), 4)
	e.box(-half, -tall, half * 2, tall + 48, ink)
	for x: int in range(-half + 20, half, pier):
		e.box(x, -tall, 12, tall, seam)
	e.box(-half, 0, half * 2, 48, seam)
	return e


static func _hearth(e: Fen.Easel, x: int, half: int, tall: int, seed: int) -> void:
	e.disc(x, -tall + half * 0.7, half + 12, half * 0.7 + 10, 85, -1.0, 0.0)
	e.box(x - half - 12, -tall + half * 0.7, half * 2 + 24, tall - half * 0.7, 85)
	e.disc(x, -tall + half * 0.7, half + 8, half * 0.7 + 6, 104, -1.0, 0.0)
	e.box(x - half - 8, -tall + half * 0.7, half * 2 + 16, tall - half * 0.7, 104)
	e.disc(x, -tall + half * 0.7, half, half * 0.7, 84, -1.0, 0.0)
	e.box(x - half, -tall + half * 0.7, half * 2, tall - half * 0.7, 84)
	fire(e, x, -4, half * 0.86, tall * 0.78, seed)
	e.box(x - half, -4, half * 2, 4, 27)


## Crumpets. Four forks, one fire, no conversation.
static func _toast(kit: Kit) -> void:
	var b := Fen.level(kit, 5582, 806, 700)
	var e := _back(150, 128, 57, 85, 62)
	e.glow(26, -30, 118, 96, 2, EMBER)
	_hearth(e, 26, 38, 74, 5)
	e.hang(b)
	b.box(-24, -80, 100, 5, 84)
	b.box(-24, -80, 100, 2, 91)
	for q: Array in [[-14, 54], [2, 2], [54, 182]]:
		b.box(q[0], -90, 8, 10, q[1])
		b.box(q[0] + 2, -92, 4, 2, q[1])
	b.disc(30, -90, 8, 8, 136)
	b.disc(30, -90, 6, 6, 125)
	b.box(30, -95, 1, 5, DARK)
	for q: Array in [[-86, 145, 1, 44], [-64, 107, 1, 34], [-42, 2, 1, 24], [94, 63, -1, 32]]:
		var x: int = q[0]
		var d: int = q[2]
		b.box(x - 1, -7, 8, 2, 91)
		b.box(x, -5, 1, 5, 84)
		b.box(x + 5, -5, 1, 5, 84)
		seated(b, x, -7, q[1], d, [2, 124, DARK, 124][(x + 90) % 4])
		var tip: int = x + (6 + q[3] if d > 0 else -q[3])
		b.line(Vector2(x + (5 if d > 0 else 0), -12), Vector2(tip, -20), 1, 107)
		b.box(tip - 2, -24, 6, 6, 91)
		b.box(tip - 1, -23, 4, 4, 125)
	# The table, and what has been achieved so far.
	b.box(-122, -14, 30, 3, 87)
	b.box(-119, -11, 3, 11, 84)
	b.box(-98, -11, 3, 11, 84)
	for i: int in 4:
		b.box(-120 + i % 2, -17 - i * 3, 11, 3, 91)
		b.box(-119 + i % 2, -17 - i * 3, 9, 1, 125)
	b.box(-104, -18, 8, 4, 107)
	b.box(-102, -20, 5, 2, 2)


static func _furnaces(b: Kit.Brush) -> void:
	var e := _back(270, 170, 57, 85, 110)
	e.glow(0, -30, 200, 104, 2, {57:48, 85:29})
	for q: Array in [[-110, 3], [0, 7], [110, 11]]: _hearth(e, q[0], 34, 84, q[1])
	e.hang(b)


## Where the big spoon is made. The city takes sugar.
static func _hearths(kit: Kit) -> void:
	_furnaces(Fen.level(kit, 5937, 900, 740, "effects"))
	var b := Fen.level(kit, 5937, 900, 740)
	Parts.pipe_run(b, [Vector2(-200, -112), Vector2(210, -112)], 9, "copper")
	for x: int in [-160, -55, 55, 160]: b.box(x, -146, 2, 30, DARK)
	# Anvil, spoon, smiths, in the shade between two fires.
	var c := b.moved(-56, 0)
	c.poly([Vector2(-18, -18), Vector2(20, -18), Vector2(10, -10), Vector2(14, 0), Vector2(-12, 0), Vector2(-8, -10)], DARK)
	c.box(-18, -18, 38, 2, 113)
	c.line(Vector2(-54, -20), Vector2(-6, -21), 3, 113)
	c.disc(10, -22, 18, 6, 135)
	c.disc(11, -23, 14, 4, FLAME)
	Fen.person(c, -62, 0, 145, 1, 2, 2)
	Fen.person(c, 32, 0, 107, -1, 1, 182)
	c.line(Vector2(31, -16), Vector2(20, -34), 2, 87)
	c.box(10, -41, 15, 8, 51)
	c.box(10, -41, 15, 2, 107)
	# Barrow and stoker.
	Fen.person(b, 38, 0, 2, 1, 2, 124)
	b.line(Vector2(43, -8), Vector2(58, -10), 2, 87)
	b.poly([Vector2(54, -14), Vector2(82, -14), Vector2(76, -4), Vector2(60, -4)], 50)
	b.arc(68, -13, 12, 6, 0, DARK, -1.0, 0.0)
	b.disc(76, -3, 4, 4, 117)
	for i: int in 4: b.disc(150 + i * 7, -4 - (i % 2) * 5, 7, 6, DARK)


## Sweeps go in black and come out pink. The water does the opposite.
static func _baths(kit: Kit) -> void:
	var b := Fen.level(kit, 6325, 950, 780)
	var e := _back(180, 110, 140, 50, 74)
	e.box(-180, -52, 360, 52, 138)
	for x: int in range(-180, 180, 40): e.box(x, -52, 4, 52, 134)
	e.box(-180, -56, 360, 4, 54)
	e.box(-180, -28, 360, 4, 54)
	for x: int in [-96, 0, 92]: e.glow(x, -84, 46, 78, 2, {134:124, 138:125})
	e.hang(b)
	for x: int in [-96, 0, 92]:
		b.box(x - 13, -90, 26, 2, DARK)
		b.box(x - 11, -88, 22, 2, Parts.LAMP_WARM)
	Parts.pipe_run(b, [Vector2(-170, -72), Vector2(170, -72)], 5, "copper")
	for i: int in 4:
		var x := -112 + i * 62
		b.box(x + 2, -70, 3, 30, 53)
		b.box(x, -42, 8, 3, 2)
		b.box(x - 20, -18, 44, 15, 50)
		b.box(x - 19, -18, 42, 13, [107, 194, 107, 145][i])
		b.box(x - 19, -8, 42, 3, 134)
		b.box(x - 22, -20, 48, 3, 2)
		for k: int in [-16, 16]: b.box(x + k, -4, 5, 4, 136)
		if i == 2: continue
		b.box(x - 9, -24, 9, 6, [26, 181, 0, 87][i])
		b.box(x - 7, -29, 6, 6, [26, 87, 0, 87][i])
		b.box(x - 8, -31, 8, 2, [DARK, 107, 0, 182][i])
		for q: Array in [[-16, 5], [3, 6], [11, 5]]: b.disc(x + q[0], -21, q[1], 4, [50, 107, 0, 107][i])
	# The third is reconsidering. Then brushes, and a towel for each stage.
	Fen.person(b, 38, 0, 26, -1, 0, DARK)
	for i: int in 3:
		b.box(118 + i * 9, -48, 1, 26, 87)
		b.box(114 + i * 9, -52, 8, 5, DARK)
	for i: int in 3: b.box(-160 + i * 12, -46, 10, 18, [DARK, 117, 107][i])
	b.box(-162, -48, 38, 2, 2)


## Coal for next door. A cat has looked into it.
static func _bunker(kit: Kit) -> void:
	var b := Fen.level(kit, 6628, 966, 780)
	var e := _back(116, 104, 85, 84, 58)
	e.glow(-46, -40, 74, 66, 2, EMBER)
	e.hang(b)
	b.box(-46, -92, 1, 20, DARK)
	b.poly([Vector2(-58, -66), Vector2(-34, -66), Vector2(-41, -74), Vector2(-51, -74)], 50)
	b.box(-52, -66, 12, 3, 139)
	b.poly([Vector2(-6, 0), Vector2(34, -48), Vector2(62, -54), Vector2(106, 0)], DARK)
	for q: Array in [[24, -34], [58, -30], [38, -18], [80, -14]]:
		b.box(q[0], q[1], 7, 4, 50)
		b.box(q[0], q[1], 4, 1, 117)
	b.poly([Vector2(26, -100), Vector2(66, -100), Vector2(56, -72), Vector2(38, -72)], 117)
	b.box(24, -100, 44, 3, 113)
	b.plate(-66, -10, 40, 10, [84, 91, 87])
	b.disc(-46, -14, 12, 6, 107)
	b.disc(-36, -17, 5, 5, 107)
	b.poly([Vector2(-41, -20), Vector2(-39, -25), Vector2(-36, -20)], 107)
	b.poly([Vector2(-36, -20), Vector2(-33, -25), Vector2(-31, -20)], 107)
	b.box(-60, -12, 12, 2, 107)
	for x: int in [-52, -47]: b.box(x, -19, 3, 5, DARK)


## Not on any plan of the works. Somebody has knitted for it.
static func _nursery(kit: Kit) -> void:
	var b := Fen.level(kit, 5586, 952, 780, "effects")
	var e := _back(150, 124, 84, 26, 60)
	e.glow(0, -24, 76, 60, 2, EMBER)
	for q: Array in [[-34, 5, 26, 8], [34, 5, 26, 8], [0, 3, 44, 12]]: e.disc(q[0], -q[1], q[2], q[3], 147)
	e.disc(-4, -8, 38, 7, 2)
	e.hang(b)
	var g := Fen.Easel.new(Rect2i(-24, -60, 50, 56), 2)
	g.form(0, -26, 17, 23, [48, 53, 194, 125])
	for y: int in range(-52, -20, 2):
		for x: int in range(-22, 24, 2):
			if g.at(x, y) and y < -22 - absi(x) / 4: g.box(x, y, 2, 2, [182, 107, 63, 107][(-y / 6) % 4])
	g.disc(0, -51, 5, 5, 182)
	g.outline(84)
	g.hang(b)
	Fen.person(b, 48, 0, 146, -1, 2, 107)
	b.box(37, -11, 6, 4, 182)
	b.disc(30, -4, 5, 4, 182)
	b.box(-56, -88, 1, 34, DARK)
	b.box(-60, -54, 9, 9, 139)
	b.box(-60, -56, 9, 2, DARK)
