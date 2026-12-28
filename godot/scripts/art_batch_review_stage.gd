extends RefCounted
## Copy an ordered Direct JSON drawing into parts. Only PAINT can read or
## change a destination. This adapter has no World, provider or file access.
const Plan = preload("res://scripts/art_batch_plan.gd")
const Proposal = preload("res://scripts/art_authoring_proposal.gd")
const Book = preload("res://scripts/depth/workbench_pattern_shelf.gd")
const Record = preload("res://scripts/workbench_art_record.gd")

var area: Rect2i
var locks := []
var asset := {}
var error := ""
var _plan := Plan.new()
var _keys := []
var _owner := PackedInt32Array()
var _mask := PackedInt64Array()
var _guard: Rect2i
var _material: int
var _part := 0


func _refuse(reason: String) -> bool:
	error = reason
	return false


func prepare(ops: Variant, extent: Vector2i, bounds: Rect2i, guards: Array, options: Dictionary) -> bool:
	area = bounds
	var canvas := Rect2i(Vector2i.ZERO,extent)
	if not area.has_area() or area.size.x > Book.MAX_SIDE or area.size.y > Book.MAX_SIDE \
			or not canvas.has_point(area.position) or not canvas.encloses(area):
		return _refuse("Stage needs an in-canvas Focus up to %d × %d. Select a region or set X/Y/W/H." % [Book.MAX_SIDE,Book.MAX_SIDE])
	if not _plan.configure(ops,canvas): return _refuse(_plan.error)
	if _plan.operations.size() > Proposal.MAX_OPERATIONS:
		return _refuse("Split this proposal into at most %d primitives per Stage." % Proposal.MAX_OPERATIONS)
	var candidates := 0
	for op: Dictionary in _plan.operations:
		if op.material not in options.materials: return _refuse("Enable the requested material first.")
		candidates += Proposal._candidates(op)
		if candidates > Proposal.MAX_STAGE_CANDIDATES:
			return _refuse("Stage exceeds the Art proposal raster budget. Split the drawing.")
		if op.shape == "polygon" and op.points.size() > Proposal.MAX_POINTS:
			return _refuse("Simplify the polygon for the Art proposal.")
	_material = options.materials[0]
	var protect := []
	if not guards.is_empty():
		_guard = area.intersection(guards[0])
		if _guard.has_area():
			locks.append(Proposal.Context.rect_values(_guard))
			protect.append(Proposal.Context.rect_values(Rect2i(_guard.position-area.position,_guard.size)))
	var sockets := []
	for i: int in ops.size():
		var raw: Dictionary = ops[i]
		_keys.append("%02d %s" % [i+1,raw.shape])
		# Plan expands a polyline into segments. Its handle remains one part.
		for j: int in (raw.points.size()-1 if raw.shape == "polyline" else 1):
			_owner.append(i)
		if not raw.get("sockets",[]) is Array: return _refuse("Use sockets as a list of [x,y] pairs.")
		for point: Variant in raw.get("sockets",[]):
			if not Record._point(point,extent) or not area.has_point(Vector2i(point[0],point[1])):
				return _refuse("Sockets need whole canvas coordinates inside Focus.")
			sockets.append([int(point[0])-area.position.x,int(point[1])-area.position.y])
	# Only explicit source fields are retained. The provider page may be
	# configured for an entirely unrelated model or a private endpoint.
	var source: Variant = ops[0].get("source",{})
	if not source is Dictionary: return _refuse("Use a source object on the first operation.")
	for field: String in ["id","run","model","settings"]:
		if source.has(field) and (not source[field] is String or source[field].strip_edges().is_empty()):
			return _refuse("Use nonempty source strings for identity and settings.")
	var settings := options.duplicate(true)
	settings.focus = Proposal.Context.rect_values(area)
	settings.protect = locks
	settings.source = source.get("settings","direct JSON")
	settings.program_sha256 = JSON.stringify(ops,"",true,true).sha256_text()
	var encoded := JSON.stringify(settings)
	var digest := encoded.sha256_text()
	asset = {"id":source.get("id","art-"+digest.left(12)), "parent":"",
		"model":source.get("model","direct JSON"),"run":"direct-json/"+str(source.get("run",digest)),
		"settings":encoded,"parts":{},"brief":{"role":"Direct artwork","plane":"play",
		"size":[area.size.x,area.size.y],"orientation":"Canvas axes","sockets":sockets,
		"protect":protect,"clearance":"Preserve masked cells and transparent holes.",
		"vary":"Revise checked parts only."}}
	_plan.trace_operations = true
	_mask.resize(area.get_area())
	return true


# One bounded raster chunk per poll, then convert the local planes to row runs.
# Each draw operation owns a bit in the 64-operation Art proposal budget.
# A later erase punches through their stack without erasing the destination.
func poll() -> bool:
	if not _plan.exhausted():
		var chunk := _plan.next_chunk()
		if chunk.is_empty(): return false
		var points: PackedInt32Array = chunk.points
		var spans: PackedInt32Array = chunk.spans
		var span := 0
		var bit := 0
		for i: int in range(0,points.size(),2):
			while span < spans.size() and spans[span] == i:
				bit = 1 << _owner[spans[span+1]]
				span += 2
			var p := Vector2i(points[i],points[i+1])
			if not area.has_point(p) or _guard.has_point(p): continue
			var at := (p.y-area.position.y)*area.size.x+p.x-area.position.x
			_mask[at] = (_mask[at] | bit) if chunk.material else 0
		return false
	if _part < _keys.size():
		var runs := []
		var bit := 1 << _part
		for y: int in area.size.y:
			var start := -1
			for x: int in area.size.x+1:
				if x < area.size.x and (_mask[y*area.size.x+x] & bit) != 0:
					if start < 0: start = x
				elif start >= 0:
					runs.append([start,y,x-start,1,_material])
					start = -1
		if not runs.is_empty(): asset.parts[_keys[_part]] = runs
		_part += 1
		return false
	if asset.parts.is_empty(): error = "No artwork remains in Focus after protection and erases."
	elif JSON.stringify(asset).to_utf8_buffer().size() > Plan.Setup.BYTE_LIMIT:
		error = "Staged artwork exceeds the authored document budget. Split the drawing."
	elif not Record.asset_ok(asset): error = "The material planes cannot be reviewed."
	return true
