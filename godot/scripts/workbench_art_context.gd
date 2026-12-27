extends RefCounted
## Recreate the immutable brief from a saved queue plan, never from the
## user's current selection. Only current native cells can authorize writes.
const Record = preload("res://scripts/workbench_art_record.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Request = preload("res://scripts/workbench_art_parts_request.gd")

static func rect(data: Variant) -> Rect2i:
	if not data is Dictionary: return Rect2i()
	for field: String in ["at","selection_size"]:
		if not data.get(field) is Array or data[field].size()!=2: return Rect2i()
		for v: Variant in data[field]:
			if not Record._number(v,1 if field=="selection_size" else 0,128 if field=="selection_size" else 8192): return Rect2i()
	return Rect2i(data.at[0],data.at[1],data.selection_size[0],data.selection_size[1])


static func context(sheet: Window, data: Dictionary) -> PackedInt32Array:
	var pixels := PackedInt32Array()
	var cut: Rect2i = sheet.cut
	var delta: Vector2i = sheet.area.position-cut.position
	var rows: Variant = data.get("current_xywh_id_finish")
	if not rows is Array: return pixels
	var work := 0
	pixels.resize(cut.get_area())
	for row: Variant in rows:
		if not row is Array or row.size()!=6: return PackedInt32Array()
		for i: int in 6:
			if not Record._number(row[i],[-1,-1,1,1,1,0][i],[128,128,130,130,4095,255][i]): return PackedInt32Array()
		var at := Vector2i(row[0],row[1])+delta
		var size := Vector2i(row[2],row[3])
		work += size.x*size.y
		var word := int(row[4]) | (int(row[5])<<16)
		if work>pixels.size() or not Record.paint_ok(word) or not Rect2i(Vector2i.ZERO,cut.size).encloses(Rect2i(at,size)): return PackedInt32Array()
		for y: int in range(at.y,at.y+size.y):
			for x: int in range(at.x,at.x+size.x):
				pixels[y*cut.size.x+x] = word
	if var_to_bytes(pixels).hex_encode().sha256_text()!=data.get("context_sha256"): return PackedInt32Array()
	return pixels


static func restore(target: RefCounted, sheet: Window, original: Dictionary, data: Dictionary) -> bool:
	target.note = "Saved request is incomplete or has an invalid footprint."
	if rect(data)!=sheet.area or not data.get("brief") is Dictionary: return false
	var brief: Dictionary = data.brief
	if brief.get("plane")!=sheet.panel.target_plane():
		target.note = "Select the original "+str(brief.get("plane",""))+" layer and read again."
		return false
	var c: Variant = data.get("controls")
	if not c is Array or c.size()!=5 or not Record._number(c[0],0,Foundry.ROLES.size()) or not Record._number(c[1],0,Foundry.STYLES.size()-1) \
			or not c[2] is bool or not Record._number(c[3],0,sheet.area.size.y-1) or not Record._number(c[4],0,target.EDGES.size()-1) \
			or not Record._number(data.get("seed_hint"),0,sheet.seed_picker.max_value) or not data.get("direction") is String: return false
	if not data.get("keys") is Array or data.keys.is_empty() or not data.get("order") is Array or not data.get("materials") is Dictionary: return false
	var sample := {}
	for key: Variant in data.order:
		if not key is String or sample.has(key): return false
		sample[key]=[[0,0,1,1,50]]
	var proof := {"id":"test","run":"plan","model":original.model,"parent":"","settings":"{}","parts":sample,"brief":brief,"order":data.order}
	if not Record.asset_ok(proof) or not Record._boxes(data.get("locked"),sheet.area.size): return false
	var shape := Vector2i(brief.size[0],brief.size[1])
	if shape.x>sheet.area.size.x or shape.y>sheet.area.size.y: return false
	var keys := []
	for key: Variant in data.keys:
		if not key is String or not sample.has(key) or key in keys: return false
		keys.append(key)
	if data.get("operation") not in ["repair","propose"]: return false
	var parent := {}
	if data.operation=="repair":
		target.note = "Return to the exact original parent or start a fresh repair."
		for asset: Dictionary in sheet.panel.assets:
			if data.get("parent_key")==Foundry.key(asset) and data.get("parent_sha256")==Foundry.identifier(asset):
				parent = asset
				break
		if parent.is_empty() or parent.order!=data.order or JSON.parse_string(JSON.stringify(parent.brief))!=brief: return false
		if not data.get("source") is Dictionary or JSON.parse_string(JSON.stringify(parent.parts))!=data.source: return false
	elif keys!=data.order or shape!=sheet.area.size: return false
	var old := context(sheet,data)
	if old.is_empty():
		target.note = "The original cell or finish data does not match its digest."
		return false
	var allowed: PackedInt32Array = sheet.panel.editor.host.simulation_worker.paint_materials()
	var palette := PackedInt32Array()
	for id: String in data.materials:
		if not id.is_valid_int() or id.to_int() not in allowed or id.to_int()<=0: return false
		palette.append(id.to_int())
	var req := Request.new()
	req.keys = keys
	req.parent = parent.duplicate(true)
	req.materials = palette
	req.brief = brief.duplicate(true)
	req.prompt = original.jobs[0].prompt
	req.settings = {"provider":"ArtGenQueue","requested_model":original.model,
		"operation":data.operation,"direction":data.direction,"scope":keys,"palette":Foundry.STYLES[int(c[1])],
		"materials":data.materials,"seed_hint":data.seed_hint,"origin":data.at,"locked":data.locked,
		"context_sha256":data.context_sha256,"series":data.series,"revision":data.revision,
		"retry_of":data.get("retry_of","")}
	if not parent.is_empty():
		req.settings.parent = Foundry.key(parent)
		req.settings.source_sha256 = Foundry.identifier(parent)
	var changed := PackedInt32Array()
	changed.resize(old.size())
	var added := 0
	for i: int in old.size():
		if old[i]!=sheet.current[i]:
			changed[i] = 1
			added += 1
	var guards := []
	for box: Array in Foundry.pack(changed,sheet.cut.size):
		guards.append([sheet.cut.position.x+int(box[0]),sheet.cut.position.y+int(box[1]),int(box[2]),int(box[3])])
	for box: Array in data.locked:
		var lock := [sheet.area.position.x+int(box[0]),sheet.area.position.y+int(box[1]),int(box[2]),int(box[3])]
		if lock not in sheet.frozen and lock not in guards: guards.append(lock)
	target.changed = guards
	target.changed_count = added
	target.recipe = data
	target.attachment = int(c[4])
	target.request = req
	target.plan = original
	target.note = ""
	target._controls(sheet,[c[0],c[1],c[2],c[3],data.seed_hint,data.direction,brief.role,", ".join(data.order)])
	if not parent.is_empty():
		sheet._refreshing = true
		sheet._choose_source(sheet.panel.assets.find(parent))
		sheet._refreshing = false
	return true
