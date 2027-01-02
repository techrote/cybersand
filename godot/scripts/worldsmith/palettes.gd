extends RefCounted

## Repainting a whole piece by a named map from one paint to another. A paint is a stock with a
## finish. Changing the finish changes only the look. Changing the stock changes what the thing
## is, how it burns, breaks and holds; the two are always told apart, and a tie is never left
## holding on to something that runs.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Inspector = preload("res://scripts/worldsmith/inspector.gd")
const BUNDLED := "res://data/assemblies/palettes.json"


static func bundled() -> Dictionary:
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUNDLED)) if FileAccess.file_exists(BUNDLED) else null
	return got if got is Dictionary else {}


## "62:5" is stock 62 in finish 5; "46:*" any finish of stock 46. -1 when it is neither.
static func value(text: String) -> int:
	var parts := text.split(":")
	if parts.size() != 2 or not parts[0].is_valid_int() or not (parts[1].is_valid_int() or parts[1] == "*"): return -1
	return int(parts[0]) | (int(parts[1]) << 16 if parts[1] != "*" else 0)


static func problem(palette: Variant) -> String:
	if not palette is Dictionary or not palette.get("map") is Dictionary or palette.map.size() > 64: return "This palette cannot be read."
	for key: Variant in palette.map:
		var to: Variant = palette.map[key]
		if not key is String or not to is String or value(key) < 0 or value(to) < 0 or "*" in to: return "This palette cannot be read."
		if not Assembly.Setup._stamp_material(value(to)): return "This palette names a paint this build does not have."
	return ""


## What a palette does to one piece: "layer:value" -> value, for every paint of it that is named.
static func swaps_for(asset: Dictionary, palette: Dictionary) -> Dictionary:
	var out := {}
	for row: Array in Assembly.stocks(asset):
		var key := "%d:%d" % [int(row[1]) & 65535,int(row[1]) >> 16]
		var any := "%d:*" % (int(row[1]) & 65535)
		var to: String = palette.map.get(key,palette.map.get(any,""))
		if not to.is_empty() and value(to) != int(row[1]): out["%s:%d" % [row[0],row[1]]] = value(to)
	return out


## Every change, for reading: [{layer, from, to, n, stock}]. `stock`: not only the look.
static func changes(asset: Dictionary, swaps: Dictionary) -> Array:
	var out := []
	for row: Array in Assembly.stocks(asset):
		var key := "%s:%d" % [row[0],row[1]]
		if swaps.has(key): out.append({"layer":row[0],"from":int(row[1]),"to":int(swaps[key]),"n":int(row[2]),"stock":(int(row[1]) & 65535) != (int(swaps[key]) & 65535)})
	return out


## Why these swaps cannot be: a tie held by, or holding, something that does not stay put.
static func stop(asset: Dictionary, swaps: Dictionary) -> String:
	for join: Dictionary in asset.structures.joins:
		for end: String in ["a","b"]:
			for box: Array in asset.play.cells:
				if not Assembly.rect(box).has_point(Structures.point(join[end])): continue
				var to: int = swaps.get("play:%d" % int(box[4]),int(box[4]))
				if not Inspector.solid(to): return "Tie %s would hold on to something that does not stay put." % str(join.id).get_slice("~",0)
	return ""


static func line(rows: Array) -> String:
	if rows.is_empty(): return ""
	var looks := rows.filter(func(r: Dictionary) -> bool: return not r.stock).size()
	var stocks := rows.size()-looks
	var loose := rows.any(func(r: Dictionary) -> bool: return r.layer == "play" and r.stock and Inspector.solid(r.from) and not Inspector.solid(r.to))
	return "%s%s%s" % ["%d only in look" % looks if looks > 0 else ""," · " if looks > 0 and stocks > 0 else "","%d to another stock: it will act like that" % stocks if stocks > 0 else ""]+(" · some of it will run" if loose else "")


## A recipe says what was drawn, and this, in what it was painted afterwards. So a run or a stroke
## taken up again comes back in its own colours, and a hand's work on it is still told apart.
static func paint_recipe(recipe: Dictionary, swaps: Dictionary) -> void:
	if swaps.is_empty(): return
	var paint: Dictionary = recipe.get("paint",{}).duplicate()
	for key: String in paint: paint[key] = swaps.get("%s:%d" % [key.get_slice(":",0),int(paint[key])],paint[key])
	for key: String in swaps: if not paint.has(key): paint[key] = swaps[key]
	recipe.paint = paint
	for key: String in ["laid","under"]: for id: String in recipe.get(key,{}):
		var long := int(recipe.size[0])*int(recipe.size[1])*4
		var laid: PackedInt32Array = Marshalls.base64_to_raw(recipe[key][id]).decompress(long,FileAccess.COMPRESSION_DEFLATE).to_int32_array()
		for i: int in laid.size(): if laid[i] > 0: laid[i] = swaps.get("%s:%d" % [id,laid[i]],laid[i])
		recipe[key][id] = Marshalls.raw_to_base64(laid.to_byte_array().compress(FileAccess.COMPRESSION_DEFLATE))


static func dressed(asset: Dictionary, paint: Dictionary) -> Dictionary:
	if paint.is_empty(): return asset
	var out := Assembly.repainted(asset,paint)
	if out.has("recipe"): out.recipe.paint = paint.duplicate()
	return out
