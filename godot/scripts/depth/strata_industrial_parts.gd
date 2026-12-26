extends RefCounted
## Reusable industrial parts for Strata maps: masses, cutaway rooms, stairs,
## rails, cranes, pipes. Each part takes a tone set instead of materials, so
## one part serves the near plane, the hazy distance or solid Play ground.
##
## ROLES is the only place that names materials. When materials change,
## repaint the whole map by editing this table.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")

## Every tone set reads [line, shade, body, light, edge].
const ROLES := {
	# Rear planes may use powders as flat paint because they never move.
	"concrete": [27, 50, 31, 58, 138],
	"dark": [27, 27, 26, 50, 117],
	"steel": [27, 50, 117, 51, 113],
	"wall": [27, 50, 140, 21, 145],
	"yellow": [84, 136, 147, 2, 139],
	"orange": [26, 29, 136, 53, 135],
	"red": [84, 85, 48, 182, 194],
	"copper": [84, 89, 53, 104, 125],
	"wood": [26, 84, 7, 91, 87],
	"teal": [27, 63, 54, 145, 121],
	"earth": [27, 27, 26, 84, 56],
	"white": [50, 134, 138, 23, 107],
	# Solid versions for the Play plane.
	"play_concrete": [100, 50, 31, 58, 113],
	"play_steel": [100, 50, 117, 51, 113],
	"play_yellow": [84, 52, 119, 118, 118],
	"play_earth": [100, 100, 100, 50, 117],
	"play_copper": [84, 85, 53, 104, 118],
}
const LAMP_COOL := 77
const LAMP_WARM := 79
const LAMP_RED := 78
const DARK := 27
const GLOW := 139

## Colour of the open sky by journey position, for windows and far tiers.
const HAZE := [[146, 140], [146, 155], [155, 146], [14, 155], [156, 14], [194, 156]]


static func tones(role: String) -> Array:
	return ROLES[role]


static func rng(seed: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = seed
	return random


## Heavy cast mass: outline, lit top lip, bevels, formwork seams and wear.
static func mass(b: Kit.Brush, x: int, y: int, w: int, h: int, role := "concrete", seed := 1, seam := 52) -> void:
	var t := tones(role)
	b.box(x, y, w, h, t[0])
	b.box(x + 1, y + 1, w - 2, h - 2, t[2])
	b.box(x + 1, y + 1, w - 2, 2, t[4])
	b.box(x + 1, y + 3, w - 2, 3, t[3])
	b.box(x + 1, y + 3, 2, h - 4, t[3])
	b.box(x + w - 4, y + 4, 3, h - 5, t[1])
	b.box(x + 1, y + h - 4, w - 2, 3, t[1])
	var random := rng(seed)
	for sy: int in range(y + seam * 3 / 4, y + h - 10, seam * 3 / 4):
		b.box(x + 3, sy, w - 7, 1, t[1])
		b.box(x + 3, sy + 1, w - 7, 1, t[3])
	for sx: int in range(x + seam, x + w - 12, seam):
		b.box(sx, y + 6, 1, h - 10, t[1])
		b.box(sx + 1, y + 6, 1, h - 10, t[3])
	for i: int in w * h / 5200:
		var px := x + 6 + random.randi() % maxi(1, w - 24)
		var py := y + 9 + random.randi() % maxi(1, h - 20)
		match random.randi() % 4:
			0: b.box(px, py, random.randi_range(5, 16), random.randi_range(2, 6), t[1])
			1: b.box(px, py, random.randi_range(4, 12), 2, t[3])
			2: # run of rust below a tie hole
				b.box(px, py, 2, 2, t[0])
				b.box(px, py + 2, 1, random.randi_range(4, 14), t[1])
			_: b.box(px, py, 2, 2, t[1])


## Floor slab seen from the side, with a bright walking edge.
static func slab(b: Kit.Brush, x: int, y: int, w: int, role := "concrete", h := 9) -> void:
	var t := tones(role)
	b.box(x, y, w, h, t[2])
	b.box(x, y, w, 2, t[4])
	b.box(x, y + 2, w, 2, t[3])
	b.box(x, y + h - 3, w, 2, t[1])
	b.box(x, y + h - 1, w, 1, t[0])


static func rail(b: Kit.Brush, x: int, foot: int, w: int, role := "yellow", h := 11) -> void:
	var t := tones(role)
	for px: int in range(x, x + w, 13): b.box(px, foot - h, 2, h, t[2])
	b.box(x + w - 2, foot - h, 2, h, t[2])
	b.box(x, foot - h, w, 2, t[3])
	b.box(x, foot - h / 2, w, 1, t[2])


## One flight between two landings, with stringer, treads and handrail.
static func stair(b: Kit.Brush, x0: int, y0: int, x1: int, y1: int, role := "concrete", hand := "yellow") -> void:
	var t := tones(role)
	var y := tones(hand)
	var count := maxi(1, absi(y1 - y0) / 4)
	for i: int in count:
		var u := float(i) / count
		var px := int(lerpf(x0, x1, u))
		var py := int(lerpf(y0, y1, u))
		var run := int(absf(x1 - x0) / count) + 1
		var left := px if x1 > x0 else px - run
		b.box(left, py, run, 9, t[1])
		b.box(left, py, run, 2, t[4])
		b.box(left, py - 11, run, 2, y[3])
		if i % 3 == 0: b.box(left, py - 10, 1, 10, y[2])


static func ladder(b: Kit.Brush, x: int, y: int, h: int, role := "yellow") -> void:
	var t := tones(role)
	b.box(x, y, 2, h, t[2])
	b.box(x + 8, y, 2, h, t[2])
	for r: int in range(y + 3, y + h, 5): b.box(x + 2, r, 6, 1, t[3])


## Fluorescent batten with a hard-edged cone on whatever is behind it.
static func strip(b: Kit.Brush, x: int, y: int, w := 22, reach := 46, warm := false) -> void:
	b.beam(x + w / 2, y + 2, w / 2 + 2, 0.42, reach, Kit.WARM if warm else Kit.COOL, 3)
	b.box(x - 2, y - 2, w + 4, 2, DARK)
	b.box(x, y, w, 2, LAMP_WARM if warm else LAMP_COOL)


static func door(b: Kit.Brush, x: int, foot: int, kind := 0, w := 18, h := 30) -> void:
	var s := tones("steel")
	b.box(x - 3, foot - h - 3, w + 6, h + 3, DARK)
	b.box(x - 2, foot - h - 2, w + 4, h + 2, s[3])
	b.box(x, foot - h, w, h, s[1])
	match kind:
		0:
			b.box(x + 1, foot - h + 1, w - 2, 1, s[2])
			b.box(x + w / 2 - 3, foot - h + 6, 6, 6, 145)
			b.box(x + w - 4, foot - h / 2, 2, 3, 2)
		1: # shutter with a hazard sill
			for r: int in range(foot - h + 2, foot - 5, 4): b.box(x, r, w, 1, s[2])
			b.box(x, foot - 5, w, 4, 76)
		_: # double leaf
			b.box(x + w / 2, foot - h, 1, h, DARK)
			b.box(x + 3, foot - h + 6, w / 2 - 6, 5, 145)
			b.box(x + w / 2 + 3, foot - h + 6, w / 2 - 6, 5, 145)
	b.box(x + w / 2 - 4, foot - h - 7, 8, 2, LAMP_WARM)


static func crate(b: Kit.Brush, x: int, foot: int, w: int, h: int, role := "orange") -> void:
	var t := tones(role)
	b.box(x, foot - h, w, h, t[0])
	b.box(x + 1, foot - h + 1, w - 2, h - 2, t[2])
	b.box(x + 1, foot - h + 1, w - 2, 2, t[3])
	b.box(x + w / 2, foot - h + 3, 1, h - 5, t[1])
	b.box(x + 1, foot - h / 2, w - 2, 1, t[1])


static func drum(b: Kit.Brush, x: int, foot: int, role := "red") -> void:
	var t := tones(role)
	b.box(x, foot - 13, 9, 13, t[0])
	b.box(x + 1, foot - 12, 7, 11, t[2])
	b.box(x + 2, foot - 12, 2, 11, t[3])
	b.box(x + 1, foot - 9, 7, 1, t[1])
	b.box(x + 1, foot - 5, 7, 1, t[1])


## A believable huddle of stores: tall at the back, small in front.
static func stores(b: Kit.Brush, x: int, foot: int, w: int, seed: int, roles := ["orange", "white", "yellow"]) -> void:
	var random := rng(seed)
	var px := x
	while px < x + w - 10:
		var role: String = roles[random.randi() % roles.size()]
		match random.randi() % 5:
			0, 1:
				var s := random.randi_range(11, 15)
				crate(b, px, foot, s, s - 2, role)
				if random.randf() < 0.6 and px + s * 2 < x + w:
					crate(b, px + s, foot, s, s - 2, role)
					crate(b, px + s / 2, foot - s + 2, s, s - 3, roles[random.randi() % roles.size()])
					px += s
				px += s + random.randi_range(1, 6)
			2:
				for k: int in random.randi_range(1, 3):
					if px + 9 < x + w: drum(b, px, foot, "red" if random.randf() < 0.6 else "teal")
					px += 10
				px += 3
			3: # locker
				var s := tones("steel")
				b.box(px, foot - 26, 14, 26, s[0])
				b.box(px + 1, foot - 25, 12, 24, s[2])
				b.box(px + 1, foot - 25, 12, 1, s[4])
				b.box(px + 7, foot - 24, 1, 23, s[1])
				b.box(px + 3, foot - 20, 2, 4, s[1])
				px += 18
			_: px += random.randi_range(10, 22)


## Wall screen. kind 0 plots a wave, 1 shows a plan view, 2 rows of status.
static func screen(b: Kit.Brush, x: int, y: int, w: int, h: int, kind := 0) -> void:
	b.box(x - 3, y - 3, w + 6, h + 6, DARK)
	b.box(x - 2, y - 2, w + 4, h + 4, 50)
	b.box(x, y, w, h, 146)
	for i: int in range(6, w, 8): b.box(x + i, y, 1, h, 140)
	match kind:
		0:
			for i: int in range(2, w - 3, 3): b.box(x + i, y + h / 2 + int(sin(i * 0.33) * h * 0.3), 3, 1, 154)
		1:
			b.box(x + w / 6, y + h / 2 - 2, w * 2 / 3, 5, 154)
			b.box(x + w / 4, y + h / 2 - 5, w / 3, 11, 154)
			b.box(x + w / 4 + 2, y + h / 2 - 3, w / 3 - 4, 7, 146)
		_:
			for r: int in range(3, h - 3, 5):
				b.box(x + 3, y + r, 3, 2, [154, 2, 182][r % 3])
				b.box(x + 9, y + r, 4 + (r * 7) % maxi(5, w - 18), 1, 145)


## Cutaway room: a lit back wall between two slabs, furnished from a seed.
## fit: "stores", "office", "plant", "bunk", "bare".
static func room(b: Kit.Brush, x: int, y: int, w: int, h: int, fit := "stores", seed := 1, warm := false, wall := "wall", fall := 0) -> void:
	var t := tones(wall)
	var foot := y + h
	b.box(x, y, w, h, t[2])
	b.box(x, y, w, 6, t[0])
	b.box(x, y + 6, w, 7, t[1])
	b.box(x, y, 3, h, t[0])
	b.box(x + 3, y + 6, 4, h - 6, t[1])
	b.box(x + w - 3, y, 3, h, t[0])
	b.box(x, foot - 14, w, 14, t[1])
	b.box(x, foot - 15, w, 1, t[3])
	for sx: int in range(x + 34, x + w - 16, 38):
		b.box(sx, y + 13, 1, h - 28, t[1])
		b.box(sx + 1, y + 13, 1, h - 28, t[3])
	var lamps := maxi(1, w / 78)
	for i: int in lamps: strip(b, x + (2 * i + 1) * w / (2 * lamps) - 11, y + 10, 22, (fall if fall > 0 else h) - 12, warm)
	pipe_run(b, [Vector2(x + 3, y + 5), Vector2(x + w - 3, y + 5)], 3, "steel")
	var random := rng(seed)
	match fit:
		"stores":
			door(b, x + 14, foot, random.randi() % 2, 18, mini(30, h - 18))
			stores(b, x + 42, foot, w - 50, seed)
		"office":
			door(b, x + w - 34, foot, 0, 16, mini(28, h - 18))
			screen(b, x + 16, y + 20, mini(64, w - 66), maxi(12, h - 44), seed % 3)
			var s := tones("steel")
			b.box(x + 14, foot - 13, mini(68, w - 60), 3, s[4])
			b.box(x + 16, foot - 10, 3, 10, s[1])
			b.box(x + mini(76, w - 52), foot - 10, 3, 10, s[1])
			for k: int in mini(3, w / 40): b.box(x + 20 + k * 17, foot - 19, 9, 6, [2, 145, 182][k])
		"plant":
			for k: int in maxi(1, w / 58):
				boiler(b, x + 30 + k * 56, foot, mini(19, h / 2 - 9), ["copper", "teal", "steel"][(seed + k) % 3])
			pipe_run(b, [Vector2(x + 6, foot - h * 0.62), Vector2(x + w - 6, foot - h * 0.62)], 4, "orange")
		"bunk":
			for k: int in maxi(1, w / 64):
				for level: int in 2:
					var by := foot - 6 - level * 19
					b.box(x + 14 + k * 60, by, 42, 3, 51)
					b.box(x + 15 + k * 60, by - 5, 40, 5, [182, 146, 54, 2][(k + level + seed) % 4])
					b.box(x + 15 + k * 60, by - 7, 9, 5, 107)
				b.box(x + 12 + k * 60, foot - 32, 2, 32, 117)
				b.box(x + 56 + k * 60, foot - 32, 2, 32, 117)


static func boiler(b: Kit.Brush, x: int, foot: int, r: int, role := "copper") -> void:
	var t := tones(role)
	b.box(x - r + 3, foot - 5, r * 2 - 6, 5, DARK)
	b.disc(x, foot - r - 3, r, r, t[0])
	b.disc(x, foot - r - 3, r - 1, r - 1, t[1])
	b.disc(x - 1, foot - r - 4, r - 3, r - 3, t[2])
	b.arc(x - 2, foot - r - 5, r - 5, r - 5, 3, t[3], -1.0, -0.1)
	b.disc(x, foot - r - 1, r / 3 + 1, r / 3 + 1, DARK)
	b.disc(x, foot - r - 1, r / 3 - 1, r / 3 - 1, 135)
	b.box(x - 2, foot - r * 2 - 14, 5, 14, t[2])


## Orthogonal pipe with flanged elbows. Points are centre lines.
static func pipe_run(b: Kit.Brush, points: Array, thick: int, role := "orange") -> void:
	var t := tones(role)
	var set := [t[1], t[2], t[4]]
	for i: int in points.size() - 1:
		var p: Vector2 = points[i]
		var q: Vector2 = points[i + 1]
		if absf(p.y - q.y) < 1.0:
			var left := int(minf(p.x, q.x))
			b.pipe(left, int(p.y) - thick / 2, int(absf(q.x - p.x)), thick, set)
			for k: int in range(left + 24, left + int(absf(q.x - p.x)) - 8, 48): b.box(k, int(p.y) - thick / 2 - 1, 3, thick + 2, t[1])
		else:
			var top := int(minf(p.y, q.y))
			b.tube(int(p.x) - thick / 2, top, thick, int(absf(q.y - p.y)), set)
			for k: int in range(top + 24, top + int(absf(q.y - p.y)) - 8, 48): b.box(int(p.x) - thick / 2 - 1, k, thick + 2, 3, t[1])
	for i: int in range(1, points.size() - 1):
		var c: Vector2 = points[i]
		b.box(int(c.x) - thick / 2 - 1, int(c.y) - thick / 2 - 1, thick + 2, thick + 2, t[1])
		b.box(int(c.x) - thick / 2, int(c.y) - thick / 2, thick, thick, t[2])
		b.box(int(c.x) - thick / 2, int(c.y) - thick / 2, thick, maxi(1, thick / 4), t[4])


## Laced column: two chords, zigzag web.
static func mast(b: Kit.Brush, x: int, y: int, w: int, h: int, role := "steel", bay := 0) -> void:
	var t := tones(role)
	var pitch := bay if bay > 0 else w
	for i: int in maxi(1, h / pitch):
		var y0 := y + i * pitch
		var y1 := mini(y + h, y0 + pitch)
		b.line(Vector2(x + 2 if i % 2 == 0 else x + w - 2, y0), Vector2(x + w - 2 if i % 2 == 0 else x + 2, y1), 3, t[1])
		b.box(x, y0, w, 2, t[1])
	var c := maxi(3, w / 6)
	b.box(x, y, c, h, t[2])
	b.box(x, y, 1, h, t[4])
	b.box(x + w - c, y, c, h, t[2])
	b.box(x + w - 1, y, 1, h, t[0])


## Plate girder with stiffeners and a lit top flange.
static func girder(b: Kit.Brush, x: int, y: int, w: int, h: int, role := "steel", bay := 30) -> void:
	var t := tones(role)
	b.box(x, y, w, h, t[0])
	b.box(x, y + 1, w, h - 2, t[2])
	b.box(x, y + h / 3, w, h / 3, t[1])
	for sx: int in range(x, x + w, bay):
		b.box(sx, y + 2, 3, h - 4, t[2])
		b.box(sx, y + 2, 1, h - 4, t[4])
	b.box(x, y, w, 3, t[3])
	b.box(x, y, w, 1, t[4])
	b.box(x, y + h - 4, w, 3, t[2])


## Overhead crane: bridge, trolley, falls and hook block. Returns the hook.
static func crane(b: Kit.Brush, x: int, y: int, w: int, trolley: int, drop: int, role := "yellow") -> Vector2i:
	var t := tones(role)
	girder(b, x, y, w, 20, role, 44)
	b.box(x + w / 8, y + 7, w / 6, 7, 76)
	b.box(x + w * 5 / 8, y + 7, w / 6, 7, 76)
	for ex: int in [x - 6, x + w - 14]: b.plate(ex, y - 5, 20, 30, [t[1], t[2], t[4]])
	b.plate(x + trolley, y - 9, 46, 36, [t[1], t[2], t[4]])
	b.box(x + trolley + 6, y - 3, 12, 9, DARK)
	b.box(x + trolley + 7, y - 2, 10, 7, 145)
	rail(b, x + trolley + 20, y - 9, 24, role, 7)
	for cx: int in [16, 28]: b.box(x + trolley + cx, y + 27, 2, drop, DARK)
	b.plate(x + trolley + 11, y + 27 + drop, 24, 12, [t[1], t[2], t[4]])
	b.box(x + trolley + 21, y + 39 + drop, 4, 7, tones("steel")[3])
	return Vector2i(x + trolley + 23, y + 46 + drop)


## Clerestory ribbon: panes of sky between dark mullions.
static func clerestory(b: Kit.Brush, x: int, y: int, w: int, h: int, sky: Array, role := "dark") -> void:
	var t := tones(role)
	b.box(x - 3, y - 3, w + 6, h + 6, t[0])
	b.box(x, y, w, h, sky[0])
	b.box(x, y + h * 2 / 3, w, h / 3, sky[1])
	for i: int in range(18, w, 18): b.box(x + i, y, 2, h, t[2])
	b.box(x, y + h / 2, w, 1, t[2])
	for i: int in w / 54:
		b.poly([Vector2(x + 14 + i * 54, y + h), Vector2(x + 14 + h + i * 54, y), Vector2(x + 18 + h + i * 54, y), Vector2(x + 18 + i * 54, y + h)], t[2])


## Cloth banner with a kettle device. No lettering.
static func banner(b: Kit.Brush, x: int, y: int, w: int, h: int, role := "red") -> void:
	var t := tones(role)
	b.box(x - 3, y - 3, w + 6, 3, DARK)
	b.box(x, y, w, h, t[2])
	b.box(x, y, 3, h, t[1])
	b.box(x + w - 4, y, 4, h, t[1])
	b.box(x + w / 3, y, 2, h, t[1])
	for i: int in w / 6: b.box(x + i * 6, y + h, 3, 2 + (i * 5) % 5, t[2])
	var c := Vector2i(x + w / 2, y + h / 2)
	var r := w / 4
	b.disc(c.x, c.y + 2, r, r * 4 / 5, t[4])
	b.box(c.x - r / 2, c.y - r, r, 3, t[4])
	b.box(c.x - 1, c.y - r - 3, 3, 3, t[4])
	b.poly([Vector2(c.x + r - 2, c.y + 4), Vector2(c.x + r + r / 2 + 1, c.y - r / 2), Vector2(c.x + r + r / 2 + 3, c.y - r / 2 + 2), Vector2(c.x + r, c.y + 8)], t[4])


static func antenna(b: Kit.Brush, x: int, foot: int, h: int) -> void:
	b.box(x, foot - h, 2, h, DARK)
	for i: int in 3: b.box(x - 5 + i, foot - h + 8 + i * 9, 12 - i * 2, 1, DARK)
	b.box(x, foot - h - 2, 2, 2, LAMP_RED)


## Ground cut open: ragged lit rim over a quiet dark body. `line` holds
## [x, y] knees; everything below them to `floor` fills.
static func earth(b: Kit.Brush, line: Array, floor: int, role := "earth", seed := 1) -> void:
	var t := tones(role)
	var random := rng(seed)
	for i: int in line.size() - 1:
		var a: Vector2 = line[i]
		var c: Vector2 = line[i + 1]
		var x := int(a.x)
		while x < int(c.x):
			var w := mini(random.randi_range(4, 11), int(c.x) - x)
			var y := int(lerpf(a.y, c.y, (x - a.x) / maxf(1.0, c.x - a.x))) + random.randi_range(-2, 2)
			b.box(x, y, w, floor - y, t[2])
			b.box(x, y, w, 2, t[4])
			b.box(x, y + 2, w, 3, t[3])
			if random.randf() < 0.25: b.box(x, y + random.randi_range(12, 40), w, random.randi_range(3, 7), t[1])
			x += w


## Distant works in two flat tones, for the hazy planes. kind picks one of:
## 0 crane, 1 gantry, 2 stacks, 3 cooling towers, 4 refinery, 5 terraces.
static func silhouette(b: Kit.Brush, kind: int, w: int, h: int, ink: int, edge: int) -> void:
	match kind % 6:
		0:
			mast_flat(b, w / 3, -h, 16, h, ink)
			b.box(-w / 6, -h, w * 7 / 6, 9, ink)
			b.box(-w / 6, -h, w * 7 / 6, 2, edge)
			b.box(-w / 6, -h + 9, 24, 15, ink)
			b.line(Vector2(w / 3 + 8, -h - 34), Vector2(w - 8, -h), 2, ink)
			b.line(Vector2(w / 3 + 8, -h - 34), Vector2(-w / 8, -h), 2, ink)
			b.box(w / 3 + 5, -h - 36, 6, 36, ink)
			b.box(w * 3 / 4, -h + 9, 2, h / 3, ink)
			b.box(w * 3 / 4 - 7, -h * 2 / 3 + 9, 16, 9, ink)
		1:
			b.box(0, -h, w, 18, ink)
			b.box(0, -h, w, 2, edge)
			for i: int in w / 14: b.box(i * 14, -h - 7, 2, 7, ink)
			b.box(0, -h - 7, w, 1, ink)
			for x: int in [w / 10, w * 7 / 10]:
				mast_flat(b, x, -h + 18, 22, h - 18, ink)
				b.line(Vector2(x + 11, -h + 60), Vector2(x + 52, -h + 18), 5, ink)
			b.box(w / 2, -h - 16, 30, 18, ink)
		2:
			b.box(0, -h / 3, w, h / 3, ink)
			for k: int in 3:
				var top := h - k * h / 6
				b.box(10 + k * w / 3, -top, 15, top, ink)
				b.box(22 + k * w / 3, -top, 3, top, edge)
				b.box(7 + k * w / 3, -top, 21, 4, edge)
				b.box(7 + k * w / 3, -top + 22, 21, 3, ink)
		3:
			for k: int in 2:
				var ww := w * (6 - k) / 10
				var hh := h * (10 - k * 3) / 10
				for y: int in range(0, hh, 4):
					var u := float(y) / hh
					var half := int(ww * 0.46 * (0.64 + 0.36 * pow(absf(u - 0.34) / 0.66, 1.7)))
					b.box(k * w / 2 + ww / 2 - half, y - hh, half * 2, 4, ink)
					b.box(k * w / 2 + ww / 2 + half - 6, y - hh, 6, 4, edge)
		4:
			b.box(0, -h / 4, w, h / 4, ink)
			for k: int in 4:
				var top: int = [h, h * 3 / 5, h * 4 / 5, h / 2][k]
				var x := k * w / 4 + 4
				b.box(x, -top, w / 8 + 6, top, ink)
				b.arc(x + w / 16 + 3, -top, w / 16 + 3, 7, 0, ink, -1.0, 0.0)
				b.box(x + w / 8 + 3, -top, 3, top, edge)
				for r: int in range(0, top - 20, 26): b.box(x - 5, -top + 14 + r, w / 8 + 16, 2, ink)
				if k > 0: b.box(x - w / 4, -h / 3 - k * 14, w / 4, 5, ink)
		_:
			for k: int in 4:
				var inset := k * w / 10
				var top := h * (k + 1) / 4
				b.box(inset, -top, w - inset * 2, h / 4 + 1, ink)
				b.box(inset, -top, w - inset * 2, 2, edge)
			b.box(w / 2, -h - 44, 3, 44, ink)


static func mast_flat(b: Kit.Brush, x: int, y: int, w: int, h: int, ink: int) -> void:
	b.box(x, y, 4, h, ink)
	b.box(x + w - 4, y, 4, h, ink)
	for i: int in maxi(1, h / w):
		b.line(Vector2(x + 2 if i % 2 == 0 else x + w - 2, y + i * w), Vector2(x + w - 2 if i % 2 == 0 else x + 2, mini(y + h, y + (i + 1) * w)), 3, ink)
