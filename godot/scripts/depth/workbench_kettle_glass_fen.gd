extends RefCounted
## The Glass Fen. Three glasshouses on one quay: a palm house whose resident
## dresses for dinner, an onion dome with somebody asleep in the lily, and a
## bell jar of luminous mushrooms. Under the canal the same plants keep their
## roots in jars and their bulbs in bed.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const Air = preload("res://scripts/depth/strata_atmosphere_profiles.gd")
const QUAY := 604
const DARK := 27
const LINE := 26
const LEAF := [153, 190, 150, 179]
const FERN := [178, 153, 176, 192]
const TRUNK := [26, 84, 187, 124]
const PETAL := [155, 180, 195, 107]
const PARTS := ["_beyond", "_far_bank", "_quay", "_palm_house", "_onion", "_bell", "_between", "_aloft", "_burrows", "_terrarium"]


static func furnish(kit: Kit) -> void:
	var from := {}
	for id: String in Kit.PLANES: from[id] = kit.rows[id].size()
	_beyond(kit)
	_far_bank(kit)
	_quay(kit)
	var near: int = kit.rows.scripted.size()
	_palm_house(kit)
	settle(kit, "scripted", near)
	near = kit.rows.scripted.size()
	_onion(kit)
	settle(kit, "scripted", near)
	_bell(kit)
	_between(kit)
	_aloft(kit)
	_burrows(kit)
	_terrarium(kit)
	for id: String in Kit.PLANES: tidy(kit, id, from[id])


static func air() -> Array:
	return []


static func toys() -> Array:
	return []


## Paint freely on a small grid, then hang the picture as few rectangles.
## Coordinates are cells around (0, 0); `u` cells make one art pixel.
class Easel:
	var u := 2
	var x0: int
	var y0: int
	var w: int
	var h: int
	var ink: PackedByteArray
	## When set, only pixels already painted (or painted in `on`) accept ink.
	var inside := false
	var on := {}

	func _init(area: Rect2i, unit := 2) -> void:
		u = unit
		x0 = area.position.x
		y0 = area.position.y
		w = ceili(float(area.size.x) / u)
		h = ceili(float(area.size.y) / u)
		ink.resize(w * h)

	func dot(px: int, py: int, m: int) -> void:
		if px < 0 or py < 0 or px >= w or py >= h: return
		var i := py * w + px
		if inside and ink[i] == 0: return
		if not on.is_empty() and not on.has(ink[i]): return
		ink[i] = m

	func _span(py: int, a: float, b: float, m: int) -> void:
		if py < 0 or py >= h: return
		for px: int in range(maxi(0, roundi((a - x0) / u)), mini(w, roundi((b - x0) / u))): dot(px, py, m)

	func at(x: int, y: int) -> int:
		var px := (x - x0) / u
		var py := (y - y0) / u
		return ink[py * w + px] if px >= 0 and py >= 0 and px < w and py < h else 0

	func box(x: float, y: float, bw: float, bh: float, m: int) -> void:
		for py: int in range(roundi((y - y0) / u), maxi(roundi((y - y0) / u) + 1, roundi((y + bh - y0) / u))): _span(py, x, maxf(x + bw, x + u), m)

	func disc(cx: float, cy: float, rx: float, ry: float, m: int, top := -1.0, bottom := 1.0) -> void:
		for py: int in range(floori((cy + ry * top - y0) / u), ceili((cy + ry * bottom - y0) / u)):
			var v := (y0 + (py + 0.5) * u - cy) / ry
			if absf(v) < 1.0 and v >= top and v <= bottom:
				var half := rx * sqrt(1.0 - v * v)
				_span(py, cx - half, cx + half, m)

	func poly(points: Array, m: int) -> void:
		var low := INF
		var high := -INF
		for p: Vector2 in points:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		for py: int in range(floori((low - y0) / u), ceili((high - y0) / u)):
			var mid := y0 + (py + 0.5) * u
			var cuts: Array[float] = []
			for i: int in points.size():
				var a: Vector2 = points[i]
				var b: Vector2 = points[(i + 1) % points.size()]
				if (a.y <= mid) != (b.y <= mid): cuts.append(a.x + (mid - a.y) * (b.x - a.x) / (b.y - a.y))
			cuts.sort()
			for i: int in range(0, cuts.size() - 1, 2): _span(py, cuts[i], cuts[i + 1], m)

	## A stroke that may taper, through every point.
	func stroke(points: Array, r0: float, r1: float, m: int, shift := Vector2.ZERO) -> void:
		for i: int in points.size() - 1:
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			var count := maxi(1, int(a.distance_to(b) / u))
			for k: int in count + (1 if i == points.size() - 2 else 0):
				var t := (i + float(k) / count) / (points.size() - 1)
				var r := lerpf(r0, r1, t)
				var p := a.lerp(b, float(k) / count) + shift * r
				if r <= u * 0.8: dot(floori((p.x - x0) / u), floori((p.y - y0) / u), m)
				else: disc(p.x, p.y, r, r, m)

	## A round limb lit from the upper left. tones run dark to light.
	func limb(points: Array, r0: float, r1: float, tones: Array) -> void:
		var last := tones.size() - 1
		for i: int in tones.size():
			var k := 1.0 - 0.28 * i if i < last else 0.2
			stroke(points, r0 * k, r1 * k, tones[i], Vector2(-0.13, -0.17) * i)

	## A ball or bulge in as many hard bands as there are tones.
	func form(cx: float, cy: float, rx: float, ry: float, tones: Array, tilt := Vector2(-0.45, -0.6)) -> void:
		for py: int in range(floori((cy - ry - y0) / u), ceili((cy + ry - y0) / u)):
			var v := (y0 + (py + 0.5) * u - cy) / ry
			if absf(v) >= 1.0: continue
			for px: int in range(floori((cx - rx - x0) / u), ceili((cx + rx - x0) / u)):
				var q := (x0 + (px + 0.5) * u - cx) / rx
				var d := q * q + v * v
				if d >= 1.0: continue
				var lit := q * tilt.x + v * tilt.y + sqrt(1.0 - d) * 0.66
				dot(px, py, tones[clampi(int((lit + 0.35) / 1.3 * tones.size()), 0, tones.size() - 1)])

	## Step what is already painted towards a lamp, in hard rings.
	func glow(cx: float, cy: float, rx: float, ry: float, bands := 3, table := Kit.WARM) -> void:
		for py: int in range(maxi(0, floori((cy - ry - y0) / u)), mini(h, ceili((cy + ry - y0) / u))):
			var v := (y0 + (py + 0.5) * u - cy) / ry
			for px: int in range(maxi(0, floori((cx - rx - x0) / u)), mini(w, ceili((cx + rx - x0) / u))):
				var i := py * w + px
				if ink[i] == 0: continue
				var q := (x0 + (px + 0.5) * u - cx) / rx
				var d := sqrt(q * q + v * v)
				if d >= 1.0: continue
				var m := ink[i]
				for band: int in ceili((1.0 - d) * bands): m = table.get(m, m)
				ink[i] = m

	## Dark contour: painted pixels that touch nothing.
	func outline(m: int, skip := {}) -> void:
		var was := ink.duplicate()
		for py: int in h:
			for px: int in w:
				var i := py * w + px
				if was[i] == 0 or skip.has(was[i]): continue
				if (px > 0 and was[i - 1] == 0) or (px < w - 1 and was[i + 1] == 0) or (py > 0 and was[i - w] == 0) \
						or (py < h - 1 and was[i + w] == 0): ink[i] = m

	## Give the rim of `body` a skin: [[depth in pixels, ink], ...] deepest first.
	func rind(body: int, skins: Array) -> void:
		var deep: int = skins[0][0]
		var away := PackedByteArray()
		away.resize(w * h)
		var edge: Array[int] = []
		for i: int in w * h:
			if ink[i] != body: edge.append(i)
		for ring: int in range(1, deep + 1):
			var next: Array[int] = []
			for i: int in edge:
				var px := i % w
				for j: int in [i - 1 if px > 0 else -1, i + 1 if px < w - 1 else -1, i - w, i + w]:
					if j >= 0 and j < w * h and ink[j] == body and away[j] == 0:
						away[j] = ring
						next.append(j)
			edge = next
		for i: int in w * h:
			if away[i] == 0: continue
			for s: Array in skins:
				if away[i] <= s[0]: ink[i] = s[1]

	## Largest areas first, each allowed to run underneath whatever follows.
	## An outline ink named as `under` goes down first, as one cheap silhouette.
	func hang(b: Kit.Brush, under := 0) -> int:
		var area := {}
		for m: int in ink: area[m] = area.get(m, 0) + 1
		area.erase(0)
		var order: Array = area.keys()
		order.sort_custom(func(a: int, c: int) -> bool: return a == under or (c != under and area[a] > area[c]))
		var rank := PackedByteArray()
		rank.resize(256)
		for i: int in order.size(): rank[order[i]] = i + 1
		var made := 0
		for i: int in order.size():
			var m: int = order[i]
			var level := i + 1
			var done := PackedByteArray()
			done.resize(w * h)
			for py: int in h:
				var px := ink.find(m, py * w)
				if px < 0: break
				if px >= (py + 1) * w: continue
				px -= py * w
				while px < w:
					var at0 := py * w + px
					if ink[at0] != m or done[at0]:
						px += 1
						continue
					# Grow downwards while narrowing, and keep the best rectangle seen.
					var wide := w - px
					var tall := 0
					var gain := 0
					var best := 0
					var size := Vector2i.ONE
					var columns := PackedInt32Array()
					while py + tall < h:
						var row := (py + tall) * w + px
						var fit := 0
						while fit < wide and rank[ink[row + fit]] >= level: fit += 1
						if fit == 0: break
						if tall == 0: columns.resize(fit)
						for k: int in range(fit, wide if tall > 0 else 0): gain -= columns[k]
						wide = fit
						for k: int in fit:
							if ink[row + k] == m and not done[row + k]:
								columns[k] += 1
								gain += 1
						tall += 1
						if gain > best:
							best = gain
							size = Vector2i(wide, tall)
					while size.x > 1 and _idle(m, done, px + size.x - 1, py, size.y): size.x -= 1
					for r: int in size.y:
						for k: int in range((py + r) * w + px, (py + r) * w + px + size.x): done[k] = 1
					b.box(x0 + px * u, y0 + py * u, size.x * u, size.y * u, m)
					made += 1
					px += size.x
		return made

	func _idle(m: int, done: PackedByteArray, px: int, py: int, tall: int) -> bool:
		for r: int in tall:
			var i := (py + r) * w + px
			if ink[i] == m and not done[i]: return false
		return true


## Redraw everything a part added as one picture. Lamps and overlaps leave a
## lot of hidden paint behind; this keeps only what can be seen.
static func settle(kit: Kit, plane: String, from: int) -> void:
	var rows: Array = kit.rows[plane]
	if rows.size() - from < 40: return
	var area := Rect2i(rows[from][0], rows[from][1], rows[from][2], rows[from][3])
	for i: int in range(from, rows.size()): area = area.merge(Rect2i(rows[i][0], rows[i][1], rows[i][2], rows[i][3]))
	var e := Easel.new(area, 1)
	for i: int in range(from, rows.size()):
		var r: Array = rows[i]
		for y: int in range(r[1] - area.position.y, r[1] - area.position.y + r[3]):
			var at0: int = y * e.w + r[0] - area.position.x
			for x: int in range(at0, at0 + r[2]): e.ink[x] = r[4]
	var old := rows.slice(from)
	rows.resize(from)
	var b := Kit.Brush.new()
	b.kit = kit
	b.plane = plane
	if e.hang(b) >= old.size():
		rows.resize(from)
		rows.append_array(old)


## Drop what later paint hides completely, then join stacked rows. The picture
## stays the same cell for cell.
static func tidy(kit: Kit, plane: String, from: int) -> void:
	var rows: Array = kit.rows[plane]
	if rows.size() == from: return
	var area := Rect2i(rows[from][0], rows[from][1], rows[from][2], rows[from][3])
	for i: int in range(from, rows.size()): area = area.merge(Rect2i(rows[i][0], rows[i][1], rows[i][2], rows[i][3]))
	var taken := PackedByteArray()
	taken.resize(area.size.x * area.size.y)
	var kept: Array = []
	# Last painted first: a row stays if it still finds a free cell.
	for i: int in range(rows.size() - 1, from - 1, -1):
		var r: Array = rows[i]
		var seen := false
		for y: int in range(r[1] - area.position.y, r[1] + r[3] - area.position.y):
			var first: int = y * area.size.x + r[0] - area.position.x
			var free := taken.find(0, first)
			if free < 0 or free >= first + r[2]: continue
			seen = true
			for x: int in range(free, first + r[2]): taken[x] = 1
		if seen: kept.append(r)
	kept.reverse()
	rows.resize(from)
	for r: Array in kept:
		var here := Rect2i(r[0], r[1], r[2], r[3])
		var joined := false
		for back: int in range(rows.size() - 1, maxi(from, rows.size() - 16) - 1, -1):
			var o: Array = rows[back]
			if o[4] == r[4] and o[0] == r[0] and o[2] == r[2] and (o[1] + o[3] == r[1] or r[1] + r[3] == o[1]):
				rows[back] = [o[0], mini(o[1], r[1]), o[2], o[3] + r[3], o[4]]
				joined = true
				break
			if Rect2i(o[0], o[1], o[2], o[3]).intersects(here): break
		if not joined: rows.append(r)


## Points along a cubic curve.
static func bend(a: Vector2, b: Vector2, c: Vector2, d: Vector2, count := 10) -> Array:
	var out: Array = []
	for i: int in count + 1: out.append(a.bezier_interpolate(b, c, d, float(i) / count))
	return out


## Everybody here is about sixteen cells tall. pose: 0 stands, 1 reaches up,
## 2 bends forward. dir faces them.
static func person(b: Kit.Brush, x: int, foot: int, coat := 153, dir := 1, pose := 0, hat := 124, boots := DARK) -> void:
	b.box(x, foot - 5, 2, 5, boots)
	b.box(x + 3, foot - 5, 2, 5, boots)
	b.box(x, foot - 11, 5, 6, coat)
	b.box(x + 1, foot - 14, 3, 3, 87)
	b.box(x - 1, foot - 15, 7, 1, hat)
	b.box(x + 1, foot - 17, 3, 2, hat)
	match pose:
		0: b.box(x + (5 if dir > 0 else -2), foot - 10, 2, 4, coat)
		1: b.box(x + (5 if dir > 0 else -2), foot - 16, 2, 7, coat)
		2: b.box(x + (5 if dir > 0 else -5), foot - 10, 5, 2, coat)


## A drooping frond: a crescent with a ragged lower edge.
static func frond(e: Easel, root: Vector2, tip: Vector2, lift: float, tones: Array, size := 9.0) -> void:
	var spine := bend(root, root.lerp(tip, 0.3) - Vector2(0, lift), root.lerp(tip, 0.75) - Vector2(0, lift), tip, 12)
	var edge: Array = spine.duplicate()
	for i: int in range(spine.size() - 1, 0, -1):
		var p: Vector2 = spine[i]
		edge.append(p + Vector2(signf(tip.x - root.x) * 2.0, size * (1.5 if i % 4 < 2 else 0.6) * (0.4 + sin(PI * i / 13.0) * 0.8)))
	e.poly(edge, tones[0])
	e.stroke(spine, 2.4, 1.2, tones[1], Vector2(0, 0.6))
	e.stroke(spine.slice(0, 10), 1.2, 1.0, tones[2], Vector2(0, -0.4))


## A blade leaf with a light upper half.
static func blade(e: Easel, root: Vector2, tip: Vector2, belly: float, tones: Array) -> void:
	var side := (tip - root).normalized().orthogonal()
	if side.y > 0: side = -side
	var low := root.lerp(tip, 0.45) - side * belly
	var high := root.lerp(tip, 0.45) + side * belly
	var under := bend(root, low, low, tip, 8)
	var over := bend(tip, high, high, root, 8)
	e.poly(under + over, tones[1])
	e.poly(bend(root, root.lerp(tip, 0.4), root.lerp(tip, 0.7), tip, 6) + over, tones[2])
	e.stroke([root, tip], 1.0, 1.0, tones[0])


## White-painted iron. Heavy members carry their own shadow.
static func iron(e: Easel, points: Array, r := 1.0) -> void:
	if r > 1.0: e.stroke(points, r + 1.0, r + 1.0, 51, Vector2(0.4, 0.2))
	e.stroke(points, r, r, 107)


## A slack wire, in short level pieces.
static func wire(b: Kit.Brush, a: Vector2, c: Vector2, sag: float) -> void:
	var count := maxi(int(absf(c.y - a.y) * 0.6 + sag), int(absf(c.x - a.x) / 9.0))
	var last := a
	for i: int in range(1, count + 1):
		var t := float(i) / count
		var q := a.lerp(c, t) + Vector2(0, sag * 4.0 * t * (1.0 - t))
		b.box(int(minf(last.x, q.x)), int((last.y + q.y) * 0.5), int(absf(q.x - last.x)) + 1, 1, DARK)
		last = q


static func lamp(b: Kit.Brush, x: int, y: int, drop: int) -> void:
	b.box(x, y, 1, drop, DARK)
	b.box(x - 4, y + drop, 9, 2, DARK)
	b.box(x - 3, y + drop + 2, 7, 7, 139)
	b.box(x - 1, y + drop + 3, 3, 5, Parts.LAMP_WARM)
	b.box(x - 2, y + drop + 9, 5, 1, DARK)


# ---------------------------------------------------------------- distance

## Far: pale onion domes and spires, two flat tones on the lilac.
static func _beyond(kit: Kit) -> void:
	for s: Array in [[4400, 640, 96, 250, 155, 180], [4990, 640, 120, 300, 180, 14], [5290, 640, 74, 210, 180, 14]]:
		var half := _onion_side(s[2], s[3])
		var b := kit.at("background", s[0], s[1])
		b.step = 4
		b.poly(half + _flip(half), s[5])
		b.box(-2, -s[3] - 40, 4, 44, s[5])
		var e := Easel.new(Rect2i(-s[2] - 8, -s[3], s[2] * 2 + 16, s[3]), 4)
		for k: float in [0.35, 0.75, -0.35, -0.75]: e.stroke(_squeeze(half, k), 2.0, 2.0, s[4])
		e.hang(b)


static func _onion_side(r: float, tall: float) -> Array:
	return [Vector2(r * 0.8, 0), Vector2(r * 0.8, -tall * 0.27)] \
		+ bend(Vector2(r * 0.74, -tall * 0.28), Vector2(r * 1.14, -tall * 0.42), Vector2(r * 1.08, -tall * 0.62), Vector2(r * 0.56, -tall * 0.76), 14) \
		+ bend(Vector2(r * 0.56, -tall * 0.76), Vector2(r * 0.27, -tall * 0.84), Vector2(r * 0.08, -tall * 0.87), Vector2(r * 0.03, -tall), 10).slice(1)


static func _flip(points: Array) -> Array:
	var out := _squeeze(points, -1.0)
	out.reverse()
	return out


static func _squeeze(points: Array, k: float) -> Array:
	return points.map(func(p: Vector2) -> Vector2: return Vector2(p.x * k, p.y))


## Middle: the other bank. Poplars, a dark glasshouse, and a water tower that
## somebody was allowed to design as a watering can.
static func _far_bank(kit: Kit) -> void:
	var base := kit.at("effects", 4835, 612)
	base.box(-500, -8, 1000, 60, 140)
	base.box(-500, -8, 1000, 2, 146)
	for t: Array in [[4262, 150], [4296, 190], [4590, 120], [4632, 168], [5010, 96], [5330, 176], [5368, 220], [5408, 160]]:
		var e := Easel.new(Rect2i(-26, -t[1] - 4, 52, t[1] + 4), 4)
		e.disc(0, -t[1] * 0.52, 19, t[1] * 0.48, 140)
		e.disc(-6, -t[1] * 0.56, 9, t[1] * 0.38, 146)
		e.box(-3, -20, 6, 20, 140)
		e.hang(kit.at("effects", t[0], 606))
	# A long dark house with a lit gardener's window.
	var g := Easel.new(Rect2i(-120, -200, 240, 200), 4)
	g.disc(0, -84, 110, 104, 140, -1.0, 0.0)
	g.box(-110, -84, 220, 84, 140)
	for k: float in [0.0, 0.36, 0.7, 1.0]:
		for side: int in [-1, 1]:
			g.stroke(bend(Vector2(108 * k * side, 0), Vector2(108 * k * side, -130), Vector2(80 * k * side, -178), Vector2(0, -186), 14), 1.5, 1.5, 146)
	for y: int in [-132, -84, -40]: g.box(-106, y, 212, 3, 146)
	g.hang(kit.at("effects", 4600, 606))
	var c := Easel.new(Rect2i(-110, -270, 240, 270), 3)
	for x: int in [-44, 38]:
		c.box(x, -130, 8, 130, 140)
		c.box(x, -130, 2, 130, 146)
	for i: int in 3: c.stroke([Vector2(-42, -4 - i * 42), Vector2(42, -44 - i * 42)], 1.5, 1.5, 140)
	c.poly([Vector2(-52, -130), Vector2(50, -130), Vector2(40, -222), Vector2(-42, -222)], 140)
	c.poly([Vector2(-50, -132), Vector2(-34, -132), Vector2(-28, -220), Vector2(-40, -220)], 146)
	c.stroke(bend(Vector2(-42, -210), Vector2(-100, -230), Vector2(-104, -150), Vector2(-50, -144), 12), 4.0, 4.0, 140)
	c.poly([Vector2(46, -152), Vector2(96, -214), Vector2(106, -206), Vector2(48, -132)], 140)
	c.poly([Vector2(86, -220), Vector2(112, -194), Vector2(118, -204), Vector2(94, -228)], 146)
	c.stroke(bend(Vector2(-30, -222), Vector2(-20, -262), Vector2(20, -262), Vector2(32, -222), 10), 4.0, 4.0, 140)
	c.box(-46, -196, 88, 3, 146)
	c.box(-46, -154, 94, 3, 146)
	c.hang(kit.at("effects", 4985, 606))


# ---------------------------------------------------------------- the quay

static func _quay(kit: Kit) -> void:
	# West end: a pier with a lamp, and steps for swans.
	var w := kit.at("scripted", 4226, QUAY)
	for i: int in 5: w.box(-34 + i * 9, 34 - i * 8, 70, 60, 58 if i % 2 else 31)
	w.plate(0, -22, 26, 116, [50, 58, 138], 3)
	w.box(-3, -26, 32, 5, 107)
	w.box(12, -58, 3, 32, 51)
	lamp(w, 13, -74, 6)
	var b := kit.at("scripted", 4835, QUAY)
	b.box(-566, 0, 1132, 92, DARK)
	b.box(-566, 1, 1132, 90, 31)
	b.box(-566, 1, 1132, 2, 107)
	b.box(-566, 3, 1132, 4, 58)
	b.box(-566, 7, 1132, 2, DARK)
	for x: int in range(-540, 560, 74):
		b.box(x, 9, 12, 80, 58)
		b.box(x + 11, 9, 2, 80, 50)
	# Blind arches at the water line, each with its own drain.
	b.step = 4
	for i: int in 15:
		var x := -522 + i * 74
		b.arc(x + 31, 36, 24, 22, 0, 138, -1.0, -0.1)
		b.arc(x + 31, 38, 22, 20, 0, 50, -1.0, 0.0)
		b.box(x + 9, 38, 44, 20, 50)
		if i % 3 == 1:
			b.box(x + 27, 24, 8, 6, 54)
			b.box(x + 28, 30, 6, 30, 21)
			b.box(x + 29, 30, 2, 30, 121)
		elif i % 3 == 2: b.box(x + 29, 22, 4, 5, 139)
	var random := Parts.rng(9)
	for i: int in 9:
		var x := random.randi_range(-556, 540)
		var fall := random.randi_range(6, 24)
		b.box(x, 2, random.randi_range(6, 15), 4, 190)
		b.box(x + 3, 5, 3, fall, [153, 176, 190][i % 3])
		b.box(x + 2, 5 + fall, 5, 3, [150, 179, 156][i % 3])


# ---------------------------------------------------------------- house one

static func _hall_points(half: float, spring: float, rise: float) -> Array:
	var out: Array = [Vector2(-half, 0), Vector2(-half, -spring)]
	for i: int in 17:
		var a := PI - PI * i / 16.0
		out.append(Vector2(cos(a) * half, -spring - sin(a) * rise))
	return out + [Vector2(half, 0)]


static func _backdrop(e: Easel, points: Array, top: float) -> void:
	e.poly(points, 63)
	e.on = {63:true}
	e.glow(-30, top + 50, 150, 130, 1, {63:185})
	e.on = {}
	e.inside = true


static func _palm_house(kit: Kit) -> void:
	var b := kit.at("scripted", 4425, QUAY)
	var e := Easel.new(Rect2i(-140, -230, 280, 230), 5)
	var nave := _hall_points(78, 128, 92)
	var aisles := _hall_points(136, 52, 70)
	e.poly(aisles, 146)
	e.poly(nave, 146)
	e.poly(_squeeze(nave, 0.86), 185)
	e.poly(_hall_points(126, 48, 62).slice(0, 7) + [Vector2(-82, 0)], 185)
	e.poly([Vector2(82, 0)] + _hall_points(126, 48, 62).slice(12), 185)
	e.inside = true
	# Background greenery, two quiet tones.
	for q: Array in [[-60, -46, 40], [58, -40, 46], [-118, -30, 26], [120, -34, 28]]: e.disc(q[0], q[1], q[2] * 0.7, q[2], 178)
	for q: Array in [[-70, -30, 28], [66, -26, 30], [-104, -16, 22], [104, -16, 26]]: e.disc(q[0], q[1], q[2], q[2], 153)
	e.hang(b)
	e = Easel.new(Rect2i(-141, -231, 282, 231), 3)
	for s: Array in [[-112, -8, -134, -72], [-106, -8, -90, -84], [112, -8, 94, -84], [114, -8, 132, -60]]:
		blade(e, Vector2(s[0], s[1]), Vector2(s[2], s[3]), 11, LEAF)
	# The resident.
	for s: Array in [[-6, -40, -68, -62], [6, -40, 62, -66]]:
		blade(e, Vector2(s[0], s[1]), Vector2(s[2], s[3]), 14, LEAF)
	e.limb(bend(Vector2(2, -34), Vector2(34, -64), Vector2(-46, -84), Vector2(-22, -122), 14), 10, 9, [26, 153, 150, 179])
	e.form(-6, -152, 48, 42, [26, 153, 150, 179, 191])
	for q: Array in [[-36, -168, 5], [-24, -182, 4], [-42, -148, 4], [-30, -134, 5], [-14, -190, 3]]: e.disc(q[0], q[1], q[2], q[2], 191)
	e.on = {26:true, 153:true, 150:true, 179:true, 191:true, 0:true}
	e.poly([Vector2(-22, -148), Vector2(34, -188), Vector2(50, -170), Vector2(48, -124), Vector2(26, -120)], 186)
	e.on = {}
	e.poly([Vector2(-14, -146), Vector2(30, -128), Vector2(18, -122)], 182)
	for i: int in 5:
		var t := 0.2 + i * 0.17
		var up := Vector2(-22, -150).lerp(Vector2(36, -190), t)
		var low := Vector2(-22, -148).lerp(Vector2(30, -118), t)
		e.poly([up + Vector2(-4, 1), up + Vector2(5, -3), up + Vector2(4, 12)], 107)
		e.poly([low + Vector2(-4, 0), low + Vector2(5, 3), low + Vector2(2, -9)], 107)
	e.limb([Vector2(-22, -149), Vector2(38, -191)], 5, 5, [148, 182, 194])
	e.limb([Vector2(-22, -146), Vector2(32, -116)], 5, 5, [148, 182, 194])
	# One eye, politely half closed.
	e.disc(-10, -178, 9, 8, 107)
	e.disc(-7, -176, 4, 4, DARK)
	e.disc(-10, -179, 10, 9, 153, -1.0, -0.15)
	e.stroke([Vector2(-21, -188), Vector2(-3, -190)], 1.0, 1.0, 26)
	# Bow tie.
	for side: int in [-1, 1]:
		e.poly([Vector2(-24, -112), Vector2(-24 + 24 * side, -124), Vector2(-24 + 24 * side, -99)], 85)
		e.poly([Vector2(-24, -112), Vector2(-24 + 21 * side, -121), Vector2(-24 + 21 * side, -108)], 182)
	e.box(-28, -117, 8, 11, 194)
	# Pot, and pots.
	e.poly([Vector2(-32, -38), Vector2(36, -38), Vector2(26, 0), Vector2(-22, 0)], 103)
	e.poly([Vector2(-30, -36), Vector2(-14, -36), Vector2(-10, 0), Vector2(-20, 0)], 53)
	e.poly([Vector2(22, -36), Vector2(34, -36), Vector2(25, 0), Vector2(14, 0)], 186)
	e.box(-38, -44, 80, 9, 103)
	e.box(-38, -44, 80, 2, 194)
	e.box(-38, -37, 80, 2, 186)
	e.inside = false
	e.hang(b)
	_dinner(b)
	# Frame. The front glass is out, for reasons nobody will discuss.
	var f := Easel.new(Rect2i(-146, -246, 292, 246))
	for side: int in [-1, 1]:
		for r: float in [0.45, 0.72]: iron(f, bend(Vector2(136 * side, -56), Vector2(118 * side, -56 - 66 * r), Vector2(98 * side, -62 - 70 * r), Vector2(80 * side, -66 - 76 * r), 8))
	for i: int in 5:
		var a := PI * (i + 0.5) / 5.0
		iron(f, [Vector2(cos(a) * 52, -128 - sin(a) * 66), Vector2(cos(a) * 76, -128 - sin(a) * 90)])
	for half: Array in [_hall_points(136, 52, 70).slice(0, 9), _hall_points(136, 52, 70).slice(11)]:
		f.stroke(half, 3.0, 3.0, 51, Vector2(0.4, 0.2))
		f.stroke(half, 2.0, 2.0, 107)
	f.stroke(nave, 3.0, 3.0, 107)
	for x: int in [-134, 82]: f.box(x, -54, 52, 3, 107)
	f.hang(b)
	b.box(-4, -240, 8, 22, 107)
	b.ball(0, -244, 6, [136, 2, 139])
	# Plinth and steps.
	for side: Array in [[-140, 104], [36, 104]]:
		b.plate(side[0], -13, side[1], 13, [51, 138, 107], 2)
		for i: int in 5: b.box(side[0] + 7 + i * 19, -9, 13, 5, 50)
	for x: int in [-60, 60]: lamp(b, x, -128, 12)


## A gardener halfway up a ladder, offering a sausage at fork's length.
static func _dinner(b: Kit.Brush) -> void:
	Parts.ladder(b, 60, -112, 112, "wood")
	person(b, 62, -108, 63, -1, 1)
	b.line(Vector2(61, -122), Vector2(44, -142), 1, 107)
	b.box(37, -148, 11, 5, 48)
	b.box(37, -148, 11, 1, 194)
	person(b, -72, 0, 146, 1, 2, 2)
	b.box(-64, -13, 10, 7, 54)
	b.box(-55, -15, 5, 2, 54)


# ---------------------------------------------------------------- house two

static func _onion(kit: Kit) -> void:
	var b := kit.at("scripted", 4795, QUAY)
	var side := _onion_side(150, 304)
	# The shell turns: shade to the right, sky caught on the left shoulder.
	var back := Easel.new(Rect2i(-165, -310, 330, 310), 5)
	back.poly(side + _flip(side), 146)
	back.poly(_squeeze(side, 0.7) + _flip(_squeeze(side, 0.95)), 185)
	back.poly(_squeeze(side, -0.62) + _flip(_squeeze(side, 0.84)), 145)
	back.inside = true
	for q: Array in [[-104, -20, 30, 44], [104, -24, 34, 50], [-20, -30, 60, 24]]: back.disc(q[0], q[1], q[2], q[3], 178)
	for q: Array in [[-84, -10, 40, 26], [92, -10, 36, 30]]: back.disc(q[0], q[1], q[2], q[3], 153)
	back.hang(b)
	var e := Easel.new(Rect2i(-165, -309, 330, 309), 3)
	# Tree ferns.
	for t: Array in [[-86, -76, -176, 9, 70], [104, 98, -138, 7, 48]]:
		e.limb(bend(Vector2(t[0], 0), Vector2(t[0] - 10, -40), Vector2(t[1] + 6, t[2] * 0.6), Vector2(t[1], t[2]), 12), t[3], t[3] * 0.7, TRUNK)
		for y: int in range(-24, int(t[2]), -46): e.stroke([Vector2(t[0] - 7 + (t[1] - t[0]) * y / t[2], y), Vector2(t[0] + 7 + (t[1] - t[0]) * y / t[2], y + 3)], 1.0, 1.0, 84)
		var r: float = t[4]
		var top := Vector2(t[1], t[2])
		for s: Array in [[0.1, -0.5, 14, 178, 176], [-1.05, 0.16, 40, 153, 150], [1.05, 0.16, 40, 153, 150], [-0.7, 0.62, 34, 176, 179], [0.72, 0.62, 34, 176, 179]]:
			frond(e, top, top + Vector2(s[0], s[1]) * r, s[2], [s[3], s[4], 191], r * 0.17)
		e.disc(top.x, top.y, 6, 5, 187)
	# The lily, occupied.
	e.limb(bend(Vector2(6, 0), Vector2(34, -30), Vector2(-16, -52), Vector2(8, -92), 10), 6, 6, [26, 153, 150, 179])
	for s: Array in [[-62, -8], [70, -12]]: blade(e, Vector2(6, -6), Vector2(s[0], s[1]), 12, LEAF)
	for s: Array in [[-60, -142], [76, -142], [-30, -154], [46, -154], [8, -160]]: _petal(e, Vector2(8, -88), Vector2(s[0], s[1]), 20, [155, 156, 195])
	e.hang(b)
	_sleeper(b.moved(8, -124))
	var g := Easel.new(Rect2i(-84, -140, 184, 62))
	for s: Array in [[-72, -124], [88, -124], [-36, -114], [52, -114], [8, -110]]: _petal(g, Vector2(8, -82), Vector2(s[0], s[1]), 19, [181, 195, 107])
	g.outline(155)
	g.hang(b, 155)
	_onion_frame(b, side)


static func _petal(e: Easel, root: Vector2, tip: Vector2, belly: float, tones: Array) -> void:
	var s := (tip - root).normalized().orthogonal() * belly
	e.poly(bend(root, root.lerp(tip, 0.3) + s, root.lerp(tip, 0.8) + s, tip, 8) + bend(tip, root.lerp(tip, 0.8) - s, root.lerp(tip, 0.3) - s, root, 8), tones[1])
	e.poly(bend(root, root.lerp(tip, 0.3) + s * 0.1, root.lerp(tip, 0.8) + s * 0.1, tip, 8) + bend(tip, root.lerp(tip, 0.8) - s, root.lerp(tip, 0.3) - s, root, 8), tones[2])
	e.stroke([root, root.lerp(tip, 0.85)], 1.0, 1.0, tones[0])


## Night-cap, blanket, one foot out.
static func _sleeper(b: Kit.Brush) -> void:
	b.box(-34, -10, 70, 14, 146)
	b.box(-34, -13, 58, 5, 63)
	b.box(-20, -15, 40, 3, 63)
	for x: int in [-22, -8, 6, 18]: b.box(x, -13, 3, 12, 2)
	b.box(-44, -14, 14, 8, 107)
	b.box(-40, -20, 8, 8, 87)
	b.box(-39, -16, 2, 1, DARK)
	b.poly([Vector2(-42, -19), Vector2(-31, -19), Vector2(-33, -26), Vector2(-48, -30), Vector2(-46, -26)], 182)
	b.box(-50, -31, 4, 4, 107)
	b.box(30, -18, 4, 6, 87)


static func _onion_frame(b: Kit.Brush, side: Array) -> void:
	var f := Easel.new(Rect2i(-172, -346, 344, 346))
	var bulb := side.slice(2)
	for k: float in [0.34, 0.7]:
		for s: int in [-1, 1]: iron(f, _squeeze(bulb, k * s))
	for q: Array in [[8, 9.0], [12, 7.0], [16, 4.0]]:
		var p: Vector2 = bulb[q[0]]
		var ring := bend(Vector2(-p.x, p.y), Vector2(-p.x * 0.5, p.y + q[1]), Vector2(p.x * 0.5, p.y + q[1]), p, 12)
		f.stroke(ring, 1.0, 1.0, 107)
	for s: int in [-1, 1]:
		f.stroke(_squeeze(bulb, s), 3.0, 1.0, 107)
	# Light sliding down the glass.
	f.stroke(_squeeze(bulb, -0.91).slice(4, 11), 3.0, 1.0, 121)
	f.hang(b)
	# Gallery on the drum.
	Parts.rail(b, -134, -84, 268, "white", 10)
	b.plate(-136, -86, 272, 9, [51, 138, 107], 2)
	b.box(-128, -77, 256, 3, DARK)
	for x: int in [-126, -84, 74, 116]:
		b.tube(x, -74, 10, 74, [51, 138, 107])
		b.box(x - 2, -76, 14, 4, 107)
		b.box(x - 2, -8, 14, 8, 138)
		b.box(x - 2, -8, 14, 2, 107)
	for x: int in [-100, 100]: b.arc(x, -58, 17, 16, 3, 138, -1.0, -0.1)
	b.arc(0, -40, 78, 36, 3, 138, -1.0, -0.4)
	# Finial, a tea light for ships.
	b.box(-2, -330, 5, 28, 107)
	b.box(-7, -312, 15, 3, 138)
	b.ball(0, -334, 8, [136, 2, 139])
	b.box(0, -354, 1, 14, DARK)
	# Lamp on a long chain, and the people on the gallery it is for.
	b.box(8, -256, 1, 52, DARK)
	b.poly([Vector2(-6, -196), Vector2(24, -196), Vector2(16, -206), Vector2(2, -206)], 136)
	b.box(0, -196, 18, 4, Parts.LAMP_WARM)
	person(b, 104, -86, 53, -1, 1)
	person(b, -112, -86, 146, 1, 0, 2)
	person(b, -58, 0, 53, 1, 0)
	person(b, 52, 0, 63, -1, 2)


# ---------------------------------------------------------------- house three

## The third stands a row further back.
static func _bell(kit: Kit) -> void:
	var b := kit.at("effects", 5160, QUAY)
	var jar := _hall_points(92, 104, 96)
	var e := Easel.new(Rect2i(-99, -207, 198, 207), 3)
	e.poly(jar, 146)
	e.inside = true
	e.on = {146:true}
	e.disc(0, 0, 130, 70, 140)
	e.on = {}
	e.glow(-14, -92, 84, 84, 3, {146:133, 140:133, 133:155, 155:180})
	e.glow(50, -56, 46, 46, 2, {146:133, 140:133, 133:155, 155:180})
	# Three lodgers and their young.
	_mushroom(e, 48, 0, 74, 34, 24, 7, [148, 181, 158, 156], 194)
	_mushroom(e, -64, 0, 48, 24, 18, 5, [63, 145, 183, 196], 141)
	_mushroom(e, -10, 0, 118, 58, 40, 12, [148, 182, 194, 125], 139)
	for q: Array in [[-38, 16, 9, 158], [22, 20, 11, 183], [80, 18, 8, 194], [-84, 14, 7, 158]]:
		e.box(q[0] - 2, -q[1], 4, q[1], 195)
		e.disc(q[0], -q[1], q[2], 7, q[3], -1.0, 0.1)
	e.poly([Vector2(-96, 0), Vector2(-60, -10), Vector2(10, -6), Vector2(60, -12), Vector2(96, 0)], 153)
	e.hang(b)
	# Front door and one lit window in the stalk.
	b.box(-15, -22, 11, 20, 84)
	b.arc(-9, -22, 6, 6, 0, 84, -1.0, 0.0)
	b.box(-7, -12, 2, 2, 139)
	b.box(-13, -58, 8, 9, 84)
	b.box(-12, -57, 6, 7, 139)
	person(b, 14, -6, 146, -1, 0, 2)
	# The glass itself: a thick rim, one long reflection, a knob.
	var g := Easel.new(Rect2i(-104, -232, 208, 236))
	g.stroke(jar, 4.0, 4.0, 51)
	g.stroke(jar, 3.0, 3.0, 121)
	g.stroke(jar.slice(1, 9), 1.0, 1.0, 107)
	g.stroke(_squeeze(jar, 0.82).slice(1, 8), 3.0, 1.0, 121)
	g.stroke(_squeeze(jar, 0.66).slice(1, 5), 1.0, 1.0, 145)
	g.form(0, -214, 15, 14, [51, 145, 121, 107])
	g.hang(b)
	b.plate(-108, -8, 216, 8, [63, 54, 143], 2)
	for x: int in [-100, 84]: b.plate(x, -30, 14, 24, [51, 138, 107], 2)
	for i: int in 9: b.box(-84 + i * 20, -5, 3, 3, 63)


static func _mushroom(e: Easel, x: int, foot: int, tall: int, rx: int, ry: int, stalk: int, tones: Array, gill: int) -> void:
	e.limb(bend(Vector2(x, foot), Vector2(x - 4, foot - tall * 0.4), Vector2(x + 4, foot - tall * 0.6), Vector2(x, foot - tall), 8), stalk, stalk * 0.7, [180, 156, 195])
	e.disc(x, foot - tall, rx * 0.92, ry * 0.34, gill, 0.0, 1.0)
	for i: int in range(-3, 4): e.stroke([Vector2(x + i * rx * 0.1, foot - tall), Vector2(x + i * rx * 0.24, foot - tall + ry * 0.3 * (1.0 - absf(i) * 0.14))], 1.0, 1.0, tones[0])
	var cap := Easel.new(Rect2i(e.x0, e.y0, e.w * e.u, e.h * e.u), e.u)
	cap.form(x, foot - tall + ry * 0.1, rx, ry * 1.1, tones)
	for py: int in e.h:
		if e.y0 + py * e.u >= foot - tall + ry * 0.12: break
		for px: int in e.w:
			if cap.ink[py * e.w + px]: e.dot(px, py, cap.ink[py * e.w + px])
	for q: Array in [[-0.5, -0.5, 0.11], [0.05, -0.72, 0.13], [0.5, -0.4, 0.1], [-0.12, -0.3, 0.09]]:
		e.disc(x + q[0] * rx, foot - tall + q[1] * ry, q[2] * rx, q[2] * rx * 0.7, 107)


# ---------------------------------------------------------------- between them

static func _between(kit: Kit) -> void:
	# Two slender standards carry the hanging gardens and most of the lamps.
	for s: Array in [[4612, 266], [4988, 380]]:
		var b := kit.at("scripted", s[0], QUAY)
		var tall: int = s[1]
		b.tube(-4, -tall, 9, tall, [51, 138, 107])
		for y: int in range(-tall + 60, -20, 58): b.box(-7, y, 15, 4, 107)
		b.plate(-11, -14, 23, 14, [51, 138, 107], 2)
		var e := Easel.new(Rect2i(-62, -tall - 2, 124, 60))
		for side: int in [-1, 1]:
			e.stroke(bend(Vector2(3 * side, -tall + 52), Vector2(10 * side, -tall + 14), Vector2(34 * side, -tall + 10), Vector2(56 * side, -tall + 2), 10), 2.0, 2.0, 138)
			e.stroke(bend(Vector2(20 * side, -tall + 20), Vector2(36 * side, -tall + 34), Vector2(16 * side, -tall + 40), Vector2(16 * side, -tall + 28), 8), 1.0, 1.0, 107)
		e.hang(b)
	var c := kit.at("scripted", 4612, QUAY)
	wire(c, Vector2(4, -150), Vector2(46, -96), 6)
	wire(c, Vector2(-4, -150), Vector2(-92, -176), 16)
	for q: Array in [[24, -120, 6], [-34, -144, 6], [-66, -156, 5]]: lamp(c, q[0], q[1], q[2])
	var d := kit.at("scripted", 4988, QUAY)
	wire(d, Vector2(4, -196), Vector2(268, -176), 16)
	d.tube(266, -180, 5, 180, [51, 138, 107])
	d.plate(261, -10, 15, 10, [51, 138, 107], 2)
	wire(d, Vector2(-4, -170), Vector2(-52, -190), 10)
	for q: Array in [[40, -186, 6], [104, -178, 8], [176, -174, 7], [236, -174, 6], [-30, -172, 6]]: lamp(d, q[0], q[1], q[2])
	person(c, -26, 0, 53, 1, 0)
	c.box(-19, -8, 12, 8, 54)
	c.box(-8, -10, 5, 2, 54)
	_audience(kit.at("scripted", 5342, QUAY))


## The front row. They have been told not to stand on the seats.
static func _audience(b: Kit.Brush) -> void:
	var e := Easel.new(Rect2i(-84, -104, 170, 104))
	for q: Array in [[-62, 54, 13, 182, 194], [-24, 78, 16, 195, 107], [18, 60, 14, 181, 158], [56, 84, 15, 2, 139]]:
		var x: float = q[0]
		var y: float = -q[1]
		var r: float = q[2]
		e.limb([Vector2(x, -10), Vector2(x - 2, y + r)], 2.5, 2.5, [153, 150, 179])
		# Two leaves, mid clap.
		e.stroke([Vector2(x - 2, y + r + 18), Vector2(x - 15, y + r)], 2.0, 4.5, 150)
		e.stroke([Vector2(x + 2, y + r + 18), Vector2(x + 13, y + r - 2)], 2.0, 4.5, 179)
		for i: int in 6:
			var a := i * TAU / 6.0 + 0.3
			e.disc(x + cos(a) * r, y + sin(a) * r, 8.0, 7.5, q[3] if i % 2 else q[4])
		e.form(x, y, r * 0.72, r * 0.72, [136, 147, 2, 139])
		for s: int in [-4, 4]: e.box(x + s - 1, y - 3, 2, 3, DARK)
		e.stroke([Vector2(x - 4, y + 4), Vector2(x, y + 6), Vector2(x + 4, y + 4)], 1.0, 1.0, DARK)
		e.poly([Vector2(x - 13, -16), Vector2(x + 13, -16), Vector2(x + 9, 0), Vector2(x - 9, 0)], 48)
		e.box(x - 15, -18, 30, 4, 53)
	e.hang(b)


# ---------------------------------------------------------------- up above

static func _canopy(e: Easel, x: float, y: float, r: float, fruit: int, seed: int) -> void:
	var random := Parts.rng(seed)
	for q: Array in [[-0.62, 0.18, 0.62], [0.64, 0.2, 0.6], [0.0, -0.3, 0.8], [0.1, 0.34, 0.6]]:
		e.form(x + q[0] * r, y + q[1] * r, q[2] * r, q[2] * r * 0.82, [178, 178, 192, 192, 127])
	for i: int in 7:
		var a := random.randf() * TAU
		var d := sqrt(random.randf()) * r * 0.95
		e.form(x + cos(a) * d, y + sin(a) * d * 0.7, 6, 6, [48, fruit, 118])


static func _aloft(kit: Kit) -> void:
	# Solid trays: [x, y, half width]. Bronze lip, earth, a rounded belly.
	var p := kit.at("play", 0, 0)
	for t: Array in [[4612, 336, 66], [4988, 222, 78], [4296, 250, 58]]:
		var e := Easel.new(Rect2i(t[0] - t[2] - 6, t[1] - 4, t[2] * 2 + 12, 34))
		e.disc(t[0], t[1] + 4, t[2], 24, 54, 0.0, 1.0)
		e.disc(t[0] - 6, t[1] + 4, t[2] - 14, 14, 127, 0.0, 1.0)
		e.disc(t[0] - 8, t[1] + 4, t[2] - 20, 9, 54, 0.0, 1.0)
		e.box(t[0] - t[2] - 4, t[1], t[2] * 2 + 8, 6, 113)
		e.box(t[0] - t[2] - 4, t[1], t[2] * 2 + 8, 2, 114)
		e.box(t[0] - t[2] + 4, t[1] - 4, t[2] * 2 - 8, 4, 109)
		e.hang(p)
	_tray_garden(kit.at("play", 4612, 336), 66, 3)
	_tray_garden(kit.at("play", 4296, 250), 58, 5)
	_orchard(kit.at("play", 4988, 218))
	_balloon(kit.at("play", 5160, 178))
	_dandelion(kit.at("scripted", 4470, 170))
	# The west garden hangs from three small balloons.
	var b := kit.at("play", 4296, 250)
	for q: Array in [[-40, -106, 21, 148], [2, -136, 25, 118], [42, -100, 20, 145]]:
		b.line(Vector2(q[0], q[1] + q[2]), Vector2(q[0] * 1.2, 0), 1, 73)
		var e := Easel.new(Rect2i(q[0] - 28, q[1] - 30, 56, 62))
		e.form(q[0], q[1], q[2], q[2] * 1.15, [85 if q[3] != 145 else 63, q[3], q[3], 107])
		e.poly([Vector2(q[0] - 4, q[1] + q[2] * 1.15 + 4), Vector2(q[0] + 4, q[1] + q[2] * 1.15 + 4), Vector2(q[0], q[1] + q[2] * 1.1 - 2)], 148)
		e.hang(b)


## Mounded green with long trailing ends. Kelp, lily and moss keep still out
## of water; the climbers that look the part would cover the sky in a minute.
static func _tray_garden(b: Kit.Brush, half: int, seed: int) -> void:
	var random := Parts.rng(seed)
	var e := Easel.new(Rect2i(-half - 12, -60, half * 2 + 24, 150))
	for i: int in 5:
		var x := lerpf(-half + 16, half - 16, i / 4.0)
		e.form(x, -4, 20, random.randf_range(14, 28), [178, 97, 192, 127])
	e.box(-half - 12, 2, half * 2 + 24, 30, 0)
	for i: int in 5:
		var x := lerpf(-half + 20, half - 20, i / 4.0) + random.randf_range(-6, 6)
		var tall := random.randf_range(28, 46)
		e.stroke([Vector2(x, -10), Vector2(x + 2, -tall)], 1.0, 1.0, 127)
		e.form(x + 2, -tall, 6, 5, [[148, 148, 107], [136, 118, 118], [85, 107, 107]][i % 3])
	for i: int in 6:
		var x := lerpf(-half - 5, half + 5, i / 5.0)
		var fall := random.randf_range(26, 44) + (36 if i % 5 == 0 else 0)
		e.stroke(bend(Vector2(x, 4), Vector2(x - 3, fall * 0.4), Vector2(x + 4, fall * 0.7), Vector2(x, fall), 6), 1.5, 1.0, [178, 97, 192][i % 3])
		for k: int in range(12, int(fall), 12): e.disc(x + (3 if k % 24 else -3), k, 3, 2, [192, 127][i % 2])
		e.disc(x, fall, 3, 3, [107, 148, 118][i % 3])
	e.hang(b)


static func _orchard(b: Kit.Brush) -> void:
	var e := Easel.new(Rect2i(-96, -114, 192, 116))
	for t: Array in [[-46, -62, 34, 53, 4], [34, -70, 40, 136, 9]]:
		e.limb(bend(Vector2(t[0], 0), Vector2(t[0] + 6, -14), Vector2(t[0] - 8, -30), Vector2(t[0], t[1] + 10), 6), 6, 4, [84, 91, 87])
		_canopy(e, t[0], t[1], t[2], t[3], t[4])
	for x: int in range(-66, 72, 22): e.disc(x, 0, 12, 7, 97, -1.0, 0.0)
	e.outline(84)
	e.hang(b, 84)
	b.box(-8, -14, 16, 14, 84)
	b.box(-7, -13, 14, 12, 91)
	for x: int in [-5, 0, 4]: b.box(x, -17, 4, 4, 118)
	person(b, -20, -2, 63, 1, 1, 87, 73)
	for x: int in [-52, 46]: b.box(x, 22, 2, 18, 97)


## A striped balloon on fruit duty.
static func _balloon(b: Kit.Brush) -> void:
	var e := Easel.new(Rect2i(-70, -78, 140, 168))
	for py: int in e.h:
		var y := e.y0 + (py + 0.5) * 2
		var half := 0.0
		if y < 10: half = 66.0 * sqrt(maxf(0.0, 1.0 - pow((y - 10) / 86.0, 2.0)))
		elif y < 68: half = lerpf(66.0, 14.0, pow((y - 10) / 58.0, 1.35))
		for px: int in e.w:
			var x := e.x0 + (px + 0.5) * 2
			if absf(x) >= half: continue
			var a := asin(clampf(x / half, -1.0, 1.0)) / PI + 0.5
			e.ink[py * e.w + px] = ([148, 148, 148] if int(a * 7.0) % 2 == 0 else [88, 125, 107])[0 if a > 0.8 else 1 if a > 0.42 else 2]
	e.outline(85)
	e.hang(b, 85)
	b.box(-62, 14, 124, 5, 136)
	for x: int in [-13, 0, 12]: b.box(x, 68, 1, 26, 73)
	b.plate(-18, 94, 37, 20, [84, 91, 87], 2)
	for y: int in [99, 105]: b.box(-16, y, 33, 1, 84)
	b.box(-3, 72, 7, 4, Parts.LAMP_WARM)
	for x: int in [-22, 19]: b.box(x, 98, 4, 9, 56)
	person(b, -12, 95, 178, -1, 1, 148, 73)
	# Net, long enough to be optimistic.
	b.line(Vector2(-14, 80), Vector2(-54, 62), 2, 87)
	b.box(-66, 58, 13, 2, 107)
	for i: int in 4: b.box(-65 + i, 60 + i * 2, 11 - i * 2, 2, 121)
	b.box(-62, 60, 5, 5, 53)
	for x: int in [5, 10, 14]: b.box(x, 91, 4, 4, 118)


## Commuting by seed.
static func _dandelion(b: Kit.Brush) -> void:
	for i: int in 7:
		var a := PI * (i + 0.5) / 7.0
		var tip := Vector2(cos(a) * 30, -sin(a) * 26)
		b.line(Vector2.ZERO, tip, 1, 107)
		b.box(int(tip.x) - 3, int(tip.y) - 2, 6, 3, 107)
	b.box(0, 0, 1, 44, 124)
	person(b, -2, 60, 53, 1, 1)
	b.box(4, 50, 7, 6, 84)


# ---------------------------------------------------------------- below

## Rear planes slide a little when the view moves. This lines a room's floor up
## with its Play floor for a view centred on `cam`, where the boat goes by.
static func level(kit: Kit, x: int, floor: int, cam := 600, plane := "scripted") -> Kit.Brush:
	var b := kit.at(plane, x, floor)
	b.origin.y = roundi(floor - (cam - kit.extent.y * 0.5) * (1.0 - kit.factor(plane)))
	return b


## [left, right, crown, floor, how much of the height is arch]
const BURROWS := [[4268, 4470, 712, 804, 0.5], [4504, 4900, 702, 818, 0.62], [4938, 5206, 726, 802, 0.5], [5244, 5408, 706, 814, 0.45], [4566, 4806, 884, 948, 0.7]]


static func _burrows(kit: Kit) -> void:
	_roots(level(kit, 4702, 818, 730, "effects"))
	for room: Array in [[_potting, 4369, 804, "effects"], [_stove, 5326, 814, "effects"], [_doctors, 4702, 818, "scripted"], [_dormitory, 5072, 802, "scripted"]]:
		var was: int = kit.rows[room[3]].size()
		room[0].call(level(kit, room[1], room[2], 730 if room[3] == "effects" else 700, room[3]))
		settle(kit, room[3], was)
	_mole(level(kit, 4686, 948, 760, "effects"))
	# One piece of ground with the rooms scooped out of it.
	var e := Easel.new(Rect2i(4230, 680, 1210, 334))
	e.box(4230, 680, 1210, 334, 100)
	for r: Array in BURROWS:
		var mid: float = (r[0] + r[1]) * 0.5
		var half: float = (r[1] - r[0]) * 0.5
		var arch: float = (r[3] - r[2]) * r[4]
		e.disc(mid, r[2] + arch, half, arch, 0, -1.0, 0.0)
		e.box(r[0], r[2] + arch, half * 2, r[3] - r[2] - arch, 0)
	# Doorways, and a ladder shaft to the lodger downstairs.
	for d: Array in [[4460, 60, 766, 804], [4890, 60, 764, 802], [5196, 60, 764, 802]]: e.box(d[0], d[2], d[1], d[3] - d[2], 0)
	e.box(4740, 810, 24, 100, 0)
	e.box(4730, 818, 44, 4, 100)
	var random := Parts.rng(77)
	for i: int in 70:
		var r: Array = BURROWS[i % 5]
		var x := random.randf_range(r[0] + 8, r[1] - 8)
		var u: float = (x - (r[0] + r[1]) * 0.5) / ((r[1] - r[0]) * 0.5)
		var y: float = r[2] + (r[3] - r[2]) * r[4] * (1.0 - sqrt(1.0 - u * u))
		e.disc(x, y, random.randf_range(4, 10), random.randf_range(3, 7), 100)
	e.rind(100, [[13, 84], [7, 109], [3, 56]])
	# Stones, and what an earlier tea party left behind.
	for i: int in 26:
		var x := random.randf_range(4240, 5420)
		var y := random.randf_range(850, 1000)
		if e.at(int(x), int(y)) != 100: continue
		var r := random.randf_range(4, 11)
		e.disc(x, y, r * 1.4, r, 50)
		e.disc(x - 1, y - 2, r, r * 0.55, 117)
	e.disc(5050, 916, 24, 18, 51)
	e.disc(5046, 912, 18, 12, 113)
	e.box(5038, 894, 24, 4, 62)
	e.disc(5050, 891, 4, 4, 113)
	e.stroke([Vector2(5070, 922), Vector2(5088, 904), Vector2(5094, 898)], 4, 2, 51)
	e.disc(5024, 914, 11, 11, 51)
	e.disc(5023, 914, 6, 7, 100)
	# Paved floors: a bright lip where feet go.
	for r: Array in BURROWS:
		e.box(r[0] - 30 if r[3] < 900 else r[0], r[3], r[1] - r[0] + (60 if r[3] < 900 else 0), 3, 58)
		e.box(r[0] - 30 if r[3] < 900 else r[0], r[3], r[1] - r[0] + (60 if r[3] < 900 else 0), 1, 113)
	e.box(4742, 816, 20, 8, 0)
	e.box(4230, 680, 1210, 4, 50)
	e.hang(kit.at("play", 0, 0))


static func _wall(b: Kit.Brush, half: int, tall: int, ink: int, seam: int, lip: int) -> void:
	b.box(-half, -tall - 30, half * 2, tall + 74, ink)
	for x: int in range(-half + 12, half, 26): b.box(x, -tall - 30, 1, tall + 30, seam)
	b.box(-half, -12, half * 2, 1, lip)
	b.box(-half, -11, half * 2, 55, seam)


static func _shelf(b: Kit.Brush, x: int, y: int, w: int) -> void:
	b.box(x, y, w, 2, 87)
	b.box(x, y + 2, w, 1, 26)
	for q: int in [x + 3, x + w - 5]: b.box(q, y + 3, 2, 5, 26)


static func _pot(b: Kit.Brush, x: int, foot: int, plant: int, tall: int) -> void:
	b.box(x, foot - 7, 9, 7, 48)
	b.box(x - 1, foot - 8, 11, 2, 53)
	if tall == 0: return
	b.box(x + 4, foot - 8 - tall, 1, tall, 153)
	b.box(x + 1, foot - 10 - tall, 7, 5, plant)
	b.box(x + 1, foot - 5 - tall / 2, 3, 2, 150)


static func _potting(b: Kit.Brush) -> void:
	_wall(b, 150, 120, 84, 26, 7)
	for x: int in [-52, 34]: Parts.strip(b, x, -76, 20, 72, true)
	_shelf(b, -92, -48, 74)
	for i: int in 5: _pot(b, -88 + i * 14, -48, [181, 179, 2, 156, 150][i], [8, 5, 11, 7, 9][i])
	# Seed drawers, each with its own opinion about spring.
	b.box(-90, -36, 60, 36, 26)
	for r: int in 3:
		for c: int in 5:
			b.box(-88 + c * 11, -34 + r * 11, 10, 10, 91 if (r + c * 2) % 4 else 87)
			b.box(-84 + c * 11, -30 + r * 11, 2, 2, 27)
	# Bench and potter.
	b.box(4, -15, 66, 3, 87)
	for x: int in [7, 63]: b.box(x, -12, 3, 12, 26)
	person(b, 22, 0, 63, 1, 2)
	_pot(b, 32, -15, 181, 7)
	_pot(b, 48, -15, 179, 0)
	b.box(56, -20, 14, 5, 56)
	for i: int in 4: b.box(4 + i * 12, -54, 1, 12 + (i % 2) * 5, 124)
	for i: int in 4: b.box(2 + i * 12, -42 + (i % 2) * 5, 5, 4, [117, 48, 117, 54][i])
	b.box(2, -56, 46, 2, 26)
	_pot(b, 80, 0, 2, 22)
	_pot(b, 74, 0, 182, 14)


## The dome's own roots, all making for a drink. This gallery is a plane
## deeper than its neighbours, so it opens up as the boat goes over.
static func _roots(b: Kit.Brush) -> void:
	_wall(b, 330, 150, 146, 140, 63)
	for x: int in [-222, -126, 0, 126, 222]:
		b.box(x - 8, -134, 16, 134, 140)
		b.box(x - 8, -134, 3, 134, 63)
	var jars := [[-168, 44, 183], [-86, 62, 135], [-32, 40, 181], [52, 74, 143], [104, 46, 194], [172, 54, 180]]
	for j: Array in jars: _jar(b, j[0], j[1], j[2])
	var e := Easel.new(Rect2i(-231, -136, 462, 138), 3)
	var random := Parts.rng(31)
	for j: Array in jars:
		for k: int in 3:
			var from := Vector2(j[0] + random.randf_range(-44, 44), -134)
			var end := Vector2(j[0] + random.randf_range(-9, 9), -random.randf_range(j[1] * 0.2, j[1] * 0.6) - 8)
			e.limb(bend(from, from + Vector2(random.randf_range(-20, 20), 34), Vector2(j[0] + random.randf_range(-16, 16), -j[1] - 34), end, 12), 5.5 if k == 0 else 3.0, 1.2, [84, 187, 124] if k % 2 else [26, 187, 87])
	for i: int in 10:
		var x := random.randf_range(-215, 215)
		e.stroke(bend(Vector2(x, -134), Vector2(x + 8, -118), Vector2(x - 8, -108), Vector2(x + 3, -134 + random.randf_range(24, 52)), 6), 2.5, 1.0, [84, 187, 88][i % 3])
	e.hang(b)
	for j: Array in jars:
		var half: int = j[1] * 2 / 5
		b.box(j[0] - half + 5, -j[1], 3, j[1] - 14, 107)
		b.box(j[0] - half - 2, -j[1] - 10, half * 2 + 4, 4, 121)


## Consultants. The patient is doing well and would like a biscuit.
static func _doctors(b: Kit.Brush) -> void:
	b.box(-216, 0, 432, 24, 50)
	b.box(-216, 0, 432, 1, 146)
	for x: int in [-126, 126]:
		b.box(x - 7, -130, 14, 130, 57)
		b.box(x - 7, -130, 3, 130, 48)
		b.box(x + 5, -130, 2, 130, 85)
		b.box(x - 10, -8, 20, 8, 58)
	Parts.ladder(b, 78, -60, 60, "wood")
	person(b, 80, -44, 107, -1, 2, 26)
	person(b, 4, 0, 107, -1, 2, 26)
	b.box(-8, -13, 6, 8, 125)
	person(b, -118, 0, 53, 1, 1)


## A lit jar on a wooden stand: liquid, meniscus, pale rim.
static func _jar(b: Kit.Brush, x: int, tall: int, ink: int) -> void:
	var half := tall * 2 / 5
	var deep := tall * 7 / 10
	b.box(x - half - 3, -7, half * 2 + 6, 7, 84)
	b.box(x - half - 3, -7, half * 2 + 6, 2, 91)
	b.box(x - half, -tall - 7, half * 2, tall, 145)
	b.box(x - half + 2, -tall - 5, half * 2 - 4, tall - 4, 63)
	b.box(x - half + 2, -deep - 7, half * 2 - 4, deep - 1, ink)
	b.box(x - half + 2, -deep - 8, half * 2 - 4, 2, 107)


static func _dormitory(b: Kit.Brush) -> void:
	_wall(b, 156, 96, 146, 140, 145)
	for i: int in 9: b.box(-124 + (i * 53) % 250, -66 + (i * 17) % 34, 2, 2, [2, 21, 125][i % 3])
	# Night light: a small moon on a cord.
	b.box(6, -84, 1, 22, DARK)
	b.disc(6, -52, 34, 30, 133)
	b.disc(6, -52, 24, 21, 155)
	b.disc(6, -52, 11, 11, 2)
	b.disc(5, -53, 9, 9, 125)
	b.disc(10, -56, 7, 7, 155)
	for i: int in 5:
		var x: int = [-122, -78, 34, 78, 106][i]
		if i == 4: continue
		_bed(b, x, [182, 54, 2, 181][i], i)
	# Tonight's chapter.
	b.box(-20, -9, 12, 3, 91)
	b.box(-19, -6, 2, 6, 26)
	b.box(-11, -6, 2, 6, 26)
	b.box(-18, -14, 5, 6, 53)
	b.box(-14, -9, 7, 3, 53)
	b.box(-9, -8, 2, 8, DARK)
	b.box(-17, -17, 3, 3, 87)
	b.box(-19, -18, 7, 1, 124)
	b.box(-17, -20, 3, 2, 124)
	b.box(-12, -14, 4, 5, 182)
	b.box(-8, -14, 4, 5, 107)
	lamp(b, 110, -76, 12)
	b.box(104, -14, 22, 14, 84)
	b.box(105, -13, 20, 2, 91)
	_pot(b, 110, -14, 195, 5)


## A bulb, tucked in. It is not to be disturbed until March.
static func _bed(b: Kit.Brush, x: int, quilt: int, seed: int) -> void:
	for px: int in [0, 38]:
		b.box(x + px, -26 if px == 0 else -17, 2, 26 if px == 0 else 17, 138)
		b.box(x + px - 1, -28 if px == 0 else -19, 4, 3, 2)
	b.box(x, -8, 40, 3, 51)
	b.box(x + 2, -12, 36, 4, 107)
	b.arc(x + 9, -17, 9, 8, 0, 85, -1.0, 1.0)
	b.arc(x + 8, -18, 8, 7, 0, 124, -1.0, 1.0)
	b.box(x + 5, -23, 1, 9, 187)
	b.box(x + 7, -28, 3, 5, 150)
	b.box(x + 9, -31, 2, 4, 179)
	b.box(x + 5, -17, 2, 1, DARK)
	b.box(x + 10, -17, 2, 1, DARK)
	b.box(x + 14, -16, 24, 6, quilt)
	b.box(x + 14, -16, 24, 1, 107)
	for i: int in 3: b.box(x + 18 + i * 7, -15, 2, 5, [107, 125, 85, 107][seed % 4])


static func _stove(b: Kit.Brush) -> void:
	_wall(b, 130, 130, 57, 85, 48)
	Parts.strip(b, -58, -90, 20, 86, true)
	b.light(8, -28, 92, 76, Kit.WARM, 1)
	# Pipes up to every glasshouse on the quay.
	for q: Array in [[-14, 10, "copper"], [30, 7, "teal"], [44, 7, "teal"]]: Parts.pipe_run(b, [Vector2(q[0], -124), Vector2(q[0], -60)], q[1], q[2])
	Parts.boiler(b, 8, 0, 34, "copper")
	b.disc(8, -36, 15, 15, DARK)
	b.disc(8, -36, 12, 12, 135)
	b.disc(8, -34, 8, 7, 139)
	for i: int in 3: b.box(0 + i * 7, -46, 2, 20, DARK)
	# The stoker, and the stoker's own small kettle.
	person(b, -44, 0, 182, 1, 2)
	b.line(Vector2(-38, -8), Vector2(-20, -14), 2, 91)
	for i: int in 3:
		for k: int in 3 - i:
			b.disc(-80 + k * 11 + i * 5, -5 - i * 9, 5, 5, 84)
			b.disc(-80 + k * 11 + i * 5, -5 - i * 9, 3, 3, 87)
	b.box(56, -20, 22, 3, 87)
	b.box(58, -17, 2, 17, 26)
	b.box(74, -17, 2, 17, 26)
	b.disc(66, -26, 7, 6, 54)
	b.box(61, -33, 10, 2, 143)
	b.box(73, -29, 5, 2, 54)


## The lodger. Rent is paid in worms.
static func _mole(b: Kit.Brush) -> void:
	_wall(b, 136, 78, 84, 26, 7)
	Parts.strip(b, 14, -52, 18, 50, true)
	Parts.ladder(b, 60, -130, 130, "wood")
	b.box(-88, -44, 52, 44, 26)
	for r: int in 3:
		b.box(-86, -30 + r * 14, 48, 1, 91)
		for k: int in 11: b.box(-85 + k * 4, -30 + r * 14 - 9 + (k * 5 + r) % 4, 3, 9 - (k * 5 + r) % 4, [182, 54, 2, 146, 107, 53][(k + r * 3) % 6])
	b.box(2, -26, 8, 26, 85)
	b.box(2, -26, 3, 26, 182)
	b.box(8, -11, 26, 11, 85)
	b.box(8, -12, 26, 3, 182)
	b.disc(18, -16, 8, 9, 50)
	b.disc(16, -27, 6, 6, 50)
	b.box(21, -28, 6, 3, 181)
	b.box(17, -30, 2, 2, 107)
	b.box(23, -20, 8, 6, 125)
	b.box(27, -20, 1, 6, 48)
	b.box(24, -7, 14, 4, 50)
	b.box(44, -14, 14, 2, 87)
	b.box(50, -12, 2, 12, 26)
	b.disc(50, -18, 5, 4, 107)


# ---------------------------------------------------------------- the toy

## A sealed globe of real plants. Unpaused it grows, is pollinated, seeds
## itself, and settles. Break the glass and it all falls in the canal.
static func _terrarium(kit: Kit) -> void:
	var p := kit.at("play", 4296, 366)
	p.box(-1, -94, 3, 54, 113)
	for y: int in range(-88, -40, 8): p.box(-2, y, 5, 3, 51)
	var e := Easel.new(Rect2i(-44, -44, 88, 88), 1)
	e.disc(0, 0, 40, 40, 121)
	e.disc(0, 0, 36, 36, 0)
	e.on = {}
	for y: int in range(10, 37):
		var half := sqrt(maxf(0.0, 36.5 * 36.5 - (y + 0.5) * (y + 0.5)))
		e.box(-half, y, half * 2, 1, 56)
	e.disc(-20, 10, 9, 8, 3, 0.0, 1.0)
	e.box(8, 4, 14, 6, 46)
	e.box(-30, 10, 2, 1, 153)
	for q: Array in [[-2, 9, 150], [-8, 9, 153], [3, 9, 153], [24, 9, 153], [-12, 9, 151], [-29, 9, 151], [12, 3, 155], [18, 3, 154], [6, 9, 152],
			[-6, -8, 158], [4, -14, 158], [10, -20, 158], [-14, -18, 158], [0, 9, 159]]: e.box(q[0], q[1], 1, 1, q[2])
	e.hang(p)
	p.box(-14, -44, 28, 6, 54)
	p.box(-14, -44, 28, 2, 127)
	p.box(-8, 39, 16, 4, 54)
