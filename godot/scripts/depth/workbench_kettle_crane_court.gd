extends RefCounted
## Crane Court. Wheels hand over to wings here: a yellow gantry lowers the
## Saturday bath flight into its cradle, and past the pad the city falls away
## down the Drop, a shaft lined with people who like a view.
const Kit = preload("res://scripts/depth/strata_map_kit.gd")
const Parts = preload("res://scripts/depth/strata_industrial_parts.gd")
const M = preload("res://scripts/workbench_kettle.gd")
const DECK := 620
const DARK := 27


static func furnish(kit: Kit) -> void:
	# The quarry's middle distance runs on behind the crane. The bath flight
	# needs clear air, so it stops at the near leg.
	view(kit, "effects", 2760, 480).box(2516, 230, 500, 392, 0)
	for part: Callable in [_beyond, _sheds, _far_wall, _street, _luggage, _workshop, _city, _gantry, _bath_flight, _court, _solid]:
		thrifty(kit, part)


static func air() -> Array:
	return []


## A brush in plain map coordinates, true when the camera looks at `eye`.
## The camera stops short of the map's top and bottom edges; so does this.
static func view(kit: Kit, plane: String, x: float, y: float) -> Kit.Brush:
	var b := kit.at(plane, 0, 0)
	var eye := Vector2(x, clampf(y, 236, 788))
	b.origin = Vector2i(((Vector2(kit.extent) * 0.5 - eye) * (1.0 - kit.factor(plane))).round())
	return b


## Draw one part, then store the same picture in fewer rectangles. Lamps,
## bevels and overlaps leave most of their paint hidden.
static func thrifty(kit: Kit, part: Callable) -> void:
	var was := {}
	for id: String in Kit.PLANES: was[id] = kit.rows[id].size()
	part.call(kit)
	for id: String in Kit.PLANES.slice(1): settle(kit, id, was[id])


static func settle(kit: Kit, plane: String, from: int) -> void:
	var rows: Array = kit.rows[plane].slice(from)
	if rows.size() < 2: return
	var area := Rect2i(rows[0][0], rows[0][1], rows[0][2], rows[0][3])
	for r: Array in rows: area = area.merge(Rect2i(r[0], r[1], r[2], r[3]))
	# Two ways to say it: trim and join what was drawn, or cover it afresh.
	# Written cells are scarce on the background, so nothing overlaps there.
	# The middle distance has rectangles to spare and is not worth the search.
	var best: Array = _cover(rows, area, false) if plane == "background" else _joined(_visible(rows, area))
	if plane == "scripted":
		for as_drawn: bool in [false, true]:
			var other := _cover(rows, area, true, as_drawn)
			if other.size() < best.size(): best = other
	kit.rows[plane].resize(from)
	kit.rows[plane].append_array(best)


## Crop every rectangle to the part of it that can still be seen.
static func _visible(rows: Array, area: Rect2i) -> Array:
	var w := area.size.x
	var seen := PackedByteArray()
	seen.resize(w * area.size.y)
	var out: Array = []
	for i: int in range(rows.size() - 1, -1, -1):
		var r: Array = rows[i]
		var low := Vector2i(1 << 30, 1 << 30)
		var high := Vector2i(-1, -1)
		var left: int = r[0] - area.position.x
		for y: int in range(r[1] - area.position.y, r[1] + r[3] - area.position.y):
			var first := -1
			var last := -1
			for k: int in range(y * w + left, y * w + left + r[2]):
				if seen[k] == 0:
					seen[k] = 1
					if first < 0: first = k
					last = k
			if first < 0: continue
			low = Vector2i(mini(low.x, first % w), mini(low.y, y))
			high = Vector2i(maxi(high.x, last % w), y)
		if high.x >= 0: out.append([low.x + area.position.x, low.y + area.position.y, high.x - low.x + 1, high.y - low.y + 1, r[4]])
	out.reverse()
	return out


## Stacked rows of one shape become one rectangle when nothing lies between.
static func _joined(rows: Array) -> Array:
	var out: Array = []
	var last := {}
	for r: Array in rows:
		var key := Vector3i(r[0], r[2], r[4])
		var at: int = last.get(key, -1)
		if at >= 0 and out[at][1] + out[at][3] == r[1]:
			var free := true
			for i: int in range(at + 1, out.size()):
				var o: Array = out[i]
				if o[0] < r[0] + r[2] and r[0] < o[0] + o[2] and o[1] < r[1] + r[3] and r[1] < o[1] + o[3]:
					free = false
					break
			if free:
				out[at][3] += r[3]
				continue
		last[key] = out.size()
		out.append(r)
	return out


## Commonest ink first, each rectangle the best one from its corner. With
## `under` it may run below any ink that is laid later; `as_drawn` lays the
## inks in the order the artist first used them.
static func _cover(rows: Array, area: Rect2i, under: bool, as_drawn := false) -> Array:
	var w := area.size.x
	var ink := PackedByteArray()
	ink.resize(w * area.size.y)
	for r: Array in rows:
		var m: int = r[4]
		for y: int in range(r[1] - area.position.y, r[1] - area.position.y + r[3]):
			var left: int = y * w + r[0] - area.position.x
			for i: int in range(left, left + r[2]): ink[i] = m
	var count := {}
	for m: int in range(1, 256):
		var n := ink.count(m)
		if n > 0: count[m] = n
	var order: Array = count.keys()
	order.sort_custom(func(a: int, c: int) -> bool: return count[a] > count[c])
	if as_drawn:
		var first := {}
		for r: Array in rows: if not first.has(r[4]): first[r[4]] = first.size()
		order.sort_custom(func(a: int, c: int) -> bool: return first[a] < first[c])
	var rank := PackedByteArray()
	rank.resize(256)
	for i: int in order.size(): rank[order[i]] = i + 1
	var out: Array = []
	for m: int in order:
		var level := rank[m]
		var most := 255 if under else level
		var left: int = count[m]
		var done := PackedByteArray()
		done.resize(ink.size())
		var i := -1
		while left > 0:
			i = ink.find(m, i + 1)
			if i < 0: break
			if done[i]: continue
			var wide := w - i % w
			var tall := 0
			var gain := 0
			var best := 0
			var size := Vector2i.ONE
			var fresh := PackedInt32Array()
			var row := i
			while row < ink.size():
				var fit := 0
				while fit < wide and rank[ink[row + fit]] >= level and rank[ink[row + fit]] <= most: fit += 1
				if fit == 0: break
				if tall == 0: fresh.resize(fit)
				else:
					for k: int in range(fit, wide): gain -= fresh[k]
				wide = fit
				for k: int in fit:
					if ink[row + k] == m and done[row + k] == 0:
						fresh[k] += 1
						gain += 1
				tall += 1
				if gain > best:
					best = gain
					size = Vector2i(wide, tall)
				# Nothing below can catch up once the column is this thin.
				elif wide * (area.size.y - i / w) < best: break
				row += w
			while size.x > 1 and _idle(ink, done, m, i + size.x - 1, w, size.y): size.x -= 1
			for y: int in size.y:
				for k: int in range(i + y * w, i + y * w + size.x): done[k] = 1
			left -= best
			out.append([i % w + area.position.x, i / w + area.position.y, size.x, size.y, m])
	return out


static func _idle(ink: PackedByteArray, done: PackedByteArray, m: int, i: int, w: int, tall: int) -> bool:
	for y: int in tall:
		if ink[i + y * w] == m and done[i + y * w] == 0: return false
	return true


## Flat [x, y, x, y ...] to points.
static func pts(flat: Array) -> Array:
	var out: Array = []
	for i: int in range(0, flat.size(), 2): out.append(Vector2(flat[i], flat[i + 1]))
	return out


## A disc from a few nested boxes: a cleaner curve, and a fifth of the rows.
static func dot(b: Kit.Brush, x: int, y: int, rx: int, ry: int, ink: int) -> void:
	var count := 3 if maxi(rx, ry) < 7 else 5 if maxi(rx, ry) < 24 else 7
	for i: int in count:
		var a := (i + 0.5) / count * PI * 0.5
		var w := maxi(1, roundi(rx * cos(a)))
		var h := maxi(1, roundi(ry * sin(a)))
		b.box(x - w, y - h, w * 2, h * 2, ink)


## Soft pool of lit mist: nested ellipses whose alternate rows overshoot.
static func mist(b: Kit.Brush, x: int, y: int, rx: int, ry: int, inks: Array) -> void:
	for i: int in inks.size():
		var k := 1.0 - float(i) / inks.size()
		var a := rx * k
		var c := ry * k
		var yy := -int(c)
		while yy < int(c):
			var over := 1.08 if (yy / 6) % 2 == 0 else 1.0
			var half := int(a * over * sqrt(maxf(0.0, 1.0 - yy * yy / (c * c))))
			b.box(x - half, y + yy, half * 2, 6, inks[i])
			yy += 6


## Sixteen cells tall. pose: 0 stand, 1 arm forward, 2 arm up, -1 arm back.
static func person(b: Kit.Brush, x: int, foot: int, coat := 53, pose := 0, hat := 84) -> void:
	b.box(x, foot - 5, 2, 5, DARK)
	b.box(x + 3, foot - 5, 2, 5, DARK)
	b.box(x, foot - 11, 5, 6, coat)
	b.box(x + 1, foot - 14, 3, 3, 87)
	b.box(x, foot - 16, 5, 2, hat)
	match pose:
		1: b.box(x + 5, foot - 11, 4, 2, coat)
		-1: b.box(x - 4, foot - 11, 4, 2, coat)
		2: b.box(x + 5, foot - 16, 2, 7, coat)


## Far: floodlit mist behind the crane, a moored airship, cold cranes.
static func _beyond(kit: Kit) -> void:
	var b := view(kit, "background", 2760, 480)
	b.step = 4
	mist(b, 2690, 590, 276, 122, [21, 145])
	Parts.silhouette(b.moved(2480, 640), 1, 240, 210, 146, 21)
	Parts.silhouette(b.moved(2800, 640), 0, 190, 250, 146, 21)
	# Airship asleep on its mast.
	b = view(kit, "background", 2900, 300)
	b.step = 4
	b.disc(2930, 150, 110, 32, 146)
	b.arc(2926, 146, 98, 24, 0, 21, -1.0, -0.1)
	b.arc(2916, 142, 72, 16, 0, 145, -1.0, -0.4)
	b.box(2894, 180, 62, 12, 146)
	b.poly(pts([3018, 144, 3056, 114, 3056, 186, 3018, 158]), 146)
	b.box(2814, 146, 8, 200, 146)
	# Down the Drop the mist gets brighter with depth.
	b = view(kit, "background", 3130, 640)
	b.step = 4
	mist(b, 3118, 800, 110, 280, [21, 145])


## Middle: vaulted sheds and a control tower, nearly lost in the dark.
static func _sheds(kit: Kit) -> void:
	var b := view(kit, "effects", 2740, 500)
	b.step = 4
	for s: Array in [[2540, 104, 92], [2756, 92, 74]]:
		b.arc(s[0], DECK, s[1], s[2], 0, 117, -1.0, 0.0)
		b.arc(s[0] + 3, DECK + 3, s[1] - 1, s[2], 0, 50, -1.0, 0.0)
		b.arc(s[0], DECK, s[1] - 18, s[2] - 18, 0, DARK, -1.0, 0.0)
		for i: int in range(-3, 4): b.box(s[0] + i * 24, DECK - 6, 5, 2, 136)
	# Something with a tail lives in the first shed.
	b.poly(pts([2480, 596, 2500, 566, 2512, 566, 2520, 592, 2600, 588, 2612, 600, 2600, 610, 2490, 608]), 50)
	b.box(2556, 560, 3, 30, 50)
	b.box(2520, 558, 80, 4, 50)
	for x: int in [2590, 2596, 2574]: b.box(x, 594, 3, 3, 2)
	b.box(2440, DECK - 2, 470, 24, DARK)


## Middle: the Drop has two sides and somebody lives on both. Every storey is
## its own building, so the outline steps and no wall runs flat for long.
## [x, y, w, h, skin, front]
static func _far_wall(kit: Kit) -> void:
	var b := view(kit, "effects", 3150, 500)
	var west := [[3006, 196, 46, 82, 1, 0], [2990, 274, 80, 86, 2, 1], [3004, 356, 54, 72, 3, 4], [2984, 424, 88, 104, 0, 1],
			[3000, 524, 62, 70, 1, 2], [2988, 590, 84, 104, 2, 3], [3000, 690, 60, 92, 3, 1], [2990, 778, 78, 190, 0, 1]]
	var east := [[3236, 112, 62, 80, 2, 0], [3200, 188, 110, 82, 3, 3], [3216, 266, 96, 72, 1, 4], [3176, 334, 140, 92, 0, 1],
			[3194, 422, 130, 72, 2, 2], [3166, 490, 150, 100, 3, 1], [3186, 586, 140, 66, 1, 0], [3170, 648, 150, 108, 0, 1],
			[3194, 752, 130, 74, 3, 3], [3164, 822, 160, 150, 2, 1]]
	var random := Parts.rng(31)
	for t: Array in west + east: _storey(b, t[0], t[1], t[2], t[3], t[4], t[5], random)
	# Control tower on the west side: a thin neck and wide tired eyes.
	b.poly(pts([2978, 150, 3080, 150, 3060, 200, 2998, 200]), DARK)
	b.poly(pts([2984, 156, 3074, 156, 3065, 178, 2993, 178]), 146)
	b.poly(pts([2984, 156, 3030, 156, 3024, 166, 2988, 166]), 21)
	for x: int in [3004, 3028, 3052]: b.box(x, 154, 3, 26, DARK)
	person(b, 3014, 180, 50, 1, 50)
	b.box(2972, 142, 114, 9, 50)
	b.box(2972, 142, 114, 2, 117)
	b.box(3026, 104, 4, 38, DARK)
	b.box(3008, 108, 40, 5, DARK)
	b.box(3027, 101, 2, 3, Parts.LAMP_RED)
	# A gondola between them, for anyone who dislikes stairs.
	b.cable(Vector2(3076, 236), Vector2(3204, 262), 9, 1, DARK)
	b.box(3134, 258, 2, 9, DARK)
	b.box(3122, 267, 27, 20, DARK)
	b.box(3123, 268, 25, 18, 85)
	b.box(3123, 268, 25, 2, 48)
	for x: int in [3126, 3137]: b.box(x, 272, 8, 7, 136)
	b.box(3129, 274, 3, 5, DARK)
	for y: Array in [[716, 128], [846, 118]]:
		b.box(3054, y[0], y[1], 7, DARK)
		b.box(3054, y[0], y[1], 1, 117)
		b.line(Vector2(3056, y[0] + 30), Vector2(3082, y[0] + 6), 4, DARK)
		b.line(Vector2(3172, y[0] + 30), Vector2(3146, y[0] + 6), 4, DARK)
	# A tram crossing at breakfast height.
	b.box(3086, 692, 54, 23, 50)
	b.box(3086, 692, 54, 2, 117)
	for i: int in 4: b.box(3091 + i * 12, 698, 8, 8, 136 if i != 2 else 63)


## Everything yellow. Rail height 296, clear of the deck by a whole airliner.
static func _gantry(kit: Kit) -> void:
	var b := view(kit, "scripted", 2760, 480)
	var y := Parts.tones("yellow")
	b.step = 3
	# Far pair of legs first, in shade, so the portal has depth.
	for x: int in [2524, 2822]:
		b.box(x, 336, 16, 264, 84)
		b.box(x, 336, 11, 264, 136)
	for x: int in [2484, 2846]:
		var face := x
		# Near leg: plated box in three lengths, each a size smaller.
		for k: int in 3:
			var top := 336 + k * 88
			var wide := 34 - k * 4
			b.box(face + k * 2, top, wide, 88, y[0])
			b.box(face + 2 + k * 2, top, wide - 4, 88, y[2])
			b.box(face + 2 + k * 2, top, 3, 88, y[4])
			b.box(face + wide - 11 + k * 2, top, 9, 88, y[1])
		for sy: int in [382, 446, 512, 566]:
			b.box(face + 5, sy, 24, 3, y[0])
			b.box(face + 5, sy + 3, 24, 1, y[3])
		b.box(face + 4, 400, 28, 10, 76)
		# Bogie.
		b.plate(face - 14, 594, 64, 12, [y[1], y[2], y[4]])
		for wx: int in [face - 4, face + 14, face + 38]:
			dot(b, wx, 612, 8, 8, DARK)
			dot(b, wx, 612, 5, 5, 117)
			dot(b, wx, 612, 2, 2, 2)
	b.box(2470, 618, 430, 3, 117)
	# Knee braces.
	b.step = 4
	for k: Array in [[2514, 404, 2574, 336], [2850, 404, 2790, 336], [2874, 404, 2934, 336]]:
		b.line(Vector2(k[0], k[1]), Vector2(k[2], k[3]), 9, y[0])
		b.line(Vector2(k[0], k[1]), Vector2(k[2], k[3]), 6, y[2])
		b.line(Vector2(k[0] - 1, k[1] - 2), Vector2(k[2] - 1, k[3] - 2), 2, y[3])
	# Mast head and stays.
	for s: int in [2486, 2770, 3064]: b.cable(Vector2(2604, 174), Vector2(s, 298), 0, 2, DARK)
	b.step = 6
	for s: Array in [[2566, 2598], [2650, 2612]]:
		b.line(Vector2(s[0], 298), Vector2(s[1], 172), 11, y[0])
		b.line(Vector2(s[0], 298), Vector2(s[1], 172), 8, y[2])
		b.line(Vector2(s[0] - 2, 298), Vector2(s[1] - 2, 172), 2, y[4])
	for sy: int in [244]: b.box(2578 + (298 - sy) / 5, sy, 62 - (298 - sy) * 2 / 5, 5, y[1])
	b.step = 3
	dot(b, 2605, 172, 13, 13, y[0])
	dot(b, 2605, 172, 10, 10, y[2])
	dot(b, 2605, 172, 4, 4, DARK)
	b.box(2603, 142, 3, 20, DARK)
	b.box(2602, 139, 5, 4, Parts.LAMP_RED)
	# Box girder: lit flange, web with lightening holes, dark belly.
	b.box(2472, 296, 604, 42, y[0])
	b.box(2473, 297, 602, 39, y[2])
	b.box(2473, 297, 602, 2, y[4])
	b.box(2473, 299, 602, 5, y[3])
	b.box(2473, 326, 602, 4, y[1])
	b.box(2473, 330, 602, 6, y[2])
	b.box(2473, 330, 602, 1, y[3])
	for i: int in 13:
		var x := 2478 + i * 46
		b.box(x, 304, 2, 22, y[1])
		b.box(x + 2, 304, 1, 22, y[4])
		if i in [1, 6, 11]: b.box(x + 5, 309, 38, 11, 76)
		else:
			b.box(x + 12, 309, 24, 12, y[0])
			b.box(x + 14, 310, 20, 10, DARK)
	b.box(3070, 290, 8, 54, y[1])
	b.box(3072, 284, 4, 5, Parts.LAMP_RED)
	b.box(2664, 285, 250, 2, 2)
	b.row(11, 24, 0, 2664, 287, 2, 9, 147)
	# Winch house, with a kettle of its own.
	Parts.mass(b, 2478, 246, 78, 50, "yellow", 4, 30)
	b.box(2486, 258, 22, 16, DARK)
	b.box(2487, 259, 20, 14, 2)
	b.box(2487, 259, 20, 4, 107)
	b.box(2496, 259, 2, 14, DARK)
	person(b, 2499, 281, 63)
	b.box(2486, 274, 22, 8, y[2])
	for i: int in 5: b.box(2520, 260 + i * 5, 26, 2, y[1])
	b.box(2474, 240, 86, 6, 50)
	b.box(2474, 240, 86, 2, 113)
	b.tube(2538, 210, 10, 32, [84, 53, 125])
	b.box(2535, 208, 16, 4, 104)
	# Trolley and falls.
	b.plate(2664, 286, 78, 24, [y[1], y[2], y[4]])
	b.box(2672, 280, 24, 8, y[2])
	b.box(2706, 276, 26, 12, 117)
	b.box(2706, 276, 26, 2, 113)
	for x: int in [2676, 2730]:
		dot(b, x, 344, 8, 8, y[0])
		dot(b, x, 344, 6, 6, y[3])
		dot(b, x, 344, 2, 2, DARK)
		b.box(x - 6, 348, 2, 34, DARK)
		b.box(x + 5, 348, 2, 34, DARK)
	b.plate(2664, 382, 78, 11, [y[1], y[2], y[4]])
	b.box(2694, 384, 18, 7, 76)
	# Driver's cab, hung where the view is best.
	b.box(2790, 338, 44, 4, DARK)
	b.poly(pts([2790, 342, 2836, 342, 2828, 378, 2794, 378]), DARK)
	b.poly(pts([2793, 344, 2833, 344, 2828, 364, 2795, 364]), 145)
	b.poly(pts([2793, 344, 2812, 344, 2804, 364, 2795, 364]), 121)
	b.box(2814, 344, 2, 21, DARK)
	b.box(2795, 365, 32, 11, y[2])
	b.box(2795, 365, 32, 2, y[4])
	b.box(2802, 354, 5, 10, DARK)
	b.box(2803, 351, 3, 3, DARK)
	# Ladder up the lee leg.
	_rungs(b, 2866, 340, 254)


static func _porthole(b: Kit.Brush, x: int, y: int, r: int, lit: int, glint: int) -> void:
	dot(b, x, y, r + 2, r + 2, 119)
	dot(b, x, y, r, r, DARK)
	dot(b, x, y + 1, r - 1, r - 1, lit)
	b.box(x - r / 2, y - r / 2, r / 2 + 1, 2, glint)


static func _airscrew(b: Kit.Brush, x: int, y: int, r: int) -> void:
	# Seen edge on: two bent blades and a polished boss.
	b.poly(pts([x - 1, y, x + 3, y, x + 6, y - r + 4, x + 3, y - r, x - 1, y - r + 6]), 91)
	b.poly(pts([x - 1, y, x + 3, y, x + 2, y + r - 6, x - 1, y + r, x - 4, y + r - 4]), 7)
	b.box(x + 1, y - r, 4, 7, 2)
	b.box(x - 3, y + r - 7, 4, 7, 2)
	dot(b, x + 3, y, 6, 5, 119)
	b.box(x + 3, y - 3, 3, 2, 107)


static func _nacelle(b: Kit.Brush, x: int, y: int, w: int) -> void:
	dot(b, x, y, 14, 9, DARK)
	b.box(x, y - 9, w, 18, DARK)
	dot(b, x, y, 12, 7, 117)
	b.pipe(x, y - 8, w - 2, 16, [50, 117, 113])
	for i: int in 3: b.box(x + w - 20 + i * 5, y - 6, 2, 12, DARK)
	b.box(x + w - 3, y - 9, 4, 18, 2)
	b.box(x - 4, y + 9, 14, 4, DARK)


## The bath flight. Claw feet, hot and cold, twelve seats and no towels.
static func _bath_flight(kit: Kit) -> void:
	var b := view(kit, "scripted", 2760, 480).moved(0, 16)
	b.step = 3
	# Tail boom: a waste pipe with a proper trap in it.
	for t: Array in [[16, 84], [13, 53]]:
		b.arc(2562, 500, 16 + t[0] / 2, 18 + t[0] / 2, t[0], t[1], 0.0, 1.0)
		b.box(2546 - t[0] / 2, 440, t[0], 60, t[1])
		b.box(2578 - t[0] / 2, 484, t[0], 16, t[1])
	b.box(2541, 444, 3, 56, 125)
	for y: int in [458, 492]: b.box(2537, y, 18, 4, 119)
	# Fin and tailplane.
	b.poly(pts([2538, 444, 2514, 384, 2538, 378, 2560, 408, 2566, 444]), DARK)
	b.poly(pts([2540, 442, 2518, 387, 2537, 381, 2557, 409, 2563, 442]), 23)
	b.poly(pts([2526, 408, 2523, 399, 2549, 397, 2556, 408]), 53)
	b.poly(pts([2533, 426, 2530, 417, 2560, 417, 2562, 426]), 63)
	b.poly(pts([2518, 387, 2522, 387, 2543, 442, 2539, 442]), 107)
	b.poly(pts([2506, 446, 2576, 440, 2580, 446, 2512, 453]), 53)
	b.poly(pts([2506, 445, 2576, 439, 2578, 441, 2508, 447]), 125)
	# Upper wing, struts, wires.
	for x: int in [2656, 2744]:
		b.line(Vector2(x, 406), Vector2(x - 12, 450), 4, 84)
		b.line(Vector2(x, 406), Vector2(x + 14, 450), 4, 84)
		b.line(Vector2(x - 1, 406), Vector2(x - 13, 450), 1, 104)
	b.poly(pts([2612, 402, 2640, 392, 2766, 388, 2790, 394, 2796, 402, 2782, 410, 2640, 412]), DARK)
	b.poly(pts([2615, 402, 2641, 394, 2766, 390, 2788, 395, 2793, 402, 2780, 408, 2640, 410]), 53)
	b.poly(pts([2628, 398, 2641, 394, 2766, 390, 2786, 394, 2766, 394, 2641, 398]), 125)
	b.poly(pts([2622, 404, 2790, 402, 2780, 408, 2640, 410]), 89)
	for x: int in [2654, 2744]: b.box(x, 391, 9, 18, 23)
	for x: int in [2664, 2742]:
		b.line(Vector2(2703 + (-34 if x < 2700 else 34), 376), Vector2(x, 392), 2, DARK)
	_nacelle(b, 2752, 416, 44)
	_airscrew(b, 2800, 416, 32)
	# Passengers, up to their necks in it.
	for f: Array in [[2630, 446, 11], [2648, 442, 13], [2668, 446, 10], [2690, 444, 12], [2712, 446, 11], [2730, 443, 12], [2750, 447, 10]]:
		dot(b, f[0], f[1], f[2] + 2, f[2], 121)
		dot(b, f[0] - 2, f[1] - 2, f[2] - 1, f[2] - 3, 105)
	for f: Array in [[2622, 182], [2658, 2], [2680, 63], [2703, 53], [2740, 182]]:
		b.box(f[0], 430, 6, 7, 87)
		b.box(f[0] - 1, 427, 8, 4, f[1])
		b.box(f[0] + 4, 432, 2, 1, DARK)
	# One of them brought the duck.
	dot(b, 2721, 432, 6, 4, 2)
	dot(b, 2725, 426, 3, 4, 2)
	b.box(2728, 426, 3, 2, 135)
	# Captain at the taps.
	b.box(2778, 428, 7, 16, 146)
	b.box(2779, 422, 5, 6, 87)
	b.box(2777, 419, 9, 4, 107)
	b.box(2780, 424, 5, 2, DARK)
	b.box(2784, 432, 10, 3, 146)
	# Hull. One slipper bath, roll-top, white over verdigris.
	for y: int in range(428, 450, 2):
		var u := (y - 428) / 22.0
		b.box(2566 + int(u * 3), y, int(10 + u * u * 54), 2, 121)
		b.box(2566 + int(u * 3), y, 4, 2, 107)
	for y: int in range(450, 526, 3):
		var u := (y - 450) / 76.0
		var left := 2568 + int(30 * u * u + 34 * pow(u, 7))
		var right := 2820 - int(38 * u * u + 30 * pow(u, 7))
		var ink: int = 107 if u < 0.3 else 121 if u < 0.46 else 54 if u < 0.68 else 63
		var dim: int = 121 if u < 0.3 else 138 if u < 0.46 else 63 if u < 0.68 else 50
		var glow: int = 105 if u < 0.3 else 107 if u < 0.46 else 145 if u < 0.68 else 54
		b.box(left - 1, y, right - left + 2, 3, DARK)
		b.box(left, y, right - left, 3, ink)
		b.box(right - 34 + int(u * 14), y, 34 - int(u * 14), 3, dim)
		b.box(left + 14, y, 26 - int(10 * u), 3, glow)
	b.box(2572, 484, 238, 3, 2)
	b.box(2572, 487, 238, 1, 84)
	b.box(2594, 517, 192, 1, 145)
	# Roll-top rim, swept up at the stern.
	b.poly(pts([2560, 426, 2576, 422, 2592, 438, 2630, 446, 2826, 446, 2828, 453, 2624, 453, 2584, 446]), 138)
	b.poly(pts([2561, 425, 2576, 421, 2593, 437, 2630, 445, 2826, 445, 2826, 449, 2626, 449, 2586, 442]), 107)
	b.box(2630, 453, 190, 1, 138)
	for i: int in 8:
		_porthole(b, 2606 + i * 25, 468, 6, [2, 139, 2, 145, 2, 139, 2, 2][i], 107)
		if i in [1, 4, 6]:
			b.box(2604 + i * 25, 468, 5, 5, 84)
			b.box(2605 + i * 25, 465, 3, 3, 84)
	# Swan-neck tap for a figurehead, dripping as they do.
	for t: Array in [[7, 84], [5, 2]]:
		b.box(2812 - t[0] / 2, 424, t[0], 24, t[1])
		b.arc(2824, 424, 12 + t[0] / 2, 12 + t[0] / 2, t[0], t[1], -1.0, 0.0)
		b.box(2836 - t[0] / 2, 424, t[0], 9, t[1])
	b.box(2810, 426, 1, 20, 107)
	b.box(2834, 440, 3, 4, 145)
	b.box(2834, 456, 2, 3, 145)
	for x: int in [2798, 2806]:
		b.box(x, 438, 3, 9, 119)
		b.box(x - 4, 435, 11, 3, 119)
		b.box(x, 432, 3, 3, 182 if x == 2798 else 128)
	# Near wing, coming out at us, with its engine.
	b.poly(pts([2636, 490, 2744, 490, 2720, 522, 2590, 522]), DARK)
	b.poly(pts([2637, 491, 2742, 491, 2719, 518, 2594, 518]), 53)
	b.poly(pts([2637, 491, 2742, 491, 2740, 494, 2632, 494]), 104)
	b.poly(pts([2732, 494, 2741, 494, 2720, 518, 2711, 518]), 125)
	b.poly(pts([2608, 508, 2728, 508, 2719, 518, 2594, 518]), 23)
	b.box(2594, 518, 126, 3, 89)
	for x: int in [2656, 2682]: b.line(Vector2(x, 492), Vector2(x - 24, 517), 1, 85)
	_nacelle(b, 2690, 502, 50)
	_airscrew(b, 2744, 502, 34)
	# Claw feet, each holding its ball. Nobody has told them about wheels.
	for x: int in [2628, 2760]:
		b.poly(pts([x - 11, 520, x + 11, 520, x + 5, 532, x + 9, 540, x - 9, 540, x - 5, 532]), 84)
		b.poly(pts([x - 9, 521, x + 7, 521, x + 2, 532, x + 5, 539, x - 7, 539, x - 4, 532]), 2)
		b.ball(x, 542, 6, [136, 119, 107])


## The court floor: cradle, ground crew, luggage for the bath flight.
static func _court(kit: Kit) -> void:
	var b := view(kit, "scripted", 2760, 560)
	for x: int in [2628, 2760]:
		b.poly(pts([x - 26, 616, x + 26, 616, x + 17, 588, x + 24, 572, x + 15, 572, x + 7, 584, x - 7, 584, x - 15, 572, x - 24, 572, x - 17, 588]), 84)
		b.poly(pts([x - 23, 614, x + 21, 614, x + 14, 588, x + 21, 574, x + 16, 574, x + 8, 587, x - 9, 587, x - 16, 574, x - 21, 574, x - 14, 588]), 147)
		b.poly(pts([x - 23, 614, x - 19, 614, x - 10, 588, x - 14, 588]), 2)
		b.box(x - 11, 592, 20, 3, 2)
		b.box(x - 12, 604, 23, 6, 76)
		for s: int in [-21, 14]: b.box(x + s, 570, 8, 5, 148)
	b.box(2600, 612, 190, 6, 50)
	b.box(2600, 612, 190, 1, 113)
	# Marshaller with bats, two hands on ropes, one critic.
	person(b, 2816, 618, 135, 2)
	b.box(2820, 598, 4, 5, M.AMBER)
	b.box(2811, 602, 2, 7, 135)
	b.box(2809, 597, 4, 5, M.AMBER)
	person(b, 2584, 618, 63, 1)
	b.line(Vector2(2592, 607), Vector2(2622, 556), 1, 87)
	person(b, 2690, 612, 53, 2)
	person(b, 2704, 612, 146, -1)
	# Trolley train of suitcases, and a loofah.
	for i: int in 3:
		var x := 2906 + i * 27
		b.box(x, 611, 23, 3, 2)
		dot(b, x + 5, 616, 3, 3, DARK)
		dot(b, x + 17, 616, 3, 3, DARK)
		b.box(x + 23, 612, 5, 1, DARK)
		for c: Array in [[[1, 12, 8, 148], [13, 8, 10, 53], [3, 9, 6, 87]], [[2, 18, 11, 63], [6, 11, 7, 2]], [[1, 9, 14, 136], [11, 10, 8, 182]]][i]:
			var y: int = 611 - c[2] - (0 if c != ([3, 9, 6, 87] as Array) and c != ([6, 11, 7, 2] as Array) else 8 + (3 if i == 1 else 0))
			b.box(x + c[0], y, c[1], c[2], DARK)
			b.box(x + c[0] + 1, y + 1, c[1] - 2, c[2] - 2, c[3])
			b.box(x + c[0] + c[1] / 2 - 1, y - 1, 3, 1, 2)


## Under the deck: three bays of people improving perfectly good aeroplanes.
## The lit wall stands on the middle plane, so the hall has a real depth.
static func _workshop(kit: Kit) -> void:
	var w := view(kit, "effects", 2720, 700)
	w.box(2520, 626, 372, 170, 140)
	w.box(2520, 626, 372, 40, DARK)
	w.box(2520, 764, 372, 32, 50)
	w.box(2520, 763, 372, 1, 21)
	for x: int in range(2546, 2890, 47): w.box(x, 666, 2, 97, 50)
	Parts.pipe_run(w, [Vector2(2520, 722), Vector2(2892, 722)], 7, "copper")
	for x: int in [2580, 2690, 2752]: Parts.strip(w, x, 670, 30, 92)
	Parts.strip(w, 2846, 670, 30, 92, true)
	var b := view(kit, "scripted", 2740, 700)
	b.step = 3
	# End piers: brick with a door, and the way up.
	for x: Array in [[2446, 70], [2914, 62]]:
		Parts.mass(b, x[0], 634, x[1], 150, "concrete", x[0], 90)
	Parts.door(b, 2476, 780, 0)
	for x: int in [2512, 2658, 2820]: Parts.mast(b, x, 634, 16, 148, "steel", 74)
	b.tube(2898, 634, 14, 148, [50, 117, 51])
	# Bay one: a gallery with the drawing office, engines below.
	b.box(2516, 700, 144, 6, 50)
	b.box(2516, 700, 144, 2, 113)
	Parts.screen(b, 2536, 660, 50, 24, 1)
	Parts.rail(b, 2528, 700, 130)
	person(b, 2598, 700, 107, -1)
	b.box(2614, 686, 30, 3, 87)
	b.line(Vector2(2618, 700), Vector2(2638, 686), 2, 84)
	b.poly(pts([2610, 686, 2642, 672, 2644, 675, 2612, 689]), 23)
	for x: int in [2546, 2612]: b.box(x, 708, 24, 2, Parts.LAMP_WARM)
	_radial(b, 2560, 744, 25)
	b.poly(pts([2544, 780, 2576, 780, 2566, 758, 2554, 758]), 147)
	b.box(2542, 776, 36, 4, 76)
	person(b, 2594, 780, 146, -1)
	Parts.crate(b, 2614, 780, 18, 15)
	Parts.crate(b, 2632, 780, 14, 11, "white")
	# Bay two: fuselage bones on trestles, frames waiting in the roof.
	b.step = 4
	for i: int in 5:
		b.arc(2696 + i * 25, 668, 9, 13, 2, 91, -1.0, 1.0)
		b.box(2695 + i * 25, 648, 2, 8, DARK)
	b.box(2682, 667, 128, 2, 7)
	b.step = 4
	for i: int in 9:
		var h := 40 - absi(i - 3) * 4
		b.arc(2690 + i * 14, 742, 6, h / 2, 2, 87, -1.0, 1.0)
	b.step = 3
	b.poly(pts([2682, 736, 2700, 722, 2732, 720, 2806, 734, 2806, 737, 2732, 724, 2702, 726, 2686, 738]), 91)
	b.poly(pts([2684, 748, 2732, 762, 2806, 748, 2806, 751, 2732, 766, 2684, 752]), 7)
	b.box(2680, 741, 126, 2, 91)
	for x: int in [2700, 2780]:
		b.line(Vector2(x, 760), Vector2(x - 9, 780), 3, 147)
		b.line(Vector2(x, 760), Vector2(x + 9, 780), 3, 147)
		b.box(x - 10, 758, 21, 3, 2)
	person(b, 2740, 780, 53, 2)
	b.box(2730, 764, 6, 16, 84)
	# Bay three: the paint shop, in trouble with a fin.
	b.poly(pts([2848, 772, 2838, 700, 2868, 690, 2894, 724, 2898, 772]), DARK)
	b.poly(pts([2850, 770, 2841, 702, 2867, 693, 2891, 725, 2895, 770]), 23)
	b.poly(pts([2848, 754, 2845, 730, 2892, 730, 2894, 754]), 148)
	b.poly(pts([2843, 716, 2841, 706, 2876, 706, 2884, 716]), 54)
	b.box(2842, 772, 60, 4, 2)
	b.box(2874, 754, 3, 9, 148)
	person(b, 2926, 780, 107, -1)
	b.box(2917, 768, 5, 2, 148)
	_rungs(b, 2946, 634, 146)
	for i: int in 3: b.box(2908 + i * 6, 774, 5, 6, [148, 54, 2][i])


## Nine-cylinder radial, seen from the front.
static func _radial(b: Kit.Brush, x: int, y: int, r: int) -> void:
	for i: int in 9:
		var a := i * TAU / 9.0 - PI / 2.0
		for k: int in 3:
			var c := Vector2i(roundi(x + cos(a) * (r - 13 + k * 5)), roundi(y + sin(a) * (r - 13 + k * 5)))
			var fin := 6 if k < 2 else 5
			b.box(c.x - fin, c.y - fin, fin * 2, fin * 2, DARK)
			b.box(c.x - fin + 1, c.y - fin + 1, fin * 2 - 2, fin * 2 - 3, [117, 51, 113][k])
	dot(b, x, y, 11, 11, DARK)
	dot(b, x, y, 9, 9, 53)
	b.arc(x - 1, y - 1, 7, 7, 2, 125, -1.0, 0.0)
	dot(b, x, y, 3, 3, 2)


## Deeper: the hall of luggage that went somewhere else.
static func _luggage(kit: Kit) -> void:
	var w := view(kit, "effects", 2690, 788)
	w.box(2380, 800, 486, 160, 26)
	w.box(2490, 916, 376, 40, DARK)
	for x: int in [2570, 2750]: Parts.strip(w, x, 812, 30, 104, true)
	# Pigeonholes full of cases.
	var random := Parts.rng(77)
	for r: int in 3:
		var foot := 852 + r * 28
		var x := 2492
		while x < 2712:
			var wide := random.randi_range(10, 24)
			var h := random.randi_range(8, 20)
			if random.randf() < 0.85:
				var ink: int = [53, 148, 63, 87, 136, 54, 182, 7][random.randi() % 8]
				w.box(x, foot - h, wide, h, DARK)
				w.box(x + 1, foot + 1 - h, wide - 2, h - 2, ink)
				w.box(x + wide / 2 - 2, foot - 1 - h, 4, 1, 2)
				if wide > 15: w.box(x + 4, foot + 1 - h, 2, h - 2, 84)
			x += wide + 2
		w.box(2490, foot, 226, 3, 91)
	for x: int in [2490, 2560, 2640, 2713]: w.box(x, 826, 3, 90, 84)
	var b := view(kit, "scripted", 2700, 788)
	b.box(2838, 790, 34, 160, 26)
	# The belt climbs out of the wall and gives up.
	Parts.pipe_run(b, [Vector2(2836, 806), Vector2(2836, 850)], 26, "steel")
	b.poly(pts([2720, 902, 2832, 868, 2846, 868, 2846, 876, 2724, 912]), DARK)
	b.poly(pts([2720, 902, 2832, 868, 2846, 868, 2832, 871, 2722, 905]), 117)
	for i: int in 4: dot(b, 2738 + i * 28, 902 - int(i * 8.4), 3, 3, 2)
	b.box(2790, 890, 4, 36, 147)
	for c: Array in [[2752, 882, 16, 11, 53], [2784, 868, 14, 14, 63], [2814, 862, 18, 9, 148]]:
		b.box(c[0], c[1], c[2], c[3], DARK)
		b.box(c[0] + 1, c[1] + 1, c[2] - 2, c[3] - 2, c[4])
		b.box(c[0] + c[2] / 2 - 2, c[1] - 2, 4, 2, 2)
	person(b, 2706, 928, 146, 1, 182)


## One capsule: chamfered shell, one round window, one private evening.
static func _capsule(b: Kit.Brush, x: int, y: int, w: int, h: int, role: String, story: int, warm: bool) -> void:
	var t := Parts.tones(role)
	b.box(x + 3, y, w - 6, h, DARK)
	b.box(x, y + 3, w, h - 6, DARK)
	b.box(x + 4, y + 1, w - 8, h - 2, t[2])
	b.box(x + 1, y + 4, w - 2, h - 8, t[2])
	b.box(x + 4, y + 1, w - 8, 2, t[4])
	b.box(x + 1, y + 4, 2, h - 10, t[3])
	b.box(x + 4, y + h - 5, w - 8, 4, t[1])
	b.box(x + w - 5, y + 4, 4, h - 8, t[1])
	var r := h / 2 - 7
	var cx := x + r + 9
	var cy := y + h / 2
	var glow: Array = [136, 2, 139] if warm else [63, 145, 121]
	b.step = 3
	dot(b, cx, cy, r + 2, r + 2, DARK)
	if story == 5:
		dot(b, cx, cy, r, r, 146)
		b.arc(cx, cy, r - 1, r - 1, 2, 21, -1.0, -0.4)
	else:
		dot(b, cx, cy, r, r, glow[1])
		b.box(cx - r + 3, cy + r - 7, r * 2 - 6, 3, glow[0])
		b.box(cx - 3, cy - r + 2, 6, 2, 107)
	b.step = 2
	match story:
		0: # reading in a wing chair
			b.box(cx - 8, cy, 4, r - 3, 85)
			b.box(cx - 8, cy + 4, 12, 4, 85)
			b.box(cx - 4, cy - 2, 5, 7, DARK)
			b.box(cx - 3, cy - 6, 4, 4, DARK)
			b.box(cx + 2, cy, 4, 3, 107)
		1: # a fern doing well
			b.box(cx - 3, cy + r - 8, 7, 5, 48)
			for i: int in 5: b.box(cx - 10 + i * 5, cy - 3 - (i % 2) * 6, 3, r - 6 + (i % 2) * 6, 153)
			b.box(cx - 8, cy + 3, 16, 3, 153)
		2: # cat
			dot(b, cx, cy + r - 7, 6, 5, DARK)
			b.box(cx + 2, cy + r - 17, 6, 6, DARK)
			b.box(cx + 2, cy + r - 19, 2, 2, DARK)
			b.box(cx + 6, cy + r - 19, 2, 2, DARK)
			b.box(cx - 9, cy + r - 11, 3, 2, DARK)
		3: # blinds
			for i: int in 5: b.box(cx - r + 3 + absi(i - 2), cy - 7 + i * 4, r * 2 - 6 - absi(i - 2) * 2, 2, t[0])
		4: # goldfish with a better flat than yours
			dot(b, cx, cy + 1, r - 2, r - 3, 146)
			b.box(cx - 4, cy - 2, 7, 4, 135)
			b.box(cx - 7, cy - 3, 3, 6, 135)
			b.box(cx + 4, cy + 5, 4, 2, 2)
			b.box(cx - 7, cy + r - 6, 2, 3, 150)
		6: # someone at the window
			b.box(cx - 4, cy + 1, 9, r - 2, DARK)
			b.box(cx - 2, cy - 6, 5, 6, DARK)
			b.box(cx + 5, cy - 3, 2, 6, DARK)
	# Services on whatever wall is left over.
	var spare := x + w - (cx + r + 4)
	if spare > 14:
		b.plate(cx + r + 6, y + 8, spare - 8, 11, [t[0], 117, 113])
		b.box(cx + r + 8, y + 12, spare - 13, 3, DARK)
		b.box(cx + r + 10, y + 21, 2, h - 24, 53)


## The near wall of the Drop: a lift core with rooms plugged into it.
static func _city(kit: Kit) -> void:
	var b := view(kit, "scripted", 3200, 500)
	b.box(3352, 128, 96, 860, DARK)
	b.box(3353, 129, 94, 858, 31)
	b.box(3353, 129, 94, 3, 138)
	b.box(3353, 129, 3, 858, 58)
	b.row(10, 0, 86, 3353, 196, 94, 2, 50)
	b.row(10, 0, 86, 3353, 198, 94, 1, 58)
	b.row(4, 0, 215, 3358, 168, 13, 5, 50)
	# Lift.
	b.box(3390, 136, 36, 800, DARK)
	for x: int in [3390, 3420]:
		b.tube(x, 136, 6, 800, [84, 136, 139])
		b.row(6, 0, 140, x - 2, 158, 10, 4, 147)
	for i: int in 13: b.box(3407, 150 + i * 62, 3, 18, M.CYAN)
	b.plate(3396, 452, 24, 34, [136, 2, 139])
	b.box(3399, 456, 18, 22, 145)
	person(b, 3402, 478, 148)
	person(b, 3410, 478, 63)
	# Stems and ducts behind the rooms.
	b.tube(3339, 190, 10, 740, [29, 136, 135])
	b.tube(3280, 420, 8, 510, [50, 117, 113])
	b.box(3258, 640, 14, 290, 50)
	b.box(3258, 640, 2, 290, 117)
	# Slabs the rooms sit on, then the rooms. [x, y, w, h, role, story, warm]
	for s: Array in [[3270, 246, 90], [3240, 396, 120], [3226, 548, 134], [3250, 690, 110], [3210, 842, 150]]:
		Parts.slab(b, s[0], s[1], s[2], "concrete", 9)
		b.poly(pts([s[0] + 14, s[1] + 9, s[0] + 40, s[1] + 9, s[0] + 40, s[1] + 26]), 50)
	for c: Array in [
			[3290, 196, 66, 50, "white", 6, true], [3300, 156, 52, 40, "teal", 5, false],
			[3268, 346, 88, 50, "concrete", 4, false], [3292, 300, 62, 46, "white", 0, true], [3304, 262, 48, 38, "orange", 3, true],
			[3238, 500, 66, 48, "white", 2, true], [3306, 506, 48, 42, "concrete", 5, false], [3262, 456, 74, 44, "teal", 1, true],
			[3276, 640, 78, 50, "white", 3, false], [3286, 592, 62, 46, "orange", 0, true],
			[3222, 790, 82, 52, "concrete", 6, true], [3254, 744, 60, 46, "white", 5, false], [3300, 704, 54, 40, "orange", 1, true],
			[3240, 880, 74, 50, "white", 0, true]]:
		_capsule(b, c[0], c[1], c[2], c[3], c[4], c[5], c[6])
	# The west side of the shaft, hung on the pier below the court.
	for s: Array in [[2976, 694, 78], [2976, 806, 70]]:
		Parts.slab(b, s[0], s[1], s[2], "concrete", 8)
		b.line(Vector2(2978, s[1] + 26), Vector2(s[0] + s[2] - 12, s[1] + 8), 5, 50)
	for c: Array in [[2992, 648, 60, 46, "orange", 2, true], [2986, 764, 56, 42, "white", 4, false], [2984, 858, 60, 44, "teal", 6, true]]:
		_capsule(b, c[0], c[1], c[2], c[3], c[4], c[5], c[6])
	person(b, 3044, 694, 2, 1, 107)
	# Terraces: railings, awning, a telescope, plants, a noodle counter.
	for r: Array in [[3270, 246, 22], [3240, 396, 28], [3226, 548, 14], [3250, 690, 28], [3210, 842, 14]]: Parts.rail(b, r[0], r[1], r[2])
	person(b, 3276, 246, 53, 1)
	b.line(Vector2(3283, 238), Vector2(3262, 228), 3, 2)
	person(b, 3246, 396, 182, -1)
	b.poly(pts([3232, 660, 3280, 652, 3280, 658, 3232, 668]), 182)
	b.box(3254, 678, 20, 3, 87)
	person(b, 3256, 690, 107)
	Parts.antenna(b, 3312, 156, 34)
	# Washing day, strung clean across.
	for l: Array in [[2986, 708, 3254, 716, 16, 3], [3000, 560, 3228, 566, 12, 8]]:
		b.cable(Vector2(l[0], l[1]), Vector2(l[2], l[3]), l[4], 1, 113)
		var random := Parts.rng(l[5])
		var x: float = l[0] + 26.0
		while x < l[2] - 26:
			var u: float = (x - l[0]) / float(l[2] - l[0])
			var y := int(lerpf(l[1], l[3], u) + l[4] * 4.0 * u * (1.0 - u))
			var w := random.randi_range(8, 17)
			if random.randf() < 0.5:
				var ink: int = [107, 182, 145, 2, 156, 53, 23][random.randi() % 7]
				var h := random.randi_range(11, 22)
				b.box(int(x), y + 1, w, h, ink)
				b.box(int(x) + w - 2, y + 2, 2, h - 1, Kit.DARK.get(ink, 138))
			x += w + random.randi_range(3, 16)
	# The bottom. A net, because things fall out of baths.
	b = view(kit, "scripted", 3180, 788)
	for x: int in [2996, 3190]:
		b.box(x, 830, 5, 100, 147)
		b.box(x, 830, 2, 100, 139)
	b = b.moved(0, -52)
	for k: int in 3: b.cable(Vector2(2998, 886 + k * 9), Vector2(3192, 886 + k * 9), 14 - k * 4, 2, [113, 117, 113][k])
	for i: int in 15:
		var u := (i + 0.7) / 15.4
		b.box(2998 + int(194 * u), 888 + int(56 * u * (1.0 - u)), 2, 17 - int(32 * u * (1.0 - u)), 117)
	dot(b, 3088, 893, 10, 7, 2)
	dot(b, 3096, 883, 6, 6, 2)
	b.box(3101, 883, 6, 3, 135)
	b.box(3097, 880, 2, 2, DARK)
	b.box(3126, 893, 14, 3, DARK)
	dot(b, 3133, 892, 5, 6, DARK)
	b = b.moved(0, 52)
	person(b, 3030, 930, 135, 2)
	# Dumplings, ten steps from the pad.
	b.box(3200, 914, 40, 16, 85)
	b.box(3200, 914, 40, 2, 48)
	for i: int in 6: b.box(3196 + i * 8, 896, 8, 8 + (i % 2) * 2, [182, 107][i % 2])
	for x: int in [3199, 3239]: b.box(x, 896, 2, 34, 84)
	b.box(3206, 908, 12, 6, 113)
	person(b, 3224, 926, 107, 0, 107)
	person(b, 3186, 930, 63, 1)
	b.box(2984, 954, 450, 56, 26)
	for i: int in 4:
		var x := 3000 + i * 112
		b.box(x, 960, 84, 46, 84)
		b.box(x + 26, 962, 32, 44, 136)
		b.box(x + 30, 960, 24, 2, Parts.LAMP_WARM)
		b.pipe(x - 6, 969 + (i % 2) * 8, 96, 7, [[84, 53, 125], [63, 54, 121], [50, 117, 113], [84, 53, 125]][i])
	Parts.boiler(b, 3036, 1005, 13, "copper")
	Parts.boiler(b, 3380, 1005, 13, "teal")


## What wheels and rotors touch.
static func _solid(kit: Kit) -> void:
	var p := kit.at("play", 0, 0)
	# Deck: a deep girder on corbels. The low road needs its headroom, so the
	# posts stop at a crosshead and the columns behind carry on down.
	for x: int in [2500, 2660, 2820, 2960]: p.box(x, 634, 12, 146, 0)
	Parts.girder(p, 2460, 630, 520, 18, "play_steel", 40)
	for x: int in [2500, 2660, 2820]:
		p.poly(pts([x - 18, 648, x + 30, 648, x + 18, 666, x - 6, 666]), 50)
		p.poly(pts([x - 16, 648, x + 26, 648, x + 14, 663, x - 4, 663]), 117)
		p.poly(pts([x - 16, 648, x - 13, 648, x - 2, 663, x - 4, 663]), 113)
	Parts.mass(p, 2952, 640, 28, 72, "play_concrete", 3, 40)
	p.box(2968, 620, 12, 4, M.HAZARD)
	p.box(2976, 634, 4, 6, M.CYAN)
	# Crane top: a street for anything that flies.
	Parts.girder(p, 2560, 288, 250, 8, "play_yellow", 50)
	# Bedrock with the luggage hall cut out of it.
	Parts.slab(p, 2460, 790, 420, "play_concrete", 9)
	p.box(2516, 806, 340, 124, 0)
	var random := Parts.rng(9)
	for i: int in 22:
		var x := 2508 + i * 16
		var d := random.randi_range(0, 8) + (18 if i < 2 or i > 19 else 0)
		p.box(x, 799, 16, 7 + d, M.BASALT)
		p.box(x, 804 + d, 16, 2, 50)
	for i: int in 9:
		var y := 806 + i * 14
		var l := random.randi_range(0, 9)
		var r := random.randi_range(0, 9)
		p.box(2512, y, 4 + l, 14, M.BASALT)
		p.box(2514 + l, y, 2, 14, 50)
		p.box(2852 - r, y, 8 + r, 14, M.BASALT)
		p.box(2852 - r, y, 2, 14, 117)
	Parts.slab(p, 2504, 928, 360, "play_concrete", 9)
	Parts.mass(p, 2880, 780, 100, 232, "play_concrete", 7)
	p.box(2880, 780, 100, 2, M.ROAD)
	p.box(2972, 782, 8, 10, M.HAZARD)
	# Old outfall with its own garden, and the conduit that keeps the ring lit.
	p.disc(2930, 868, 24, 24, 50)
	p.disc(2930, 868, 20, 20, 117)
	p.disc(2930, 868, 17, 17, M.BASALT)
	for x: int in [2920, 2929, 2938]: p.box(x, 852, 3, 32, M.STEEL)
	p.box(2912, 888, 38, 5, M.MOSS)
	for i: int in 5: p.box(2915 + i * 7, 893, 5, 5 + (i * 7) % 13, M.MOSS)
	p.box(2954, 790, 5, 222, 50)
	p.box(2954, 790, 1, 222, 113)
	# Floor of the Drop: a landing ring nobody has polished lately.
	Parts.mass(p, 2980, 930, 456, 82, "play_concrete", 11)
	p.box(3020, 930, 150, 3, M.HAZARD)
	for x: int in [3012, 3094, 3172]: p.box(x, 928, 6, 3, M.CYAN)
	for i: int in 4:
		p.box(3000 + i * 112, 964, 84, 40, 0)
		for k: int in 3:
			p.box(3000 + i * 112, 964, 9 - k * 3, 3 + k * 3, 50)
			p.box(3075 + k * 3 + i * 112, 964, 9 - k * 3, 3 + k * 3, 50)
		p.box(3000 + i * 112, 962, 84, 2, 113)
	p.box(2980, 950, 456, 4, 50)
	p.box(2980, 950, 456, 1, 113)
	# Ledges, each a small landing ring on brackets.
	for l: Array in [[3332, 742, 104], [3350, 590, 86], [3340, 446, 96], [3366, 338, 70], [3376, 236, 60]]:
		p.poly(pts([l[0] + 34, l[1] + 9, 3436, l[1] + 9, 3436, l[1] + 34]), 50)
		p.poly(pts([l[0] + 40, l[1] + 9, 3436, l[1] + 9, 3436, l[1] + 12]), 117)
		Parts.slab(p, l[0], l[1], l[2], "play_steel", 9)
		p.box(l[0], l[1], l[2], 2, M.ROAD)
		p.box(l[0] + 2, l[1] + 9, 16, 2, M.CYAN)
		p.box(l[0] - 2, l[1] + 1, 3, 5, M.CYAN)
	for l: Array in [[738, 62], [848, 46]]:
		p.poly(pts([2980, l[0] + 9, 2980 + l[1] - 22, l[0] + 9, 2980, l[0] + 32]), 50)
		Parts.slab(p, 2980, l[0], l[1], "play_steel", 9)
		p.box(2980, l[0], l[1], 2, M.ROAD)
		p.box(2962 + l[1], l[0] + 9, 16, 2, M.CYAN)
		p.box(2979 + l[1], l[0] + 1, 3, 5, M.CYAN)
	# The end of the jib is a pad too, if nobody is lifting.
	Parts.slab(p, 3000, 284, 78, "play_steel", 9)
	p.box(3000, 284, 78, 2, M.ROAD)
	p.box(3040, 281, 38, 3, M.HAZARD)
	p.box(3077, 285, 3, 6, M.CYAN)
	p.box(3058, 293, 16, 2, M.CYAN)
	# The toy: the rinse tank. One shell and the whole Drop gets a shower.
	for x: int in [3346, 3366]: p.box(x, 455, 2, 12, M.IRON)
	p.box(3341, 466, 32, 36, M.GLASS)
	p.box(3344, 470, 26, 29, M.WATER)
	p.box(3341, 466, 32, 4, M.GOLD)
	p.box(3341, 499, 32, 3, M.GOLD)


## One building in the stack. skin picks its cladding, front what it does:
## 0 ribbon windows, 1 balconies, 2 a fan, 3 an arcade, 4 a round tank.
static func _storey(b: Kit.Brush, x: int, y: int, w: int, h: int, skin: int, front: int, random: RandomNumberGenerator) -> void:
	var t: Array = [[27, 50, 140], [27, 140, 21], [27, 49, 140], [27, 26, 84]][skin]
	b.box(x, y, w, h, t[0])
	b.box(x + 1, y + 2, w - 3, h - 2, t[1])
	b.box(x + 1, y + 2, 2, h - 2, t[2])
	b.box(x + w * 4 / 5, y + 4, w / 5 - 2, h - 4, 27 if skin != 1 else 50)
	b.box(x - 3, y, w + 6, 4, t[0])
	b.box(x - 3, y, w + 6, 1, 117)
	match front:
		0:
			for r: int in range(12, h - 14, 20):
				b.box(x + 5, y + r, w - 12, 9, DARK)
				var k := x + 7
				while k < x + w - 18:
					var run := random.randi_range(6, 16)
					if random.randf() < 0.55: b.box(k, y + r + 1, run, 7, [136, 84, 63, 2][random.randi() % 4])
					k += run + 2
		1:
			for r: int in range(12, h - 24, 34):
				b.box(x - 5, y + r + 19, w * 3 / 5, 3, DARK)
				b.box(x - 5, y + r + 19, w * 3 / 5, 1, 117)
				b.box(x - 5, y + r + 12, w * 3 / 5, 1, 50 if skin != 0 else 117)
				for k: int in range(6, w * 3 / 5 - 8, 14):
					var ink: int = [136, 2, 84, 63, 84, 136][random.randi() % 6]
					b.box(x + k, y + r + 3, 8, 16, DARK)
					b.box(x + k + 1, y + r + 4, 6, 15 if ink != 2 else 9, ink)
				if random.randf() < 0.6: b.box(x + 2 + random.randi() % 14, y + r + 13, 6, 6, [153, 85, 148][random.randi() % 3])
				b.box(x + w * 2 / 3, y + r + 4, 7, 9, [136, 84, 63][random.randi() % 3])
		2:
			var r := mini(w, h) / 2 - 8
			var c := Vector2(x + w * 2 / 5, y + h / 2 + 1)
			dot(b, int(c.x), int(c.y), r + 3, r + 3, t[2])
			dot(b, int(c.x), int(c.y), r, r, DARK)
			b.step = 3
			for k: int in 3:
				var d := Vector2.from_angle(k * PI / 3.0 + 0.3) * (r - 3)
				b.line(c - d, c + d, 5, 50)
			b.step = 2
			dot(b, int(c.x), int(c.y), 4, 4, 117)
		3:
			var foot := y + h - 10
			b.box(x + 3, foot, w - 8, 2, 117)
			for k: int in range(8, w - 22, 21):
				b.box(x + k + 1, foot - 38, 13, 38, DARK)
				b.box(x + k, foot - 34, 15, 34, DARK)
				b.box(x + k + 3, foot - 34, 9, 34, 136)
				b.box(x + k + 3, foot - 18, 9, 18, 2)
				if random.randf() < 0.6: b.box(x + k + 5, foot - 12, 4, 12, DARK)
			b.box(x + 4, y + 10, w - 10, 4, 85)
		_:
			for k: int in 4: b.box(x + 1 + k * w / 4, y + 6, w / 4, h - 6, [49, 61, 50, 27][k])
			for r: int in range(14, h, 18):
				b.box(x - 1, y + r, w + 2, 3, DARK)
				b.box(x - 1, y + r, w + 2, 1, 117)
			b.box(x + w * 2 / 3, y - 8, 3, 8, DARK)


## The bottom is a street like any other: a warm arcade, late and open.
static func _street(kit: Kit) -> void:
	var b := view(kit, "effects", 3170, 788)
	b.box(2976, 866, 372, 80, 84)
	b.box(2976, 866, 372, 5, DARK)
	b.box(2976, 866, 372, 1, 117)
	b.step = 3
	for i: int in 8:
		var x := 2986 + i * 45
		b.arc(x + 18, 894, 18, 16, 0, DARK, -1.0, 0.0)
		b.box(x, 893, 36, 46, DARK)
		b.arc(x + 18, 896, 15, 14, 0, 136, -1.0, 0.0)
		b.box(x + 3, 895, 30, 44, 136)
		b.box(x + 7, 902, 22, 37, 2)
		b.box(x + 16, 884, 5, 7, 107)
		match i % 4:
			0: b.box(x + 4, 918, 28, 20, 85)
			1:
				b.box(x + 9, 922, 5, 17, DARK)
				b.box(x + 18, 925, 5, 14, DARK)
			2:
				for k: int in 4: b.box(x + 4 + k * 7, 908, 7, 6 + (k % 2) * 2, [182, 107][k % 2])
				b.box(x + 14, 920, 5, 19, DARK)
			3:
				b.box(x + 5, 914, 26, 2, DARK)
				for k: int in 4: b.box(x + 7 + k * 6, 908, 4, 6, [54, 148, 23, 53][k])
	# Lanterns on a line, brightest where you should land.
	b.cable(Vector2(2990, 852), Vector2(3330, 852), 12, 1, DARK)
	for i: int in 9:
		var u := (i + 0.7) / 9.6
		var y := 853 + int(48.0 * u * (1.0 - u))
		b.box(2990 + int(340 * u), y, 7, 8, [2, 182, 139][i % 3])
		b.box(2992 + int(340 * u), y + 2, 3, 4, 107)


static func _rungs(b: Kit.Brush, x: int, y: int, h: int) -> void:
	b.box(x, y, 2, h, 147)
	b.box(x + 8, y, 2, h, 147)
	for r: int in range(y + 4, y + h, 8): b.box(x + 2, r, 6, 2, 2)
