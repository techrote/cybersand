extends RefCounted
## The Kettle. One copper vessel the size of a tenement, cut open over its own
## hob. A whistle organ on the lid, a carrying handle nobody could lift, the
## night shift waiting on the balconies, and a burner hall with a cat in it.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const M = preload("res://scripts/workbench_kettle.gd")
const CX := 7060
const DARK := 27


static func furnish(kit: Kit) -> void:
	var marks := {}
	for plane: String in Kit.PLANES: marks[plane] = kit.rows[plane].size()
	_beyond(kit)
	_middle(kit)
	_handle(kit)
	_towers(kit)
	_organ(kit)
	_inside(kit)
	_hob(kit)
	_shell(kit)
	_hall(kit)
	_toy(kit)
	for plane: String in Kit.PLANES: tidy(kit, plane, marks[plane])


static func air() -> Array:
	return []


# --- shared small things ----------------------------------------------------

## Drop what later paint hides completely, then join stacked rows. The picture
## stays the same cell for cell; the document gets a good deal lighter.
static func tidy(kit: Kit, plane: String, from: int) -> void:
	var rows: Array = kit.rows[plane]
	var fresh: Array = rows.slice(from)
	if fresh.is_empty(): return
	var area := Rect2i(fresh[0][0], fresh[0][1], fresh[0][2], fresh[0][3])
	for r: Array in fresh: area = area.merge(Rect2i(r[0], r[1], r[2], r[3]))
	var owner := PackedByteArray()
	owner.resize(area.size.x * area.size.y)
	var kept: Array = []
	# Last painted first: a row survives if it still finds a free cell.
	for i: int in range(fresh.size() - 1, -1, -1):
		var r: Array = fresh[i]
		var seen := false
		for y: int in range(r[1] - area.position.y, r[1] + r[3] - area.position.y):
			var at: int = y * area.size.x + r[0] - area.position.x
			var free := owner.find(0, at)
			if free < 0 or free >= at + r[2]: continue
			seen = true
			for x: int in range(free, at + r[2]): owner[x] = 1
		if seen: kept.append(r)
	kept.reverse()
	var out: Array = rows.slice(0, from)
	for r: Array in kept:
		var here := Rect2i(r[0], r[1], r[2], r[3])
		var joined := false
		for back: int in range(out.size() - 1, maxi(from, out.size() - 14) - 1, -1):
			var o: Array = out[back]
			if o[4] == r[4] and o[0] == r[0] and o[2] == r[2] and (o[1] + o[3] == r[1] or r[1] + r[3] == o[1]):
				out[back] = [o[0], mini(o[1], r[1]), o[2], o[3] + r[3], o[4]]
				joined = true
				break
			if Rect2i(o[0], o[1], o[2], o[3]).intersects(here): break
		if not joined: out.append(r)
	kit.rows[plane] = out


## Merge equal neighbouring rows, so a slow curve costs a handful of boxes.
static func spans(b: Kit.Brush, from: int, to: int, step: int, ink: int, edge: Callable) -> void:
	var last := Vector2i.ZERO
	var start := from
	var y := from
	while y <= to:
		var now := Vector2i.ZERO
		if y < to: now = edge.call(y)
		if now != last:
			if last.y > last.x: b.box(last.x, start, last.y - last.x, y - start, ink)
			last = now
			start = y
		y += step


## A shaded elliptical hoop. `outer` and `inner` count cells in from the rim.
static func bow(b: Kit.Brush, c: Vector2i, r: Vector2i, outer: int, inner: int, ink: int, side: int, top: float, bottom: float, step := 2) -> void:
	for s: int in ([-1, 1] if side == 0 else [side]):
		spans(b, int(top * r.y) / step * step, int(bottom * r.y) / step * step, step, ink, func(y: int) -> Vector2i:
			var mid := y + step * 0.5
			var u := mid / float(r.y - outer)
			if absf(u) >= 1.0: return Vector2i.ZERO
			var far := int((r.x - outer) * sqrt(1.0 - u * u)) / step * step
			var v := mid / float(r.y - inner)
			var near := int((r.x - inner) * sqrt(1.0 - v * v)) / step * step if absf(v) < 1.0 else 0
			return Vector2i(near, far) if s > 0 else Vector2i(-far, -near))


## Somebody 16 cells tall. hat: 0 cap, 1 topper, 2 bun, 3 bobble, 4 hard hat,
## 5 chef. mug: -1 left hand, 1 right hand, 0 none.
static func folk(b: Kit.Brush, x: int, foot: int, coat: int, hat := 0, mug := 0, long := false, skin := 87) -> void:
	b.box(x, foot - 4, 2, 4, DARK)
	b.box(x + 4, foot - 4, 2, 4, DARK)
	b.box(x, foot - 11, 6, 9 if long else 7, coat)
	b.box(x + 5, foot - 11, 1, 9 if long else 7, 26)
	b.box(x + 1, foot - 15, 4, 4, skin)
	match hat:
		0:
			b.box(x, foot - 16, 6, 2, 50)
			b.box(x + 5, foot - 15, 2, 1, 50)
		1:
			b.box(x + 1, foot - 21, 4, 5, DARK)
			b.box(x - 1, foot - 16, 8, 1, DARK)
			b.box(x + 1, foot - 17, 4, 1, 182)
		2:
			b.box(x, foot - 16, 5, 2, 84)
			b.box(x - 2, foot - 17, 3, 3, 84)
		3:
			b.box(x, foot - 17, 6, 2, 182)
			b.box(x, foot - 15, 6, 1, 125)
			b.box(x + 2, foot - 19, 2, 2, 125)
		4:
			b.box(x, foot - 17, 6, 2, 2)
			b.box(x - 1, foot - 15, 8, 1, 2)
		5: b.box(x, foot - 20, 6, 5, 107)
	if mug != 0:
		var hand := x + 6 if mug > 0 else x - 5
		b.box(x + 5 if mug > 0 else x - 2, foot - 10, 3, 2, coat)
		b.box(hand + 1, foot - 12, 4, 4, 107)
		b.box(hand + (5 if mug > 0 else 0), foot - 11, 1, 2, 107)
		b.box(hand + 1, foot - 12, 4, 1, 84)


## A hanging string of small lamps, or flags.
static func garland(b: Kit.Brush, a: Vector2, c: Vector2, sag: float, inks: Array, every := 15, flags := false) -> void:
	b.cable(a, c, sag, 1, DARK)
	var count := int(a.distance_to(c) / every)
	for i: int in range(1, count):
		var t := float(i) / count
		var p := a.lerp(c, t) + Vector2(0, sag * 4.0 * t * (1.0 - t))
		var ink: int = inks[i % inks.size()]
		if flags:
			b.box(int(p.x) - 3, int(p.y) + 1, 7, 2, ink)
			b.box(int(p.x) - 2, int(p.y) + 3, 5, 2, ink)
			b.box(int(p.x) - 1, int(p.y) + 5, 3, 2, ink)
			b.box(int(p.x), int(p.y) + 7, 1, 2, ink)
		else:
			b.box(int(p.x) - 1, int(p.y) + 1, 3, 1, DARK)
			b.box(int(p.x) - 1, int(p.y) + 2, 3, 3, ink)


static func gauge(b: Kit.Brush, x: int, y: int, r: int, turn: float) -> void:
	b.disc(x, y, r + 4, r + 4, DARK)
	b.disc(x, y, r + 3, r + 3, 136)
	b.arc(x, y, r + 3, r + 3, 3, 139, -1.0, -0.1)
	b.disc(x, y, r, r, 84)
	b.disc(x, y, r - 1, r - 1, 125)
	for i: int in 9:
		var a := PI * (0.8 + i * 0.175)
		b.box(x - 1 + int(cos(a) * (r - 5)), y - 1 + int(sin(a) * (r - 5)), 2, 2, 182 if i > 6 else 84)
	var d := Vector2(cos(turn), sin(turn))
	b.line(Vector2(x, y) - d * 5, Vector2(x, y) + d * (r - 7), 2, 182)
	b.disc(x, y, 3, 3, DARK)


static func wheel(b: Kit.Brush, x: int, y: int, r: int, ink := 182) -> void:
	b.arc(x, y, r, r, 2, ink)
	b.box(x - r + 1, y - 1, r * 2 - 2, 2, ink)
	b.box(x - 1, y - r + 1, 2, r * 2 - 2, ink)
	b.box(x - 1, y - 1, 3, 3, 84)


# --- far --------------------------------------------------------------------

## Calm sky behind the handle, repeating the scenery's own dawn rings.
static func dawn(kit: Kit, x0: int, x1: int, y0: int, y1: int) -> void:
	var sun := kit.seen("background", Vector2(7860, 700))
	var rings := [[1420, 520, 14], [980, 400, 156], [640, 280, 194], [380, 180, 125]]
	for y: int in range(y0, y1, 4):
		var row := y / 4
		var over := 1.0 + (0.035 if row % 2 == 0 else 0.0) + (0.03 if row % 4 == 0 else 0.0)
		var left := x0
		var right := x1
		var ink := 14
		for ring: Array in rings.slice(1):
			var away := (y + 2 - sun.y) / float(ring[1] * over)
			if absf(away) >= 1.0: break
			var half := int(ring[0] * over * sqrt(1.0 - away * away))
			var a := clampi(sun.x - half, left, right)
			var c := clampi(sun.x + half, left, right)
			if a > left: kit.put("background", left, y, a - left, 4, ink)
			if c < right: kit.put("background", c, y, right - c, 4, ink)
			left = a
			right = c
			ink = ring[2]
		if right > left: kit.put("background", left, y, right - left, 4, ink)


static func _beyond(kit: Kit) -> void:
	var left := kit.seen("background", Vector2(6860, 0)).x
	var right := kit.seen("background", Vector2(7420, 0)).x
	dawn(kit, left, right, 300, 640)
	var clouds: Script = load("res://scripts/depth/workbench_kettle_scenery.gd")
	clouds.cloud(kit.at("background", 6880, 300), 280, 156, 194, 14, 31)
	for s: Array in [[6880, 1, 170, 190, 148, 19], [7120, 3, 180, 130, 148, 19]]:
		var b := kit.at("background", s[0], 690)
		b.step = 4
		Parts.silhouette(b, s[1], s[2], s[3], s[4], s[5])


# --- middle -----------------------------------------------------------------

## The city's tea caddy stands behind the kettle, tall as a church and dark
## against the dawn, with its chests stacked in the yard at its foot.
static func _middle(kit: Kit) -> void:
	var b := kit.at("effects", 6722, 640)
	b.step = 4
	# Lid: knob, dome, collar.
	b.disc(0, -286, 15, 13, 26)
	b.arc(0, -238, 72, 42, 0, 26, -1.0, 0.0)
	b.arc(5, -238, 66, 38, 0, 168, -1.0, 0.0)
	b.arc(26, -238, 40, 34, 0, 186, -1.0, -0.1)
	b.box(-84, -240, 168, 12, 26)
	b.box(-84, -240, 168, 3, 103)
	# Shoulders, then three faces of an eight-sided tin.
	b.poly([Vector2(-80, -228), Vector2(80, -228), Vector2(112, -186), Vector2(-112, -186)], 168)
	b.poly([Vector2(-42, -228), Vector2(48, -228), Vector2(62, -186), Vector2(-54, -186)], 186)
	b.poly([Vector2(48, -228), Vector2(80, -228), Vector2(112, -186), Vector2(62, -186)], 103)
	b.box(-112, -186, 224, 420, 168)
	b.box(-112, -186, 6, 420, 26)
	b.box(-54, -186, 116, 420, 186)
	b.box(62, -186, 50, 420, 103)
	for x: int in [-56, 60]: b.box(x, -186, 3, 420, 26)
	for y: int in [-174, -34, 86]:
		b.box(-112, y, 224, 12, 26)
		b.box(-112, y + 2, 58, 5, 189)
		b.box(-54, y + 2, 114, 5, 147)
		b.box(62, y + 2, 50, 5, 194)
	# Pressed into the front: a steaming cup in an oval, almost lost.
	b.disc(4, -100, 47, 56, 26)
	b.disc(4, -100, 43, 52, 103)
	b.disc(4, -100, 39, 48, 168)
	b.poly([Vector2(-18, -98), Vector2(26, -98), Vector2(18, -72), Vector2(-10, -72)], 103)
	b.arc(27, -88, 9, 9, 3, 103)
	b.box(-20, -68, 48, 4, 103)
	for i: int in 3: b.line(Vector2(-7 + i * 11, -106), Vector2(-3 + i * 11, -128), 3, 103)
	# Reading rooms on every face; three people still up.
	b.windows(-40, -14, 5, 2, Vector2i(20, 42), Vector2i(12, 26), [2, 194], 26, 8, 0.4)
	b.windows(-98, -160, 2, 6, Vector2i(20, 42), Vector2i(11, 26), [2, 194], 26, 12, 0.25)
	b.windows(72, -14, 2, 2, Vector2i(19, 42), Vector2i(10, 26), [194], 168, 4, 0.3)
	# Chests in the yard, on a plinth that goes all the way down.
	b.box(-128, 228, 262, 170, 27)
	b.box(-128, 228, 262, 10, 26)
	b.box(-128, 228, 262, 2, 189)
	for c: Array in [[-112, 176, 58, 58], [-52, 190, 52, 44], [2, 182, 60, 52], [-90, 128, 54, 48], [-30, 140, 48, 50], [66, 194, 46, 40]]:
		b.box(c[0], c[1], c[2], c[3], 27)
		b.box(c[0] + 2, c[1] + 2, c[2] - 4, c[3] - 4, 189)
		b.box(c[0] + 2, c[1] + 2, c[2] - 4, 3, 147)
		b.box(c[0] + 8, c[1] + 10, c[2] - 16, c[3] - 20, 168)


# --- near, above ------------------------------------------------------------

static func _handle(kit: Kit) -> void:
	var b := kit.at("scripted", CX, 540)
	var r := Vector2i(238, 300)
	for s: Array in [[0, 44, DARK, 0], [2, 40, 186, 0], [7, 26, 53, 0], [11, 17, 194, -1], [3, 6, 194, 1]]:
		bow(b, Vector2i.ZERO, r, s[0], s[1], s[2], s[3], -1.0, 0.2, 4)
	b.step = 4
	# The grip: turned walnut between two brass ferrules.
	for s: Array in [[-7, 50, DARK, 0], [-5, 48, 26, 0], [-2, 40, 84, 0], [2, 30, 7, 0], [6, 20, 91, 0], [9, 13, 87, -1]]:
		bow(b, Vector2i.ZERO, r, s[0], s[1], s[2], s[3], -1.03, -0.86, 4)
	for side: int in [-1, 1]:
		for k: Array in [[0, 24, DARK], [2, 20, 136], [5, 13, 2], [7, 5, 139]]:
			var a := Vector2(side * 118, -264)
			var d := Vector2(side * 0.80, 0.60) # along the arm
			var n := Vector2(-side * 0.60, 0.80) # into the arm
			var from: Vector2 = a - n * 9 + d * float(k[0])
			b.poly([from, from + d * float(k[1]), from + d * float(k[1]) + n * 64, from + n * 64], k[2])
	# Lugs, big as cart wheels, bolted to the shoulders.
	b.step = 4
	for side: int in [-1, 1]:
		b.disc(side * 214, 40, 32, 32, DARK)
		b.disc(side * 214, 40, 30, 30, 136)
		b.disc(side * 214 - 1, 39, 26, 26, 2)
		b.disc(side * 214, 40, 18, 18, 136)
		b.arc(side * 214, 40, 28, 28, 3, 139, -1.0, -0.2)
		b.disc(side * 214, 40, 9, 9, DARK)
		b.disc(side * 214 - 1, 39, 7, 7, 53)


## Handrail with its posts well apart; the galleries are mostly railing.
static func rail(b: Kit.Brush, x: int, foot: int, w: int) -> void:
	for i: int in w / 26 + 1: b.box(x + mini(i * 26, w - 2), foot - 11, 2, 11, 147)
	b.box(x, foot - 11, w, 2, 2)
	b.box(x, foot - 6, w, 1, 147)


## A steel flight between two landings: stringer, treads, one handrail.
static func flight(b: Kit.Brush, x0: int, y0: int, x1: int, y1: int) -> void:
	var count := maxi(1, absi(y1 - y0) / 8)
	var run := absi(x1 - x0) / count + 1
	for i: int in count:
		var x := int(lerpf(x0, x1, float(i) / count)) - (run if x1 < x0 else 0)
		var y := int(lerpf(y0, y1, float(i) / count))
		b.box(x, y, run + 1, 10, 50)
		b.box(x, y, run + 1, 2, 194)
		b.box(x, y - 12, run + 1, 2, 2)


## Laced steel post, cheap enough to run the height of a tower.
static func _post(b: Kit.Brush, x: int, y: int, h: int) -> void:
	var fine := b.step
	b.step = 8
	for i: int in h / 50:
		var a := Vector2(x + (3 if i % 2 == 0 else 17), y + i * 50)
		b.line(a, Vector2(x + (17 if i % 2 == 0 else 3), y + i * 50 + 50), 3, 50)
	b.step = fine
	b.box(x, y, 4, h, 117)
	b.box(x, y, 1, h, 113)
	b.box(x + 16, y, 4, h, 117)
	b.box(x + 19, y, 1, h, DARK)


## Two service towers with the night shift on them.
static func _towers(kit: Kit) -> void:
	var b := kit.at("scripted", 6800, 480)
	for x: int in [-52, 24]: _post(b, x, -128, 300)
	# Cabin on top: one lamp, one kettle keeper who has been counting.
	Parts.mass(b, -58, -196, 110, 68, "dark", 4)
	b.box(-46, -180, 62, 34, DARK)
	b.box(-44, -178, 58, 30, 136)
	b.box(-44, -178, 58, 10, 2)
	b.box(-16, -178, 2, 30, DARK)
	folk(b, -34, -148, 63, 0, 1)
	b.box(24, -168, 18, 40, 84)
	b.box(26, -166, 14, 38, 26)
	b.box(-64, -202, 122, 7, 50)
	b.box(-64, -202, 122, 2, 194)
	Parts.antenna(b, -44, -202, 40)
	b.box(18, -226, 10, 24, 48)
	b.box(16, -229, 14, 4, 194)
	for y: int in [-128, -38, 44]:
		Parts.slab(b, -62, y, 156, "dark", 9)
		b.box(-62, y, 156, 2, 194)
		rail(b, -62, y, 154)
	flight(b, 24, -128, 78, -38)
	flight(b, 66, -38, 18, 44)
	gauge(b, -16, -76, 25, -0.5)
	folk(b, 24, -38, 53, 4)
	folk(b, -52, 44, 182, 2, 1)
	folk(b, -34, 44, 146, 0, -1)
	folk(b, 74, 44, 54, 3, 1, true)
	# East: the canteen gallery, and the queue that begins here.
	var e := kit.at("scripted", 7330, 480)
	for x: int in [-30, 52]: _post(e, x, -150, 340)
	# Strut from the quay to the belly of the spout.
	for x: int in [38, 84]: e.line(Vector2(x, 416), Vector2(74, 296), 8, 50)
	for x: int in [36, 82]: e.line(Vector2(x, 416), Vector2(72, 296), 2, 51)
	e.box(48, 360, 36, 4, 50)
	e.plate(56, 286, 40, 12, [84, 189, 2])
	for f: Array in [[-150, -44, 140], [-52, -72, 200], [44, -34, 158]]:
		Parts.slab(e, f[1], f[0], f[2], "dark", 9)
		e.box(f[1], f[0], f[2], 2, 194)
		rail(e, f[1], f[0], f[2] - 2)
	# Canteen: awning, urn, hatch.
	e.box(-30, -104, 104, 52, DARK)
	e.box(-28, -102, 100, 50, 84)
	e.box(-20, -92, 62, 24, 2)
	e.box(-20, -92, 62, 8, 125)
	e.box(-24, -68, 70, 4, 87)
	for i: int in 9: e.box(-34 + i * 12, -112, 12, 12, [182, 125][i % 2])
	for i: int in 9: e.box(-32 + i * 12, -100, 8, 3, [182, 125][i % 2])
	folk(e, 0, -68, 107, 5)
	Parts.boiler(e, 28, -66, 8, "copper")
	for i: int in 5: e.box(-18 + i * 7, -72, 4, 4, 107)
	e.box(54, -86, 14, 34, 26)
	for q: Array in [[-66, 53, 1, 1], [-50, 146, 2, 1], [82, 182, 0, -1], [98, 54, 3, -1], [113, 48, 1, -1]]:
		folk(e, q[0], -52, q[1], q[2], q[3], q[1] == 53)
	flight(e, 118, -52, 72, 44)
	folk(e, -18, 44, 136, 4, 1)
	folk(e, 4, 44, 63, 0, -1)
	# On top a jib carries the city's one teabag towards the cup.
	Parts.crane(e, -44, -196, 258, 194, 6)
	for x: int in [-26, 56]: e.box(x, -176, 10, 26, 136)
	var t := e.moved(173, -144)
	t.box(0, 0, 1, 40, 125)
	t.poly([Vector2(-16, 40), Vector2(16, 40), Vector2(24, 56), Vector2(24, 104), Vector2(-24, 104), Vector2(-24, 56)], 84)
	t.poly([Vector2(-15, 42), Vector2(15, 42), Vector2(22, 57), Vector2(22, 102), Vector2(-22, 102), Vector2(-22, 57)], 125)
	t.box(-20, 74, 40, 27, 136)
	t.box(-20, 74, 40, 3, 87)
	t.box(16, 58, 5, 43, 91)
	t.box(-22, 58, 3, 44, 107)


## The whistle is an organ. It is only ever played once a day.
static func _organ(kit: Kit) -> void:
	var b := kit.at("scripted", CX, 500)
	b.box(-108, 0, 216, 46, DARK)
	b.box(-106, 2, 212, 42, 186)
	b.box(-106, 2, 212, 3, 125)
	b.box(-106, 5, 212, 6, 194)
	b.box(-106, 11, 212, 5, 53)
	b.box(-106, 36, 212, 8, 26)
	# The great horn, straight above the real mouth.
	var bell := [[0, 10], [-96, 10], [-128, 16], [-148, 27], [-160, 40]]
	for ply: Array in [[0, 0, DARK], [2, 2, 189], [2, 9, 2], [4, 14, 139]]:
		for i: int in bell.size() - 1:
			var lo: Array = bell[i]
			var hi: Array = bell[i + 1]
			b.poly([Vector2(-lo[1] - 4 + ply[0], lo[0]), Vector2(-hi[1] - 4 + ply[0], hi[0]), Vector2(hi[1] + 4 - ply[1] * (1.0 if ply[1] < 3 else 1.6), hi[0]), Vector2(lo[1] + 4 - ply[1] * (1.0 if ply[1] < 3 else 1.1), lo[0])], ply[2])
	b.box(-46, -166, 92, 7, DARK)
	b.box(-45, -165, 90, 5, 2)
	b.box(-45, -165, 90, 2, 107)
	# Pipes: long and fat in the middle, thin and shrill at the ends.
	var x := 24
	for i: int in 6:
		var w: int = [19, 16, 14, 12, 10, 8][i]
		var h: int = [190, 156, 126, 100, 78, 60][i]
		var lip := -26 - (5 - i) * 5
		for side: int in [-1, 1]:
			var l := x if side > 0 else -x - w
			b.box(l, -h, w, h, DARK)
			b.box(l + 1, -h + 1, w - 2, h - 1, 189)
			b.box(l + 2, -h + 1, w / 2, h - 1, 2)
			b.box(l + 3, -h + 1, maxi(1, w / 6), h - 1, 107)
			b.box(l + w - 3, -h + 1, 2, h - 1, 84)
			b.box(l - 1, -h - 4, w + 2, 5, 84)
			b.box(l, -h - 4, w, 3, 139)
			b.poly([Vector2(l + 2, lip), Vector2(l + w / 2, lip - w * 0.8), Vector2(l + w - 2, lip)], DARK)
			b.box(l + 1, lip, w - 2, 2, 107)
		x += w + 1
	for side: int in [-1, 1]:
		b.box(20 if side > 0 else -110, -14, 90, 14, 84)
		b.box(20 if side > 0 else -110, -14, 90, 3, 194)
		b.box(20 if side > 0 else -110, -11, 90, 3, 186)
	# The organist has been warming up since midnight.
	b.box(-16, -20, 32, 20, 26)
	b.box(-14, -20, 28, 3, 107)
	folk(b, -3, -2, DARK, 1, 0, true)
	# Steam mains to the towers.
	Parts.pipe_run(b, [Vector2(-106, 24), Vector2(-150, 24), Vector2(-150, -10), Vector2(-226, -10)], 14, "copper")
	Parts.pipe_run(b, [Vector2(106, 24), Vector2(166, 24), Vector2(166, 60)], 14, "copper")
	wheel(b, -128, 24, 10)
	wheel(b, 134, 24, 10)


## The dome from within. Copper gores between riveted ribs, brighter towards
## the whistle, a catwalk each side for the scalers, and below the tide only a
## quiet dark bowl, which shows once the kettle has been poured.
static func _inside(kit: Kit) -> void:
	var b := kit.at("scripted", CX, 700)
	for s: Array in [[1.0, DARK], [0.84, 26], [0.5, 168]]:
		spans(b, -60, 164, 16, s[1], func(y: int) -> Vector2i:
			var half := int(M._half(y + 702) * float(s[0])) / 4 * 4
			return Vector2i(-half, half - (16 if s[0] == 1.0 else 0)))
	for f: float in [-0.6, 0.6]:
		spans(b, -60, 164, 16, DARK, func(y: int) -> Vector2i:
			var x := int(M._half(y + 702) * f) / 2 * 2
			return Vector2i(x, x + 5))
	for y: int in [40, 100]:
		var low: int = M._half(y + 702) - 8
		b.box(-low, y, low * 2, 3, DARK)
	# Above the water.
	var gore := func(from: float, to: float, ink: int, inset := 0) -> void:
		spans(b, -160, -56, 8, ink, func(y: int) -> Vector2i:
			var half: int = M._half(y + 702)
			return Vector2i(int(half * from) + inset, int(half * to)))
	gore.call(-1.0, 0.96, DARK)
	for side: int in [-1, 1]:
		for g: Array in [[0.80, 0.94, 26], [0.62, 0.78, 168], [0.36, 0.60, 186]]:
			if side > 0: gore.call(g[0], g[1], g[2])
			else: gore.call(-g[1], -g[0], g[2])
	# The lit flank of every rib faces the whistle's daylight.
	for g: Array in [[-0.785, 189], [-0.605, 103], [0.78, 189], [0.60, 189]]:
		spans(b, -160, -56, 8, g[1], func(y: int) -> Vector2i:
			var x := int(M._half(y + 702) * float(g[0]))
			return Vector2i(x, x + 3))
	for y: int in [-122, -92]:
		var half: int = M._half(y + 702) - 8
		b.box(-half, y, half * 2, 3, DARK)
		b.box(-half + 24, y + 3, half * 2 - 48, 1, 189)
		for x: int in range(-half + 16, half - 12, 44): b.box(x, y - 5, 2, 2, 103)
	# Throat of the hood: polished, so it catches the sky.
	for q: Array in [[118, 168], [92, 186], [36, 103]]:
		var foot: int = q[0]
		b.poly([Vector2(-foot * 0.2, -164), Vector2(foot * 0.2, -164), Vector2(foot, -74), Vector2(-foot, -74)], q[1])
	for y: int in [-132, -104]: b.box(-int(20 + (y + 164) * 0.98), y, int(20 + (y + 164) * 0.98) * 2, 2, 189)
	# The trap hangs on two chains.
	for x: int in [-66, 64]:
		for i: int in 5: b.box(x - (i % 2), -122 + i * 11, 2 + (i % 2) * 2, 9, 2 if i % 2 == 0 else 136)
	# Lamps in cages, each with its own pool on the copper.
	b.step = 4
	for x: int in [-196, 196]:
		for p: Array in [[46, 34, 186], [32, 24, 103], [17, 13, 104]]: b.disc(x, -96, p[0], p[1], p[2])
		b.box(x - 1, -132, 2, 26, DARK)
		b.box(x - 6, -107, 12, 4, DARK)
		b.box(x - 4, -103, 8, 7, 2)
		b.box(x - 2, -102, 4, 5, Parts.LAMP_WARM)
	b.step = 2
	# Scalers' catwalks, one each side, braced back to the wall.
	for side: int in [-1, 1]:
		var x := -268 if side < 0 else 116
		b.line(Vector2(side * 262, -58), Vector2(side * 208, -76), 5, DARK)
		b.box(x, -78, 140, 7, DARK)
		b.box(x, -78, 140, 5, 51)
		b.box(x, -78, 140, 1, 113)
		rail(b, x, -78, 140)
	# West: taking the temperature. It is, still, cold.
	folk(b, -168, -78, 182, 2)
	b.line(Vector2(-160, -87), Vector2(-138, -56), 4, 107)
	b.line(Vector2(-160, -86), Vector2(-150, -72), 2, 182)
	folk(b, -190, -78, 63, 1, -1, true)
	# East: one chips the limescale, one supervises.
	folk(b, 208, -78, 2, 4)
	b.line(Vector2(214, -88), Vector2(224, -98), 2, 136)
	b.box(221, -102, 8, 5, 113)
	folk(b, 178, -78, 54, 0, 1)
	for c: Array in [[226, -116, 16, 18], [238, -100, 14, 14], [232, -85, 9, 7]]:
		b.box(c[0], c[1], c[2], c[3], 134)
		b.box(c[0], c[1], c[2] - 3, 3, 107)
	b.box(-272, -60, 532, 3, 134)
	b.box(-272, -57, 532, 30, DARK)
	# The spout's own dark throat, for when the water has gone.
	var t := kit.at("scripted", CX + 360, 700)
	t.step = 8
	t.poly([Vector2(-104, 0), Vector2(58, -58), Vector2(58, 24), Vector2(-104, 118)], DARK)
	t.poly([Vector2(-104, 60), Vector2(58, -18), Vector2(58, 24), Vector2(-104, 118)], 186)
	# Quality control floats.
	b.disc(154, -52, 22, 12, 136)
	b.disc(153, -54, 21, 11, 2)
	b.disc(140, -70, 10, 10, 136)
	b.disc(139, -71, 9, 9, 157)
	b.disc(158, -56, 11, 6, 157)
	b.box(125, -70, 7, 4, 53)
	b.box(136, -75, 3, 3, DARK)


# --- the solid kettle -------------------------------------------------------

## The kettle's outside, `far` cells off the wall, measured square to it.
static func _rim(y: float, far: float) -> int:
	var wall := [[540, 110], [560, 190], [600, 250], [660, 290], [720, 304], [780, 300], [830, 280], [862, 250], [876, 236]]
	var last := Vector2.ZERO
	var point := Vector2.ZERO
	for i: int in wall.size():
		var here := Vector2(wall[i][1], wall[i][0])
		var a := Vector2(wall[maxi(i - 1, 0)][1], wall[maxi(i - 1, 0)][0])
		var c := Vector2(wall[mini(i + 1, wall.size() - 1)][1], wall[mini(i + 1, wall.size() - 1)][0])
		var along := (c - a).normalized()
		point = here + Vector2(along.y, -along.x) * far
		if i == 0 and y <= point.y: return 0
		if y <= point.y: return int(lerpf(last.x, point.x, (y - last.y) / (point.y - last.y)))
		last = point
	return int(point.x)


static func _shell(kit: Kit) -> void:
	var p := kit.at("play", CX, 0)
	# Section through the shell: seam, clay lagging, copper plate, lit rim.
	for side: int in [-1, 1]:
		var runs := [[524, 598], [642, 876]] if side < 0 else [[524, 672], [834, 876]]
		for run: Array in runs:
			for ply: Array in [[0, 18, 100], [0, 16, 103], [0, 3, 84], [6, 16, 53], [13, 16, 118 if side < 0 else 104]]:
				spans(p, run[0], run[1], 2, ply[2], func(y: int) -> Vector2i:
					var far := _rim(y + 1, ply[1])
					var near := maxi(110, _rim(y + 1, ply[0]))
					if far <= near: return Vector2i.ZERO
					return Vector2i(near, far) if side > 0 else Vector2i(-far, -near))
		# Plates lap square to the curve. Every other lap is a brass hoop.
		for n: int in 13:
			var y := 566 + n * 24
			if (side < 0 and y > 586 and y < 654) or (side > 0 and y > 656 and y < 850): continue
			var a := Vector2(_rim(y, 1), y)
			var slope := Vector2(_rim(y + 6, 1) - _rim(y - 6, 1), 12).normalized()
			var out := Vector2(slope.y, -slope.x) * 16.0
			for ply: Array in ([[10, 84], [8, 119], [3, 118]] if n % 2 == 0 else [[2, 84]]):
				var half := slope * (int(ply[0]) * 0.5)
				var lap := []
				for v: Vector2 in [a - half, a + half, a + out + half, a + out - half]: lap.append(Vector2(v.x * side, v.y))
				p.poly(lap, ply[1])
	# Lid: a stepped copper dome around the whistle.
	for side: int in [-1, 1]:
		for ply: Array in [[0, 100], [2, 53], [14, 103], [30, 65]]:
			spans(p, 510, 536, 2, ply[1], func(y: int) -> Vector2i:
				var u := (538 - y) / 34.0
				var half := 38 + int(84 * sqrt(maxf(0.0, 1.0 - u * u))) - int(ply[0])
				if half < 38: return Vector2i.ZERO
				return Vector2i(36, half) if side > 0 else Vector2i(-half, -36))
		p.box(36 if side > 0 else -126, 532, 90, 4, 119)
		p.box(36 if side > 0 else -126, 532, 90, 1, 118)
		for i: int in 5: p.box(side * (50 + i * 16) - 1, 540, 3, 2, 118)
	# Brass lips where the plating stops for the inlet and the spout.
	p.poly([Vector2(-264, 588), Vector2(-244, 588), Vector2(-240, 599), Vector2(-268, 599)], 84)
	p.poly([Vector2(-262, 589), Vector2(-245, 589), Vector2(-241, 597), Vector2(-266, 597)], 119)
	# Feet that have stood on this hob for two hundred years.
	for side: int in [-1, 1]:
		for ply: Array in [[0, 100], [2, 53], [7, 103]]:
			spans(p, 832, 860, 2, ply[1], func(y: int) -> Vector2i:
				var near := _rim(y, 16)
				var far := 300 + int(8 * sin((y - 832) * 0.11)) - int(ply[0])
				if far <= near: return Vector2i.ZERO
				return Vector2i(near, far) if side > 0 else Vector2i(-far, -near))
		var x := side * 298
		p.box(x - 21 if side > 0 else x - 20, 870, 41, 6, 100)
		p.disc(x, 862, 20, 14, 100)
		p.disc(x, 861, 18, 12, 52)
		p.disc(x - 2, 859, 14, 9, 119)
		p.disc(x - 6, 856, 5, 4, 118)
		for k: int in [-9, 1, 10]: p.box(x + k, 864, 2, 11, 84)
		p.box(x - 18, 872, 36, 2, 119)
	# Spout: lagged above and below, collared where it pours.
	for s: Array in [[Vector2(296, 681), Vector2(446, 625), -14, 100], [Vector2(296, 681), Vector2(446, 625), -12, 53], [Vector2(296, 673), Vector2(446, 617), -4, 104],
			[Vector2(296, 822), Vector2(446, 716), 18, 100], [Vector2(296, 820), Vector2(446, 716), 15, 85], [Vector2(296, 818), Vector2(446, 716), 6, 53]]:
		var drop := Vector2(0, s[2])
		p.poly([s[0], s[1], s[1] + drop, s[0] + drop], s[3])
	for i: int in 3:
		var x := 328 + i * 38
		p.box(x, 681 - (x - 296) * 56 / 150 - 17, 8, 20, 84)
		p.box(x + 1, 681 - (x - 296) * 56 / 150 - 16, 6, 18, 119)
		p.box(x, 820 - (x - 296) * 106 / 150 - 2, 8, 22, 84)
		p.box(x + 1, 820 - (x - 296) * 106 / 150 - 1, 6, 20, 119)
	p.box(434, 606, 14, 18, 84)
	p.box(435, 607, 12, 16, 119)
	p.box(435, 607, 12, 3, 118)
	p.box(434, 716, 14, 22, 84)
	p.box(435, 717, 12, 20, 119)
	p.box(435, 717, 3, 20, 118)


## Solid parts of the burner hall: grate, columns, walls, floor.
static func _hall(kit: Kit) -> void:
	var p := kit.at("play", CX, 0)
	p.box(-304, 886, 608, 114, 0)
	# Hob plate. Fins over each ring, riveted beam between.
	p.box(-304, 886, 608, 24, 100)
	p.box(-304, 888, 608, 18, 50)
	p.box(-304, 888, 608, 2, 117)
	p.box(-304, 904, 608, 2, 51)
	p.box(-320, 876, 640, 2, 119)
	for i: int in range(-306, 310, 18): p.box(i, 880, 3, 2, 51)
	# Open over each ring, but for three trivet prongs, and the plate glowing.
	for c: int in [-240, -120, 0, 120, 240]:
		p.box(c - 46, 886, 92, 24, 0)
		for x: int in [-46, -2, 42]:
			p.box(c + x, 886, 4, 18, 100)
			p.box(c + x, 886, 1, 17, 117)
		p.box(c - 40, 882, 80, 4, 65)
		p.box(c - 26, 884, 52, 2, 104)
	for x: int in [-180, -60, 60, 180]:
		p.box(x - 7, 910, 14, 90, 100)
		p.box(x - 6, 910, 12, 90, 50)
		p.box(x - 5, 910, 3, 90, 117)
		p.box(x - 4, 910, 1, 90, 113)
		for y: int in [910, 992]:
			p.box(x - 11, y, 22, 8, 100)
			p.box(x - 10, y + 1, 20, 3, 119)
	for x: int in [-322, 304]:
		Parts.mass(p, x, 886, 18, 114, "play_concrete", 3)
	p.box(-322, 1000, 644, 3, 113)
	p.box(-322, 1003, 644, 9, 50)


## The hob, cut open; floor at +52. The camera cannot get lower than 13 cells
## of parallax above it, so the whole hall is hung that much lower.
static func _hob(kit: Kit) -> void:
	var b := kit.at("scripted", CX, 948).moved(0, 13)
	b.box(-320, -74, 640, 150, DARK)
	b.step = 6
	for c: int in [-240, -120, 0, 120, 240]:
		b.arc(c, -4, 54, 56, 0, 26, -1.0, 0.0)
		b.box(c - 54, -4, 108, 48, 26)
		# The brick keeps the heat in rings of its own.
		b.arc(c, -4, 48, 50, 0, 84, -1.0, 0.0)
		b.box(c - 48, -4, 96, 48, 84)
		b.disc(c, 6, 42, 40, 7)
		b.disc(c, 14, 27, 23, 91)
		for y: int in range(-22, 44, 22): b.box(c - 48, y, 96, 1, 26)
	b.step = 2
	b.box(-320, 44, 640, 8, 117)
	b.box(-320, 44, 640, 1, 194)
	b.box(-320, 52, 640, 24, DARK)
	# Gas main, with a tap for every ring.
	Parts.pipe_run(b, [Vector2(-316, 30), Vector2(316, 30)], 11, "copper")
	for c: int in [-240, -120, 0, 120, 240]:
		b.tube(c - 34, 4, 7, 24, [84, 53, 194])
		b.box(c - 36, 22, 11, 5, 2)
		wheel(b, c - 31, 13, 7)
		_ring(b, c)
	_crew(b)


## One gas ring: iron crown on two legs, ports all round, flames up the plate.
static func _ring(b: Kit.Brush, c: int) -> void:
	for x: int in [-34, 26]:
		b.box(c + x, 0, 8, 52, DARK)
		b.box(c + x + 1, 0, 3, 50, 51)
	b.disc(c, 2, 47, 9, DARK)
	b.disc(c, 1, 45, 7, 50)
	b.disc(c, 0, 36, 4, 146)
	var random := Parts.rng(c + 900)
	# Back row first, dimmer and between the front ones.
	for i: int in 4: _flame(b, c - 27 + i * 18, -2, random.randi_range(26, 36), 10, [146])
	for i: int in 5:
		var h: int = [40, 52, 58, 52, 40][i] + random.randi_range(-3, 3)
		_flame(b, c - 36 + i * 18, 3, h, 13, [197, 183, 154])
	b.box(c - 46, 1, 92, 6, DARK)
	b.box(c - 45, 2, 90, 4, 51)
	b.box(c - 45, 2, 90, 1, 113)
	for i: int in 9: b.box(c - 38 + i * 9, 3, 4, 2, 26)


## A tongue of gas: fat low down, a leaning tip, bright only at the root.
static func _flame(b: Kit.Brush, x: int, foot: int, h: int, w: int, inks: Array) -> void:
	for ply: int in inks.size():
		var tall: float = h * [1.0, 0.64, 0.34][ply]
		var wide: float = w * [1.0, 0.58, 0.32][ply]
		var y := 0
		while y < int(tall):
			var u: float = y / tall
			var half := wide * 0.5 * sqrt(maxf(0.0, 1.0 - u)) * (0.72 + 0.55 * sin(minf(1.0, u * 2.4) * PI * 0.5) * (1.0 - u))
			var tip := sin(u * 2.6 + x) * u * 3.0
			if half >= 0.6: b.box(roundi(x - half + tip), foot - y - 8, maxi(2, roundi(half * 2)), 8, inks[ply])
			y += 8


static func _crew(b: Kit.Brush) -> void:
	# Stoker one, on the tap.
	folk(b, -285, 52, 146, 4)
	b.box(-279, 42, 6, 2, 146)
	# Stoker two makes toast.
	folk(b, -152, 52, 182, 0)
	b.line(Vector2(-146, 43), Vector2(-124, 12), 2, 113)
	b.box(-130, 3, 11, 10, 84)
	b.box(-129, 4, 9, 8, 87)
	b.box(-176, 38, 18, 14, 84)
	b.box(-175, 39, 16, 12, 7)
	for i: int in 3: b.box(-174 + i * 5, 31, 3, 8, 87)
	# The cat has the best spot in the city, and a cushion.
	b.box(-22, 44, 44, 8, 85)
	b.box(-20, 42, 40, 4, 182)
	b.disc(1, 35, 17, 9, 84)
	b.disc(1, 35, 16, 8, 194)
	b.disc(-10, 38, 7, 6, 135)
	for x: int in [-16, -8]: b.box(x, 30, 3, 4, 135)
	b.box(-14, 38, 3, 1, 84)
	b.box(-8, 38, 3, 1, 84)
	for x: int in [0, 6, 12]: b.box(x, 27, 2, 6, 136)
	b.box(-4, 41, 21, 3, 136)
	b.box(-6, 41, 3, 2, 125)
	# Socks on the return pipe.
	b.cable(Vector2(64, 4), Vector2(176, 4), 3, 1, 125)
	for i: int in 5:
		var x := 72 + i * 11
		if i == 2: continue
		b.box(x, 7, 4, 9, [182, 125, 0, 54, 2][i])
		b.box(x, 14, 7, 3, [182, 125, 0, 54, 2][i])
	# Off duty, on a crate, with the good mug.
	Parts.crate(b, 136, 52, 16, 9, "wood")
	folk(b, 141, 45, 53, 0, 1)
	folk(b, 160, 52, 54, 3, -1)
	# The gas clerk and his meter.
	b.box(262, 8, 40, 44, DARK)
	b.box(263, 9, 38, 42, 63)
	b.box(263, 9, 38, 2, 145)
	gauge(b, 275, 22, 7, -0.9)
	gauge(b, 292, 22, 5, -2.0)
	for i: int in 4: b.box(267 + i * 8, 36, 5, 3, [2, 182, 145, 2][i])
	folk(b, 250, 52, 48, 1, 0, true)


## Header tank: glass, water, two brass caps, sitting on a solid shelf.
static func _toy(kit: Kit) -> void:
	var p := kit.at("play", 6800, 0)
	Parts.girder(p, -56, 350, 118, 10, "play_steel", 30)
	p.box(-56, 348, 118, 2, 119)
	p.box(-46, 300, 44, 48, 0)
	p.box(-46, 300, 44, 48, 120)
	p.box(-42, 306, 36, 38, 3)
	p.box(-48, 296, 48, 6, 119)
	p.box(-48, 296, 48, 2, 118)
	p.box(-48, 343, 48, 5, 119)
