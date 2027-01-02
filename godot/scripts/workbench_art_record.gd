extends RefCounted
## Source material rectangles are retained with the decision. No model text
## is interpreted as code, a file name, a command or a request to paint.

static func _keys(row: Variant, names: Array) -> bool:
	return row is Dictionary and row.size() == names.size() and row.has_all(names)


static func _number(v: Variant, low: int, high: int) -> bool:
	return (v is int or v is float) and v >= low and v <= high and int(v) == v


static func _point(p: Variant, extent: Vector2i) -> bool:
	return p is Array and p.size() == 2 and _number(p[0],0,extent.x-1) and _number(p[1],0,extent.y-1)


# Packed PAINT values keep the low 16 bits for the material. An unfinished
# source has exactly the same integer representation as earlier Parts assets.
static func paint_ok(value: Variant) -> bool:
	if not _number(value,1,0xffffff): return false
	var id := CyberMaterialFinish.material_of(int(value))
	if id == 10 or id >= preload("res://scripts/microscenario_contract.gd").MATERIAL_COUNT: return false
	return CyberMaterialFinish.valid_value(int(value))


static func _boxes(rects: Variant, extent: Vector2i, values := false) -> bool:
	if not rects is Array: return false
	var work := 0
	for box: Variant in rects:
		if not box is Array or box.size() != (5 if values else 4): return false
		if not _number(box[0],0,extent.x-1) or not _number(box[1],0,extent.y-1) \
				or not _number(box[2],1,extent.x-int(box[0])) or not _number(box[3],1,extent.y-int(box[1])): return false
		if values:
			if not paint_ok(box[4]): return false
			work += int(box[2])*int(box[3])
			if work > extent.x*extent.y: return false
	return true


static func ascii_stencil(asset: Dictionary) -> bool:
	var brief: Dictionary = asset.get("brief",{})
	var dimensions: Variant = brief.get("size",[])
	return asset.get("run","").begins_with("direct-json/ascii-v1/") and brief.get("role","") == "ASCII stencil" \
		and brief.get("plane","") == "play" and dimensions is Array and dimensions.size() == 2 \
		and _number(dimensions[0],160,160) and _number(dimensions[1],80,80) \
		and asset.get("parts",{}) is Dictionary and asset.parts.keys() == ["Stencil"]


static func asset_ok(asset: Variant) -> bool:
	if not asset is Dictionary: return false
	var names := ["id","parent","run","model","brief","settings","parts"]
	if asset.has("order"): names.append("order")
	if not _keys(asset,names): return false
	var brief: Variant = asset.brief
	if not _keys(brief,["role","size","plane","orientation","sockets","clearance","protect","vary"]): return false
	for v: Variant in [asset.id,asset.run,asset.model,asset.settings,brief.role,brief.orientation,brief.clearance,brief.vary]:
		if not v is String or v.strip_edges().is_empty(): return false
	if not asset.parent is String or asset.id == asset.parent or brief.plane not in ["play","scripted","effects","background"]: return false
	if not ascii_stencil(asset) and (not _point(brief.size,Vector2i(129,129)) or brief.size.min() == 0): return false
	var size := Vector2i(brief.size[0],brief.size[1])
	if not brief.sockets is Array or not _boxes(brief.protect,size): return false
	for point: Variant in brief.sockets:
		if not _point(point,size): return false
	if not asset.parts is Dictionary or asset.parts.is_empty(): return false
	if asset.has("order"):
		if not asset.order is Array or asset.order.size() != asset.parts.size(): return false
		var seen := {}
		for key: Variant in asset.order:
			if not key is String or not asset.parts.has(key) or seen.has(key): return false
			seen[key] = true
	for key: Variant in asset.parts:
		if not key is String or key.strip_edges().is_empty() or not _boxes(asset.parts[key],size,true) or asset.parts[key].is_empty(): return false
	return true


static func valid(rows: Variant, size: Vector2i) -> bool:
	if not rows is Array: return false
	for row: Variant in rows:
		if not row is Dictionary: return false
		var names := ["asset","parts","target","plane","review","locks","mode"]
		if row.has("sources"): names.append("sources")
		if row.has("placed"): names.append("placed")
		if not _keys(row,names) or not asset_ok(row.asset): return false
		if row.has("sources"):
			if not row.sources is Array: return false
			var seen := {}
			for source: Variant in row.sources:
				if not asset_ok(source): return false
				var key := JSON.stringify([source.run,source.id])
				if seen.has(key): return false
				seen[key] = true
		if row.has("placed") and not _boxes(row.placed,Vector2i(row.asset.brief.size[0],row.asset.brief.size[1]),true): return false
		if row.plane not in ["play","scripted","effects","background"] or row.review not in ["author","accepted"] or row.mode not in ["stamp","gaps"]: return false
		if not _point(row.target,size) or not _boxes(row.locks,size): return false
		if row.target[0]+row.asset.brief.size[0] > size.x or row.target[1]+row.asset.brief.size[1] > size.y: return false
		if not row.parts is Array or row.parts.is_empty(): return false
		for key: Variant in row.parts:
			if not key is String or not row.asset.parts.has(key): return false
	return true


static func canonical(row: Dictionary) -> void:
	row.target = Array(PackedInt32Array(row.target))
	for source: Dictionary in row.get("sources",[]):
		canonical({"target":[],"locks":[],"asset":source})
	var brief: Dictionary = row.asset.brief
	brief.size = Array(PackedInt32Array(brief.size))
	for rows: Array in [row.locks,brief.sockets,brief.protect,row.get("placed",[])] + row.asset.parts.values():
		for i: int in rows.size(): rows[i] = Array(PackedInt32Array(rows[i]))

# The file writers sort object keys. Retain compositing order explicitly.
static func ordered(asset: Dictionary) -> Dictionary:
	var copy := asset.duplicate(true)
	canonical({"target":[],"locks":[],"asset":copy})
	if not copy.has("order"): copy.order = copy.parts.keys()
	return copy


static func within_part(old: Array, new_boxes: Array, width: int, height: int) -> bool:
	var mask := PackedByteArray()
	mask.resize(width*height)
	for box: Array in old:
		for y: int in range(box[1],box[1]+box[3]):
			for x: int in range(box[0],box[0]+box[2]): mask[y*width+x] = 1
	for box: Array in new_boxes:
		for y: int in range(box[1],box[1]+box[3]):
			for x: int in range(box[0],box[0]+box[2]):
				if not mask[y*width+x]: return false
	return true
