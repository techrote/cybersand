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
##   report()  count rectangles and written cells against the real limits.
const Setup = preload("res://scripts/workbench_setup.gd")
const Layers = preload("res://scripts/depth/workbench_layer_document.gd")
const Project = preload("res://scripts/architectural_generator_project.gd")
const Districts = preload("res://scripts/depth/strata_native_districts.gd")
const PLANES := ["play", "scripted", "effects", "background"]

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
