extends RefCounted

# A draft can move or detach a frame that was prepainted into Play. Stage
# changes on a copy of the same start that the Equipment Lab will apply.
# Sample only the involved footprints, never the live simulation.
const Plan = preload("res://scripts/industry_machine_layout.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Baseline = preload("res://scripts/workbench_material_baseline.gd")


static func _paint(box: Rect2i, edits: Array, extent: Vector2i, baseline: Dictionary, generated: Dictionary) -> Dictionary:
	# Newer paint takes precedence. Match both authored brush shapes and
	# preserve the finish byte when deciding if a plate is plain Metal.
	var values := {}
	var cells := box.get_area()
	for i: int in range(edits.size()-1,-1,-1):
		if values.size()==cells: break
		var stamp: Array = edits[i]
		var p := Vector2i(int(stamp[0]),int(stamp[1]))
		var r := int(stamp[2])
		var covered := Rect2i(p-Vector2i(r,r),Vector2i.ONE*(2*r+1)) if stamp.size()==4 else Rect2i(p,Vector2i(r,int(stamp[3])))
		if not box.intersects(covered): continue
		var overlap := box.intersection(covered)
		for y: int in range(overlap.position.y,overlap.end.y):
			for x: int in range(overlap.position.x,overlap.end.x):
				var q := Vector2i(x,y)
				if values.has(q) or (stamp.size()==4 and q.distance_squared_to(p)>r*r): continue
				values[q] = int(stamp[-1])
	for y: int in range(box.position.y,box.end.y):
		for x: int in range(box.position.x,box.end.x):
			var q := Vector2i(x,y)
			if values.has(q): continue
			var offset := y*extent.x+x
			var value := 0
			if not baseline.is_empty():
				offset *= Baseline.STRIDE
				value = int(baseline.cells.decode_u16(offset)) | (int(baseline.cells[offset+2]) << 16)
			elif not generated.is_empty():
				value = int(generated.cells[offset])
			values[q] = value
	return values


static func _index(setup: Dictionary) -> Dictionary:
	var by_id := {}
	for u: Dictionary in setup.deckwalker.get("industry",{}).get("machines",{}).get("units",[]): by_id[int(u.id)] = u
	return by_id


static func stage(before: Dictionary, next: Dictionary, baseline: Dictionary, generated: Dictionary, keep: Dictionary) -> String:
	var extent := Setup.extent_of(next)
	if extent!=Setup.extent_of(before): return "Reopen Equipment Lab after resizing Play."
	var old := _index(before)
	var pending := _index(next)
	var edits: Array = next.edits.duplicate()
	var limit := Setup.MAX_STAMPS
	if not baseline.is_empty() or not generated.is_empty(): limit = mini(limit,Setup.native_rectangle_budget())
	# Clear old locations first, allowing a partial move across the same
	# footprint. Damage during play cannot erase or grant authored material.
	for id: int in old:
		var row: Dictionary = old[id]
		if not row.existing or keep.has(id): continue
		if pending.has(id) and pending[id].existing and pending[id].cell==row.cell: continue
		var values := _paint(Plan.box(row),edits,extent,baseline,generated)
		for v: int in values.values():
			if v!=Plan.FRAME: return "Frame #%d has custom paint. Keep old Metal or restore the original plate." % id
		var erase := Plan.stamp(row)
		erase[4] = 0
		edits.append(erase)
	var solids := CyberNativeCellWorld.structural_materials()
	for id: int in pending:
		var row: Dictionary = pending[id]
		var moved: bool = old.has(id) and row.cell!=old[id].cell
		if old.has(id) and not moved and row.existing==old[id].existing: continue
		var area := Plan.box(row)
		var p := Plan.point(row.cell)+Vector2i(0,2)
		if not Rect2i(Vector2i.ZERO,extent).encloses(area) or not Rect2i(Vector2i.ZERO,extent).has_point(p):
			return "Keep frame #%d and its support inside Play." % id
		var values := _paint(Rect2i(area.position,area.size+Vector2i.DOWN),edits,extent,baseline,generated)
		var support := CyberMaterialFinish.material_of(values[p])
		if support not in [1,58] and support not in solids:
			return "Frame #%d needs solid Play at %s." % [id,p]
		var empty := true
		var metal := true
		for q: Vector2i in values:
			if not area.has_point(q): continue
			empty = empty and values[q]==0
			metal = metal and CyberMaterialFinish.material_of(values[q])==Plan.FRAME
		if row.existing and metal: continue
		if not empty: return "Clear the space for #%d or bind a full Metal frame." % id
		if row.existing:
			if not moved or not old[id].existing: return "Paint Metal for #%d or clear Existing metal." % id
			edits.append(Plan.stamp(row))
	if edits.size()>limit: return "No room for frame edits. Flatten Play or move fewer units."
	if edits.size()==next.edits.size(): return ""
	# A joined restart replaces Main. Confirm the overlay will fit the
	# retained source document before asking the owner for that restart.
	var candidate := next.duplicate()
	candidate.edits = edits
	if not baseline.is_empty():
		var error := Baseline.validate_document(candidate,baseline)
		if not error.is_empty(): return error
	elif not generated.is_empty():
		var error := Baseline.GeneratedMaps.edit_work_error(candidate)
		if not error.is_empty(): return error
	next.edits = edits
	return ""
