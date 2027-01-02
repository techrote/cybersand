extends RefCounted

## A construction made to measure: a few numbers with names an author cares about, and the parts
## that follow from them. A part is a stroke, a network, an area, a mechanism or a piece from the
## shelf. What a part takes from the numbers is written down as sums: so many times this, plus that,
## rounded, and no less than so much. Nothing written in a kit is ever run.
##
## When a number changes, the parts that depend on it are made again and the others are the ones
## that were there, by name and by cell. A copy may have numbers of its own; where it has none it
## follows the kit.
##
## recipe: {"kind":"kit","version":1,"controls":[{"id","label","unit","least","most","step","value","from"?}],
##   "values":{id: its own number}, "parts":[{"id","title","make"|"piece"|"asset","at":[x,y],"bind":{path: sum},"when"?}]}
## A sum: {"plus":n,"of":[[id, times], …],"round"?,"least"?,"most"?}.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")
const Brush = preload("res://scripts/worldsmith/brush.gd")
const Net = preload("res://scripts/worldsmith/net.gd")
const Regions = preload("res://scripts/worldsmith/regions.gd")
const Mechanisms = preload("res://scripts/worldsmith/mechanisms.gd")
const Tiles = preload("res://scripts/worldsmith/tiles.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const MOST_CONTROLS := 16
const MOST_PARTS := 40
const ROOM := Vector2i(1792,1536)   # the sheet a kit is made on, its own 0, 0 in the middle
const MIDDLE := Vector2i(896,1024)
const MAKES := ["brush","net","region","mechanism"]
static var _made := {}               # parts made lately, by all that went into them
static var fresh_parts := 0          # how many the last kit had to make, for telling and for tests


# ---- the document -----------------------------------------------------------------------------

static func problem(r: Variant) -> String:
	if not r is Dictionary or r.get("kind") != "kit" or int(r.get("version",0)) != 1: return "This kit was made by another build."
	if not r.get("controls") is Array or r.controls.size() > MOST_CONTROLS: return "A kit has up to %d numbers." % MOST_CONTROLS
	var ids := {}
	for c: Variant in r.controls:
		if not c is Dictionary or not c.get("id") is String or ids.has(c.id) or c.id.is_empty() or c.id.length() > 24 or not c.get("label") is String or c.label.is_empty() or c.label.length() > 32: return "A number of this kit cannot be read."
		if not Setup._number(c.get("least"),-100000.0,100000.0) or not Setup._number(c.get("most"),-100000.0,100000.0) or float(c.least) >= float(c.most) or not Setup._number(c.get("step"),0.001,10000.0) or not Setup._number(c.get("value"),c.least,c.most): return "“%s” has no range." % c.label
		if c.has("from"):
			var why := _sum(c["from"],ids)
			if not why.is_empty(): return "“%s” %s" % [c.label,why]
		ids[c.id] = true
	if not r.get("values") is Dictionary: return "This kit has unreadable numbers."
	for id: Variant in r.values: if not Setup._number(r.values[id],-100000.0,100000.0): return "This kit has unreadable numbers."
	if not r.get("parts") is Array or r.parts.is_empty() or r.parts.size() > MOST_PARTS: return "A kit has 1 to %d parts." % MOST_PARTS
	var parts := {}
	for p: Variant in r.parts:
		if not p is Dictionary or not p.get("id") is String or parts.has(p.id) or not p.get("title") is String or not p.get("at") is Array or p.at.size() != 2 or not p.get("bind") is Dictionary: return "A part of this kit cannot be read."
		parts[p.id] = true
		var ways := ["make","piece","asset"].filter(func(k: String) -> bool: return p.has(k))
		if ways.size() != 1: return "Part “%s” is made of nothing, or of two things." % p.title
		if p.has("make") and (not p.make is Dictionary or p.make.get("kind") not in MAKES): return "Part “%s” is made in a way this build does not know." % p.title
		if p.has("asset"):
			var why := Assembly.problem(p.asset)
			if not why.is_empty(): return "Part “%s”: %s" % [p.title,why]
		for path: Variant in p.bind:
			if not path is String or not _path_ok(path,p): return "Part “%s” has no “%s”." % [p.title,path]
			var why := _sum(p.bind[path],ids)
			if not why.is_empty(): return "“%s” of “%s” %s" % [path,p.title,why]
		if p.has("when"):
			var why := _sum(p.when,ids)
			if not why.is_empty(): return "Part “%s” %s" % [p.title,why]
	return ""


static func _sum(s: Variant, ids: Dictionary) -> String:
	if not s is Dictionary or not Setup._number(s.get("plus",0.0),-100000.0,100000.0) or not s.get("of") is Array or s.of.size() > 8: return "cannot be worked out."
	for t: Variant in s.of:
		if not t is Array or t.size() != 2 or not Setup._number(t[1],-1000.0,1000.0): return "cannot be worked out."
		if not ids.has(t[0]): return "goes by a number that is not there, or comes after it."
	for key: String in ["round","least","most"]: if s.has(key) and not Setup._number(s[key],-100000.0,100000.0): return "cannot be worked out."
	return ""


# A place in a part: at.0, or something its recipe has.
static func _path_ok(path: String, part: Dictionary) -> bool:
	if path in ["at.0","at.1","modules"]: return path != "modules" or not part.has("make")
	if path in ["outline.w","outline.h"]: return part.get("make",{}).get("kind","") == "region"
	return part.has("make") and reach(part.make,path) != null


static func reach(from: Variant, path: String) -> Variant:
	for key: String in path.split("."):
		if from is Dictionary:
			if not from.has(key): return null
			from = from[key]
		elif from is Array:
			if not key.is_valid_int() or int(key) < 0 or int(key) >= from.size(): return null
			from = from[int(key)]
		else: return null
	return from if from is int or from is float else null


static func put(into: Variant, path: String, value: float) -> void:
	var keys := path.split(".")
	for i: int in keys.size()-1: into = into[keys[i]] if into is Dictionary else into[int(keys[i])]
	var last := keys[-1]
	var was: Variant = into[last] if into is Dictionary else into[int(last)]
	# A count stays a count.
	var v: Variant = roundi(value) if was is int else value
	if into is Dictionary: into[last] = v
	else: into[int(last)] = v


## The numbers as they count now: a copy's own, else what follows from others, else the kit's.
static func numbers(r: Dictionary) -> Dictionary:
	var out := {}
	for c: Dictionary in r.controls:
		var v: float = float(r.values[c.id]) if r.values.has(c.id) else worth(c["from"],out) if c.has("from") else float(c.value)
		out[c.id] = clampf(v,float(c.least),float(c.most))
	return out


static func worth(s: Dictionary, now: Dictionary) -> float:
	var out := float(s.get("plus",0.0))
	for t: Array in s.of: out += float(now.get(t[0],0.0))*float(t[1])
	if float(s.get("round",0.0)) > 0.0: out = snappedf(out,float(s.round))
	if s.has("least"): out = maxf(out,float(s.least))
	if s.has("most"): out = minf(out,float(s.most))
	return out


## Which parts go by a number, straight or by way of another number.
static func depends(r: Dictionary, id: String) -> Array:
	var touched := {id:true}
	for c: Dictionary in r.controls: if c.has("from") and not r.values.has(c.id) and c["from"].of.any(func(t: Array) -> bool: return touched.has(t[0])): touched[c.id] = true
	var goes := func(s: Dictionary) -> bool: return s.of.any(func(t: Array) -> bool: return touched.has(t[0]))
	return r.parts.filter(func(p: Dictionary) -> bool: return p.bind.values().any(goes) or (p.has("when") and goes.call(p.when))).map(func(p: Dictionary) -> String: return p.id)


# ---- making it --------------------------------------------------------------------------------

## {"asset","at"} or {"error"}. `pieces`: name on the shelf -> {"asset"} or {"error"}.
static func make(r: Dictionary, title: String, pieces: Callable) -> Dictionary:
	var why := problem(r)
	if not why.is_empty(): return {"error":why}
	# The same numbers whether they came from a hand or from a file.
	r = Groups.plain(r)
	var now := numbers(r)
	var sheets := {}
	for id: String in Brush.PLANES: sheets[id] = Image.create_empty(ROOM.x,ROOM.y,false,Image.FORMAT_RGB8)
	var all := []
	var ground := ""
	fresh_parts = 0
	for p: Dictionary in r.parts:
		if p.has("when") and worth(p.when,now) <= 0.0: continue
		var at := Vector2i(roundi(worth(p.bind["at.0"],now)) if p.bind.has("at.0") else int(p.at[0]),roundi(worth(p.bind["at.1"],now)) if p.bind.has("at.1") else int(p.at[1]))
		var told := {}
		for path: String in p.bind: if path not in ["at.0","at.1"]: told[path] = worth(p.bind[path],now)
		# A stroke and an area read what is there. The others are the same wherever they stand.
		var reads: bool = p.has("make") and p.make.kind in ["brush","region"]
		var key := hash([p.get("make",p.get("piece",hash(p.get("asset",{})))),told,at if reads else Vector2i.ZERO,ground if reads else ""])
		var got: Dictionary = _made.get(key,{})
		if got.is_empty():
			fresh_parts += 1
			got = _part(p,at,told,sheets,pieces)
			if got.has("error"):
				# Dressing that finds nothing to hold on to is simply not there, with these numbers.
				if p.has("make") and p.make.kind == "brush" and Brush.KINDS.get(p.make.brush,["","",""])[2] == "dress" and "hold on to" in got.error: continue
				return {"error":"%s: %s" % [p.title,got.error]}
			if _made.size() > 160: _made.clear()
			_made[key] = got
		var place: Vector2i = got.at if reads else got.at+at+MIDDLE
		all.append({"id":p.id,"title":p.title,"asset":got.asset,"at":place})
		if not Rect2i(Vector2i.ZERO,ROOM).encloses(Rect2i(place,Assembly.size_of(got.asset))): return {"error":"%s would reach further than a kit may." % p.title}
		for id: String in Brush.PLANES:
			var layer := Hands.layer(got.asset,id)
			for b: Array in layer.carve: sheets[id].fill_rect(Rect2i(place+Vector2i(b[0],b[1]),Vector2i(b[2],b[3])),Color8(0,0,0))
			for b: Array in layer.cells: sheets[id].fill_rect(Rect2i(place+Vector2i(b[0],b[1]),Vector2i(b[2],b[3])),Color8(int(b[4]) & 255,int(b[4]) >> 8 & 255,int(b[4]) >> 16 & 255))
		# What grows on things looks at Play and at what is right behind it, not at far leaves.
		if not got.asset.play.cells.is_empty() or not got.asset.play.carve.is_empty() or got.asset.rear.has("scripted"): ground = str(hash([ground,key,place]))
	if all.is_empty(): return {"error":"With these numbers nothing is left of it."}
	var out := together(title,all,"kit")
	if out.has("error"): return out
	out.asset.recipe = r.duplicate(true)
	out.asset.category = "Kits"
	out.asset.tags = ["kit","made to measure"]
	if r.has("note"): out.asset.note = str(r.note).left(400)
	Hands.lay(out.asset)
	why = Assembly.problem(out.asset)
	return {"error":why} if not why.is_empty() else {"asset":Assembly.canonical(out.asset),"at":out.at-MIDDLE}


static func _part(p: Dictionary, at: Vector2i, told: Dictionary, sheets: Dictionary, pieces: Callable) -> Dictionary:
	if not p.has("make"):
		var got: Dictionary = {"asset":p.asset} if p.has("asset") else pieces.call(p.piece)
		if got.has("error"): return got
		if told.has("modules"):
			var most := int(got.asset.get("fit",{}).get("most",1))
			got = Assembly.modules(got.asset,clampi(roundi(told.modules),1,most))
			if got.has("error"): return got
		return {"asset":got.asset,"at":Vector2i.ZERO}
	var r: Dictionary = p.make.duplicate(true)
	for path: String in told: if not path.begins_with("outline."): put(r,path,told[path])
	var here := at+MIDDLE
	match r.kind:
		"mechanism":
			var made := Mechanisms.make(r)
			return made if made.has("error") else {"asset":made.asset,"at":Vector2i.ZERO}
		"net":
			var made := Net.make(r)
			return made if made.has("error") else {"asset":made.asset,"at":made.at}
		"brush":
			for q: Array in r.path:
				q[0] += here.x
				q[1] += here.y
			for q: Array in r.get("avoid",[]):
				q[0] += here.x
				q[1] += here.y
			var made := Brush.make(r,func(id: String) -> Image: return sheets[id],func(_id: String) -> Array: return [])
			return made if made.has("error") else {"asset":made.asset,"at":made.at}
		"region":
			var wide := roundi(told.get("outline.w",float(r.area[0])))
			var high := roundi(told.get("outline.h",float(r.area[1])))
			if r.has("outline"):
				var size := Vector2i(clampi(wide,4,1200),clampi(high,4,1200))
				r.area = [size.x,size.y]
				r.mask = Groups.pack(shape(str(r.outline),size))
				r.erase("outline")
			var made := Regions.make(r,here-Vector2i(int(r.area[0])/2,int(r.area[1])),func(id: String) -> Image: return sheets[id],func(_id: String) -> Array: return [],pieces)
			return made if made.has("error") else {"asset":made.asset,"at":made.at}
	return {"error":"This build cannot make it."}


const OUTLINES := ["box","oval","trunk","mound"]

## An outline that goes by its size: {box, oval, trunk, mound}, one byte a cell.
static func shape(name_: String, size: Vector2i) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size.x*size.y)
	for y: int in size.y:
		var t := (y+0.5)/size.y
		var half := 1.0
		match name_:
			"oval": half = sqrt(maxf(0.0,1.0-pow(t*2.0-1.0,2.0)))
			"mound": half = sqrt(maxf(0.0,1.0-pow(1.0-t,2.0)))
			"trunk": half = 0.62+0.38*pow(maxf(0.0,(t-0.72)/0.28),2.0)+0.12*pow(maxf(0.0,(0.16-t)/0.16),2.0)+0.03*sin(t*9.0)
		var a := clampi(roundi(size.x*(0.5-half*0.5)),0,size.x)
		var b := clampi(roundi(size.x*(0.5+half*0.5)),0,size.x)
		for x: int in range(a,b): out[y*size.x+x] = 1
	return out


## Several pieces as one, where a later one may lie over an earlier. Each keeps the cells that are
## still its own. `parts`: [{"id","title","asset","at"}]. {"asset","at"} or {"error"}.
static func together(title: String, parts: Array, prefix: String) -> Dictionary:
	var area := Rect2i(parts[0].at,Assembly.size_of(parts[0].asset))
	for p: Dictionary in parts: area = area.merge(Rect2i(p.at,Assembly.size_of(p.asset)))
	var over := {}
	for id: String in Brush.PLANES: over[id] = Tiles.sheet(area.size)
	var ready := []
	for i: int in range(parts.size()-1,-1,-1):
		var asset: Dictionary = parts[i].asset
		var at: Vector2i = parts[i].at-area.position
		var size := Assembly.size_of(asset)
		var whole := Rect2i(Vector2i.ZERO,size)
		var cut: Dictionary = asset
		for id: String in Brush.PLANES:
			var layer := Hands.layer(asset,id)
			if layer.cells.is_empty() and layer.carve.is_empty(): continue
			var pic := Tiles.sheet(size)
			for b: Array in layer.carve: pic.fill_rect(Assembly.rect(b),Color8(0,0,0,255))
			Tiles.stamp(pic,layer.cells)
			var lid: Image = over[id].get_region(Rect2i(at,size))
			if not lid.is_invisible():
				var left := pic.duplicate() as Image
				left.blit_rect_mask(Tiles.sheet(size),lid,whole,Vector2i.ZERO)
				if left.get_data() != pic.get_data():
					if is_same(cut,asset): cut = asset.duplicate(true)
					var got := Regions.boxes(left)
					if id == "play": cut.play = got
					elif got.cells.is_empty(): cut.rear.erase(id)
					else: cut.rear[id].merge({"cells":got.cells,"carve":got.carve},true)
					_trim(cut,id,left)
			over[id].blit_rect_mask(pic,pic,whole,at)
		if Assembly.owners(cut).is_empty(): continue
		ready.push_front({"asset":cut,"at":at,"id":parts[i].id,"title":parts[i].title})
	var made := Assembly.compose(title,ready)
	if made.has("error"): return made
	for g: Dictionary in made.asset.groups:
		if g.id.begins_with("part") and not "/" in g.id and g.parent.is_empty():
			var n := int(g.id.trim_prefix("part"))
			g["piece"] = "%s/%s" % [prefix,ready[n].id]
			g.title = ready[n].title
			g.erase("recipe")
			g.erase("link")
	return {"asset":made.asset,"at":area.position}


# The parts inside a part that was partly covered: theirs are the cells that are left.
static func _trim(asset: Dictionary, layer: String, left: Image) -> void:
	var raw := left.get_data().to_int32_array()
	var w := left.get_width()
	for g: Dictionary in asset.get("groups",[]):
		if not g.masks.has(layer): continue
		var box := Groups.rect(g)
		var mask := Groups.mask(g,layer)
		var any := false
		for i: int in mask.size():
			if mask[i] == 0: continue
			if raw[(box.position.y+i/box.size.x)*w+box.position.x+i%box.size.x] == 0: mask[i] = 0
			else: any = true
		if any: g.masks[layer] = Groups.pack(mask)
		else: g.masks.erase(layer)


# ---- by an author -----------------------------------------------------------------------------

## Every number a part has that a control could set: [[path, what it is now], …].
static func settable(part: Dictionary) -> Array:
	var out := [["at.0",float(part.at[0])],["at.1",float(part.at[1])]]
	if not part.has("make"): return out
	var r: Dictionary = part.make
	match r.kind:
		"brush":
			for key: String in r.params: out.append(["params."+key,float(r.params[key])])
			out.append_array([["path.%d.0" % (r.path.size()-1),float(r.path[-1][0])],["path.%d.1" % (r.path.size()-1),float(r.path[-1][1])],["seed",float(r.seed)]])
		"mechanism": for key: String in r.params: out.append(["params."+key,float(r.params[key])])
		"net":
			out.append_array([["bore",float(r.bore)],["wall",float(r.wall)],["hold",float(r.hold)]])
			for id: String in r.nodes: for key: String in ["w","h","fill","rate"]: if r.nodes[id].has(key): out.append(["nodes.%s.%s" % [id,key],float(r.nodes[id][key])])
		"region":
			for i: int in r.rules.size(): for key: String in Regions.RULES[r.rules[i]["do"]][2]: out.append(["rules.%d.%s" % [i,key],float(r.rules[i][key])])
	return out


## In words: what of which part.
static func path_name(part: Dictionary, path: String) -> String:
	var keys := path.split(".")
	match keys[0]:
		"at": return "where it stands, %s" % ("across" if keys[1] == "0" else "down")
		"path": return "where it ends, %s" % ("across" if keys[2] == "0" else "down")
		"params":
			if part.make.kind == "brush": for row: Array in Brush.params(part.make.brush): if row[0] == keys[1]: return str(row[1]).to_lower()
			if part.make.kind == "mechanism": for row: Array in Mechanisms.KINDS[part.make.mechanism][2]: if row[0] == keys[1]: return str(row[1]).to_lower()
		"rules": return "%s, %s" % [Regions.RULES[part.make.rules[int(keys[1])]["do"]][0].to_lower(),Regions.RULES[part.make.rules[int(keys[1])]["do"]][2][keys[2]][0].to_lower()]
		"nodes": return "tank %s, %s" % [keys[1].trim_prefix("n"),{"w":"width","h":"depth","fill":"how full","rate":"rate"}[keys[2]]]
	return " ".join(keys)


## With one more number, that sets one thing of one part. It starts as that thing is now.
static func with_control(r: Dictionary, label: String, part_id: String, path: String, least: float, most: float) -> Dictionary:
	var out := r.duplicate(true)
	for p: Dictionary in out.parts:
		if p.id != part_id: continue
		var now := 0.0
		for row: Array in settable(p): if row[0] == path: now = row[1]
		var n := 1
		while out.controls.any(func(c: Dictionary) -> bool: return c.id == "c%d" % n): n += 1
		out.controls.append({"id":"c%d" % n,"label":label,"unit":"","least":minf(least,now),"most":maxf(most,now),"step":1.0 if absf(most-least) > 4.0 else 0.05,"value":now})
		p.bind[path] = {"plus":0.0,"of":[["c%d" % n,1.0]]}
		var why := problem(out)
		return {"error":why} if not why.is_empty() else {"recipe":out}
	return {"error":"There is no such part."}


static func without_control(r: Dictionary, id: String) -> Dictionary:
	var out := r.duplicate(true)
	var now := numbers(r)
	# What went by it stays as it is now.
	for p: Dictionary in out.parts:
		for path: String in p.bind.keys():
			if not p.bind[path].of.any(func(t: Array) -> bool: return t[0] == id): continue
			var v := worth(p.bind[path],now)
			p.bind.erase(path)
			if path == "at.0": p.at[0] = roundi(v)
			elif path == "at.1": p.at[1] = roundi(v)
			elif p.has("make") and not path.begins_with("outline."): put(p.make,path,v)
		if p.has("when") and p.when.of.any(func(t: Array) -> bool: return t[0] == id): p.erase("when")
	for c: Dictionary in out.controls: if c.has("from") and c["from"].of.any(func(t: Array) -> bool: return t[0] == id): c.erase("from")
	out.controls = out.controls.filter(func(c: Dictionary) -> bool: return c.id != id)
	out.values.erase(id)
	return out
