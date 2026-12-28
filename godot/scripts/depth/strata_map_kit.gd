extends RefCounted

## Compose one large Workbench map across Play and the three Strata planes.
## Every shape becomes an ordinary authored rectangle, so Paint, Undo, Save and
## Test Play treat the result like hand-made work. Nothing here owns a World.
##
## The recurring chores it removes:
##   at()      place scenery where the player will SEE it. Rear planes move less
##             than the foreground, so their stored position is not the map
##             position. The kit applies the document's own depth and strength.
##   gen()     drop one clean GEN structure into any plane, cropped, scaled and
##             recoloured to a district palette, without ruin cuts.
##   sprite()  stamp Pattern Collection art or a small ASCII drawing with
##             mirror, scale and ink swaps, on Play as well as decoration.
##   light()   relight what is already drawn around a lamp. Every material
##             steps to its lit neighbour in hard-edged pools, so walls, pipes
##             and floors all catch the same lamp. shade() does the reverse.
##   report()  count rectangles and written cells against the real limits.
const Setup = preload("res://scripts/workbench_setup.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const Project = preload("res://scripts/architectural_generator_project.gd")
const Districts = preload("res://scripts/depth/strata_native_districts.gd")
const PLANES := ["play", "scripted", "effects", "background"]

## One step towards lamplight, moonlight and shadow. A material without an
## entry keeps its own colour, which is right for neon, water and glass.
const WARM := {27:26, 26:84, 73:26, 95:26, 100:26, 59:26, 60:61, 61:88, 149:84, 50:30, 140:20, 146:20, 49:117, 21:20,
	20:136, 117:20, 1:88, 84:7, 83:7, 90:84, 7:91, 91:87, 57:48, 116:48, 85:48, 48:104, 89:103, 65:136, 136:147, 56:103, 109:103,
	103:102, 102:104, 58:30, 31:30, 30:20, 88:124, 51:62, 62:113, 64:113, 63:54, 54:127, 52:119, 53:104, 119:118,
	66:88, 72:63, 133:148, 148:182, 68:113, 97:177, 153:150, 150:176}
const COOL := {27:50, 26:50, 73:50, 95:50, 100:50, 59:50, 60:140, 61:49, 50:140, 140:21, 21:145, 146:21, 20:21, 49:51,
	84:117, 90:50, 57:148, 85:148, 1:51, 51:62, 58:113, 31:58, 62:114, 64:113, 63:145, 54:145, 65:148, 7:88, 113:121, 68:113}
const DARK := {104:102, 102:48, 48:57, 57:85, 85:84, 84:26, 26:27, 7:84, 91:7, 87:91, 81:91, 53:89, 89:85, 52:7, 119:52, 118:119,
	62:51, 113:62, 114:113, 51:49, 49:50, 50:27, 117:50, 140:50, 146:140, 58:31, 31:50, 30:58, 63:146, 54:63, 65:85, 136:65,
	64:117, 1:50, 61:60, 98:70, 125:124, 124:20, 147:136, 128:146, 145:63, 103:89, 56:84, 109:56, 88:117}

var extent: Vector2i
var strength: float
var depths: Dictionary
var rows := {}
var errors: Array[String] = []
var _presets := {}
var _generated := {}


func _init(canvas: Vector2i, plane_depths := {"scripted":0.35, "effects":0.15, "background":0.8},
		parallax_strength := 0.75) -> void:
	extent = canvas
	depths = plane_depths.duplicate()
	depths["play"] = 0.0
	strength = parallax_strength
	for id: String in PLANES: rows[id] = []


func factor(plane: String) -> float:
	return 1.0 - float(depths[plane]) * strength


## The plane cell that sits behind map cell `world` when the camera looks at it.
func seen(plane: String, world: Vector2) -> Vector2i:
	var centre := Vector2(extent) * 0.5
	return Vector2i((centre + (world - centre) * factor(plane)).round())


## A brush anchored where the player sees (x, y). Sizes are never rescaled.
func at(plane: String, x: float, y: float, mirror := false) -> Brush:
	var brush := Brush.new()
	brush.kit = self
	brush.plane = plane
	brush.origin = seen(plane, Vector2(x, y))
	brush.mirror = mirror
	return brush


func put(plane: String, x: int, y: int, w: int, h: int, material: int) -> void:
	var a := Vector2i(maxi(x, 0), maxi(y, 0))
	var b := Vector2i(mini(x + w, extent.x), mini(y + h, extent.y))
	if b.x > a.x and b.y > a.y: rows[plane].append([a.x, a.y, b.x - a.x, b.y - a.y, material])


## Relight rows already on a plane inside an ellipse. `bands` counts hard
## steps from the rim to the lamp. `cone` keeps only what is below the lamp,
## widening with depth, for shaded street lamps.
func light(plane: String, centre: Vector2i, rx: int, ry: int, table := WARM, bands := 3, cone := 0.0, step := 4) -> void:
	var area := Rect2i(centre - Vector2i(rx, ry), Vector2i(rx, ry) * 2)
	var out: Array = []
	for row: Array in rows[plane]:
		var rect := Rect2i(row[0], row[1], row[2], row[3])
		if not table.has(row[4]) or not rect.intersects(area):
			out.append(row)
			continue
		out.append(row)
		var ink: int = row[4]
		for band: int in bands:
			if not table.has(ink): break
			ink = table[ink]
			var scale := 1.0 - float(band) / bands
			var a := rx * scale
			var b := ry * scale
			var y := maxi(rect.position.y, centre.y - int(b))
			y = centre.y + floori(float(y - centre.y) / step) * step
			while y < mini(rect.end.y, centre.y + int(b)):
				var away := (y + step * 0.5 - centre.y)
				var half := a * sqrt(maxf(0.0, 1.0 - away * away / (b * b)))
				if cone > 0.0: half = minf(half, (away + 6.0) * cone * (0.55 + 0.45 * scale)) if away > -6.0 else 0.0
				var piece := Rect2i(centre.x - int(half), y, int(half) * 2, step).intersection(rect)
				if piece.has_area(): out.append([piece.position.x, piece.position.y, piece.size.x, piece.size.y, ink])
				y += step
	rows[plane] = out


## The hard-edged wash under a batten: a trapezoid from `half` cells wide,
## opening by `spread` cells per cell of fall, in nested lengths.
func beam(plane: String, lamp: Vector2i, half: int, spread: float, reach: int, table := COOL, bands := 3) -> void:
	var out: Array = []
	var most := half + int(reach * spread) + 1
	var area := Rect2i(lamp.x - most, lamp.y, most * 2, reach)
	for row: Array in rows[plane]:
		out.append(row)
		var rect := Rect2i(row[0], row[1], row[2], row[3])
		if not table.has(row[4]) or not rect.intersects(area): continue
		var ink: int = row[4]
		for band: int in bands:
			if not table.has(ink): break
			ink = table[ink]
			var length := int(reach * [1.0, 0.6, 0.28, 0.14][band])
			for y: int in range(0, length, 3):
				# The last rows break up instead of ending on a line.
				if length - y <= 9 and (y / 3) % 2 == 1: continue
				var wide := int((half + y * spread) * (1.0 - 0.14 * band))
				var piece := Rect2i(lamp.x - wide, lamp.y + y, wide * 2, 3).intersection(rect)
				if piece.has_area(): out.append([piece.position.x, piece.position.y, piece.size.x, piece.size.y, ink])
	rows[plane] = out


## Step everything in a rectangle towards shadow: under eaves, behind piers.
func shade(plane: String, area: Rect2i, steps := 1, table := DARK) -> void:
	var out: Array = []
	for row: Array in rows[plane]:
		out.append(row)
		var piece := Rect2i(row[0], row[1], row[2], row[3]).intersection(area)
		if not piece.has_area(): continue
		var ink: int = row[4]
		for i: int in steps: ink = table.get(ink, ink)
		if ink != row[4]: out.append([piece.position.x, piece.position.y, piece.size.x, piece.size.y, ink])
	rows[plane] = out


## Anything that would make the document refuse to load.
func problems() -> Array[String]:
	var found: Array[String] = errors.duplicate()
	for id: String in PLANES:
		if rows[id].size() > _most(id): found.append("%s exceeds %d rectangles" % [id, _most(id)])
		if id != "play" and _cells(id) > Layers.MAX_LAYOUT_WRITES: found.append(id + " exceeds the written-cell budget")
	return found


## One line per plane against the document's own limits.
func report() -> Array[String]:
	var lines: Array[String] = problems()
	for id: String in PLANES:
		lines.append("%s %d/%d rectangles, %.1fM cells" % [id, rows[id].size(), _most(id), _cells(id) / 1048576.0])
	return lines


func _most(id: String) -> int:
	return Setup.MAX_STAMPS if id == "play" else Layers.MAX_RECTANGLES


func _cells(id: String) -> int:
	var total := 0
	for row: Array in rows[id]: total += int(row[2]) * int(row[3])
	return total


## Remove fully covered boxes after the last shading pass. A transparent
## pixel means a later write already owns that cell, including explicit
## Empty. Retain partially visible boxes whole, in original painter order.
func cull_hidden(id: String) -> void:
	var uncovered := Image.create_empty(extent.x,extent.y,false,Image.FORMAT_LA8)
	uncovered.fill(Color.WHITE)
	var keep := []
	for i: int in range(rows[id].size()-1,-1,-1):
		var r: Array = rows[id][i]
		var area := Rect2i(r[0],r[1],r[2],r[3])
		if uncovered.get_region(area).is_invisible(): continue
		uncovered.fill_rect(area,Color.TRANSPARENT)
		keep.append(r)
	keep.reverse()
	rows[id] = keep


## Copy finished planes into an ordinary document and setup.
func finish(data: Dictionary, document: Dictionary) -> void:
	data.edits.append_array(rows.play)
	document.presentation.parallax_strength = strength
	for id: String in PLANES.slice(1):
		var plane := Layers.plane(document, id)
		plane.depth = float(depths[id])
		plane.rectangles.append_array(rows[id])


# One style over the whole tile, no automatic tunnels. Cached because a
# district normally repeats a structure at several places and scales.
func _structure(style: String, seed: int, options: Dictionary) -> Array:
	var key := JSON.stringify([style, seed, options])
	if _generated.has(key): return _generated[key]
	_generated[key] = []
	if _presets.is_empty():
		for preset: Dictionary in Project.builtin_presets(): _presets[preset.id] = preset
	if not _presets.has(style):
		errors.append("Unknown GEN style " + style)
		return []
	var side: int = options.get("side", 256)
	var preset: Dictionary = _presets[style].duplicate(true)
	for pair: Array in [["room", "room_size"], ["floor", "floor_height"], ["wall", "wall_thickness"],
			["door", "door_width"], ["shaft", "shaft_width"]]:
		if options.has(pair[0]): preset.geometry[pair[1]] = int(options[pair[0]])
	if options.has("ink"):
		preset.materials = {"wall":int(options.ink[0]), "floor":int(options.ink[1]), "window":int(options.ink[2])}
	var project := Project.default_project()
	project.merge({"seed":seed, "extent":[side, side], "zone_scale":side / 2, "automatic_tunnels":false,
		"automatic_doors":options.get("doors", true), "automatic_windows":options.get("windows", true),
		"styles":[{"enabled":true, "share":100.0, "preset":preset}]}, true)
	var compiled := Project.compile(project)
	if not compiled.get("ok", false):
		errors.append("GEN %s · %s" % [style, compiled.get("error", "")])
		return []
	if not ClassDB.class_exists(&"CyberWorldGenerator"):
		errors.append("GEN needs the native runtime")
		return []
	var generator: Object = ClassDB.instantiate(&"CyberWorldGenerator")
	var ready: Dictionary = generator.configure(compiled.recipe)
	if not ready.get("ok", false):
		errors.append("GEN %s · %s" % [style, ready.get("error", "")])
		return []
	var chunks: Array[PackedByteArray] = []
	for cy: int in side / 128:
		for cx: int in side / 128:
			var packet: Dictionary = generator.generate_chunk(Vector2i(cx, cy))
			if not packet.get("ok", false):
				errors.append("GEN %s · %s" % [style, packet.get("error", "")])
				return []
			chunks.append(packet.cells)
	var packed: Dictionary = Districts._rectangles(Districts._stitch_chunks(chunks, side), side, Vector2i.ZERO, Layers.MAX_RECTANGLES)
	if packed.has("error"): errors.append("GEN %s · %s" % [style, packed.error])
	_generated[key] = packed.get("rows", [])
	return _generated[key]


class Brush:
	var kit: RefCounted
	var plane: String
	var origin: Vector2i
	var mirror := false

	## Rows of a curve share one height so silhouettes stay cheap and chunky.
	var step := 2

	func moved(dx: int, dy: int) -> Brush:
		var copy := Brush.new()
		copy.kit = kit
		copy.plane = plane
		copy.mirror = mirror
		copy.step = step
		copy.origin = origin + Vector2i(-dx if mirror else dx, dy)
		return copy

	func box(x: int, y: int, w: int, h: int, material: int) -> Brush:
		kit.put(plane, origin.x - x - w if mirror else origin.x + x, origin.y + y, w, h, material)
		return self

	func frame(x: int, y: int, w: int, h: int, t: int, material: int) -> Brush:
		box(x, y, w, t, material)
		box(x, y + h - t, w, t, material)
		box(x, y + t, t, h - 2 * t, material)
		return box(x + w - t, y + t, t, h - 2 * t, material)

	## Repeat one column or course: [count, dx, dy].
	func row(count: int, dx: int, dy: int, x: int, y: int, w: int, h: int, material: int) -> Brush:
		for i: int in count: box(x + i * dx, y + i * dy, w, h, material)
		return self

	func disc(cx: int, cy: int, rx: int, ry: int, material: int) -> Brush:
		return arc(cx, cy, rx, ry, 0, material)

	## Ellipse band from the outer radius inwards. thick 0 fills it.
	## top/bottom clip rows as fractions of ry, so -1..0 is an arch.
	func arc(cx: int, cy: int, rx: int, ry: int, thick: int, material: int, top := -1.0, bottom := 1.0) -> Brush:
		var y := int(top * ry)
		while y < int(bottom * ry):
			var mid := (y + step * 0.5) / float(ry)
			if absf(mid) < 1.0:
				var half := roundi(rx * sqrt(1.0 - mid * mid))
				var inner := 0
				if thick > 0 and ry > thick and rx > thick:
					var near := (y + step * 0.5) / float(ry - thick)
					if absf(near) < 1.0: inner = roundi((rx - thick) * sqrt(1.0 - near * near))
				if inner <= 0: box(cx - half, cy + y, half * 2, step, material)
				else:
					box(cx - half, cy + y, half - inner, step, material)
					box(cx + inner, cy + y, half - inner, step, material)
			y += step
		return self

	## Filled polygon, scanned in `step` rows.
	func poly(points: Array, material: int) -> Brush:
		var low := INF
		var high := -INF
		for p: Vector2 in points:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		var y := int(floorf(low))
		while y < int(high):
			var mid := y + step * 0.5
			var cuts: Array[float] = []
			for i: int in points.size():
				var a: Vector2 = points[i]
				var b: Vector2 = points[(i + 1) % points.size()]
				if (a.y <= mid) != (b.y <= mid): cuts.append(a.x + (mid - a.y) * (b.x - a.x) / (b.y - a.y))
			cuts.sort()
			for i: int in range(0, cuts.size() - 1, 2):
				var x := roundi(cuts[i])
				if roundi(cuts[i + 1]) > x: box(x, y, roundi(cuts[i + 1]) - x, step, material)
			y += step
		return self

	## A bar of constant thickness between two points.
	func line(a: Vector2, b: Vector2, thick: int, material: int) -> Brush:
		if is_equal_approx(a.y, b.y): return box(int(minf(a.x, b.x)), int(a.y - thick * 0.5), int(absf(b.x - a.x)), thick, material)
		if is_equal_approx(a.x, b.x): return box(int(a.x - thick * 0.5), int(minf(a.y, b.y)), thick, int(absf(b.y - a.y)), material)
		var side := (b - a).normalized().orthogonal() * thick * 0.5
		return poly([a + side, b + side, b - side, a - side], material)

	## A hanging cable or pipe. sag in cells at mid span.
	func cable(a: Vector2, b: Vector2, sag: float, thick: int, material: int) -> Brush:
		var count := maxi(2, int(a.distance_to(b) / 12.0))
		for i: int in count:
			var t := float(i) / count
			var p := a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t))
			var u := float(i + 1) / count
			var q := a.lerp(b, u) + Vector2(0, sag * 4.0 * u * (1.0 - u))
			box(int(p.x), int(minf(p.y, q.y)), int(q.x) - int(p.x), thick + int(absf(q.y - p.y)), material)
		return self

	## Windows with a fixed seed: a few lit, most dark, some missing.
	func windows(x: int, y: int, columns: int, courses: int, pitch: Vector2i, size: Vector2i,
			lit: Array, dark: int, seed: int, chance := 0.3) -> Brush:
		var random := RandomNumberGenerator.new()
		random.seed = seed
		for r: int in courses:
			for c: int in columns:
				var value := random.randf()
				var pick: int = lit[random.randi() % lit.size()] if not lit.is_empty() else dark
				if value < chance: box(x + c * pitch.x, y + r * pitch.y, size.x, size.y, pick)
				elif dark > 0: box(x + c * pitch.x, y + r * pitch.y, size.x, size.y, dark)
		return self

	## Braced girder: two chords with alternating diagonals.
	func truss(x: int, y: int, w: int, h: int, bay: int, chord: int, web: int, t := 4) -> Brush:
		var count := maxi(1, w / bay)
		var width := float(w) / count
		for i: int in count:
			var a := Vector2(x + i * width, y + (h - t if i % 2 == 0 else t))
			var b := Vector2(x + (i + 1) * width, y + (t if i % 2 == 0 else h - t))
			line(a, b, maxi(2, t - 1), web)
		box(x, y, w, t, chord)
		return box(x, y + h - t, w, t, chord)

	## ASCII drawing: `ink` maps characters to materials, "." leaves the plane.
	func sprite(x: int, y: int, art: Array, ink: Dictionary, scale := 1) -> Brush:
		for r: int in art.size():
			var text: String = art[r]
			var c := 0
			while c < text.length():
				var end := c + 1
				while end < text.length() and text[end] == text[c]: end += 1
				if ink.has(text[c]): box(x + c * scale, y + r * scale, (end - c) * scale, scale, int(ink[text[c]]))
				c = end
		return self

	## Round column or pipe, lit from the left. tones run dark to light.
	func tube(x: int, y: int, w: int, h: int, tones: Array) -> Brush:
		box(x, y, w, h, tones[1])
		box(x + w - maxi(1, w / 4), y, maxi(1, w / 4), h, tones[0])
		return box(x + w / 5, y, maxi(1, w / 5), h, tones[2])

	## The same pipe lying down.
	func pipe(x: int, y: int, w: int, h: int, tones: Array) -> Brush:
		box(x, y, w, h, tones[1])
		box(x, y + h - maxi(1, h / 4), w, maxi(1, h / 4), tones[0])
		return box(x, y + h / 5, w, maxi(1, h / 5), tones[2])

	## Raised plate: light top and left edges, dark bottom and right.
	func plate(x: int, y: int, w: int, h: int, tones: Array, t := 2) -> Brush:
		box(x, y, w, h, tones[1])
		box(x, y + h - t, w, t, tones[0])
		box(x + w - t, y, t, h, tones[0])
		box(x, y, w, t, tones[2])
		return box(x, y, t, h, tones[2])

	func ball(cx: int, cy: int, r: int, tones: Array) -> Brush:
		disc(cx, cy, r, r, tones[0])
		disc(cx - r / 8, cy - r / 8, r * 7 / 8, r * 7 / 8, tones[1])
		return disc(cx - r / 3, cy - r / 3, r / 3, r / 3, tones[2])

	func light(x: int, y: int, rx: int, ry: int, table := WARM, bands := 3, cone := 0.0, band_step := 4) -> Brush:
		kit.light(plane, origin + Vector2i(-x if mirror else x, y), rx, ry, table, bands, cone, band_step)
		return self

	func beam(x: int, y: int, half: int, spread: float, reach: int, table := COOL, bands := 3) -> Brush:
		kit.beam(plane, origin + Vector2i(-x if mirror else x, y), half, spread, reach, table, bands)
		return self

	func shade(x: int, y: int, w: int, h: int, steps := 1) -> Brush:
		kit.shade(plane, Rect2i(origin.x - x - w if mirror else origin.x + x, origin.y + y, w, h), steps)
		return self

	## A Pattern Collection motif, recoloured by {old material: new material}.
	func motif(x: int, y: int, asset: Dictionary, swap := {}, scale := 1) -> Brush:
		var size: Vector2i = asset["size"]
		for r: int in size.y:
			var c := 0
			while c < size.x:
				var id: int = asset.ids[r * size.x + c]
				var end := c + 1
				while end < size.x and asset.ids[r * size.x + end] == id: end += 1
				if id != 0: box(x + c * scale, y + r * scale, (end - c) * scale, scale, int(swap.get(id, id)))
				c = end
		return self

	## One GEN structure cropped to w x h cells. Options: seed, side, room,
	## floor, wall, door, shaft, doors, windows, ink [wall, floor, window],
	## scale, from [x, y] inside the generated tile.
	func gen(x: int, y: int, w: int, h: int, style: String, options := {}) -> Brush:
		var recipe := options.duplicate()
		for key: String in ["seed", "scale", "from"]: recipe.erase(key)
		var zoom: int = options.get("scale", 1)
		var from: Array = options.get("from", [0, 0])
		for item: Array in kit._structure(style, int(options.get("seed", 1)), recipe):
			var a := Vector2i(maxi(int(item[0]) - from[0], 0), maxi(int(item[1]) - from[1], 0)) * zoom
			var b := Vector2i(int(item[0]) + int(item[2]) - from[0], int(item[1]) + int(item[3]) - from[1]) * zoom
			b = b.min(Vector2i(w, h))
			if b.x > a.x and b.y > a.y: box(x + a.x, y + a.y, b.x - a.x, b.y - a.y, int(item[4]))
		return self
