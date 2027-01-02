extends RefCounted

## The pieces a map is made of, remembered with the map. A group names what belongs together:
## which cells of each layer, which ties, hung pieces, zones and lamps, and where it can join.
## It owns nothing. The cells, ties and lamps stay with their owners and may be edited as ever;
## a name that no longer stands for anything is simply not there when it is looked for.
##
## Optional key of a start, `assemblies`. The same rows, in a piece's own coordinates, are the
## `groups` of an assembly, so a piece made of pieces comes apart again wherever it is put.
const Setup = preload("res://scripts/workbench_setup.gd")
const Gear = preload("res://scripts/worldsmith/gear.gd")
const KEY := "assemblies"
const MOST := 512
const KEYS := ["id","title","parent","area","masks","ties","hung","zones","lamps","sockets"]
const OPTIONAL := ["piece","recipe","knobs","link","crew","gear"]     # crew: the map's own numbers of the machines in it. gear: its liquid devices, by what and where they are
const LAYERS := ["play","background","scripted","effects"]
const MASK_BYTES := 262144
const RECIPE_BYTES := 524288
static var _sound := {}


static func rect(row: Dictionary) -> Rect2i: return Rect2i(int(row.area[0]),int(row.area[1]),int(row.area[2]),int(row.area[3]))
static func fresh_id() -> String: return "g"+Crypto.new().generate_random_bytes(12).hex_encode()
static func of(setup: Dictionary) -> Array: return setup.get(KEY,[])


# ---- which cells ------------------------------------------------------------------------------

## One byte a cell of the area, 0 or 1, packed small. A piece is mostly long runs.
static func pack(mask: PackedByteArray) -> String: return Marshalls.raw_to_base64(mask.compress(FileAccess.COMPRESSION_DEFLATE))


static func unpack(text: String, cells: int) -> PackedByteArray:
	var raw := Marshalls.base64_to_raw(text)
	return raw.decompress(cells,FileAccess.COMPRESSION_DEFLATE) if not raw.is_empty() else PackedByteArray()


static func mask(row: Dictionary, layer: String) -> PackedByteArray:
	var size := rect(row).size
	var out := unpack(row.masks[layer],size.x*size.y) if row.masks.has(layer) else PackedByteArray()
	if out.size() != size.x*size.y: out.resize(size.x*size.y)
	return out


## Where rectangles lie, as such a mask.
static func cover(rows: Array, size: Vector2i) -> PackedByteArray:
	var image := Image.create_empty(size.x,size.y,false,Image.FORMAT_L8)
	for row: Array in rows: image.fill_rect(Rect2i(int(row[0]),int(row[1]),int(row[2]),int(row[3])),Color8(1,1,1))
	return image.get_data()


static func turned_mask(raw: PackedByteArray, size: Vector2i, turns: int, mirror: bool) -> PackedByteArray:
	var image := Image.create_from_data(size.x,size.y,false,Image.FORMAT_L8,raw)
	if mirror: image.flip_x()
	match posmod(turns,4):
		1: image.rotate_90(CLOCKWISE)
		2: image.rotate_180()
		3: image.rotate_90(COUNTERCLOCKWISE)
	return image.get_data()


# ---- soundness --------------------------------------------------------------------------------

static func problem(rows: Variant, extent: Vector2i) -> String:
	if not rows is Array or rows.is_empty() or rows.size() > MOST: return "A map remembers 1–%d pieces, or has no list of them." % MOST
	var names := {}
	for row: Variant in rows:
		if not row is Dictionary or not Setup._keys(row,KEYS+OPTIONAL.filter(func(k: String) -> bool: return row.has(k))): return "A piece has missing or unknown fields."
		if not row.id is String or row.id.is_empty() or row.id.length() > 64 or names.has(row.id): return "Every piece needs a name of its own."
		names[row.id] = row
		if not row.title is String or row.title.length() > 64 or not row.parent is String: return "Check a piece's title."
		if not row.area is Array or row.area.size() != 4 or not Setup.valid_finish_region(row.area,extent): return "A piece lies outside the map."
		if not row.masks is Dictionary or row.masks.size() > LAYERS.size(): return "A piece names unknown layers."
		var cells := int(row.area[2])*int(row.area[3])
		for layer: Variant in row.masks:
			var packed: Variant = row.masks[layer]
			if layer not in LAYERS or not packed is String or packed.length() > MASK_BYTES: return "A piece names unknown layers."
			var key := hash([packed,cells])
			if _sound.has(key): continue
			if unpack(packed,cells).size() != cells: return "The cells of a piece are damaged."
			if _sound.size() > 4096: _sound.clear()
			_sound[key] = true
		for key: String in ["ties","hung","zones"]:
			if not row[key] is Array or row[key].size() > 512 or not row[key].all(func(id: Variant) -> bool: return id is String and id.length() <= 64): return "A piece has unreadable parts."
		if not row.lamps is Array or row.lamps.size() > 64 or not row.lamps.all(func(p: Variant) -> bool: return p is Array and p.size() == 2 and Setup._integer(p[0],0,8192) and Setup._integer(p[1],0,8192)): return "A piece has unreadable lamps."
		if not row.sockets is Array or row.sockets.size() > 64 or not row.sockets.all(func(s: Variant) -> bool: return s is Dictionary and s.get("at") is Array and s.at.size() == 2 and s.get("id") is String and s.get("facing") is String and s.get("kind") is String): return "A piece has unreadable sockets."
		if row.has("recipe") and (not row.recipe is Dictionary or JSON.stringify(row.recipe).length() > RECIPE_BYTES): return "A piece has an unreadable recipe."
		if row.has("link") and (not row.link is Dictionary or not row.link.get("title") is String or not row.link.get("digest") is String or JSON.stringify(row.link).length() > 16384): return "A piece has an unreadable link to the shelf."
		if row.has("piece") and (not row.piece is String or row.piece.length() > 64): return "A piece has an unreadable origin."
		if row.has("crew") and (not row.crew is Array or row.crew.is_empty() or row.crew.size() > 64 or not row.crew.all(func(n: Variant) -> bool: return Setup._integer(n,1,2147483646))): return "A piece has unreadable machines."
		if row.has("gear") and not Gear.sound(row.gear): return "A piece has unreadable liquid devices."
		if row.has("knobs") and (not row.knobs is Array or row.knobs.size() > 16): return "A piece has unreadable settings."
	for row: Dictionary in rows:
		var up: String = row.parent
		var steps := 0
		while not up.is_empty():
			if not names.has(up) or steps > 32: return "A piece belongs to one that is not there."
			up = names[up].parent
			steps += 1
	return ""


## Whole numbers as whole numbers, whether they came from a hand or from a file.
static func plain(v: Variant) -> Variant:
	if v is float and floorf(v) == v and absf(v) < 1e15: return int(v)
	if v is Array: return v.map(plain)
	if v is Dictionary:
		var out := {}
		for key: Variant in v: out[key] = plain(v[key])
		return out
	return v


static func canonical(rows: Array) -> void:
	for row: Dictionary in rows:
		for key: String in ["recipe","link"]: if row.has(key): row[key] = plain(row[key])
		for knob: Dictionary in row.get("knobs",[]): for key: String in ["least","most","value"]: knob[key] = float(knob[key])
		row.area = Array(PackedInt32Array(row.area))
		if row.has("crew"): row.crew = Array(PackedInt32Array(row.crew))
		for device: Dictionary in row.get("gear",[]): device.box = Array(PackedInt32Array(device.box))
		for i: int in row.lamps.size(): row.lamps[i] = Array(PackedInt32Array(row.lamps[i]))
		for socket: Dictionary in row.sockets:
			socket.at = Array(PackedInt32Array(socket.at))
			for key: String in ["material","span","give"]: if socket.has(key): socket[key] = int(socket[key])


# ---- families ---------------------------------------------------------------------------------

static func find(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows: if row.id == id: return row
	return {}


static func below(rows: Array, id: String) -> Array:
	var out := []
	for row: Dictionary in rows: if row.parent == id: out.append_array([row]+below(rows,row.id))
	return out


static func top(rows: Array, row: Dictionary) -> Dictionary:
	while not row.parent.is_empty():
		var up := find(rows,row.parent)
		if up.is_empty(): break
		row = up
	return row


## The innermost piece at a cell, drawn cells first. {} for none.
static func at(rows: Array, cell: Vector2i, layer := "") -> Dictionary:
	var best := {}
	var least := 1 << 40
	for row: Dictionary in rows:
		var area := rect(row)
		if not area.has_point(cell) or area.get_area() >= least: continue
		var i := (cell.y-area.position.y)*area.size.x+cell.x-area.position.x
		for id: String in row.masks:
			if (layer.is_empty() or layer == id) and mask(row,id)[i]:
				best = row
				least = area.get_area()
				break
	return best


## What several pieces cover and name, for a selection: {area, masks, named}.
static func together(rows: Array) -> Dictionary:
	var area := rect(rows[0])
	for row: Dictionary in rows: area = area.merge(rect(row))
	var out := {"area":area,"masks":{},"named":{"piece":true}}
	for layer: String in LAYERS:
		var sheet := Image.create_empty(area.size.x,area.size.y,false,Image.FORMAT_L8)
		for row: Dictionary in rows:
			if not row.masks.has(layer): continue
			var box := rect(row)
			var raw := mask(row,layer)
			var there := sheet.get_region(Rect2i(box.position-area.position,box.size)).get_data()
			if there.count(0) != there.size(): for i: int in raw.size(): raw[i] = raw[i] | there[i]
			sheet.blit_rect(Image.create_from_data(box.size.x,box.size.y,false,Image.FORMAT_L8,raw),Rect2i(Vector2i.ZERO,box.size),box.position-area.position)
		out.masks[layer] = sheet.get_data()
	for row: Dictionary in rows:
		for id: String in row.ties+row.hung: out.named["tie:"+id] = true
		for id: String in row.zones: out.named["zone:"+id] = true
		for id: int in row.get("crew",[]): out.named["crew:%d" % id] = true
		for device: Dictionary in row.get("gear",[]): out.named[Gear.key_of(device)] = true
		for p: Array in row.lamps: out.named["lamp:%d,%d" % [p[0],p[1]]] = true
	return out


static func moved(row: Dictionary, by: Vector2i) -> Dictionary:
	var out := row.duplicate(true)
	out.area[0] += by.x
	out.area[1] += by.y
	for device: Dictionary in out.get("gear",[]):
		device.box[0] += by.x
		device.box[1] += by.y
	for p: Array in out.lamps:
		p[0] += by.x
		p[1] += by.y
	for socket: Dictionary in out.sockets:
		socket.at[0] += by.x
		socket.at[1] += by.y
	return out


## Two names for what was one, and the links between them. `names` covers ties, hung and zones.
static func renamed(rows: Array, names: Dictionary, ids := {}) -> Array:
	var own := {}
	for row: Dictionary in rows: own[row.id] = ids.get(row.id,"") if ids.has(row.id) else fresh_id()
	return rows.map(func(row: Dictionary) -> Dictionary:
		var out := row.duplicate(true)
		out.id = own[row.id]
		out.parent = own.get(row.parent,"")
		for key: String in ["ties","hung","zones"]: out[key] = row[key].map(func(id: String) -> String: return names.get(id,id))
		if out.has("crew"): out.crew = row.crew.map(func(id: int) -> int: return names.get("crew:%d" % id,id))
		for knob: Dictionary in out.get("knobs",[]):
			knob.ids = knob.ids.map(func(id: String) -> String: return "crew:%d" % names[id] if knob.part == "crew" and names.has(id) else str(names.get(id,id)))
			if knob.has("with"): knob.with = names.get(knob.with,knob.with)
		return out)


## Where a new piece goes so that it stands as the old one did: by a socket both have, else on the
## same foot, middle over middle.
static func instead(old: Dictionary, new: Dictionary, corner: Vector2i) -> Vector2i:
	for a: Dictionary in old.sockets:
		for b: Dictionary in new.sockets:
			if a.has("join") or b.has("join") or a.facing != b.facing or a.kind != b.kind or a.get("family","") != b.get("family",""): continue
			return corner+Vector2i(a.at[0]-b.at[0],a.at[1]-b.at[1])
	return corner+Vector2i((int(old.size[0])-int(new.size[0]))/2,int(old.size[1])-int(new.size[1]))


## Which of the new parts are the old ones, when a piece is made again in its place: the same
## title, size and spot. They keep their names, and so do their ties. `ids`, `names`: what the new
## piece calls a part -> what the map calls it. `gone`, `added`, `kept`: for telling.
static func matching(now: Array, rows: Array, lifted: Dictionary) -> Dictionary:
	var out := {"ids":{},"names":{},"gone":[],"added":[],"kept":[]}
	var old: Array = rows.filter(func(r: Dictionary) -> bool: return r.id in lifted.get("pieces",[]) and not r.get("recipe",{}).has("under"))
	var free := old.duplicate()
	for row: Dictionary in now:
		var was := {}
		if row.id == "whole": was = find(old,lifted.get("whole",""))
		elif row.has("piece"):
			# A part that a recipe has given a lasting name is that part wherever it stands now.
			for o: Dictionary in free: if o.get("piece","") == row.piece: was = o; break
		else: for o: Dictionary in free:
			if o.title == row.title and o.area == row.area: was = o; break
		if was.is_empty():
			out.added.append(row)
			continue
		free.erase(was)
		out.ids[row.id] = was.id
		if row.id != "whole": out.kept.append(row)
		for key: String in ["ties","hung","zones"]:
			var left: Array = was[key].duplicate()
			for id: String in row[key]:
				if out.names.has(id): continue
				for mine: String in left:
					if mine.get_slice("~",0) == id.get_slice("~",0) and mine not in out.names.values():
						out.names[id] = mine
						left.erase(mine)
						break
	out.gone = free.filter(func(r: Dictionary) -> bool: return r.id != lifted.get("whole",""))
	return out


## How two turnings add up. Mirrored first, then turned, as everywhere.
static func turned_by(was: Dictionary, turns: int, mirror: bool) -> Dictionary:
	return {"turns":posmod(turns-int(was.turns) if mirror else turns+int(was.turns),4),"mirror":bool(was.mirror) != mirror}
