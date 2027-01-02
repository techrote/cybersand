extends RefCounted

## An area of a map made by rules: what it is made of, where it is open, what runs along its
## surfaces, what stands on them, what lies behind. The rules are worked in order, and each sees
## what the ones before it have left. They are the same tiles, brushes and pieces an author uses by
## hand, and what comes out is one ordinary piece with a part for every rule and every thing in it.
##
## Nothing is counted off one after another. What stands at a place is decided by that place, so a
## rule that changes changes its own, and taking one thing away moves no other.
##
## recipe: {"kind":"region","version":1,"seed","area":[w,h],"mask","open","ways":[{"points","width"}],
##   "focus":[[x,y,r]],"stirs":[[x,y,r,seed]],"rules":[…],"over":{key: {"off"|"by"|"seed"}},"from"}
## A rule: {"id","do","on","seed","where":{…},…}. See RULES for what each kind takes.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Hands = preload("res://scripts/worldsmith/hands.gd")
const Tiles = preload("res://scripts/worldsmith/tiles.gd")
const Brush = preload("res://scripts/worldsmith/brush.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const LIQUIDS: Array[int] = preload("res://scripts/transport_profiles.gd").LIQUIDS
const PLANES := ["play","scripted","background","effects"]
const FAR := {"background":0.45,"effects":0.05,"scripted":0.0}
const MOST_RULES := 24
const MOST_AREA := 786432
const MOST_ITEMS := 160
const MOST_ROWS := 64               # things that get a row of their own; the rest belong to their rule
const ROOM := 88
const SIDES := ["up","right","down","left"]
const OUT := {"up":Vector2i.UP,"right":Vector2i.RIGHT,"down":Vector2i.DOWN,"left":Vector2i.LEFT}
const MODES := ["along","out","across"]
const ONTO := ["all","open","solid"]
## kind: [name, what it does, {number: [label, least, most, step, start]}]
const RULES := {
	"tiles":["Fill with tiles","A family of tiles inside the outline, with its rim along every edge.",{"age":["Old",0.0,1.0,0.05,0.0],"wet":["Wet",0.0,1.0,0.05,0.0],"patch":["Patches",8.0,90.0,2.0,30.0],"gap":["Gap",0.0,24.0,1.0,0.0],"dip":["Dip",-24.0,24.0,1.0,0.0],"rim":["Edge",0.0,1.0,1.0,1.0]}],
	"open":["Hollow out","Chambers and the ways between them. What the author drew as a way stays one.",{"space":["Apart",40.0,320.0,4.0,130.0],"density":["How many",0.0,1.0,0.05,0.7],"size":["Chambers",8.0,160.0,2.0,52.0],"flat":["Flattened",0.3,1.0,0.05,0.65],"way":["Ways",0.0,80.0,2.0,24.0],"join":["Joined up",0.0,1.0,0.05,0.8],"rough":["Uneven",0.0,1.0,0.05,0.5]}],
	"strokes":["Strokes on surfaces","A brush, begun on the surfaces there are: along them, out of them, or across to the next.",{"space":["Apart",16.0,320.0,4.0,90.0],"density":["How many",0.0,1.0,0.05,0.6],"long":["Length",12.0,420.0,4.0,110.0],"vary":["Variation",0.0,1.0,0.05,0.4],"lean":["Leans",-60.0,60.0,2.0,0.0]}],
	"pieces":["Things on surfaces","Pieces from the shelf, each set on a surface it is made for.",{"space":["Apart",12.0,320.0,4.0,80.0],"density":["How many",0.0,1.0,0.05,0.5],"most":["At most",1.0,60.0,1.0,16.0]}]}

static var _families := {}
static var _kept := {}               # the state before a rule, by what led to it; the last few
const MOST_KEPT := 12
const KEPT_BYTES := 201326592        # and never more than this together
static var took := {}               # ms by rule of the last area made, for measuring

var recipe := {}
var box := Rect2i()                 # the part of the map that is worked on
var size := Vector2i.ZERO
var from := Vector2i.ZERO           # the outline's corner, in the box
var inside := PackedByteArray()     # the outline, one byte a cell of the box
var view := {}                      # plane -> Image as it is by now
var drawn := {}                     # plane -> Image of what the region itself has drawn
var allow := {}                     # plane -> Image: where it may draw
var locked := {}                    # the same, for what nobody may draw over and nothing else
var solid := PackedByteArray()
var deep := PackedFloat32Array()    # how far in from the outline, in quarters
var items: Array = []               # [{"key","rule","asset"?,"at"?,"box","title"}]
var rows: Array = []                # {"key","title","masks"}
var notes := PackedStringArray()
var lamps := 0
var noise := FastNoiseLite.new()
var _edge := {}
var _dirty := Rect2i()               # drawn on since it was last looked at
var _whole: Image                    # the outline as a cut-out
var _ways: Array = []


# ---- the recipe -------------------------------------------------------------------------------

static func fresh(mask: PackedByteArray, area: Vector2i) -> Dictionary:
	return {"kind":"region","version":1,"seed":1,"area":[area.x,area.y],"mask":Groups.pack(mask),"open":"","ways":[],"focus":[],"stirs":[],"rules":[],"over":{},"from":[0,0]}


static func rule(id: String, what: String, more := {}) -> Dictionary:
	var out := {"id":id,"do":what,"on":true,"seed":0,"where":{"part":"all","from":0,"to":0,"axis":"","curve":[]}}
	for key: String in RULES[what][2]: out[key] = RULES[what][2][key][4]
	match what:
		"tiles": out.merge({"family":"porous-rock","plane":"","onto":"all"})
		"strokes": out.merge({"brush":"roots","params":{},"mode":"along","sides":["up"],"plane":"","also":[]})
		"pieces": out.merge({"set":[]})
	out.merge(more,true)
	return out


static func problem(r: Variant) -> String:
	if not r is Dictionary or r.get("kind") != "region" or int(r.get("version",0)) != 1: return "This area was filled by another build."
	if not Setup._integer(r.get("seed"),0,2147483647) or not r.get("area") is Array or r.area.size() != 2 or not Setup._integer(r.area[0],4,4096) or not Setup._integer(r.area[1],4,4096) or int(r.area[0])*int(r.area[1]) > MOST_AREA: return "An area has 4 to 4096 cells a side and up to %d in all." % MOST_AREA
	if not r.get("mask") is String or Groups.unpack(r.mask,int(r.area[0])*int(r.area[1])).size() != int(r.area[0])*int(r.area[1]): return "The outline of this area is damaged."
	if not r.get("rules") is Array or r.rules.size() > MOST_RULES: return "Use up to %d rules." % MOST_RULES
	for key: String in ["ways","focus","stirs"]: if not r.get(key) is Array or r[key].size() > 64: return "This area has unreadable marks."
	for w: Variant in r.ways: if not w is Dictionary or not w.get("points") is Array or w.points.size() < 1 or w.points.size() > 400 or not Setup._number(w.get("width"),2.0,240.0): return "A way of this area cannot be read."
	if not r.get("over") is Dictionary or r.over.size() > 256: return "This area has unreadable changes."
	var seen := {}
	for q: Variant in r.rules:
		if not q is Dictionary or not RULES.has(q.get("do")) or not q.get("id") is String or seen.has(q.id) or not q.get("on") is bool or not Setup._integer(q.get("seed"),0,2147483647) or not q.get("where") is Dictionary: return "A rule of this area cannot be read."
		seen[q.id] = true
		for key: String in RULES[q.do][2]:
			var n: Array = RULES[q.do][2][key]
			if not Setup._number(q.get(key),n[1],n[2]): return "%s: %s is out of range." % [RULES[q.do][0],n[0]]
		match q.do:
			"tiles": if not q.get("family") is String or q.get("plane") not in [""]+PLANES or q.get("onto") not in ONTO: return "A rule names no family of tiles."
			"strokes": if not Brush.KINDS.has(q.get("brush")) or q.get("mode") not in MODES or not q.get("sides") is Array or not q.get("params") is Dictionary: return "A rule names a brush this build does not have."
			"pieces": if not q.get("set") is Array or q.set.size() > 24 or not q.set.all(func(p: Variant) -> bool: return p is Dictionary and p.get("piece") is String and Setup._number(p.get("weight"),0.0,100.0)): return "A rule names no pieces."
	return ""


static func outline(r: Dictionary) -> PackedByteArray: return Groups.unpack(r.mask,int(r.area[0])*int(r.area[1]))


# ---- working it -------------------------------------------------------------------------------

## The area at `at` of a map. `sheets`: layer -> Image of the whole map as it is without this area.
## `locks`: layer -> [Rect2i] nobody may draw over. `pieces`: name -> {"asset"} or {"error"}.
## `edition`: says which map it is. With one, what stood before each rule is kept a while, so that a
## rule that changes is worked again from there and not from the beginning.
## {"asset","at","items","notes"} or {"error"}.
static func make(r: Dictionary, at: Vector2i, sheets: Callable, locks: Callable, pieces: Callable, title := "Filled area", edition := "") -> Dictionary:
	var why := problem(r)
	if not why.is_empty(): return {"error":why}
	if not r.rules.any(func(q: Dictionary) -> bool: return q.on): return {"error":"Add a rule first."}
	return load("res://scripts/worldsmith/regions.gd").new()._make(r,at,sheets,locks,pieces,title,edition)


func _make(r: Dictionary, at: Vector2i, sheets: Callable, locks: Callable, pieces: Callable, title: String, edition: String) -> Dictionary:
	recipe = r
	var whole: Image = sheets.call("play")
	var area := Rect2i(at,Vector2i(int(r.area[0]),int(r.area[1])))
	box = area.grow(ROOM).intersection(Rect2i(Vector2i.ZERO,whole.get_size()))
	if not box.has_area(): return {"error":"The area lies outside the map."}
	size = box.size
	from = at-box.position
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.1
	for id: String in PLANES:
		view[id] = sheets.call(id).get_region(box)
		drawn[id] = Tiles.sheet(size)
	_outline(area)
	_touch(Rect2i(Vector2i.ZERO,size))
	for id: String in PLANES:
		allow[id] = _white()
		for lock: Rect2i in locks.call(id): allow[id].fill_rect(Rect2i(lock.position-box.position,lock.size),Color(0,0,0,0))
	for id: String in PLANES: locked[id] = allow[id].duplicate()
	_keep_ways()
	took = {}
	var todo: Array = r.rules.filter(func(q: Dictionary) -> bool: return q.on)
	var bare := {}
	for key: String in ["seed","area","mask","open","ways","focus","stirs"]: bare[key] = r[key]
	var key_: int = 0 if edition.is_empty() else hash([edition,at,bare,size])
	var keys := []
	for i: int in todo.size():
		# What was taken away, moved or stirred of a rule's own things is part of that rule.
		var own := {}
		for k: String in r.over: if k.begins_with(str(todo[i].id)+"/"): own[k] = r.over[k]
		keys.append(key_)
		key_ = hash([key_,todo[i],own])
	var first := 0
	if not edition.is_empty():
		for i: int in range(todo.size()-1,0,-1): if _kept.has(keys[i]): first = i; break
		if first > 0: _resume(_kept[keys[first]])
	for i: int in range(first,todo.size()):
		var q: Dictionary = todo[i]
		if i > first and not edition.is_empty(): _keep(keys[i])
		var began := Time.get_ticks_usec()
		match q.do:
			"tiles": _tiles(q)
			"open": _hollow(q)
			"strokes": _strokes(q)
			"pieces": _pieces(q,pieces)
		took[q.id] = (Time.get_ticks_usec()-began)/1000
	var began_ := Time.get_ticks_usec()
	var out := _piece(title)
	took["piece"] = (Time.get_ticks_usec()-began_)/1000
	return out


func _keep(key: int) -> void:
	_look()
	var state := {"view":{},"drawn":{},"solid":solid.duplicate(),"items":items.duplicate(),"rows":rows.duplicate(),"notes":notes.duplicate(),"lamps":lamps}
	for id: String in PLANES:
		state.view[id] = view[id].duplicate()
		state.drawn[id] = drawn[id].duplicate()
	_kept.erase(key)
	_kept[key] = state
	var one := size.x*size.y*29
	while _kept.size() > MOST_KEPT or (_kept.size() > 1 and _kept.size()*one > KEPT_BYTES): _kept.erase(_kept.keys()[0])


func _resume(state: Dictionary) -> void:
	for id: String in PLANES:
		view[id] = state.view[id].duplicate()
		drawn[id] = state.drawn[id].duplicate()
	solid = state.solid.duplicate()
	items = state.items.duplicate()
	rows = state.rows.duplicate()
	notes = state.notes.duplicate()
	lamps = state.lamps
	_dirty = Rect2i()
	_edge = {}


static func forget() -> void: _kept.clear()


func _white() -> Image:
	var out := Tiles.sheet(size)
	out.fill(Color8(1,1,1,255))
	return out


func _outline(area: Rect2i) -> void:
	inside.resize(size.x*size.y)
	var mask := outline(recipe)
	for y: int in area.size.y:
		var to := from.y+y
		if to < 0 or to >= size.y: continue
		for x: int in area.size.x:
			if mask[y*area.size.x+x] and from.x+x >= 0 and from.x+x < size.x: inside[to*size.x+from.x+x] = 1
	# How deep a place is, four cells to a step: twice over the sheet is enough.
	var q := Vector2i(ceili(size.x/4.0),ceili(size.y/4.0))
	deep.resize(q.x*q.y)
	for y: int in q.y: for x: int in q.x: deep[y*q.x+x] = 9999.0 if inside[mini(size.y-1,y*4+2)*size.x+mini(size.x-1,x*4+2)] else 0.0
	for back: bool in [false,true]:
		for n: int in q.x*q.y:
			var i := q.x*q.y-1-n if back else n
			if deep[i] == 0.0: continue
			var x := i%q.x
			var y := i/q.x
			var s := 1 if back else -1
			var best := deep[i]
			for near: Array in [[s,0,4.0],[0,s,4.0],[s,s,5.6],[-s,s,5.6]]:
				var a: int = x+near[0]
				var b: int = y+near[1]
				best = minf(best,(deep[b*q.x+a] if a >= 0 and b >= 0 and a < q.x and b < q.y else 0.0)+near[2])
			deep[i] = best


func depth(c: Vector2i) -> float:
	var w := ceili(size.x/4.0)
	return deep[clampi(c.y/4,0,ceili(size.y/4.0)-1)*w+clampi(c.x/4,0,w-1)]


# What the author keeps open: nothing solid is ever drawn there.
func _keep_ways() -> void:
	var gone := Color(0,0,0,0)
	var open := Groups.unpack(recipe.open,int(recipe.area[0])*int(recipe.area[1])) if not str(recipe.open).is_empty() else PackedByteArray()
	if open.size() == int(recipe.area[0])*int(recipe.area[1]):
		var w := int(recipe.area[0])
		for y: int in int(recipe.area[1]):
			var x := open.find(1,y*w)
			while x >= 0 and x < (y+1)*w:
				var to := x
				while to < (y+1)*w and open[to]: to += 1
				allow.play.fill_rect(Rect2i(from+Vector2i(x-y*w,y),Vector2i(to-x,1)),gone)
				x = open.find(1,to) if to < open.size() else -1
	for w: Dictionary in recipe.ways:
		var line := []
		for p: Array in w.points: line.append(Vector2(p[0],p[1])+Vector2(from))
		_ways.append([line,float(w.width)*0.5])
		for c: Array in _tube(line,float(w.width)*0.5,0.35,int(recipe.seed)): allow.play.fill_rect(Rect2i(c[0],c[1],c[2],1),gone)


# Rows of cells within `half` of a line, with an uneven edge: [x, y, width].
func _tube(line: Array, half: float, rough: float, seed_: int) -> Array:
	var low := Vector2(1e9,1e9)
	var high := Vector2(-1e9,-1e9)
	for p: Vector2 in line:
		low = low.min(p)
		high = high.max(p)
	var room := half*(1.0+rough*0.9)+2.0
	var a := Vector2i((low-Vector2.ONE*room).floor()).clamp(Vector2i.ZERO,size)
	var b := Vector2i((high+Vector2.ONE*room).ceil()).clamp(Vector2i.ZERO,size)
	var out := []
	noise.seed = seed_ & 0x7fffffff
	# Each row is looked at only where the line comes near it.
	for y: int in range(a.y,b.y):
		var spans := []
		for i: int in maxi(1,line.size()-1):
			var p: Vector2 = line[i]
			var q: Vector2 = line[mini(i+1,line.size()-1)]
			var t0 := 0.0
			var t1 := 1.0
			if absf(q.y-p.y) > 0.001:
				t0 = clampf((y-room-p.y)/(q.y-p.y),0.0,1.0)
				t1 = clampf((y+room-p.y)/(q.y-p.y),0.0,1.0)
			elif absf(p.y-y) > room: continue
			if t0 == t1 and absf(p.lerp(q,t0).y-y) > room: continue
			var l := minf(p.lerp(q,t0).x,p.lerp(q,t1).x)-room
			var h := maxf(p.lerp(q,t0).x,p.lerp(q,t1).x)+room
			spans.append([maxi(a.x,floori(l)),mini(b.x,ceili(h)),p,q])
		if spans.is_empty(): continue
		var start := -1
		var x0: int = spans.map(func(s: Array) -> int: return s[0]).min()
		var x1: int = spans.map(func(s: Array) -> int: return s[1]).max()
		for x: int in range(x0,x1+1):
			var is_in := false
			if x < x1:
				var c := Vector2(x+0.5,y+0.5)
				var edge := half*(1.0+(noise.get_noise_2d(x*0.3,y*0.3)*1.5+noise.get_noise_2d(x*1.1+70.0,y*1.1)*0.6)*rough)
				for s: Array in spans:
					if x < s[0] or x >= s[1]: continue
					if Geometry2D.get_closest_point_to_segment(c,s[2],s[3]).distance_squared_to(c) < edge*edge: is_in = true; break
			if is_in and start < 0: start = x
			elif not is_in and start >= 0:
				out.append([start,y,x-start])
				start = -1
	return out


# ---- where ------------------------------------------------------------------------------------

func luck(q: Dictionary, a: int, b: int, c := 0) -> float: return Tiles.chance(seed_at(q,Vector2i(a,b)*16),a,b,c)


## The seed that counts at a place: the area's, the rule's, and any stirring there.
func seed_at(q: Dictionary, p: Vector2i) -> int:
	var out := int(recipe.seed)*7919+int(q.seed)*104729+hash(q.id)%1000003
	for s: Array in recipe.stirs: if Vector2(p-from).distance_squared_to(Vector2(s[0],s[1])) < float(s[2])*float(s[2]): out += int(s[3])*15485863
	return out


## How much a rule applies at a place, 0 to 1.
func weight(q: Dictionary, c: Vector2i) -> float:
	var w: Dictionary = q.where
	var out := 1.0
	if w.get("part","all") != "all":
		var d := depth(c)
		var a := float(w.get("from",0))
		var b := float(w.get("to",0))
		if w.part == "rim": out = 1.0-smoothstep(maxf(0.0,b-maxf(8.0,a)),b,d) if b > 0 else 1.0
		elif w.part == "core": out = smoothstep(a*0.7,a+8.0,d)
	if not str(w.get("axis","")).is_empty() and w.get("curve",[]).size() >= 2:
		var t := float(c.y-from.y)/int(recipe.area[1]) if w.axis == "down" else float(c.x-from.x)/int(recipe.area[0])
		out *= Brush.curve_at(w.curve,clampf(t,0.0,1.0))
	if w.get("near",false) and not recipe.focus.is_empty():
		var best := 0.0
		for f: Array in recipe.focus: best = maxf(best,1.0-Vector2(c-from).distance_to(Vector2(f[0],f[1]))/maxf(1.0,float(f[2])))
		out *= best
	return clampf(out,0.0,1.0)


func even(q: Dictionary) -> bool: return q.where.get("part","all") == "all" and (str(q.where.get("axis","")).is_empty() or q.where.get("curve",[]).size() < 2) and not q.where.get("near",false)


## What is solid by now, read again only where something was drawn since.
func _look() -> void:
	if not _dirty.has_area(): return
	var at := _dirty.intersection(Rect2i(Vector2i.ZERO,size))
	_dirty = Rect2i()
	if solid.size() != size.x*size.y: solid.resize(size.x*size.y)
	var raw: PackedByteArray = view.play.get_region(at).get_data()
	var w := at.size.x
	for y: int in at.size.y:
		var to := (at.position.y+y)*size.x+at.position.x
		var line := raw.slice(y*w*3,(y+1)*w*3)
		if line.count(0) == line.size():
			for x: int in w: solid[to+x] = 0
			continue
		for x: int in w:
			var v := line[x*3] | line[x*3+1] << 8
			solid[to+x] = 1 if v != 0 and v not in LIQUIDS else 0


func _touch(area: Rect2i) -> void:
	_dirty = area if not _dirty.has_area() else _dirty.merge(area)
	_edge = {}


## Where a rule works, as a cut-out. Uneven rules thin out along patches, not by single cells.
## `unit`: by how many cells at once, for what comes in courses or plates.
func cutout(q: Dictionary, onto: String, unit := Vector2i.ONE) -> Image:
	var flat := even(q)
	if flat and onto == "all" and _whole != null: return _whole
	var raw := PackedInt32Array()
	raw.resize(size.x*size.y)
	if onto != "all": _look()
	noise.seed = seed_at(q,Vector2i.ZERO) & 0x7fffffff
	var want := 1 if onto == "solid" else 0
	var any := onto == "all"
	var coarse := unit != Vector2i.ONE
	for y: int in size.y:
		var at := y*size.x
		if inside.find(1,at) >= at+size.x or inside.find(1,at) < 0: continue
		for x: int in size.x:
			var i := at+x
			if inside[i] == 0 or (not any and solid[i] != want): continue
			if not flat:
				var c := Vector2i(x,y)
				if coarse: c = from+Vector2i((Vector2(c-from)/Vector2(unit)).floor())*unit+unit/2
				var w := weight(q,c)
				if w < 0.999 and w <= noise.get_noise_2d(c.x*0.45,c.y*0.45)*0.5+0.5: continue
			raw[i] = -1
	var out := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw.to_byte_array())
	if flat and any: _whole = out
	return out


# ---- putting it in ----------------------------------------------------------------------------

# Draws sheets where they may go: on what the region draws, and on what the next rule sees. `at`:
# where they lie. A stroke brings only its own small sheet.
func _commit(layers: Dictionary, key: String, title: String, at := Vector2i.ZERO) -> void:
	var masks := {}
	for id: String in layers:
		var pic: Image = layers[id]
		var mine := Rect2i(at,pic.get_size())
		var there := mine.intersection(Rect2i(Vector2i.ZERO,size))
		if not there.has_area(): continue
		var own := Rect2i(there.position-at,there.size)
		var kept := Tiles.sheet(there.size)
		kept.blit_rect_mask(pic,pic,own,Vector2i.ZERO)
		var may: Image = allow[id].get_region(there)
		var last := Tiles.sheet(there.size)
		last.blit_rect_mask(kept,may,Rect2i(Vector2i.ZERO,there.size),Vector2i.ZERO)
		if last.is_invisible(): continue
		var all_ := Rect2i(Vector2i.ZERO,there.size)
		drawn[id].blit_rect_mask(last,last,all_,there.position)
		var flat := last.duplicate() as Image
		flat.convert(Image.FORMAT_RGB8)
		view[id].blit_rect_mask(flat,last,all_,there.position)
		masks[id] = [last,there.position]
		if id == "play": _touch(there)
	if not masks.is_empty(): rows.append({"key":key,"title":title,"masks":masks})


static func family(id: String) -> RefCounted:
	if _families.has(id): return _families[id]
	var f: Dictionary = Tiles.family(id)
	if f.is_empty(): return null
	if _families.size() > 24: _families.clear()
	_families[id] = Tiles.new(f)
	return _families[id]


func _tiles(q: Dictionary) -> void:
	var t: RefCounted = family(q.family)
	if t == null:
		notes.append("The tiles “%s” are not on this computer." % q.family)
		return
	var title: String = str(t.fam.title)
	if t.fam.mode == "finish": _looks(q,t,title); return
	var mask := cutout(q,q.onto,Vector2i.ONE if t.fam.soft else Vector2i(maxi(1,int(t.fam.tile[0])/4),maxi(1,int(t.fam.tile[1])/4)))
	var used := mask.get_used_rect()
	if not used.has_area(): return
	var how := {"seed":seed_at(q,Vector2i.ZERO) & 0x7fffffff,"age":q.age,"wet":q.wet,"patch":q.patch,"gap":int(q.gap),"at":from}
	if not recipe.stirs.is_empty(): how["seed_of"] = func(p: Vector2i) -> int: return seed_at(q,p) & 0x7fffffff
	if int(q.dip) != 0: how["dip"] = int(q.dip)
	var whole := Rect2i(Vector2i.ZERO,size)
	if t.cells.size() > 1:
		# A family with its own ends: whole tiles, each by who its neighbours are.
		var step := Vector2i(int(t.fam.tile[0]),int(t.fam.tile[1]))+Vector2i.ONE*int(q.gap)
		var known := {}
		var there := func(g: Vector2i) -> bool:
			if not known.has(g):
				var c: Vector2i = from+g*step+step/2
				known[g] = Rect2i(Vector2i.ZERO,size).has_point(c) and mask.get_pixelv(c).a > 0.5
			return known[g]
		how["role_of"] = func(g: Vector2i) -> String:
			if not there.call(g): return ""
			var v := "" if there.call(g+Vector2i.UP) else "top" if not there.call(g+Vector2i.UP) and there.call(g+Vector2i.DOWN) else "top"
			if v.is_empty() and not there.call(g+Vector2i.DOWN): v = "bottom"
			var h := "left" if not there.call(g+Vector2i.LEFT) else "right" if not there.call(g+Vector2i.RIGHT) else ""
			return "fill" if v.is_empty() and h.is_empty() else (v+" "+h).strip_edges()
		mask = _white()
	var got: Dictionary = t.fill(used.grow(Vector2i(t.fam.tile[0],t.fam.tile[1]).x if t.cells.size() > 1 else 0).intersection(whole),how)
	var base := used.grow(Vector2i(t.fam.tile[0],t.fam.tile[1]).x if t.cells.size() > 1 else 0).intersection(whole)
	var layers := {}
	var plane: String = q.plane
	for id: String in got:
		var to := id
		if not plane.is_empty():
			# Put on another layer, a family is the one picture it mainly is.
			if id != _main(t.fam): continue
			to = plane
			if plane == "play" and t.fam.mode == "behind": to = "scripted"
		var sheet := Tiles.sheet(size)
		sheet.blit_rect(got[id],Rect2i(Vector2i.ZERO,base.size),base.position)
		if to != "play": _unholed(sheet)
		layers[to] = Tiles.sheet(size)
		layers[to].blit_rect_mask(sheet,mask,whole,Vector2i.ZERO)
	_commit(layers,"region/"+q.id,title)
	if int(q.rim) > 0 and (plane.is_empty() or plane == "play"): _rim(q,t,mask,title)


static func _main(f: Dictionary) -> String:
	if f.mode == "stock": return "play"
	for t: Dictionary in f.tiles: for id: String in ["scripted","effects","background"]: if t.cells.has(id): return id
	return "scripted"


# A hole in a tile is open on Play. Behind it there is simply nothing.
func _unholed(pic: Image) -> void:
	if pic.get_data().to_int32_array().find(-16777216) < 0: return
	var raw := pic.get_data().to_int32_array()
	var i := raw.find(-16777216)
	while i >= 0:
		raw[i] = 0
		i = raw.find(-16777216,i+1)
	pic.set_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw.to_byte_array())


## Every cell on a surface: [cell, side, way out as it slopes]. What is solid and has open beside it.
func surfaces() -> Array:
	_look()
	if _edge.has("list"): return _edge.list
	var out := []
	var w := size.x
	var side_of := PackedByteArray()
	side_of.resize(w*size.y)
	var near := PackedInt32Array()
	var ways: Array[Vector2] = []
	for d: Vector2i in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(3,0),Vector2i(-3,0),Vector2i(0,3),Vector2i(0,-3),Vector2i(2,2),Vector2i(-2,2),Vector2i(2,-2),Vector2i(-2,-2),Vector2i(5,0),Vector2i(-5,0),Vector2i(0,5),Vector2i(0,-5)]:
		near.append(d.y*w+d.x)
		ways.append(Vector2(d).normalized())
	for y: int in range(5,size.y-5):
		for x: int in range(5,w-5):
			var i := y*w+x
			if solid[i] == 0 or (solid[i-1] and solid[i+1] and solid[i-w] and solid[i+w]): continue
			var n := Vector2.ZERO
			for k: int in 16: if solid[i+near[k]] == 0: n += ways[k]
			var side := 0
			if n == Vector2.ZERO: side = 0 if solid[i-w] == 0 else 2 if solid[i+w] == 0 else 3 if solid[i-1] == 0 else 1
			elif absf(n.y) >= absf(n.x)*0.9: side = 0 if n.y < 0 else 2
			else: side = 3 if n.x < 0 else 1
			side_of[i] = side
			out.append([Vector2i(x,y),SIDES[side],n.normalized()])
	_edge.list = out
	_edge.side = side_of
	return out


# The band just inside every surface: `cells` in it, `far` how deep each is, `of` the surface cell it
# belongs to. The last two are sheets, one value a cell.
func band(wide: int) -> Dictionary:
	_look()
	if _edge.get("wide",0) >= wide: return _edge.band
	var w := size.x
	var far := PackedFloat32Array()
	far.resize(w*size.y)
	far.fill(999.0)
	var of := PackedInt32Array()
	of.resize(w*size.y)
	var todo := PackedInt32Array()
	for s: Array in surfaces():
		var i: int = s[0].y*w+s[0].x
		far[i] = 0.0
		of[i] = i
		todo.append(i)
	var steps := [-1,1,-w,w]
	var most := float(wide)
	var n := 0
	while n < todo.size():
		var i := todo[n]
		n += 1
		if far[i] >= most-1.0: continue
		var s := of[i]
		var sx := s%w
		var sy := s/w
		for step: int in steps:
			var k := i+step
			if k < 0 or k >= solid.size() or solid[k] == 0: continue
			var dx := k%w-sx
			var dy := k/w-sy
			var d := sqrt(float(dx*dx+dy*dy))
			if d >= most or far[k] <= d+0.01: continue
			if far[k] == 999.0: todo.append(k)
			far[k] = d
			of[k] = s
	_edge.band = {"cells":todo,"far":far,"of":of}
	_edge.wide = wide
	return _edge.band


# The family's edge, along every surface its own cells have.
func _rim(q: Dictionary, t: RefCounted, mask: Image, title: String) -> void:
	var how := {"seed":seed_at(q,Vector2i.ZERO) & 0x7fffffff,"age":q.age,"wet":q.wet}
	var own: PackedInt32Array = mask.get_data().to_int32_array()
	var w := size.x
	var layers := {}
	for key: String in ["rim","over"]:
		var b: Dictionary = t.fam[key]
		if b.strips.is_empty() or int(b.deep) == 0: continue
		var strips := _raw(t,key)
		var raw := PackedInt32Array()
		raw.resize(w*size.y)
		var long := int(b.long)
		var state := {}
		var state_of := func(c: Vector2i) -> String:
			var g := Vector2i(c.x/12,c.y/12)
			if not state.has(g): state[g] = t.state_at((c.x-from.x)*0.1,(c.y-from.y)*0.1,how,0.5)
			return state[g]
		var of := func(side: String, c: Vector2i) -> PackedInt32Array:
			var by: Dictionary = strips.get(side,{})
			if by.is_empty(): return PackedInt32Array()
			var s: String = state_of.call(c)
			var all_: Array = by.get(s,by.get("sound",by.values()[0]))
			return all_[int(Tiles.chance(how.seed,c.x/long,c.y/long,7)*all_.size())%all_.size()]
		if key == "rim":
			var all_ := band(int(b.deep))
			var known := {}
			for i: int in all_.cells:
				if own[i] == 0 or inside[i] == 0 or all_.far[i] >= int(b.deep): continue
				var s: int = all_.of[i]
				if not known.has(s):
					var c := Vector2i(s%w,s/w)
					var side: int = _edge.side[s]
					known[s] = [of.call(SIDES[side],c),posmod(c.x-from.x if side%2 == 0 else c.y-from.y,long)]
				var got: Array = known[s]
				if got[0].is_empty(): continue
				var v: int = got[0][int(all_.far[i])*long+got[1]]
				if v != 0: raw[i] = v
		else:
			for s: Array in surfaces():
				var c: Vector2i = s[0]
				if own[c.y*w+c.x] == 0: continue
				var strip: PackedInt32Array = of.call(s[1],c)
				if strip.is_empty(): continue
				var u := posmod(c.x-from.x if s[1] in ["up","down"] else c.y-from.y,long)
				var out: Vector2i = OUT[s[1]]
				for h: int in int(b.deep):
					var v := strip[h*long+u]
					var p := c+out*(h+1)
					if p.x < 0 or p.y < 0 or p.x >= w or p.y >= size.y or solid[p.y*w+p.x]: break
					if v != 0: raw[p.y*w+p.x] = v
		var plane: String = b.plane
		if not layers.has(plane): layers[plane] = Image.create_from_data(w,size.y,false,Image.FORMAT_RGBA8,raw.to_byte_array())
		else:
			var more := Image.create_from_data(w,size.y,false,Image.FORMAT_RGBA8,raw.to_byte_array())
			layers[plane].blit_rect_mask(more,more,Rect2i(Vector2i.ZERO,size),Vector2i.ZERO)
	if not layers.is_empty(): _commit(layers,"region/%s/edge" % q.id,title+", edge")


static func _raw(t: RefCounted, key: String) -> Dictionary:
	var out: Dictionary = t.strips(key)
	for side: String in out: for state: String in out[side]: out[side][state] = out[side][state].map(func(s: Array) -> PackedInt32Array: return s[1].get_data().to_int32_array())
	return out


# Only the look of what is there, and only to one its stock has.
func _looks(q: Dictionary, t: RefCounted, title: String) -> void:
	_look()
	var mask: PackedInt32Array = cutout(q,"solid").get_data().to_int32_array()
	var plane: String = q.plane if not q.plane.is_empty() else "play"
	var there: PackedByteArray = view[plane].get_data()
	var raw := PackedInt32Array()
	raw.resize(size.x*size.y)
	var table := {}
	for stock: String in t.fam.table: table[int(stock)] = t.fam.table[stock]
	var put := func(i: int, level: int) -> void:
		var v := there[i*3] | there[i*3+1] << 8
		if not table.has(v): return
		var looks: Array = table[v]
		raw[i] = v | int(looks[mini(level,looks.size())-1]) << 16 | -16777216
	var how := {"seed":seed_at(q,Vector2i.ZERO) & 0x7fffffff,"age":q.age,"wet":q.wet,"patch":q.patch,"at":from}
	var got: Dictionary = t.fill(Rect2i(Vector2i.ZERO,size),how)
	if got.has("play"):
		var levels: PackedInt32Array = got.play.get_data().to_int32_array()
		for i: int in levels.size(): if levels[i] != 0 and mask[i] != 0: put.call(i,levels[i] & 255)
	var b: Dictionary = t.fam.rim
	if not b.strips.is_empty():
		var strips := _raw(t,"rim")
		var all_ := band(int(b.deep))
		for i: int in all_.cells:
			if mask[i] == 0 or all_.far[i] >= int(b.deep): continue
			var s: int = all_.of[i]
			var side: int = _edge.side[s]
			if not strips.has(SIDES[side]): continue
			var strip: PackedInt32Array = strips[SIDES[side]].values()[0][0]
			var v := strip[int(all_.far[i])*int(b.long)+posmod(s%size.x-from.x if side%2 == 0 else s/size.x-from.y,int(b.long))]
			if v != 0: put.call(i,v & 255)
	var pic := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw.to_byte_array())
	var edge := _edge
	_look()
	_commit({plane:pic},"region/"+q.id,title)
	# The same cells are solid as before, so nothing has to be looked at again.
	_dirty = Rect2i()
	_edge = edge


# ---- hollows ----------------------------------------------------------------------------------

func _hollow(q: Dictionary) -> void:
	var s := int(q.space)
	var low := Vector2i((Vector2(-from)/s).floor())
	var high := Vector2i((Vector2(size-from)/s).ceil())
	var spots := {}
	for y: int in range(low.y,high.y+1):
		for x: int in range(low.x,high.x+1):
			var c := from+Vector2i(x*s,y*s)+Vector2i(int((0.2+0.6*luck(q,x,y,1))*s),int((0.2+0.6*luck(q,x,y,2))*s))
			var key := "%s/%d,%d" % [q.id,x,y]
			var mine: Dictionary = recipe.over.get(key,{})
			if mine.has("by"): c += Vector2i(int(mine.by[0]),int(mine.by[1]))
			if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y or inside[c.y*size.x+c.x] == 0 or mine.has("off"): continue
			if luck(q,x,y,3) > float(q.density)*weight(q,c): continue
			var r := float(q.size)*0.5*(0.6+0.8*luck(q,x,y,4)*(1.0 if not mine.has("seed") else Tiles.chance(int(mine.seed),x,y)*1.4))
			spots[Vector2i(x,y)] = [Vector2(c),r,key]
	var gone := Tiles.sheet(size)
	var ink := Color8(0,0,0,255)
	for g: Vector2i in spots:
		var me: Array = spots[g]
		var wide: float = me[1]
		var tall: float = wide*float(q.flat)
		# A chamber is a short line with a round end, as flat as it is asked to be.
		var arm := Vector2(wide-tall,(luck(q,g.x,g.y,5)-0.5)*tall*0.5)
		for c: Array in _tube([me[0]-arm,me[0]+arm],tall,float(q.rough),seed_at(q,Vector2i(me[0]))+hash(g)%9973): gone.fill_rect(Rect2i(c[0],c[1],c[2],1),ink)
		items.append({"key":me[2],"rule":q.id,"box":Rect2i(Vector2i(me[0]-Vector2(wide,tall)),Vector2i(int(wide*2),int(tall*2))),"title":"Chamber"})
		if float(q.way) <= 0.0: continue
		for to: Vector2i in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i(1,1)]:
			if not spots.has(g+to) or luck(q,g.x*3+to.x,g.y*3+to.y,6) > float(q.join)*(0.45 if to == Vector2i(1,1) else 1.0): continue
			var you: Array = spots[g+to]
			var mid: Vector2 = (me[0]+you[0])*0.5+Vector2(luck(q,g.x,g.y,7+to.x)-0.5,luck(q,g.x,g.y,9+to.y)-0.5)*s*0.45
			for c: Array in _tube([me[0],mid,you[0]],float(q.way)*0.5*(0.7+0.6*luck(q,g.x,g.y,11+to.y)),float(q.rough),seed_at(q,Vector2i(mid))): gone.fill_rect(Rect2i(c[0],c[1],c[2],1),ink)
	for w: Array in _ways: for c: Array in _tube(w[0],w[1],0.35,int(recipe.seed)): gone.fill_rect(Rect2i(c[0],c[1],c[2],1),ink)
	# Only inside the outline, and not through its skin unless a way leads there.
	var cut := Tiles.sheet(size)
	var raw := PackedInt32Array()
	raw.resize(size.x*size.y)
	var skin := float(q.where.get("from",0)) if q.where.get("part","") == "core" else 0.0
	var step := ceili(size.x/4.0)
	for i: int in raw.size(): if inside[i] and (skin <= 0.0 or deep[(i/size.x/4)*step+(i%size.x)/4] > skin): raw[i] = -1
	var mask := Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw.to_byte_array())
	cut.blit_rect_mask(gone,mask,Rect2i(Vector2i.ZERO,size),Vector2i.ZERO)
	# What is to be kept open is open in any case.
	var kept: Image = allow.play
	allow.play = locked.play
	var ways := Tiles.sheet(size)
	for w: Array in _ways: for c: Array in _tube(w[0],w[1],0.35,int(recipe.seed)): ways.fill_rect(Rect2i(c[0],c[1],c[2],1),ink)
	cut.blit_rect_mask(ways,ways,Rect2i(Vector2i.ZERO,size),Vector2i.ZERO)
	_commit({"play":cut},"region/"+q.id,"Hollows")
	allow.play = kept


# ---- along the surfaces -----------------------------------------------------------------------

## Places on surfaces a rule begins at: one at most to each square of a grid laid over the area,
## the same one whatever happens elsewhere. [[cell, side, way out, key, grid, …], …], surest first.
func places(q: Dictionary, sides: Array) -> Array:
	var s := int(q.space)
	var best := {}
	for p: Array in surfaces():
		if p[1] not in sides or inside[p[0].y*size.x+p[0].x] == 0: continue
		var g := Vector2i(Vector2(p[0]-from)/s) if p[0].x >= from.x and p[0].y >= from.y else Vector2i((Vector2(p[0]-from)/s).floor())
		var n := Tiles.chance(seed_at(q,p[0]),p[0].x-from.x,p[0].y-from.y,3)
		var k := [g,p[1]]
		if not best.has(k) or best[k][5] > n: best[k] = [p[0],p[1],p[2],"%s/%d,%d%s" % [q.id,g.x,g.y,str(p[1])[0]],g,n]
	var out := []
	for k: Array in best:
		var p: Array = best[k]
		var mine: Dictionary = recipe.over.get(p[3],{})
		# The surest come first. Fewer, and it is the last ones that go; what one of them kept out
		# was less sure than it was, and goes before it does.
		p.append(luck(q,p[4].x,p[4].y,20+SIDES.find(p[1]))/maxf(0.001,weight(q,p[0])))
		if p[6] > float(q.density): continue
		if mine.has("by"):
			# Moved by hand: to the surface nearest to where it was let go.
			var want: Vector2i = p[0]+Vector2i(int(mine.by[0]),int(mine.by[1]))
			var near := 1e9
			for o: Array in surfaces(): if o[1] == p[1] and Vector2(o[0]-want).length_squared() < near:
				near = Vector2(o[0]-want).length_squared()
				p[0] = o[0]
				p[2] = o[2]
		out.append(p)
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[6] < b[6])
	return out


func _open(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y and solid[c.y*size.x+c.x] == 0


func _strokes(q: Dictionary) -> void:
	var n := 0
	# None of them sees the others, only what was there before this rule. So each stands for itself.
	var all_places := places(q,q.sides)
	var before := {}
	for id: String in PLANES: before[id] = view[id].duplicate()
	for p: Array in all_places:
		if n >= MOST_ITEMS: notes.append("%s: only the first %d." % [Brush.KINDS[q.brush][0],MOST_ITEMS]); break
		if recipe.over.get(p[3],{}).has("off"): continue
		var mine: Dictionary = recipe.over.get(p[3],{})
		var seed_ := (seed_at(q,p[0])+hash(p[3])+int(mine.get("seed",0))*7907) & 0xffffff
		var free := Tiles.chance(seed_,3,5)
		var long := float(q.long)*(1.0+(free-0.5)*2.0*float(q.vary))
		var path := _path(q,p,long,seed_)
		if path.size() < 2: continue
		var stroke := {"kind":"brush","brush":q.brush,"version":1,"seed":seed_+1,"params":Brush.fresh(q.brush).params.merged(q.params,true),"path":path}
		if not str(q.plane).is_empty(): stroke["plane"] = q.plane
		for key: String in ["also","curves"]: if q.has(key) and not q[key].is_empty(): stroke[key] = q[key].duplicate(true)
		var made := Brush.make(stroke,func(id: String) -> Image: return before[id],func(_id: String) -> Array: return [])
		if made.has("error"):
			if Brush.problem(stroke) != "": notes.append("%s: %s" % [Brush.KINDS[q.brush][0],made.error]); return
			continue
		var layers := {}
		for id: String in PLANES:
			var layer := Hands.layer(made.asset,id)
			if layer.cells.is_empty() and layer.carve.is_empty(): continue
			layers[id] = Tiles.sheet(Assembly.size_of(made.asset))
			for b: Array in layer.carve: layers[id].fill_rect(Rect2i(b[0],b[1],b[2],b[3]),Color8(0,0,0,255))
			Tiles.stamp(layers[id],layer.cells)
		_commit(layers,"region/"+p[3],Brush.KINDS[q.brush][0],made.at)
		items.append({"key":p[3],"rule":q.id,"box":Rect2i(made.at,Assembly.size_of(made.asset)),"title":Brush.KINDS[q.brush][0]})
		n += 1


func _path(q: Dictionary, p: Array, long: float, seed_: int) -> Array:
	var c: Vector2i = p[0]
	var out: Vector2i = OUT[p[1]]
	var along := Vector2i(absi(out.y),absi(out.x))*(1 if Tiles.chance(seed_,1,1) < 0.5 else -1)
	var pts := [[c.x,c.y,1.0]]
	match q.mode:
		"along":
			# From place to place on the same surface, up and down with it, until it ends.
			var at := c
			for s: int in int(long/8.0):
				var next := at+along*8
				var found := Vector2i(-1,-1)
				for d: int in 18:
					for k: int in [d,-d]:
						var o := next+out*k
						if not _open(o) and _open(o+out): found = o; break
					if found.x >= 0: break
				if found.x < 0: break
				at = found
				pts.append([at.x,at.y,1.0])
		"out":
			var way := (Vector2(out)+Vector2(p[2])*0.6).normalized().rotated(deg_to_rad(float(q.lean)))
			var at := Vector2(c)
			for s: int in int(long/10.0):
				way = way.rotated((Tiles.chance(seed_,s,9)-0.5)*0.35*float(q.vary))
				at += way*10.0
				if s > 0 and not _open(Vector2i(at)): break
				pts.append([at.x,at.y,1.0])
		"across":
			var way := Vector2(out).rotated(deg_to_rad(float(q.lean)+(Tiles.chance(seed_,2,2)-0.5)*50.0*float(q.vary)))
			var at := Vector2(c)+way*6.0
			var far := 6.0
			while far < long*2.0 and _open(Vector2i(at)):
				at += way*4.0
				far += 4.0
			if far < 20.0 or _open(Vector2i(at)) or at.x < 0 or at.y < 0 or at.x >= size.x or at.y >= size.y: return []
			var side := way.orthogonal()*(1.0 if Tiles.chance(seed_,4,4) < 0.5 else -1.0)*far*0.12
			for k: int in range(1,7): pts.append([lerpf(c.x,at.x,k/6.0)+side.x*sin(k*PI/6.0),lerpf(c.y,at.y,k/6.0)+side.y*sin(k*PI/6.0),1.0])
	return pts


# ---- things -----------------------------------------------------------------------------------

func _pieces(q: Dictionary, pieces: Callable) -> void:
	var kinds := {}
	for p: Dictionary in q.set:
		var got: Dictionary = pieces.call(p.piece)
		if got.has("error"): notes.append("“%s”: %s" % [p.piece,got.error]); continue
		for flip: bool in [false,true]:
			var made := Assembly.turned(got.asset,0,true) if flip else {"asset":got.asset}
			if made.has("error"): continue
			# It is set on a surface by its mount, or stands on its foot when it has none.
			var mounts: Array = made.asset.sockets.filter(func(s: Dictionary) -> bool: return s.kind == "mount")
			var size_ := Assembly.size_of(made.asset)
			var foot: Dictionary = {"at":[size_.x/2,size_.y-1],"facing":"down"} if mounts.is_empty() else mounts[0]
			if flip and foot.facing in ["up","down"] and not q.get("mirror",true): continue
			var side: String = Assembly.FACINGS[(Assembly.FACINGS.find(foot.facing)+2)%4]
			if not kinds.has(side): kinds[side] = []
			kinds[side].append([float(p.weight),made.asset,Structures.point(foot.at),p.piece])
	if kinds.is_empty(): return
	var n := 0
	var taken := {}
	for p: Array in places(q,kinds.keys()):
		if n >= int(q.most) or items.size() >= MOST_ITEMS*2: break
		_look()
		var all_: Array = kinds[p[1]]
		var mine: Dictionary = recipe.over.get(p[3],{})
		var sum: float = all_.reduce(func(a: float, k: Array) -> float: return a+k[0],0.0)
		var pick := Tiles.chance(seed_at(q,p[0])+int(mine.get("seed",0))*7907,p[4].x,p[4].y,31)*sum
		var got: Array = all_[-1]
		for k: Array in all_:
			pick -= k[0]
			if pick <= 0.0: got = k; break
		var asset: Dictionary = got[1]
		if lamps+asset.lights.size() > Assembly.Lights.MOST-2: continue
		var size_ := Assembly.size_of(asset)
		var corner: Vector2i = p[0]+OUT[p[1]]-got[2]
		if not Rect2i(Vector2i.ZERO,size).encloses(Rect2i(corner,size_)): continue
		# Room for what is solid in it, and for it among the others.
		var clash := 0
		var all_cells := 0
		for b: Array in asset.play.cells:
			for y: int in range(b[1],b[1]+b[3]): for x: int in range(b[0],b[0]+b[2]):
				all_cells += 1
				if solid[(corner.y+y)*size.x+corner.x+x]: clash += 1
		if all_cells > 0 and clash*8 > all_cells: continue
		if PLANES.any(func(id: String) -> bool: return Hands.layer(asset,id).cells.any(func(b: Array) -> bool: return allow[id].get_pixelv(corner+Vector2i(b[0],b[1])).a < 0.5 or allow[id].get_pixelv(corner+Vector2i(b[0]+b[2]-1,b[1]+b[3]-1)).a < 0.5)): continue
		var area := Rect2i(corner,size_)
		if taken.values().any(func(o: Rect2i) -> bool: return o.grow(-2).intersects(area)): continue
		if asset.has("gear") or asset.has("crew"): notes.append("“%s” has devices or machines. Place it by hand." % asset.title); continue
		# One that was taken away still keeps its place, or the next best would stand there at once.
		taken[p[3]] = area
		lamps += asset.lights.size()
		n += 1
		if mine.has("off"): continue
		for id: String in PLANES:
			var layer := Hands.layer(asset,id)
			for b: Array in layer.cells:
				var c := Color8(int(b[4]) & 255,int(b[4]) >> 8 & 255,int(b[4]) >> 16 & 255)
				view[id].fill_rect(Rect2i(corner+Vector2i(b[0],b[1]),Vector2i(b[2],b[3])),c)
				# The piece brings these cells itself.
				drawn[id].fill_rect(Rect2i(corner+Vector2i(b[0],b[1]),Vector2i(b[2],b[3])),Color(0,0,0,0))
		if not asset.play.cells.is_empty(): _touch(area)
		items.append({"key":p[3],"rule":q.id,"asset":asset,"at":corner,"box":area,"title":asset.title})


# ---- as one piece -----------------------------------------------------------------------------

# A sheet as rectangles, one for each run that goes on downwards. {"cells","carve"}.
static func boxes(pic: Image) -> Dictionary:
	var used := pic.get_used_rect()
	var out := {"cells":[],"carve":[]}
	if not used.has_area(): return out
	var raw := pic.get_region(used).get_data().to_int32_array()
	var w := used.size.x
	var open := {}
	for y: int in used.size.y:
		var x := 0
		while x < w:
			var v := raw[y*w+x]
			var a := x
			x += 1
			if v == 0: continue
			while x < w and raw[y*w+x] == v: x += 1
			var k := Vector3i(a,x-a,v)
			var row: Variant = open.get(k)
			if row != null and row[1]+row[3] == y+used.position.y: row[3] += 1
			else:
				var fresh := [a+used.position.x,y+used.position.y,x-a,1,v & 0xffffff]
				open[k] = fresh
				(out.cells if v & 0xffffff else out.carve).append(fresh)
	for c: Array in out.carve: c.resize(4)
	return out


func _piece(title: String) -> Dictionary:
	var used := Rect2i()
	for id: String in PLANES:
		var mine: Rect2i = drawn[id].get_used_rect()
		if mine.has_area(): used = mine if not used.has_area() else used.merge(mine)
	for it: Dictionary in items: if it.has("asset"): used = it.box if not used.has_area() else used.merge(it.box)
	if not used.has_area(): return {"error":"These rules draw nothing here."}
	# The outline is always inside, so that the area can be taken up by it.
	var base := Assembly.fresh(title,used.size)
	for id: String in PLANES:
		var got := boxes(drawn[id].get_region(used))
		if got.cells.is_empty() and got.carve.is_empty(): continue
		if id == "play": base.play = got
		elif not got.cells.is_empty(): base.rear[id] = {"cells":got.cells,"carve":[],"depth":FAR[id],"opacity":1.0}
	base.groups = _rows(used)
	var asset := base
	var things := items.filter(func(it: Dictionary) -> bool: return it.has("asset"))
	if not things.is_empty():
		var parts := [{"asset":base,"at":Vector2i.ZERO}]
		for it: Dictionary in things: parts.append({"asset":it.asset,"at":it.at-used.position})
		var made := Assembly.compose(title,parts)
		if made.has("error"): return made
		asset = made.asset
		var own := {"part0":"region/ground"}
		for i: int in things.size(): own["part%d" % (i+1)] = "region/"+things[i].key
		for g: Dictionary in asset.groups: if own.has(g.id): g["piece"] = own[g.id]
		asset.groups[0].title = "Ground"
	asset.title = title
	asset.category = "Areas"
	asset.tags = ["area","filled"]
	asset.note = "Filled by rules. Take it up again to change one, or the outline."
	asset.origin = [used.size.x/2,used.size.y/2]
	asset.recipe = recipe.duplicate(true)
	asset.recipe.from = [from.x-used.position.x,from.y-used.position.y]
	Hands.lay(asset)
	var why := Assembly.problem(asset)
	if not why.is_empty(): return {"error":why}
	return {"asset":Assembly.canonical(asset),"at":box.position+used.position,"notes":notes,
		"items":items.map(func(it: Dictionary) -> Dictionary: return {"key":it.key,"rule":it.rule,"title":it.title,"box":Rect2i(it.box.position+box.position,it.box.size)})}


# A row for each rule, and for the largest of the things they made. Later rules lie over earlier ones.
func _rows(used: Rect2i) -> Array:
	var out := []
	# Each has the cells that are still its own: not what was drawn over or opened since.
	var over := {}
	for id: String in PLANES: over[id] = Tiles.sheet(size)
	for it: Dictionary in items: if it.has("asset"): for id: String in PLANES: for b: Array in Hands.layer(it.asset,id).cells: over[id].fill_rect(Rect2i(it.at+Vector2i(b[0],b[1]),Vector2i(b[2],b[3])),Color8(1,1,1,255))
	for i: int in range(rows.size()-1,-1,-1):
		var own := {}
		for id: String in rows[i].masks:
			var pic: Image = rows[i].masks[id][0]
			var at: Vector2i = rows[i].masks[id][1]
			var box_ := Rect2i(Vector2i.ZERO,pic.get_size())
			var mine := pic.duplicate() as Image
			mine.blit_rect_mask(Tiles.sheet(pic.get_size()),over[id].get_region(Rect2i(at,pic.get_size())),box_,Vector2i.ZERO)
			over[id].blit_rect_mask(pic,pic,box_,at)
			if not mine.is_invisible(): own[id] = [mine,at]
		rows[i] = {"key":rows[i].key,"title":rows[i].title,"masks":own}
	var mine := rows
	if mine.size() > MOST_ROWS:
		# The small ones are their rule's.
		var by := {}
		var big := mine.duplicate()
		big.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _area_of(a) > _area_of(b))
		var keep := {}
		for r: Dictionary in big.slice(0,MOST_ROWS): keep[r.key] = true
		mine = rows.filter(func(r: Dictionary) -> bool: return keep.has(r.key))
	for r: Dictionary in mine:
		var area := Rect2i()
		for id: String in r.masks:
			var u: Rect2i = r.masks[id][0].get_used_rect()
			u.position += r.masks[id][1]
			if u.has_area(): area = u if not area.has_area() else area.merge(u)
		area = area.intersection(used)
		if not area.has_area(): continue
		var masks := {}
		for id: String in r.masks:
			# Openings are no cells of anybody.
			var sheet := Tiles.sheet(area.size)
			sheet.blit_rect(r.masks[id][0],Rect2i(Vector2i.ZERO,r.masks[id][0].get_size()),r.masks[id][1]-area.position)
			var raw := sheet.get_data().to_int32_array()
			var bytes := PackedByteArray()
			bytes.resize(raw.size())
			var any := false
			for i: int in raw.size():
				if raw[i] != 0 and raw[i] != -16777216:
					bytes[i] = 1
					any = true
			if any: masks[id] = Groups.pack(bytes)
		if masks.is_empty(): continue
		out.append({"id":"r%d" % out.size(),"title":r.title,"parent":"","area":[area.position.x-used.position.x,area.position.y-used.position.y,area.size.x,area.size.y],"masks":masks,"ties":[],"hung":[],"zones":[],"lamps":[],"sockets":[],"piece":r.key})
	return out


static func _area_of(r: Dictionary) -> int:
	var n := 0
	for id: String in r.masks: n += r.masks[id][0].get_used_rect().get_area()
	return n


# ---- turned with its piece --------------------------------------------------------------------

## The outline, the ways and the marks turn. The rules do not: up stays up, so once it is changed
## the area grows for the way it stands. Until then it is as it was drawn, turned.
static func turned(r: Dictionary, size_: Vector2i, turns: int, mirror: bool) -> void:
	var off := Hands.off_of(r)
	var own := Vector2i(int(r.area[0]),int(r.area[1]))
	var corner := off+Vector2i(int(r.from[0]),int(r.from[1]))
	var to := Assembly.map_box([corner.x,corner.y,own.x,own.y],size_,turns,mirror)
	Hands.turned(r,size_,turns,mirror)
	r.from = [int(to[0])-int(r.off[0]),int(to[1])-int(r.off[1])]
	r.area = [int(to[2]),int(to[3])]
	for key: String in ["mask","open"]:
		if str(r[key]).is_empty(): continue
		r[key] = Groups.pack(Groups.turned_mask(Groups.unpack(r[key],own.x*own.y),own,turns,mirror))
	var spot := func(p: Array) -> Array:
		var q := Assembly.map_point(Vector2i(int(p[0]),int(p[1])),own,turns,mirror)
		return [q.x,q.y]+p.slice(2)
	for w: Dictionary in r.ways: w.points = w.points.map(spot)
	for key: String in ["focus","stirs"]: r[key] = r[key].map(spot)
