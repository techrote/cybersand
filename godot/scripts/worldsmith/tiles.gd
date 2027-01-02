extends RefCounted

## Families of tiles: what an area of something looks like inside, where it ends, where it is old or
## wet, and what grows out of its edge. Each tile is made of the map's own cells, so what a family
## draws on Play is that stock and behaves as it; there is no picture standing in for it.
##
##   stock   draws material. On Play it can be stood on, broken and burnt as what it is.
##   finish  changes only the look of stock that is there, and only to a look that stock has.
##   behind  draws behind Play only.
##
## A soft family is old, broken or wet in patches with outlines of their own, across its tiles. The
## others are so by the tile, as plates and bricks are.
##
## An area need not be square. Tiles fill it on a grid and are cut by its outline; a rim is laid
## along the outline itself, wherever it runs, by which way that part of it faces.
const Setup = preload("res://scripts/workbench_setup.gd")
const Files = preload("res://scripts/workbench_art_foundry.gd")
const FORMAT := "cybersand-tiles"
const FOLDER := "res://data/assemblies/tiles/"
const OWN := "user://workbench-assemblies/tiles/"
const SUFFIX := ".tiles.json"
const MODES := ["stock","finish","behind"]
const STATES := ["sound","aged","broken","wet"]
const SIDES := ["up","right","down","left"]
const ROLES := ["fill","top","bottom","left","right","top left","top right","bottom left","bottom right","inner top left","inner top right","inner bottom left","inner bottom right","lone"]
const PLANES := ["play","scripted","background","effects"]
const KEYS := ["format","version","looks","title","note","category","tags","mode","tile","stagger","soft","tiles","rim","over"]
const MOST_TILES := 128
const MOST_SIDE := 128
const BYTES := 2*1024*1024
static var _known := {}


# ---- the file ---------------------------------------------------------------------------------

static func problem(f: Variant) -> String:
	if not f is Dictionary or f.get("format") != FORMAT: return "Not a family of tiles."
	if not Setup._integer(f.get("version"),1,2147483647) or int(f.version) > 1: return "Made by a newer Worldsmith."
	if not Setup._keys(f,KEYS+["pieces","table"].filter(func(k: String) -> bool: return f.has(k))): return "Missing or unknown fields."
	if not Setup._integer(f.looks,1,1000000) or int(f.looks) > CyberMaterialFinish.VERSION: return "Needs a newer material catalogue."
	if not f.title is String or f.title.strip_edges().is_empty() or f.title.length() > 48 or not f.note is String or f.note.length() > 400 or not f.category is String or not f.tags is Array: return "Check the title, note and tags."
	if f.mode not in MODES or not f.soft is bool or not Setup._number(f.stagger,0.0,1.0): return "Unknown kind of tiles."
	if not f.tile is Array or f.tile.size() != 2 or not Setup._integer(f.tile[0],4,MOST_SIDE) or not Setup._integer(f.tile[1],4,MOST_SIDE): return "A tile is 4–%d cells a side." % MOST_SIDE
	if not f.tiles is Array or f.tiles.size() > MOST_TILES: return "Use up to %d tiles." % MOST_TILES
	var size := Vector2i(int(f.tile[0]),int(f.tile[1]))
	for t: Variant in f.tiles:
		if not t is Dictionary or not Setup._keys(t,["role","state","weight","mirror","turn","cells"]) or t.role not in ROLES or t.state not in STATES or not Setup._number(t.weight,0.0,100.0) or not t.mirror is bool or not t.turn is bool: return "A tile cannot be read."
		if t.turn and size.x != size.y: return "Only a square tile can be turned."
		var why := _cells(f.mode,t.cells,size)
		if not why.is_empty(): return why
	for key: String in ["rim","over"]:
		var band: Variant = f[key]
		if not band is Dictionary or not Setup._keys(band,["deep","long","plane","strips"]) or not Setup._integer(band.deep,0,64) or not Setup._integer(band.long,4,256) or band.plane not in PLANES or not band.strips is Array or band.strips.size() > 64: return "The edge of this family cannot be read."
		if f.mode == "behind" and band.plane == "play": return "A family that is only behind Play cannot draw on it."
		for s: Variant in band.strips:
			if not s is Dictionary or not Setup._keys(s,["side","state","weight","cells"]) or s.side not in SIDES or s.state not in STATES or not Setup._number(s.weight,0.0,100.0): return "A strip cannot be read."
			if not _rows(s.cells,Vector2i(int(band.long),maxi(1,int(band.deep))),f.mode): return "A strip holds something this build cannot place."
	# Which look each step stands for, by stock. Nothing else is ever touched.
	if (f.mode == "finish") != f.has("table"): return "Only a family that changes looks has a table of them, and it needs one."
	if f.has("table"):
		if not f.table is Dictionary or f.table.is_empty() or f.table.size() > 32: return "The table of looks cannot be read."
		for stock: Variant in f.table:
			if not stock is String or not stock.is_valid_int() or not f.table[stock] is Array or f.table[stock].is_empty() or f.table[stock].size() > 8: return "The table of looks cannot be read."
			for look: Variant in f.table[stock]: if not Setup._integer(look,0,4095) or not CyberMaterialFinish.valid_value(int(stock) | int(look) << 16): return "Stock %s has no such look." % stock
	if f.has("pieces"):
		if not f.pieces is Array or f.pieces.size() > 16: return "Use up to 16 pieces."
		for p: Variant in f.pieces: if not p is Dictionary or not Setup._keys(p,["piece","side","every"]) or not p.piece is String or p.side not in SIDES or not Setup._integer(p.every,16,1024): return "A fitting of this family cannot be read."
	return ""


static func _cells(mode: String, cells: Variant, size: Vector2i) -> String:
	if not cells is Dictionary or cells.is_empty(): return "A tile is empty."
	for id: Variant in cells:
		if id not in PLANES or (mode == "behind" and id == "play"): return "A tile names a layer it may not draw on."
		if not _rows(cells[id],size,mode): return "A tile holds something this build cannot place. Check stock, finish and size."
	return ""


static func _rows(rows: Variant, size: Vector2i, mode: String) -> bool:
	if not rows is Array or rows.size() > 4096: return false
	for r: Variant in rows:
		if not r is Array or r.size() != 5 or not Setup.valid_finish_region(r.slice(0,4),size): return false
		if mode == "finish" and not Setup._integer(r[4],1,8): return false
		if int(r[4]) == 0 and mode != "stock": return false                   # only stock can have a hole through it
	return mode == "finish" or Setup._stamps_valid(rows.filter(func(r: Array) -> bool: return int(r[4]) > 0),size,true)


static func canonical(f: Dictionary) -> Dictionary:
	var out := f.duplicate(true)
	out.version = 1
	out.looks = int(out.looks)
	out.tile = Array(PackedInt32Array(out.tile))
	out.stagger = float(out.stagger)
	for t: Dictionary in out.tiles:
		t.weight = float(t.weight)
		for id: String in t.cells: t.cells[id] = t.cells[id].map(func(r: Array) -> Array: return Array(PackedInt32Array(r)))
	for key: String in ["rim","over"]:
		out[key].deep = int(out[key].deep)
		out[key].long = int(out[key].long)
		for s: Dictionary in out[key].strips:
			s.weight = float(s.weight)
			s.cells = s.cells.map(func(r: Array) -> Array: return Array(PackedInt32Array(r)))
	for p: Dictionary in out.get("pieces",[]): p.every = int(p.every)
	return out


static func decode(text: String) -> Dictionary:
	if text.to_utf8_buffer().size() > BYTES: return {"error":"The family is larger than 2 MiB."}
	var parser := JSON.new()
	if parser.parse(text) != OK: return {"error":"Damaged JSON at line %d." % parser.get_error_line()}
	var why := problem(parser.data)
	return {"error":why} if not why.is_empty() else {"family":canonical(parser.data)}


## Every family there is: {id: {"title","category","mode","note","error"}}. Your own come first.
static func all(again := false) -> Dictionary:
	if not _known.is_empty() and not again: return _known
	_known = {}
	for folder: String in [OWN,FOLDER]:
		if not DirAccess.dir_exists_absolute(folder): continue
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(SUFFIX): continue
			var id := ("own:" if folder == OWN else "")+file.trim_suffix(SUFFIX)
			var got := decode(FileAccess.get_file_as_string(folder+file))
			_known[id] = {"family":got.family} if got.has("family") else {"error":got.error,"title":file}
	return _known


static func family(id: String) -> Dictionary: return all().get(id,{}).get("family",{})
static func title_of(id: String) -> String: return str(family(id).get("title",id))


static func save(f: Dictionary) -> Dictionary:
	var why := problem(f)
	if not why.is_empty(): return {"error":why}
	var slug := str(f.title).to_lower().strip_edges().validate_filename().replace(" ","-").left(48)
	if slug.is_empty(): return {"error":"Use letters or digits in the title."}
	if DirAccess.make_dir_recursive_absolute(OWN) != OK: return {"error":"The folder for tiles cannot be made."}
	var done: Dictionary = preload("res://scripts/worldsmith/library.gd").Files.write_text(OWN+slug+SUFFIX,JSON.stringify(canonical(f)),BYTES)
	if not done.ok: return {"error":done.error}
	all(true)
	return {"id":"own:"+slug}


## A family out of a part of a map, cut into tiles. Three by three makes corners, edges and a
## middle; anything else makes so many kinds of the same. {"family"} or {"error"}.
static func cut(title: String, asset: Dictionary, tile: Vector2i, mode := "stock") -> Dictionary:
	var size := Vector2i(int(asset.size[0]),int(asset.size[1]))
	var across := size/tile
	if across.x < 1 or across.y < 1: return {"error":"The selection is smaller than one tile."}
	var out := {"format":FORMAT,"version":1,"looks":CyberMaterialFinish.VERSION,"title":title,"note":"Cut from a map.","category":"Yours","tags":["own"],"mode":mode,"tile":[tile.x,tile.y],"stagger":0.0,"soft":false,"tiles":[],
		"rim":{"deep":0,"long":16,"plane":"play" if mode != "behind" else "scripted","strips":[]},"over":{"deep":0,"long":16,"plane":"effects","strips":[]}}
	var nine: bool = across == Vector2i(3,3)
	var names := ["top left","top","top right","left","fill","right","bottom left","bottom","bottom right"]
	var layers := {}
	for id: String in PLANES:
		var rows: Array = asset.play.cells if id == "play" else asset.rear.get(id,{"cells":[]}).cells
		if not rows.is_empty() and not (id == "play" and mode == "behind"): layers[id] = rows
	for y: int in across.y:
		for x: int in across.x:
			var box := Rect2i(Vector2i(x,y)*tile,tile)
			var cells := {}
			for id: String in layers:
				var mine := []
				for r: Array in layers[id]:
					var c := Rect2i(r[0],r[1],r[2],r[3]).intersection(box)
					if c.has_area(): mine.append([c.position.x-box.position.x,c.position.y-box.position.y,c.size.x,c.size.y,r[4]])
				if not mine.is_empty(): cells[id] = mine
			if cells.is_empty() or out.tiles.size() >= MOST_TILES: continue
			out.tiles.append({"role":names[y*3+x] if nine else "fill","state":"sound","weight":1.0,"mirror":false,"turn":false,"cells":cells})
	if not out.tiles.any(func(t: Dictionary) -> bool: return t.role == "fill"): return {"error":"Nothing is drawn in the middle of the selection."}
	var why := problem(out)
	return {"error":why} if not why.is_empty() else {"family":canonical(out)}


# ---- drawing them -----------------------------------------------------------------------------

static func ink(v: int) -> Color: return Color8(v & 255,v >> 8 & 255,v >> 16 & 255,255)
static func sheet(size: Vector2i) -> Image: return Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)


static func stamp(image: Image, rows: Array, at := Vector2i.ZERO) -> void:
	for r: Array in rows: image.fill_rect(Rect2i(at+Vector2i(r[0],r[1]),Vector2i(r[2],r[3])),ink(int(r[4])) if int(r[4]) > 0 else Color8(0,0,0,255))


static func chance(seed_: int, a: int, b: int, c := 0) -> float:
	# The same for the same place, whatever else is drawn. Nothing here counts as it goes.
	var h := (seed_*73856093) ^ (a*19349663) ^ (b*83492791) ^ (c*2654435761)
	h = (h ^ (h >> 15))*2246822519 & 0x7fffffffffffffff
	h = (h ^ (h >> 13))*3266489917 & 0x7fffffffffffffff
	return float((h ^ (h >> 16)) & 0xffffff)/16777216.0


var fam := {}
var cells := {}                     # role -> state -> [[weight, {plane: Image}, mirror, turn], …]
var noise := FastNoiseLite.new()


func _init(f: Dictionary) -> void:
	fam = f
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.1
	var size := Vector2i(int(f.tile[0]),int(f.tile[1]))
	for t: Dictionary in f.tiles:
		if not cells.has(t.role): cells[t.role] = {}
		if not cells[t.role].has(t.state): cells[t.role][t.state] = []
		var pics := {}
		for id: String in t.cells:
			pics[id] = sheet(size)
			stamp(pics[id],t.cells[id])
		cells[t.role][t.state].append([t.weight,pics,t.mirror,t.turn])


## Which state a place is in. Old and wet come in patches, broken only where it is old.
func state_at(x: float, y: float, how: Dictionary, luck: float) -> String:
	var old := float(how.get("age",0.0))
	var damp := float(how.get("wet",0.0))
	noise.seed = int(how.get("seed",1))
	if damp > 0.0 and noise.get_noise_2d(x*0.6+900.0,y*0.9)*0.5+0.5+(luck-0.5)*0.15 < damp: return "wet"
	if old > 0.0:
		var n := noise.get_noise_2d(x,y)*0.5+0.5+(luck-0.5)*0.3
		if n < old*0.45: return "broken"
		if n < old: return "aged"
	return "sound"


func _pick(role: String, state: String, luck: float) -> Array:
	var by: Dictionary = cells.get(role,{})
	if by.is_empty(): return []
	var all_: Array = by.get(state,by.get("aged" if state == "broken" else "sound",by.values()[0]))
	var sum := 0.0
	for t: Array in all_: sum += t[0]
	var at := luck*sum
	for t: Array in all_:
		at -= t[0]
		if at <= 0.0: return t
	return all_[-1]


## Fills `area` on a grid: {plane: Image}, not yet cut by any outline. how: {seed, age, wet, at (where
## the grid begins), gap, role_of (grid cell -> role), skip (grid cell -> bool), seed_of (place -> seed)}.
func fill(area: Rect2i, how: Dictionary) -> Dictionary:
	if not cells.has("fill"): return {}
	if not fam.soft or (float(how.get("age",0.0)) <= 0.0 and float(how.get("wet",0.0)) <= 0.0): return _grid(area,how,"")
	# The whole area once in every state it has, each cut to its own patches.
	var out := _grid(area,how,"sound")
	var patches := _patches(area,how)
	for state: String in patches:
		if not cells.fill.has(state): continue
		var got := _grid(area,how,state)
		for id: String in PLANES:
			if not got.has(id) and not out.has(id): continue
			if not out.has(id): out[id] = sheet(area.size)
			out[id].blit_rect_mask(got.get(id,sheet(area.size)),patches[state],Rect2i(Vector2i.ZERO,area.size),Vector2i.ZERO)
	return out


# Where it is in which state, as cut-outs, two cells to a step.
func _patches(area: Rect2i, how: Dictionary) -> Dictionary:
	var half := (area.size+Vector2i.ONE)/2
	var raws := {}
	var names := STATES.slice(1).filter(func(s: String) -> bool: return cells.fill.has(s))
	for s: String in names:
		raws[s] = PackedInt32Array()
		raws[s].resize(half.x*half.y)
	var scale := 1.0/maxf(8.0,float(how.get("patch",26.0)))
	var from: Vector2i = how.get("at",Vector2i.ZERO)
	for y: int in half.y:
		for x: int in half.x:
			var p := Vector2(area.position-from+Vector2i(x*2,y*2))*scale*10.0
			var s := state_at(p.x/2.3,p.y/2.3,how,0.5+noise.get_noise_2d(p.x*1.1+300.0,p.y*1.1)*0.4)
			if raws.has(s): raws[s][y*half.x+x] = -1
	var out := {}
	for s: String in names:
		if raws[s].find(-1) < 0: continue
		var pic := Image.create_from_data(half.x,half.y,false,Image.FORMAT_RGBA8,raws[s].to_byte_array())
		pic.resize(half.x*2,half.y*2,Image.INTERPOLATE_NEAREST)
		out[s] = pic.get_region(Rect2i(Vector2i.ZERO,area.size))
	return out


# `only`: every tile in this one state; "" when each has its own.
func _grid(area: Rect2i, how: Dictionary, only: String) -> Dictionary:
	var out := {}
	var tile := Vector2i(int(fam.tile[0]),int(fam.tile[1]))
	var step := tile+Vector2i.ONE*int(how.get("gap",0))
	var from: Vector2i = how.get("at",Vector2i.ZERO)
	var low := Vector2i((Vector2(area.position-from)/Vector2(step)).floor())-Vector2i.ONE
	var high := Vector2i((Vector2(area.end-from)/Vector2(step)).ceil())+Vector2i.ONE
	if int(how.get("dip",0)) != 0: low.y -= 1
	var role_of: Callable = how.get("role_of",Callable())
	var skip: Callable = how.get("skip",Callable())
	var whole := Rect2i(Vector2i.ZERO,tile)
	for gy: int in range(low.y,high.y):
		var shift := roundi(float(fam.stagger)*step.x) if posmod(gy,2) == 1 else 0
		var dip := int(how.get("dip",0))
		for gx: int in range(low.x,high.x):
			var corner := from+Vector2i(gx*step.x+shift,gy*step.y+posmod(gx*dip,step.y))
			if not Rect2i(corner,tile).intersects(area) or (not skip.is_null() and skip.call(Vector2i(gx,gy),corner)): continue
			var seed_: int = how.seed if not how.has("seed_of") else how.seed_of.call(corner+tile/2)
			var role: String = "fill" if role_of.is_null() else role_of.call(Vector2i(gx,gy))
			if role.is_empty(): continue
			var got := _pick(role,only if not only.is_empty() else state_at(gx*2.3,gy*2.3,how,chance(seed_,gx,gy,5)),chance(seed_,gx,gy))
			if got.is_empty(): got = _pick("fill","sound",chance(seed_,gx,gy))
			var flip: bool = got[2] and chance(seed_,gx,gy,1) < 0.5
			var turn: int = int(chance(seed_,gx,gy,2)*4.0) if got[3] else 0
			for id: String in got[1]:
				if not out.has(id): out[id] = sheet(area.size)
				var pic: Image = got[1][id]
				if flip or turn > 0:
					pic = pic.duplicate()
					if flip: pic.flip_x()
					for i: int in turn: pic.rotate_90(CLOCKWISE)
				out[id].blit_rect_mask(pic,pic,whole,corner-area.position)
	return out


## The strips of an edge, as pictures: {side: {state: [[weight, Image], …]}}.
func strips(key: String) -> Dictionary:
	var band: Dictionary = fam[key]
	var out := {}
	for s: Dictionary in band.strips:
		if not out.has(s.side): out[s.side] = {}
		if not out[s.side].has(s.state): out[s.side][s.state] = []
		var pic := sheet(Vector2i(int(band.long),int(band.deep)))
		stamp(pic,s.cells)
		out[s.side][s.state].append([s.weight,pic])
	return out


## What a family looks like repeated, for looking at seams: `n` tiles each way, in drawn colours.
func picture(n := Vector2i(4,3), how := {}) -> Image:
	var tile := Vector2i(int(fam.tile[0]),int(fam.tile[1]))
	var got := fill(Rect2i(Vector2i.ZERO,tile*n),{"seed":1}.merged(how,true))
	var out := Image.create_empty(tile.x*n.x,tile.y*n.y,false,Image.FORMAT_RGBA8)
	out.fill(Color("0b141c"))
	var inks := {}
	for id: String in ["background","scripted","play","effects"]:
		if not got.has(id): continue
		var raw: PackedInt32Array = got[id].get_data().to_int32_array()
		for i: int in raw.size():
			var v := raw[i]
			if v == 0: continue
			if not inks.has(v): inks[v] = preload("res://scripts/worldsmith/assembly.gd").ink(v & 0xffffff)
			out.set_pixel(i%out.get_width(),i/out.get_width(),inks[v].darkened({"background":0.6,"scripted":0.35}.get(id,0.0)))
	return out
