extends RefCounted

## Strokes that only change what is already there: a finish, or an opening. Such a stroke owns no
## cells and cannot be carried off. It is remembered as what it changed: `laid`, the value it gave
## each cell, and `under`, what had been there. So it can be made again or taken off later, and
## only where the map still shows what it laid. A cell changed since is somebody else's.
##
## It belongs to the piece most of it is on, and goes along when that is moved, turned or copied.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Brush = preload("res://scripts/worldsmith/brush.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const LAYERS := ["play","scripted"]
const NONE := -1


static func is_mark(row: Dictionary) -> bool: return row.get("recipe",{}).has("under")


## The map with some of them taken off, to grow another on or to compare with.
class View:
	extends RefCounted
	var sheets := {}
	func _init(planes: RefCounted) -> void: for id: String in LAYERS: sheets[id] = planes.image(id).duplicate()
	func image(id: String) -> Image: return sheets[id]
	func bytes(id: String, area: Rect2i) -> PackedByteArray: return sheets[id].get_region(area).get_data()
	func put(id: String, area: Rect2i, values: PackedInt32Array) -> void:
		var raw := bytes(id,area)
		for i: int in values.size():
			if values[i] == NONE: continue
			raw[i*3] = values[i] & 255
			raw[i*3+1] = values[i] >> 8 & 255
			raw[i*3+2] = values[i] >> 16 & 255
		sheets[id].blit_rect(Image.create_from_data(area.size.x,area.size.y,false,sheets[id].get_format(),raw),Rect2i(Vector2i.ZERO,area.size),area.position)


# ---- what it remembers -----------------------------------------------------------------------

static func pack(raw: PackedInt32Array) -> String: return Marshalls.raw_to_base64(raw.to_byte_array().compress(FileAccess.COMPRESSION_DEFLATE))


## In the stroke's own frame, NONE where it did nothing. Empty when it did nothing on that layer.
static func grid(recipe: Dictionary, key: String, id: String) -> PackedInt32Array:
	var size := Vector2i(int(recipe.size[0]),int(recipe.size[1]))
	if not recipe.get(key,{}).has(id) or size.x < 1 or size.y < 1 or size.x*size.y > Brush.MOST_AREA: return PackedInt32Array()
	var out := Marshalls.base64_to_raw(recipe[key][id]).decompress(size.x*size.y*4,FileAccess.COMPRESSION_DEFLATE).to_int32_array()
	return out if out.size() == size.x*size.y else PackedInt32Array()


static func sound(recipe: Dictionary) -> bool:
	if not recipe.get("under") is Dictionary or not recipe.get("laid") is Dictionary or recipe.under.keys() != recipe.laid.keys() or not recipe.get("size") is Array or recipe.size.size() != 2: return false
	return recipe.under.keys().all(func(id: Variant) -> bool: return id in LAYERS and recipe.under[id] is String and recipe.laid[id] is String and not grid(recipe,"laid",id).is_empty() and not grid(recipe,"under",id).is_empty())


static func _stood(raw: PackedInt32Array, size: Vector2i, frame: Dictionary, back := false) -> PackedInt32Array:
	if raw.is_empty() or (frame.turns == 0 and not frame.mirror): return raw
	# Four bytes a cell, so a picture turns them without touching them.
	var image := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw.to_byte_array())
	if not back and frame.mirror: image.flip_x()
	for i: int in frame.turns: image.rotate_90(COUNTERCLOCKWISE if back else CLOCKWISE)
	if back and frame.mirror: image.flip_x()
	return image.get_data().to_int32_array()


## As it stands on the map, over the area of its row: {layer: {"laid","under"}}.
static func standing(row: Dictionary) -> Dictionary:
	var out := {}
	if not sound(row.recipe): return out
	var frame := Assembly.frame_of(row.recipe)
	var size := Vector2i(int(row.recipe.size[0]),int(row.recipe.size[1]))
	for id: String in row.recipe.laid: out[id] = {"laid":_stood(grid(row.recipe,"laid",id),size,frame),"under":_stood(grid(row.recipe,"under",id),size,frame)}
	return out


static func _write(row: Dictionary, id: String, key: String, raw: PackedInt32Array) -> void:
	row.recipe[key][id] = pack(_stood(raw,Groups.rect(row).size,Assembly.frame_of(row.recipe),true))


static func at(rows: Array, cell: Vector2i) -> Array:
	var out := []
	for row: Dictionary in rows:
		if not is_mark(row) or not Groups.rect(row).has_point(cell): continue
		var box := Groups.rect(row)
		var i := (cell.y-box.position.y)*box.size.x+cell.x-box.position.x
		var got := standing(row)
		if got.values().any(func(l: Dictionary) -> bool: return l.laid[i] != NONE): out.append(row)
	return out


static func count(row: Dictionary) -> int:
	var n := 0
	for layer: Dictionary in standing(row).values(): n += layer.laid.size()-layer.laid.count(NONE)
	return n


## Whether a part of the map, as what is drawn in it, has the cells this changed.
static func lies_in(row: Dictionary, has: Dictionary, area: Rect2i) -> bool:
	var box := Groups.rect(row)
	if not area.encloses(box): return false
	var own := 0
	var here := 0
	var got := standing(row)
	for id: String in got:
		for i: int in got[id].laid.size():
			if got[id].laid[i] <= 0: continue
			own += 1
			if has.has(id) and has[id][(box.position.y-area.position.y+i/box.size.x)*area.size.x+box.position.x-area.position.x+i%box.size.x]: here += 1
	return own > 0 and here >= own*0.9


## The piece most of it is on: the innermost that has at least half of its cells. "" for none.
static func home(rows: Array, row: Dictionary) -> String:
	var box := Groups.rect(row)
	var got := standing(row)
	var own := 0
	for id: String in got: own += got[id].laid.size()-got[id].laid.count(NONE)
	var best := ""
	var least := 1 << 40
	for other: Dictionary in rows:
		if is_mark(other) or other.masks.is_empty(): continue
		var area := Groups.rect(other)
		var cut := area.intersection(box)
		if not cut.has_area() or area.get_area() >= least: continue
		var n := 0
		for id: String in got:
			if not other.masks.has(id): continue
			var mask := Groups.mask(other,id)
			for y: int in range(cut.position.y,cut.end.y): for x: int in range(cut.position.x,cut.end.x):
				if got[id].laid[(y-box.position.y)*box.size.x+x-box.position.x] != NONE and mask[(y-area.position.y)*area.size.x+x-area.position.x]: n += 1
		if n*2 >= own:
			best = other.id
			least = area.get_area()
	return best


# ---- taking one off --------------------------------------------------------------------------

## What is given back where the map still shows what it laid. {"back": {layer: values or NONE},
## "held": {layer: 1 where a later change stands}, "kept": how many of those}.
static func lifted(row: Dictionary, planes: RefCounted) -> Dictionary:
	var out := {"back":{},"held":{},"kept":0}
	var got := standing(row)
	var box := Groups.rect(row)
	for id: String in got:
		var raw: PackedByteArray = planes.bytes(id,box)
		var back := PackedInt32Array()
		var held := PackedByteArray()
		back.resize(box.get_area())
		back.fill(NONE)
		held.resize(box.get_area())
		for i: int in back.size():
			if got[id].laid[i] == NONE: continue
			if raw[i*3] | raw[i*3+1] << 8 | raw[i*3+2] << 16 == got[id].laid[i]: back[i] = got[id].under[i]
			else:
				held[i] = 1
				out.kept += 1
		out.back[id] = back
		out.held[id] = held
	return out


## Values over an area as a piece that writes them: {"asset","at"}, or {} when there are none.
static func as_asset(title: String, area: Rect2i, values: Dictionary) -> Dictionary:
	var low := Vector2i(1 << 20,1 << 20)
	var high := Vector2i(-1,-1)
	for id: String in values:
		var raw: PackedInt32Array = values[id]
		for y: int in area.size.y:
			var line := raw.slice(y*area.size.x,(y+1)*area.size.x)
			if line.count(NONE) == area.size.x: continue
			for x: int in area.size.x: if line[x] != NONE:
				low = low.min(Vector2i(x,y))
				high = high.max(Vector2i(x,y))
	if high.x < 0: return {}
	var box := Rect2i(low,high-low+Vector2i.ONE)
	var out := Assembly.fresh(title,box.size)
	for id: String in values:
		var drawn := PackedInt32Array()
		var open := PackedInt32Array()
		drawn.resize(box.get_area())
		open.resize(box.get_area())
		for y: int in box.size.y: for x: int in box.size.x:
			var v: int = values[id][(y+low.y)*area.size.x+x+low.x]
			if v > 0: drawn[y*box.size.x+x] = v
			elif v == 0: open[y*box.size.x+x] = 1
		var layer := {"cells":Foundry.pack(drawn,box.size),"carve":Foundry.pack(open,box.size).map(func(r: Array) -> Array: return r.slice(0,4)) if open.count(1) else []}
		if id == "play": out.play = layer
		elif not layer.cells.is_empty() or not layer.carve.is_empty(): out.rear[id] = layer.merged({"depth":0.0,"opacity":1.0})
	return {"asset":Assembly.canonical(out),"at":area.position+low}


## The cells in which one view of the map differs from it, as such values. For an area.
static func difference(view: View, planes: RefCounted, area: Rect2i) -> Dictionary:
	var out := {}
	for id: String in LAYERS:
		var a: PackedByteArray = view.bytes(id,area)
		var b: PackedByteArray = planes.bytes(id,area)
		if a == b: continue
		var values := PackedInt32Array()
		values.resize(area.get_area())
		values.fill(NONE)
		for i: int in values.size(): if a[i*3] != b[i*3] or a[i*3+1] != b[i*3+1] or a[i*3+2] != b[i*3+2]: values[i] = a[i*3] | a[i*3+1] << 8 | a[i*3+2] << 16
		out[id] = values
	return out


## What a piece is made of again, with the marks that were on it: laid once more on every cell that
## is again what they were laid on.
static func laid_on(asset: Dictionary, corner: Vector2i, marks: Array) -> Dictionary:
	var out := asset.duplicate(true)
	var size := Assembly.size_of(asset)
	for id: String in LAYERS:
		var layer: Dictionary = out.play if id == "play" else out.rear.get(id,{})
		if layer.is_empty() or layer.cells.is_empty(): continue
		var raw := Assembly.raster({"cells":layer.cells,"carve":[]},size)
		var n := 0
		for row: Dictionary in marks:
			var got := standing(row)
			if not got.has(id): continue
			var box := Groups.rect(row)
			for i: int in got[id].laid.size():
				var v: int = got[id].laid[i]
				if v <= 0: continue
				var c := box.position+Vector2i(i%box.size.x,i/box.size.x)-corner
				if not Rect2i(Vector2i.ZERO,size).has_point(c) or raw[c.y*size.x+c.x] != got[id].under[i]: continue
				raw[c.y*size.x+c.x] = v
				n += 1
		if n == 0: continue
		for i: int in raw.size(): raw[i] = maxi(0,raw[i])
		layer.cells = Foundry.pack(raw,size)
	return out


## Others that were laid over `row` remember it as what was under them. When it changes or goes,
## what they would give back changes too. `now`: over the area of `row`, NONE where it did nothing.
static func hand_on(rows: Array, row: Dictionary, now: Callable) -> void:
	var box := Groups.rect(row)
	var mine := standing(row)
	for other: Dictionary in rows:
		if other.id == row.id or not is_mark(other) or not Groups.rect(other).intersects(box): continue
		var area := Groups.rect(other)
		var got := standing(other)
		for id: String in got:
			if not mine.has(id): continue
			var changed := false
			var under: PackedInt32Array = got[id].under
			var cut := area.intersection(box)
			for y: int in range(cut.position.y,cut.end.y): for x: int in range(cut.position.x,cut.end.x):
				var i := (y-area.position.y)*area.size.x+x-area.position.x
				var k := (y-box.position.y)*box.size.x+x-box.position.x
				if got[id].laid[i] == NONE or mine[id].laid[k] == NONE or under[i] != mine[id].laid[k]: continue
				under[i] = now.call(id,Vector2i(x,y),mine[id].under[k])
				changed = true
			if changed: _write(other,id,"under",under)


## The row a placed stroke is remembered by. `corner`: where its own box is.
static func row_of(asset: Dictionary, corner: Vector2i) -> Dictionary:
	var recipe: Dictionary = asset.recipe.duplicate(true)
	recipe.erase("off")
	var size := Vector2i(int(recipe.size[0]),int(recipe.size[1]))
	if Assembly.frame_of(recipe).turns%2 == 1: size = Vector2i(size.y,size.x)
	return {"id":Groups.fresh_id(),"title":asset.title,"parent":"","area":[corner.x,corner.y,size.x,size.y],"masks":{},"ties":[],"hung":[],"zones":[],"lamps":[],"sockets":[],"recipe":recipe}
