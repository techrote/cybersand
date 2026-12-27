extends RefCounted

## Sparse surface footprint. A new pass starts a fresh centreline, never a
## segment from the previous mouse-up. All discs use PAINT's integer lattice.
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Procedural = preload("res://scripts/workbench_paint_procedural.gd")
const LIMIT := Shapes.MAX_OPERATION_CELLS


static func refuse(error: String) -> Dictionary:
	return {"ok":false,"error":error}


static func count_points(spec: Dictionary) -> int:
	var count: int = spec.path.size()
	for stroke: Dictionary in spec.get("passes",[]): count += stroke.path.size()
	return count


static func bounds(spec: Dictionary, extent: Vector2i) -> Rect2i:
	var area := Rect2i()
	for stroke: Dictionary in [spec]+spec.get("passes",[]):
		var path: Array = stroke.path
		var low := Vector2i(path[0][0],path[0][1])
		var high := low
		for pair: Array in path:
			var p := Vector2i(pair[0],pair[1])
			low = low.min(p)
			high = high.max(p)
		var box := Rect2i(low,high-low+Vector2i.ONE).grow(int(stroke.radius))
		area = area.merge(box) if area.has_area() else box
	# A bank only grows a visible cap where the cell just above it is free.
	if spec.recipe == "Bank": area = area.grow_individual(0,1,0,0)
	return area.intersection(Rect2i(Vector2i.ZERO,extent))


# Merge the last run immediately for continuous motion. Sort once per row
# to join overlaps across passes, including backwards strokes and loops.
static func raster(spec: Dictionary, extent: Vector2i, limit: int = LIMIT) -> Dictionary:
	if count_points(spec) > Setup.GEN_PATH_POINTS:
		return refuse("Too many samples. Go Back one stroke or keep this patch first.")
	var rows := {}
	var work := 0
	for stroke: Dictionary in [spec]+spec.get("passes",[]):
		var path: Array = stroke.path
		var radius := int(stroke.radius)
		var spans := PackedInt32Array()
		for dy: int in range(-radius,radius+1):
			spans.append(floori(sqrt(radius*radius-dy*dy)))
		var a := Vector2i(path[0][0],path[0][1])
		for i: int in range(1,maxi(2,path.size())):
			var pair: Array = path[mini(i,path.size()-1)]
			var b := Vector2i(pair[0],pair[1])
			work += (maxi(absi(a.x-b.x),absi(a.y-b.y))+1)*spans.size()
			if work > Procedural.MAX_WORK: return refuse("Mask exceeds brush planning budget. Use a shorter stroke.")
			var line := Shapes.line(a,b,0,extent,LIMIT)
			if not line.accepted: return refuse(line.error)
			var points: PackedInt32Array = line.cells
			for j: int in range(0,points.size(),2):
				var x := points[j]
				var top := points[j+1]-radius
				for k: int in range(maxi(0,-top),mini(spans.size(),extent.y-top)):
					var y := top+k
					var lo := maxi(0,x-spans[k])
					var hi := mini(extent.x,x+spans[k]+1)
					if not rows.has(y): rows[y] = []
					var row: Array = rows[y]
					if not row.is_empty():
						var last: Vector2i = row[-1]
						if lo <= last.y and hi >= last.x:
							row[-1] = Vector2i(mini(lo,last.x),maxi(hi,last.y))
							continue
					row.append(Vector2i(lo,hi))
			a = b
	var ys := rows.keys()
	ys.sort()
	var runs: Array[Vector3i] = []
	var count := 0
	for y: int in ys:
		var row: Array = rows[y]
		row.sort()
		var right := -1
		for span: Vector2i in row:
			if span.y <= right: continue
			if span.x <= right:
				runs[-1].z += span.y-right
				count += span.y-right
			else:
				runs.append(Vector3i(span.x,y,span.y-span.x))
				count += span.y-span.x
			right = span.y
			if count > limit: return refuse("Mask exceeds %d cells. Back removes the last stroke." % limit)
	return {"ok":true,"runs":runs,"count":count}


# Compress the exact freehand exclusion to ordinary [x,y,w,h] locks. Neither
# changing preset nor painting a larger pass can silently refill the hole.
static func protect(stroke: Dictionary, extent: Vector2i) -> Dictionary:
	var mask := raster(stroke,extent)
	if not mask.ok: return mask
	var boxes := []
	var open := {}
	for span: Vector3i in mask.runs:
		var key := Vector2i(span.x,span.z)
		if open.has(key):
			var prev: Array = boxes[open[key]]
			if prev[1]+prev[3] == span.y:
				prev[3] += 1
				continue
		open[key] = boxes.size()
		boxes.append([span.x,span.y,span.z,1])
	return {"ok":true,"boxes":boxes,"count":mask.count}


# Partition only when a single native capture cannot cover the stroke. Each
# touched tile reads its tight rectangle. Ordinals map captures back to the
# complete row-major footprint, so texture and edges never restart at a tile.
static func prepare(spec: Dictionary, extent: Vector2i, limit: int = LIMIT) -> Dictionary:
	var mask := raster(spec,extent,limit)
	if not mask.ok: return mask
	var area := bounds(spec,extent)
	var single := area.get_area() <= limit and area.size.x <= 2048 and area.size.y <= 2048
	var bank: bool = spec.recipe == "Bank"
	var side := floori(sqrt(limit))-int(bank)
	var pieces := {}
	var points: Array[Vector2i] = []
	var index := {}
	for span: Vector3i in mask.runs:
		var x := span.x
		while x < span.x+span.z:
			var tile := Vector2i.ZERO if single else Vector2i(x/side,span.y/side)
			var end := span.x+span.z if single else mini(span.x+span.z,(tile.x+1)*side)
			var line := Rect2i(x,span.y,end-x,1)
			if not pieces.has(tile): pieces[tile] = {"area":area if single else line,"runs":[]}
			var piece: Dictionary = pieces[tile]
			if not single: piece.area = piece.area.merge(line)
			piece.runs.append(Vector4i(x,span.y,end-x,points.size()))
			for px: int in range(x,end):
				var p := Vector2i(px,span.y)
				index[p] = points.size()
				points.append(p)
			x = end
	var above := PackedByteArray()
	if bank:
		above.resize(points.size())
		if not single:
			for piece: Dictionary in pieces.values():
				if piece.area.position.y > 0: piece.area = piece.area.grow_individual(0,1,0,0)
	var source := PackedInt32Array()
	source.resize(points.size())
	return {"ok":true,"spec":spec.duplicate(true),"extent":extent,"area":area,
		"parts":pieces.values(),"next":0,"points":points,"index":index,"source":source,"above":above}


static func read(job: Dictionary, region: Rect2i, materials: PackedInt32Array) -> bool:
	if job.next >= job.parts.size() or region != job.parts[job.next].area or region.get_area() != materials.size():
		return false
	for run: Vector4i in job.parts[job.next].runs:
		var offset := (run.y-region.position.y)*region.size.x+run.x-region.position.x
		for x: int in run.z: job.source[run.w+x] = materials[offset+x]
		if not job.above.is_empty() and run.y > 0:
			for x: int in run.z: job.above[run.w+x] = int(materials[offset+x-region.size.x] != 0)
	job.next += 1
	return true
