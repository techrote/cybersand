extends RefCounted

## What a recipe laid, kept in it, so that a later change can tell a hand's work from its own. A
## cell that is not what was laid there is somebody's, and stays. Kept small: the values that
## occur, and for each cell which of them.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const LAYERS := ["play","background","scripted","effects"]
const ABSENT := -1


static func layer(asset: Dictionary, id: String) -> Dictionary: return asset.play if id == "play" else asset.rear.get(id,{"cells":[],"carve":[]})


## Writes into the recipe of a made piece what it lays. Openings count: an opened cell is laid empty.
static func lay(asset: Dictionary) -> void:
	var size := Assembly.size_of(asset)
	var laid := {}
	for id: String in LAYERS:
		var rows := layer(asset,id)
		if rows.cells.is_empty() and rows.carve.is_empty(): continue
		laid[id] = pack(Assembly.raster(rows,size))
	asset.recipe.laid = laid
	asset.recipe.size = [size.x,size.y]
	asset.recipe.off = [0,0]


static func pack(values: PackedInt32Array) -> Dictionary:
	var known := {}
	var out := PackedByteArray()
	out.resize(values.size()*2)
	var was := -2
	var n := 0
	for i: int in values.size():
		var v := values[i]
		if v != was:
			was = v
			if not known.has(v): known[v] = known.size()
			n = known[v]
		if n > 0:
			out[i*2] = n & 255
			out[i*2+1] = n >> 8
	return {"values":known.keys(),"cells":Marshalls.raw_to_base64(out.compress(FileAccess.COMPRESSION_DEFLATE))}


static func unpack(held: Dictionary, count: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var raw := Marshalls.base64_to_raw(str(held.get("cells","")))
	if raw.is_empty() or count < 1: return out
	raw = raw.decompress(count*2,FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != count*2: return out
	var known := PackedInt32Array(held.values)
	out.resize(count)
	for i: int in count:
		var n := raw[i*2] | raw[i*2+1] << 8
		out[i] = known[n] if n < known.size() else ABSENT
	return out


static func size_of(recipe: Dictionary) -> Vector2i: return Vector2i(int(recipe.size[0]),int(recipe.size[1])) if recipe.get("size") is Array else Vector2i.ZERO
static func off_of(recipe: Dictionary) -> Vector2i: return Vector2i(int(recipe.off[0]),int(recipe.off[1])) if recipe.get("off") is Array else Vector2i.ZERO


static func values(recipe: Dictionary, id: String) -> PackedInt32Array:
	var size := size_of(recipe)
	return unpack(recipe.laid[id],size.x*size.y) if recipe.get("laid",{}).has(id) else PackedInt32Array()


## Cells that are not what was laid: {[layer, cell of the map]: what is there}. `at`: where the
## recipe's own corner is now. Only cells it laid are asked about; what was drawn beside it is beside it.
static func since(recipe: Dictionary, at: Vector2i, planes: RefCounted) -> Dictionary:
	var out := {}
	var size := size_of(recipe)
	for id: String in recipe.get("laid",{}):
		var laid := values(recipe,id)
		if laid.is_empty(): continue
		var raw: PackedByteArray = planes.bytes(id,Rect2i(at,size))
		for i: int in laid.size():
			if laid[i] == ABSENT: continue
			var v := raw[i*3] | raw[i*3+1] << 8 | raw[i*3+2] << 16
			if v != laid[i]: out[[id,at+Vector2i(i%size.x,i/size.x)]] = v
	return out


static func turned(recipe: Dictionary, size: Vector2i, turns: int, mirror: bool) -> void:
	if not recipe.has("laid"): return
	var own := size_of(recipe)
	var off := off_of(recipe)
	recipe.off = Assembly.map_box([off.x,off.y,own.x,own.y],size,turns,mirror).slice(0,2)
	recipe.size = [own.y,own.x] if turns%2 else [own.x,own.y]
	for id: String in recipe.laid:
		var held: Dictionary = recipe.laid[id]
		var raw := Marshalls.base64_to_raw(held.cells).decompress(own.x*own.y*2,FileAccess.COMPRESSION_DEFLATE)
		var image := Image.create_from_data(own.x,own.y,false,Image.FORMAT_LA8,raw)
		if mirror: image.flip_x()
		match posmod(turns,4):
			1: image.rotate_90(CLOCKWISE)
			2: image.rotate_180()
			3: image.rotate_90(COUNTERCLOCKWISE)
		recipe.laid[id] = {"values":held.values,"cells":Marshalls.raw_to_base64(image.get_data().compress(FileAccess.COMPRESSION_DEFLATE))}


## The piece as it was made, with what a hand has done since put back in: {"asset","at"}. Where a
## hand drew outside what it would now be, the piece is framed wider and keeps it.
static func kept(made: Dictionary, held: Dictionary) -> Dictionary:
	if held.is_empty(): return made
	var size := Assembly.size_of(made.asset)
	var area := Rect2i(made.at,size)
	for key: Array in held: if held[key] > 0: area = area.merge(Rect2i(key[1],Vector2i.ONE))
	var out: Dictionary = Assembly.framed(made.asset,Rect2i(area.position-made.at,area.size)) if area != Rect2i(made.at,size) else made.asset.duplicate(true)
	var by := {}
	for key: Array in held:
		if not area.has_point(key[1]): continue
		if not by.has(key[0]): by[key[0]] = []
		by[key[0]].append([key[1]-area.position,held[key]])
	for id: String in by:
		var rows := layer(out,id)
		var cells := Assembly.raster(rows,area.size)
		for row: Array in by[id]: cells[row[0].y*area.size.x+row[0].x] = row[1]
		var open := PackedInt32Array()
		open.resize(cells.size())
		for i: int in cells.size():
			if cells[i] == 0: open[i] = 1
			elif cells[i] == ABSENT: cells[i] = 0
		var packed := {"cells":Foundry.pack(cells,area.size),"carve":Foundry.pack(open,area.size).map(func(r: Array) -> Array: return r.slice(0,4))}
		if id == "play": out.play = packed
		elif out.rear.has(id): out.rear[id].merge(packed,true)
		elif not packed.cells.is_empty(): out.rear[id] = packed.merged({"depth":{"background":0.45,"scripted":0.0,"effects":0.2}[id],"opacity":1.0})
	return {"asset":out,"at":area.position}
