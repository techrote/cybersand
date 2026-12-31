extends RefCounted

## Optional Setup-v2 authoring. No worker, shard or live physics identity belongs
## here. Joins name two Play cells and their expected base materials. Foreground
## references the author's stable join key, never an index or a runtime handle.
# Omission preserves legacy front-plane passthrough and exact old starts.
const TRAVERSAL := ["deck","drop","ladder"]
const TABLES := {"materials":512,"regions":512,"joins":256,"foreground":128}
const BASE := {"strength":1.0,"bending":1.0,"transfer":1.0,"impact_threshold":9.0,
	"impact_transfer":1.0,"mass":1.0,"inertia":1.0,"com_x":0.0,"com_y":0.0}
const LIMITS := {"strength":[0.01,100.0],"bending":[0.01,100.0],"transfer":[0.0,1.0],
	"impact_threshold":[0.0,100000.0],"impact_transfer":[0.0,1.0],
	"mass":[0.01,100.0],"inertia":[0.01,100.0],"com_x":[-256.0,256.0],"com_y":[-256.0,256.0]}
const REQUIRED := {"materials":["material"],"regions":["id","box","fixed"],
	"joins":["id","a","b","ma","mb"],"foreground":["id","box","material","physical","joins"]}
const LOCAL_FIELDS := {"joins":["strength","bending","transfer"],"foreground":["mass","inertia","com_x","com_y"]}


static func fresh() -> Dictionary:
	return {"version":1,"defaults":{},"materials":[],"regions":[],"joins":[],"foreground":[]}


static func rect(row: Dictionary) -> Rect2i:
	return Rect2i(row.box[0],row.box[1],row.box[2],row.box[3])


static func point(pair: Array) -> Vector2i:
	return Vector2i(pair[0],pair[1])


static func _integer(value: Variant, lo: int, hi: int) -> bool:
	return (value is float or value is int) and value >= lo and value <= hi and floor(value) == value


static func _geometry(values: Variant, size: Vector2i, count: int) -> bool:
	if not values is Array or values.size() != count or not _integer(values[0],0,size.x-1) \
			or not _integer(values[1],0,size.y-1): return false
	return count == 2 or (_integer(values[2],1,size.x-int(values[0])) and _integer(values[3],1,size.y-int(values[1])))


static func _settings(row: Dictionary, fields: Array, table := "defaults") -> bool:
	if not row.has_all(fields): return false
	for key: Variant in row:
		if key in fields: continue
		if key == "traversal" and table == "foreground":
			if not row[key] is String or row[key] not in TRAVERSAL: return false
			continue
		if key == "name" and "id" in fields:
			var label: Variant = row.name
			if not label is String or label.is_empty() or label.length() > 40 \
					or label != label.strip_edges() or label != label.strip_escapes(): return false
			continue
		if not LIMITS.has(key) or (LOCAL_FIELDS.has(table) and key not in LOCAL_FIELDS[table]): return false
		var n: Variant = row[key]
		if not (n is float or n is int) or not is_finite(n) or n < LIMITS[key][0] or n > LIMITS[key][1]: return false
	return true


static func problem(doc: Variant, size: Vector2i, material_valid: Callable) -> String:
	if not doc is Dictionary or doc.size() != 6 or not doc.has_all(fresh().keys()) \
			or not _integer(doc.version,1,1) or not doc.defaults is Dictionary or not _settings(doc.defaults,[]):
		return "Unknown Structures format or invalid map defaults."
	var ids := {}
	var materials := {}
	var bonds := {}
	var fronts: Array[Rect2i] = []
	var solids := PackedInt32Array()
	for table: String in TABLES:
		if not doc[table] is Array or doc[table].size() > TABLES[table]:
			return "Structures · %s must be a list of at most %d entries." % [table,TABLES[table]]
		for row: Variant in doc[table]:
			if not row is Dictionary or not _settings(row,REQUIRED[table],table):
				return "Structures · check %s fields and tuning ranges." % table
			if row.has("id"):
				if not row.id is String or row.id.is_empty() or row.id.length() > 64 or row.id != row.id.strip_edges() \
						or row.id != row.id.strip_escapes() or ids.has(row.id): return "Invalid or duplicate structure ID."
				ids[row.id] = table
			for key: String in ["material","ma","mb"]:
				if row.has(key) and (not _integer(row[key],1,4095) or not material_valid.call(int(row[key]))):
					return "Structures · choose a known, non-empty material for %s." % table
			if row.has("box") and not _geometry(row.box,size,4): return "Keep the whole structure inside the canvas."
			match table:
				"materials":
					if materials.has(int(row.material)): return "Edit the existing rule for that material."
					materials[int(row.material)] = true
				"regions":
					if not row.fixed is bool: return "Invalid Fixed to hull switch."
				"joins":
					if not _geometry(row.a,size,2) or not _geometry(row.b,size,2) or point(row.a) == point(row.b):
						return "Place two distinct join endpoints inside the canvas."
				"foreground":
					if not row.physical is bool or not row.joins is Array or row.joins.size() > TABLES.joins:
						return "Invalid foreground release or bond list."
					var box := rect(row)
					if row.physical and box.get_area() > 4096: return "A physical foreground piece can contain up to 4,096 cells."
					if row.physical:
						if not Rect2i(Vector2i.ZERO,size).encloses(box.grow(1)):
							return "Leave one cell at the canvas edges for the physical piece."
						if solids.is_empty() and ClassDB.class_has_method(&"CyberNativeCellWorld",&"structural_materials"):
							solids = ClassDB.class_call_static(&"CyberNativeCellWorld",&"structural_materials")
						if not solids.has(int(row.material)): return "Choose solid structural material for physical fallout."
					for other: Rect2i in fronts:
						if box.intersects(other): return "Foreground assemblies cannot own the same cells."
					fronts.append(box)
					for id: Variant in row.joins:
						if not id is String or ids.get(id) != "joins" or bonds.has(id):
							return "A foreground bond must name one existing, unclaimed join."
						bonds[id] = row.id
	return ""


static func canonical(doc: Dictionary) -> void:
	doc.version = int(doc.version)
	for table: String in TABLES:
		for row: Dictionary in doc[table]:
			for key: String in ["material","ma","mb"]:
				if row.has(key): row[key] = int(row[key])
			for key: String in ["a","b","box"]:
				if row.has(key): row[key] = Array(PackedInt32Array(row[key]))


static func _overlay(out: Dictionary, row: Dictionary, label: String) -> void:
	for key: String in BASE:
		if row.has(key):
			out[key] = float(row[key])
			out.sources[key] = label


## Resolve each property independently. Omitting a property inherits it, and a
## more local explicit ×1.0 cancels a broad preset without multiplying it again.
static func effective(doc: Dictionary, cell: Vector2i, material: int, override: Dictionary = {}) -> Dictionary:
	var out := BASE.duplicate()
	out.sources = {}
	for key: String in BASE: out.sources[key] = "engine"
	out.fixed = false
	out.sources.fixed = "engine"
	_overlay(out,doc.get("defaults",{}),"map")
	for row: Dictionary in doc.get("materials",[]):
		if int(row.material) == material: _overlay(out,row,"material %d" % material)
	for row: Dictionary in doc.get("regions",[]):
		if rect(row).has_point(cell):
			_overlay(out,row,row.id)
			out.fixed = row.fixed
			out.sources.fixed = row.id
	_overlay(out,override,str(override.get("id","override")))
	return out


## Resolve the construction recipe, including edits above a generated or
## flattened baseline. This never samples a worker-owned World or a texture.
static func material_at(bench: Control, cell: Vector2i) -> int:
	var setup: Dictionary = bench.applied
	if cell.x < 0 or cell.y < 0 or cell.x >= setup.extent[0] or cell.y >= setup.extent[1]: return 0
	var edits: Array = setup.edits
	for i: int in range(edits.size()-1,-1,-1):
		var stamp: Array = edits[i]
		var dx := cell.x-int(stamp[0])
		var dy := cell.y-int(stamp[1])
		if stamp.size() == 5:
			if dx >= 0 and dy >= 0 and dx < stamp[2] and dy < stamp[3]: return int(stamp[4]) & 65535
		elif dx*dx+dy*dy <= stamp[2]*stamp[2]: return int(stamp[3]) & 65535
	var index := cell.y*int(setup.extent[0])+cell.x
	if not bench._material_baseline.is_empty(): return bench._material_baseline.cells.decode_u16(index*3)
	if not bench._generated_active.is_empty(): return bench._generated_active.cells[index]
	return 0
