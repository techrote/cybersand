extends RefCounted

## GEN at brush scale. All inputs are copies from PAINT or an authored canvas.
## "owned" is a before-image of the last accepted result, never a replay command.
const Shapes = preload("res://scripts/workbench_paint_editor_shapes.gd")
const History = preload("res://scripts/workbench_paint_editor_history.gd")
const Procedural = preload("res://scripts/workbench_paint_procedural.gd")
const LIMIT := Shapes.MAX_OPERATION_CELLS
const CLEARANCE := 28
const DECK := "Deck"
const REPAIR := "Bond"
const PIPE := "Pipe"
const PLATE := 1854 # Steel plate / pale
const WEB := 1598   # Steel plate / scored
const BRICK := 2105 # Industrial brick / soot
const MORTAR := 570 # Reinforced concrete / worn
const STRIPE := 76
const PITCH := 5


static func draft(recipe: String, stroke: Array, radius: int, seed: int, locks: Array = []) -> Dictionary:
	var path := []
	for p: Vector2i in stroke:
		if path.is_empty() or path.back() != [p.x,p.y]: path.append([p.x,p.y])
	return {"version":1,"plane":"play","recipe":recipe,"path":path,"radius":radius,
		"seed":seed,"locks":locks.duplicate(true),"owned":[]}


static func refusal(reason: String, point := Vector2i(-1,-1)) -> Dictionary:
	return {"ok":false,"error":reason,"conflict":point}


static func _point(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]),int(pair[1]))


# World-space exclusions shared by GEN and art review. Do not copy these
# into another receipt. Undo or removing the source releases its exclusions.
static func protections(applied: Dictionary, plane: String) -> Array:
	var boxes := []
	var size: Array = applied.get("extent",[Shapes.MAX_EXTENT,Shapes.MAX_EXTENT])
	var canvas := Rect2i(0,0,size[0],size[1])
	for row: Dictionary in applied.get("gen_regions",[]):
		if row.plane != plane: continue
		boxes.append_array(row.locks)
		if row.recipe != DECK: continue
		for pin: Array in row.get("pins",[]):
			# Keep the fixed socket and one tread's width of empty headroom.
			# The generated floor and its underside can still be revised.
			var p := _point(pin)
			boxes.append([p.x,p.y,1,1])
			var door := Rect2i(p.x-PITCH/2,p.y-CLEARANCE,PITCH,CLEARANCE).intersection(canvas)
			if door.has_area(): boxes.append([door.position.x,door.position.y,door.size.x,door.size.y])
	for row: Dictionary in applied.get("art_receipts",[]):
		if row.plane != plane: continue
		boxes.append_array(row.locks)
		for box: Array in row.asset.brief.protect:
			boxes.append([box[0]+row.target[0],box[1]+row.target[1],box[2],box[3]])
		for socket: Array in row.asset.brief.sockets:
			boxes.append([socket[0]+row.target[0],socket[1]+row.target[1],1,1])
	return boxes


static func bounds(spec: Dictionary, extent: Vector2i) -> Rect2i:
	var first := _point(spec.path[0])
	var region := Rect2i(first, Vector2i.ONE)
	for pair: Array in spec.path: region = region.merge(Rect2i(_point(pair),Vector2i.ONE))
	region = region.grow(int(spec.radius))
	# Headroom at either raised end and the column beyond each socket are read only.
	if spec.recipe == DECK: region = region.grow_individual(1,CLEARANCE,1,1)
	return region.intersection(Rect2i(Vector2i.ZERO,extent))


# Use the same tie-breaking as PAINT. At each centre, add exact integer
# disc spans to a difference array. Overlapping segments and retraced strokes
# no longer hash and sort every covered cell once per mouse sample.
static func _mask(spec: Dictionary, area: Rect2i, extent: Vector2i) -> Dictionary:
	var radius := int(spec.radius)
	var work := 0
	var spans := PackedInt32Array()
	for dy: int in range(-radius,radius+1):
		spans.append(floori(sqrt(radius*radius-dy*dy)))
	var edges := PackedInt32Array()
	edges.resize(area.get_area()+1)
	var width := area.size.x
	var a := _point(spec.path[0])
	for i: int in range(1,maxi(2,spec.path.size())):
		var b := _point(spec.path[mini(i,spec.path.size()-1)])
		work += (maxi(absi(a.x-b.x),absi(a.y-b.y))+1)*spans.size()
		if work > Procedural.MAX_WORK: return refusal("Mask exceeds brush planning budget. Use a shorter stroke.")
		var segment := Shapes.line(a,b,0,extent,LIMIT)
		if not segment.accepted: return refusal(segment.error)
		var pairs: PackedInt32Array = segment.cells
		for j: int in range(0,pairs.size(),2):
			var x := pairs[j]-area.position.x
			var top := pairs[j+1]-area.position.y-radius
			for k: int in range(maxi(0,-top),mini(spans.size(),area.size.y-top)):
				var row := (top+k)*width
				edges[row+maxi(0,x-spans[k])] += 1
				edges[row+mini(width,x+spans[k]+1)] -= 1
		a = b
	var mask := PackedByteArray()
	mask.resize(area.get_area())
	var depth := 0
	for i: int in mask.size():
		depth += edges[i]
		if depth > 0: mask[i] = 1
	return {"ok":true,"mask":mask}


static func _index(p: Vector2i, area: Rect2i) -> int:
	return (p.y-area.position.y)*area.size.x+p.x-area.position.x


static func _fixed_ids() -> Dictionary:
	var fixed := {}
	if ClassDB.class_exists(&"CyberDemoBridge"):
		var bridge: Object = ClassDB.instantiate(&"CyberDemoBridge")
		var catalogue: Dictionary = bridge.inspect_material_catalogue()
		for row: Dictionary in catalogue.materials:
			if row.valid and row.state_name == "Solid" and not row.movable:
				fixed[int(row.id)] = true
	return fixed


static func _pin(point: Vector2i, area: Rect2i, source: PackedInt32Array, fixed: Dictionary, tolerance: int) -> int:
	for distance: int in tolerance+1:
		for y: int in [point.y-distance,point.y+distance]:
			var p := Vector2i(point.x,y)
			if not area.has_point(p) or not area.has_point(p+Vector2i.UP): continue
			var i := _index(p,area)
			if fixed.has(source[i] & 255) and source[i-area.size.x] == 0: return y
	return -1


# Trace the stroke inside its brush envelope. One-cell risers are separated
# by four flat cells. Refuse impossible grades, gaps and blocked clearances.
static func _deck(spec: Dictionary, area: Rect2i, terrain: PackedInt32Array,
		mask: PackedByteArray, proposal: PackedInt32Array) -> Dictionary:
	var a := _point(spec.path[0])
	var b := _point(spec.path[-1])
	if a.x > b.x:
		var swap := a
		a = b
		b = swap
	if b.x-a.x < 3: return refusal("Pin two floor edges across a gap.",b)
	var fixed := _fixed_ids()
	for p: Vector2i in [a,b]:
		var pin := _pin(p,area,terrain,fixed,int(spec.radius))
		if pin < 0: return refusal("Missing fixed floor at %d, %d. Pin both doorways." % [p.x,p.y],p)
		var edge := Vector2i(p.x,pin)
		if spec.has("pins") and edge != _point(spec.pins[0 if p.x == a.x else 1]):
			return refusal("The pinned floor moved. Draw a new join to change sockets.",p)
		# Read the first cell back into the room, outside the write span.
		var inside := p.x-1 if p.x == a.x else p.x+1
		for y: int in range(pin-CLEARANCE,pin):
			var neighbour := Vector2i(inside,y)
			if area.has_point(neighbour) and terrain[_index(neighbour,area)] != 0:
				return refusal("The room behind the pinned edge is obstructed.",neighbour)
		if p.x == a.x: a.y = pin
		else: b.y = pin
	spec.pins = [[a.x,a.y],[b.x,b.y]]
	var floor_y := a.y
	var previous_step := a.x
	for x: int in range(a.x,b.x+1):
		if x > a.x and x < b.x:
			var top := area.end.y
			var bottom := area.position.y
			for y: int in range(area.position.y,area.end.y):
				if mask[_index(Vector2i(x,y),area)] != 0:
					top = mini(top,y)
					bottom = y
			var target := (top+bottom)/2
			var remaining := (b.x-x)/PITCH
			if x-previous_step >= PITCH:
				var next := clampi(target,b.y-remaining,b.y+remaining)
				if next != floor_y:
					floor_y += signi(next-floor_y)
					previous_step = x
		var p := Vector2i(x,floor_y)
		if x == b.x and floor_y != b.y: return refusal("The span is too steep. Move a socket or widen the gap.",p)
		if not area.has_point(p) or not area.has_point(p-Vector2i(0,CLEARANCE)): return refusal("The deck needs 28 cells of headroom.",p)
		for d: int in range(1,CLEARANCE+1):
			var above := Vector2i(x,floor_y-d)
			if terrain[_index(above,area)] != 0:
				return refusal("Blocked at %d, %d. Keep 28 cells clear above the deck." % [x,above.y],above)
		if x == a.x or x == b.x: continue
		var idx := _index(p,area)
		if not area.has_point(p) or mask[idx] == 0:
			return refusal("Deck leaves the mask here. Use a gentler stroke or wider brush.",p)
		if terrain[idx] != 0 and not fixed.has(terrain[idx] & 255):
			return refusal("The deck meets loose matter here.",p)
		if mask[idx] == 2 and terrain[idx] == 0: return refusal("A protected opening breaks the deck.",p)
		var pitch := 12+posmod(int(spec.seed),7)
		var phase := posmod(x+int(spec.seed),pitch)
		# Vary the underside, never the grade or doorway headroom.
		var depth := 2+int(spec.radius)/2
		if phase < 3 or phase > pitch-3: depth += 2
		for d: int in depth:
			if p.y+d >= area.end.y: break
			var k := idx+d*area.size.x
			if mask[k] == 0: break
			if mask[k] == 2 or terrain[k] != 0: continue
			var value := PLATE if d == 0 or d == depth-1 or phase <= 1 else WEB
			if d in [1,2] and phase >= 3 and phase < pitch/2: value = STRIPE
			proposal[k] = value
	return {"ok":true,"pins":[a,b]}


# Staggered brick courses. A pre-existing cell, including any painted art,
# is always kept. Use world coordinates so separate dabs can join cleanly.
static func _bond(seed: int, area: Rect2i, terrain: PackedInt32Array,
		mask: PackedByteArray, proposal: PackedInt32Array) -> void:
	for i: int in mask.size():
		if mask[i] != 1 or terrain[i] != 0: continue
		var y := area.position.y+i/area.size.x
		var x := area.position.x+i%area.size.x+((y/6)%2)*6
		var material := BRICK if Procedural._noise(x/12,y/6,seed) < 710 else 57
		if x%12 == 0 or y%6 == 0: material = MORTAR
		proposal[i] = material


# Copper with a narrow glint, bronze shadow and paired compression rings.
# Both offsets from the edge use the original mask so a locked cell does not
# redirect the line. Anchoring the couplings to world cells joins short runs.
static func _pipe(spec: Dictionary, area: Rect2i, terrain: PackedInt32Array,
		mask: PackedByteArray, proposal: PackedInt32Array) -> void:
	var spacing := 18+posmod(int(spec.seed),13)
	var inset := maxi(1,int(spec.radius)/3)
	for i: int in mask.size():
		if mask[i] != 1 or terrain[i] != 0: continue
		var y := i/area.size.x
		var x := i%area.size.x
		var phase := posmod(x+y+area.position.x+area.position.y+int(spec.seed),spacing)
		var value := 69
		if y < inset or x < inset or not mask[i-inset*area.size.x] or not mask[i-inset]: value = 119
		if x+1 == area.size.x or y+1 == area.size.y or not mask[i+1] or not mask[i+area.size.x]: value = 52
		if phase <= 3: value = 114 if phase == 1 else 54
		proposal[i] = value


static func plan(specification: Dictionary, extent: Vector2i, source: PackedInt32Array,
		protected: Array = []) -> Dictionary:
	var spec := specification.duplicate(true)
	var area := bounds(spec,extent)
	if area.get_area() > LIMIT or area.get_area() != source.size():
		return refusal("The complete mask and its surroundings need one PAINT capture.")
	var built := _mask(spec,area,extent)
	if not built.ok: return built
	var mask: PackedByteArray = built.mask
	var terrain := source.duplicate()
	var proposed := PackedInt32Array()
	proposed.resize(mask.size())
	# A saved lock is always read-only. A manual erasure also stays empty,
	# including on subsequent versions after it leaves the owned rectangle list.
	var lock_work := 0
	for row: Array in spec.locks + protected:
		var lock := area.intersection(Rect2i(row[0],row[1],row[2],row[3]))
		lock_work += lock.get_area()
		if lock_work > Procedural.MAX_WORK: return refusal("Overlapping locks exceed the brush work budget.")
		for y: int in range(lock.position.y,lock.end.y):
			for x: int in range(lock.position.x,lock.end.x):
				var idx := _index(Vector2i(x,y),area)
				if mask[idx]: mask[idx] = 2
	if spec.recipe != DECK and not mask.has(1):
		var hit := mask.find(2)
		return refusal("Protected doorway or lock. Move the stroke outside it.",
			area.position+Vector2i(hit%area.size.x,hit/area.size.x))
	var changed := 0
	for row: Array in spec.owned:
		var rect := Rect2i(row[0],row[1],row[2],row[3])
		if not area.encloses(rect): return refusal("Saved geometry does not fit this mask.")
		for y: int in range(rect.position.y,rect.end.y):
			for x: int in range(rect.position.x,rect.end.x):
				var i := _index(Vector2i(x,y),area)
				if mask[i] == 0: return refusal("Saved geometry crosses the stroke boundary.")
				if mask[i] == 2: continue
				if source[i] == int(row[4]): terrain[i] = 0
				else:
					mask[i] = 2
					spec.locks.append([x,y,1,1])
					changed += 1
	var solved := {"ok":true,"pins":[]}
	if spec.recipe == DECK:
		solved = _deck(spec,area,terrain,mask,proposed)
		if not solved.ok: return solved
	elif spec.recipe == REPAIR: _bond(int(spec.seed),area,terrain,mask,proposed)
	elif spec.recipe == PIPE: _pipe(spec,area,terrain,mask,proposed)
	else: return refusal("Unknown local recipe.")
	var owned := PackedInt32Array()
	var cells := PackedInt32Array()
	var before := PackedInt32Array()
	var preview := PackedInt32Array()
	preview.resize(mask.size())
	preview.fill(-1)
	for i: int in mask.size():
		if mask[i] != 1 or terrain[i] != 0: continue
		var x := area.position.x+i%area.size.x
		var y := area.position.y+i/area.size.x
		if spec.plane != "play": proposed[i] &= 255
		if proposed[i] != 0: owned.append_array([x,y,proposed[i]])
		if proposed[i] == source[i]: continue
		cells.append_array([x,y,proposed[i]])
		before.append(source[i])
		preview[i] = proposed[i]
	if cells.is_empty(): return refusal("No difference. Try another seed or an empty part of the map.")
	var encoded := History.stamps(owned,extent)
	if not encoded.accepted: return refusal(encoded.error)
	spec.owned = encoded.stamps
	return {"ok":true,"area":area,"spec":spec,"cells":cells,"before":before,"pins":solved.pins,
		"overrides":changed,"clip":{"size":area.size,"materials":preview,"at":area.position}}
