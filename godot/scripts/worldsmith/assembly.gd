extends RefCounted

## One reusable piece of a map: a versioned document of owner-specific parts in their existing
## native forms. Data only. It holds no script, no live handle and no running state, and it is
## checked by the validators that already own each part.
##
## Three things stay apart. `cells` say what was drawn and where (presence and content).
## `carve` says what is meant to be open. Whether a present cell may fill, keep or replace what
## the destination has is the placement policy, and is never written here.
const Setup = preload("res://scripts/workbench_setup.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Lights = preload("res://scripts/light_fixtures.gd")
const CastKit = preload("res://scripts/workbench_cast_kit.gd")
const LIQUIDS: Array[int] = preload("res://scripts/transport_profiles.gd").LIQUIDS
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Crew = preload("res://scripts/worldsmith/crew.gd")
const Gear = preload("res://scripts/worldsmith/gear.gd")
const FORMAT := "cybersand-assembly"
const VERSION := 4                    # 2 adds what a socket will take, pieces within a piece, and settings. 3: machines. 4: liquid devices. Older ones read as before.
const PLAIN := 2                      # what a piece without either is written as, so that it reads anywhere it did
const BYTES := 4*1024*1024
const SIDE := 4096
const AREA := 8388608
const CELLS := 262144                 # what one PAINT request takes, and so the most a layer may carry
const REAR := ["background","scripted","effects"]      # back to front, as they are drawn
const FACINGS := ["right","down","left","up"]          # clockwise
# edge: solid against solid. pipe: an opening that goes on. mount: needs something solid to sit
# on. decor: only looks joined. support: what a hanging tie holds on to.
const SOCKETS := ["support","edge","pipe","decor","mount"]
const SOCKET_MORE := ["family","span","give","stock"]
const STOCKS := {"any":[],"steel":[28,29,50,51,52,53,54,62,63,64,65,66,67,68,69,119],"stone":[1,13,30,31,38,39,40,41,42,43,49,57,58,59,61,100],"wood":[7,45,46,47,81,83],"glass":[35,55,70,71,72],"earth":[2,14,56,97,11]}
# What may be set on a piece without redrawing it, and how far. The limits are Structures' own.
const SETTINGS := {"joins":["strength","bending"],"regions":["strength","impact_threshold"],"foreground":["mass","linked"],"lights":["strength","reach"],"crew":["mass_multiplier"],"gear":["rate","speed","angle","supply"]}
const TABLES := ["regions","joins","foreground"]
const MOST_SOCKETS := 32
const MARGIN := 2048                  # a tie may reach this far out of the piece to what holds it
const KEYS := ["format","version","looks","title","note","category","tags","size","origin","sockets","protect","clearance",
	"play","rear","lights","structures","left_out","provenance"]
const OPTIONAL := ["surfaces","cast","fit","fixed","groups","knobs","recipe","crew","gear"]
const MOVES := ["mirror","turn"]


static func fresh(title: String, size: Vector2i) -> Dictionary:
	return {"format":FORMAT,"version":PLAIN,"looks":CyberMaterialFinish.VERSION,"title":title,"note":"","category":"Unsorted","tags":[],
		"size":[size.x,size.y],"origin":[0,0],"sockets":[],"protect":[],"clearance":[],"play":{"cells":[],"carve":[]},"rear":{},"lights":[],
		"structures":{"materials":[],"regions":[],"joins":[],"foreground":[]},"left_out":[],"provenance":{}}


## Written as the lowest version that has what it uses, so that older builds read all they can.
static func stamp(asset: Dictionary) -> Dictionary:
	asset.version = 4 if asset.has("gear") else 3 if asset.has("crew") else mini(int(asset.version),PLAIN)
	return asset


static func size_of(asset: Dictionary) -> Vector2i: return Vector2i(int(asset.size[0]),int(asset.size[1]))
static func origin_of(asset: Dictionary) -> Vector2i: return Vector2i(int(asset.origin[0]),int(asset.origin[1]))
static func rect(box: Array) -> Rect2i: return Rect2i(int(box[0]),int(box[1]),int(box[2]),int(box[3]))


static func text(asset: Dictionary) -> String: return JSON.stringify(asset,"",true,true)
static func digest(asset: Dictionary) -> String: return text(asset).sha256_text()


static func _words(value: Variant, most: int, empty := false) -> bool:
	return value is String and value.length() <= most and (empty or not value.strip_edges().is_empty()) and value == value.strip_edges() and value == value.strip_escapes()


static func _boxes(value: Variant, size: Vector2i, most := 1024) -> bool:
	if not value is Array or value.size() > most: return false
	for box: Variant in value:
		if not box is Array or box.size() != 4 or not Setup.valid_finish_region(box,size): return false
	return true


static func _layer(value: Variant, size: Vector2i, extra: Array, name: String) -> String:
	if not Setup._keys(value,["cells","carve"]+extra): return "%s has missing or unknown fields." % name
	if not value.cells is Array or value.cells.size() > Setup.MAX_STAMPS or not Setup._stamps_valid(value.cells,size,true):
		return "%s holds a cell this build cannot place. Check material, finish and bounds." % name
	var total := 0
	for row: Array in value.cells:
		if int(row[4]) == 0: return "%s writes Empty as content. An opening belongs in carve." % name
		total += int(row[2])*int(row[3])
	if not _boxes(value.carve,size,4096): return "%s has an opening outside the piece." % name
	for box: Array in value.carve: total += int(box[2])*int(box[3])
	return "%s carries %d cells. The most is %d." % [name,total,CELLS] if total > CELLS else ""


## "" for a sound document, or the first reason it is refused.
static func problem(asset: Variant) -> String:
	if not asset is Dictionary or asset.get("format") != FORMAT: return "Not a Worldsmith assembly."
	if not Setup._integer(asset.get("version"),1,2147483647): return "Assembly version missing."
	if int(asset.version) > VERSION: return "Made by a newer Worldsmith (version %d)." % int(asset.version)
	if not Setup._keys(asset,KEYS+OPTIONAL.filter(func(key: String) -> bool: return asset.has(key))): return "Missing or unknown assembly fields."
	if not Setup._integer(asset.looks,1,1000000): return "Material catalogue version missing."
	if int(asset.looks) > CyberMaterialFinish.VERSION: return "Needs a newer material catalogue (%d). This build has %d." % [int(asset.looks),CyberMaterialFinish.VERSION]
	if not _words(asset.title,64): return "Give the piece a title of 1–64 characters."
	if not _words(asset.note,400,true) or not _words(asset.category,32): return "Check the note and category."
	if not asset.tags is Array or asset.tags.size() > 16 or not asset.tags.all(func(t: Variant) -> bool: return _words(t,24)): return "Use up to 16 short tags."
	if not asset.size is Array or asset.size.size() != 2 or not Setup._integer(asset.size[0],1,SIDE) or not Setup._integer(asset.size[1],1,SIDE) \
			or int(asset.size[0])*int(asset.size[1]) > AREA: return "The piece must be 1–%d cells a side, %d in all." % [SIDE,AREA]
	var size := size_of(asset)
	if not Setup._gen_path_valid([asset.origin],size): return "The origin must lie on the piece."
	if not _boxes(asset.protect,size) or not _boxes(asset.clearance,size): return "A protected or clear area lies outside the piece."
	var why := _layer(asset.play,size,[],"Play")
	if not why.is_empty(): return why
	if not asset.rear is Dictionary: return "Unknown rear layers."
	for id: Variant in asset.rear:
		if id not in REAR: return "Unknown rear layer."
		why = _layer(asset.rear[id],size,["depth","opacity"],str(id).capitalize())
		if not why.is_empty(): return why
		if not Setup._number(asset.rear[id].depth,0.0,1.0) or not Setup._number(asset.rear[id].opacity,0.0,1.0): return "Invalid rear depth or opacity."
	if not asset.lights is Array or not Lights.valid(asset.lights,size): return "Invalid lamps, or more than %d." % Lights.MOST
	why = _ties(asset,size)
	if not why.is_empty(): return why
	if asset.has("surfaces") and not CyberMaterialSurface.valid(asset.surfaces): return "Invalid surface tuning."
	if asset.has("cast"):
		why = CastKit.valid(asset.cast)
		if not why.is_empty(): return "Cast · "+why
	if asset.has("crew"):
		if int(asset.version) < 3: return "Machines need version 3 of the format."
		why = Crew.problem(asset.crew,size)
		if not why.is_empty(): return why
	if asset.has("gear"):
		if int(asset.version) < 4: return "Liquid devices need version 4 of the format."
		why = Gear.problem(asset.gear,size)
		if not why.is_empty(): return why
	if asset.has("fixed") and (not asset.fixed is Array or not asset.fixed.all(func(v: Variant) -> bool: return v in MOVES)): return "Unknown transform restriction."
	if asset.has("fit"):
		why = fit_problem(asset)
		if not why.is_empty(): return why
	if asset.has("groups"):
		if not asset.groups is Array or not asset.groups.is_empty():
			why = Groups.problem(asset.groups,size)
			if not why.is_empty(): return why
	if asset.has("knobs"):
		why = knobs_problem(asset.knobs,asset)
		if not why.is_empty(): return why
	if asset.has("recipe") and (not asset.recipe is Dictionary or JSON.stringify(asset.recipe).length() > Groups.RECIPE_BYTES): return "The recipe of this piece cannot be read."
	if not asset.left_out is Array or asset.left_out.size() > 64: return "Invalid list of what was left out."
	for row: Variant in asset.left_out:
		if not Setup._keys(row,["owner","id","why"]) or not row.values().all(func(v: Variant) -> bool: return v is String and v.length() <= 200): return "Invalid list of what was left out."
	if not asset.provenance is Dictionary or JSON.stringify(asset.provenance).length() > 4096: return "Invalid provenance."
	return ""


static func _ties(asset: Dictionary, size: Vector2i) -> String:
	if not asset.sockets is Array or asset.sockets.size() > MOST_SOCKETS: return "Use up to %d sockets." % MOST_SOCKETS
	if not Setup._keys(asset.structures,["materials"]+TABLES): return "Unknown structure fields."
	# The existing validator judges the rows, moved to a canvas wide enough for ties that reach out.
	var doc := Structures.fresh()
	for table: String in ["materials"]+TABLES:
		if not asset.structures[table] is Array: return "Unknown structure fields."
		for row: Variant in asset.structures[table]:
			if not row is Dictionary: return "Unknown structure fields."
			var moved: Dictionary = row.duplicate(true)
			for key: String in ["a","b","box"]:
				if not moved.has(key): continue
				if not moved[key] is Array or moved[key].size() < 2 or not Setup._integer(moved[key][0],-MARGIN,SIDE+MARGIN) or not Setup._integer(moved[key][1],-MARGIN,SIDE+MARGIN):
					return "A structure lies too far from the piece."
				moved[key][0] += MARGIN
				moved[key][1] += MARGIN
			doc[table].append(moved)
	var why := Structures.problem(doc,Vector2i.ONE*(SIDE+2*MARGIN),Setup._stamp_material)
	if not why.is_empty(): return why
	var names := {}
	var reach := {}
	for socket: Variant in asset.sockets:
		if not socket is Dictionary or not Setup._keys(socket,["id","at","facing","kind"]+(["join","material"] if socket.has("join") else [])+SOCKET_MORE.filter(func(k: String) -> bool: return socket.has(k))): return "Invalid socket."
		if not _words(socket.get("family",""),24,true) or not STOCKS.has(socket.get("stock","any")) or not Setup._integer(socket.get("span",1),1,256) or not Setup._integer(socket.get("give",0),0,64): return "Invalid socket family, width or stock."
		if not _words(socket.id,40) or names.has(socket.id): return "Give every socket its own name."
		names[socket.id] = true
		if socket.facing not in FACINGS or socket.kind not in SOCKETS: return "Invalid socket direction or kind."
		if not socket.at is Array or socket.at.size() != 2 or not Setup._integer(socket.at[0],-MARGIN,SIDE+MARGIN) or not Setup._integer(socket.at[1],-MARGIN,SIDE+MARGIN): return "A socket lies too far from the piece."
		if socket.has("join"): reach[socket.join] = socket
		elif not Rect2i(Vector2i.ZERO,size).has_point(Structures.point(socket.at)): return "Socket %s lies outside the piece." % socket.id
	var bounds := Rect2i(Vector2i.ZERO,size)
	for table: String in ["regions","foreground"]:
		for row: Dictionary in asset.structures[table]:
			if not bounds.encloses(Structures.rect(row)): return "Structure %s reaches out of the piece." % row.id
	for join: Dictionary in asset.structures.joins:
		if not bounds.has_point(Structures.point(join.b)): return "Tie %s holds something outside the piece." % join.id
		var inside := bounds.has_point(Structures.point(join.a))
		if inside == reach.has(join.id): return "Tie %s and its support socket disagree." % join.id
		if not inside and (not Setup._integer(reach[join.id].material,1,4095) or int(reach[join.id].material) != int(join.ma) or Structures.point(reach[join.id].at) != Structures.point(join.a)):
			return "Tie %s and its support socket disagree." % join.id
		reach.erase(join.id)
	return "" if reach.is_empty() else "A support socket names a tie that is not in the piece."


static func canonical(asset: Dictionary) -> Dictionary:
	var out := asset.duplicate(true)
	out.version = int(out.version)
	out.looks = int(out.looks)
	for key: String in ["size","origin"]: out[key] = Array(PackedInt32Array(out[key]))
	for key: String in ["protect","clearance"]:
		for i: int in out[key].size(): out[key][i] = Array(PackedInt32Array(out[key][i]))
	for layer: Dictionary in [out.play]+out.rear.values():
		for key: String in ["cells","carve"]:
			for i: int in layer[key].size(): layer[key][i] = Array(PackedInt32Array(layer[key][i]))
		for key: String in ["depth","opacity"]: if layer.has(key): layer[key] = float(layer[key])
	for socket: Dictionary in out.sockets:
		socket.at = Array(PackedInt32Array(socket.at))
		for key: String in ["material","span","give"]: if socket.has(key): socket[key] = int(socket[key])
	if out.has("groups"): Groups.canonical(out.groups)
	if out.has("recipe"): out.recipe = Groups.plain(out.recipe)
	for knob: Dictionary in out.get("knobs",[]): for key: String in ["least","most","value"]: knob[key] = float(knob[key])
	for key: String in ["extent","region"]: if out.provenance.get(key) is Array: out.provenance[key] = Array(PackedInt32Array(out.provenance[key]))
	out.lights = Lights.canonical(out.lights)
	var doc: Dictionary = out.structures.merged({"version":1})
	Structures.canonical(doc)
	doc.erase("version")
	out.structures = doc
	if out.has("surfaces"): out.surfaces = CyberMaterialSurface.canonical(out.surfaces)
	if out.has("crew"): for actor: Dictionary in out.crew: Crew.Setup.canonical_actor_numbers(actor)
	if out.has("gear"): out.gear = Gear.canonical(out.gear)
	if out.has("cast"):
		out.cast.version = 1
		out.cast.extent = Array(PackedInt32Array(out.cast.extent))
		for actor: Dictionary in out.cast.actors: Setup.canonical_actor_numbers(actor)
	if out.has("fit"):
		for key: String in ["from","to","least","most","step"]: if out.fit.has(key): out.fit[key] = int(out.fit[key])
	return out


## Parse and check. {"asset":…} or {"error":…}.
static func decode(source: String) -> Dictionary:
	if source.to_utf8_buffer().size() > BYTES: return {"error":"The assembly is larger than 4 MiB."}
	var parser := JSON.new()
	if parser.parse(source) != OK: return {"error":"Damaged JSON at line %d." % parser.get_error_line()}
	var why := problem(parser.data)
	return {"error":why} if not why.is_empty() else {"asset":canonical(parser.data)}


# ---- what it holds ---------------------------------------------------------------------------

const OWNER_NAMES := {"play":"Play material","background":"Background","scripted":"Rear architecture","effects":"Effects","lights":"Lamps","structures":"Ties and supports","surfaces":"Surface tuning","cast":"Cast","crew":"Machines","gear":"Liquid devices"}

static func count(rows: Array) -> int:
	var total := 0
	for row: Array in rows: total += int(row[2])*int(row[3])
	return total


static func owners(asset: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not asset.play.cells.is_empty() or not asset.play.carve.is_empty(): out.append("play")
	for id: String in REAR: if asset.rear.has(id): out.append(id)
	if not asset.lights.is_empty(): out.append("lights")
	if asset.structures.values().any(func(rows: Array) -> bool: return not rows.is_empty()): out.append("structures")
	if not asset.get("surfaces",{}).is_empty(): out.append("surfaces")
	if asset.has("cast"): out.append("cast")
	if asset.has("crew"): out.append("crew")
	if asset.has("gear"): out.append("gear")
	return out


static func part_line(asset: Dictionary, owner: String) -> String:
	match owner:
		"play": return "%d cells%s" % [count(asset.play.cells)," · %d opened" % count(asset.play.carve) if not asset.play.carve.is_empty() else ""]
		"lights": return "%d lamp%s" % [asset.lights.size(),"" if asset.lights.size() == 1 else "s"]
		"structures":
			var s: Dictionary = asset.structures
			return "%d ties · %d hung · %d zones" % [s.joins.size(),s.foreground.size(),s.regions.size()]
		"surfaces": return "%d looks" % asset.surfaces.size()
		"cast": return "%d machines" % asset.cast.actors.size()
		"gear": return Gear.line(asset.gear)
		"crew":
			var names := {}
			for actor: Dictionary in asset.crew: names[Crew.title_of(actor.model)] = names.get(Crew.title_of(actor.model),0)+1
			return ", ".join(names.keys().map(func(n: String) -> String: return n if names[n] == 1 else "%d × %s" % [names[n],n]))
	return "%d cells" % count(asset.rear[owner].cells)


## The same piece without some of its parts. Nothing else is lost quietly: leaving out Play takes
## the ties with it, since they would hold nothing, and `dropped` says so.
static func without(asset: Dictionary, skip: Array) -> Dictionary:
	var out := asset.duplicate(true)
	var dropped: Array = skip.duplicate()
	if "play" in skip and "structures" not in skip: dropped.append("structures")
	for owner: String in dropped:
		match owner:
			"play": out.play = {"cells":[],"carve":[]}
			"lights": out.lights = []
			"structures":
				for table: String in out.structures: out.structures[table] = []
				out.sockets = out.sockets.filter(func(s: Dictionary) -> bool: return not s.has("join"))
			"surfaces","cast": out.erase(owner)
			"crew","gear":
				out.erase(owner)
				stamp(out)
			_: out.rear.erase(owner)
		for group: Dictionary in out.get("groups",[]):
			if owner in Groups.LAYERS: group.masks.erase(owner)
			if owner == "lights": group.lamps = []
			if owner in ["crew","gear"]: group.erase(owner)
			if owner == "structures": for key: String in ["ties","hung","zones"]: group[key] = []
			if owner == "lights" or owner == "structures": group.erase("knobs")
	if out.has("knobs") and not dropped.is_empty():
		out.knobs = out.knobs.filter(func(k: Dictionary) -> bool: return not (k.part if k.part in ["lights","crew","gear"] else "structures") in dropped)
		if out.knobs.is_empty(): out.erase("knobs")
	return out


## What it is made of: [layer, value, cells], most first.
static func stocks(asset: Dictionary) -> Array:
	var out := []
	for id: String in ["play"]+REAR:
		if id != "play" and not asset.rear.has(id): continue
		var sums := {}
		for row: Array in (asset.play if id == "play" else asset.rear[id]).cells: sums[int(row[4])] = sums.get(int(row[4]),0)+int(row[2])*int(row[3])
		for value: int in sums: out.append([id,value,sums[value]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return out


## The same piece in other stock. `swaps`: "layer:value" -> value. A tie whose end changes hands
## is made for the new stock, since that is the author's own choice and not a guess.
static func repainted(asset: Dictionary, swaps: Dictionary) -> Dictionary:
	if swaps.is_empty(): return asset
	var out := asset.duplicate(true)
	for id: String in ["play"]+out.rear.keys():
		for row: Array in (out.play if id == "play" else out.rear[id]).cells: row[4] = swaps.get("%s:%d" % [id,int(row[4])],row[4])
	if swaps.keys().any(func(key: String) -> bool: return key.begins_with("play:")):
		for join: Dictionary in out.structures.joins:
			for end: Array in [["a","ma"],["b","mb"]]:
				for row: Array in out.play.cells:
					if rect(row).has_point(Structures.point(join[end[0]])): join[end[1]] = CyberMaterialFinish.material_of(int(row[4]))
		# A face of another stock joins what that stock joins.
		for group: Dictionary in [out]+out.get("groups",[]):
			for socket: Dictionary in group.sockets:
				if socket.get("stock","any") == "any": continue
				var at := Structures.point(socket.at)
				for row: Array in out.play.cells:
					if not rect(row).has_point(at): continue
					socket.stock = "any"
					for name_: String in STOCKS: if CyberMaterialFinish.material_of(int(row[4])) in STOCKS[name_]: socket.stock = name_
	return out


## What a piece is mostly made of, and what it does, in words a shelf can be searched by.
static func facts(asset: Dictionary) -> Dictionary:
	var made := {}
	var wet := false
	for row: Array in stocks(asset):
		var id := int(row[1]) & 65535
		if id in [3,8,12,16,24]: wet = true
		for name_: String in STOCKS: if id in STOCKS[name_]: made[name_] = made.get(name_,0)+int(row[2])
	var total: int = made.values().reduce(func(a: int, b: int) -> int: return a+b,0)
	var s: Dictionary = asset.structures
	var does := []
	if s.foreground.any(func(f: Dictionary) -> bool: return f.physical) or not s.joins.is_empty(): does.append("hangs")
	if not asset.lights.is_empty(): does.append("lights")
	if wet or asset.sockets.any(func(x: Dictionary) -> bool: return x.kind == "pipe"): does.append("carries water")
	if s.foreground.any(func(f: Dictionary) -> bool: return f.has("traversal")): does.append("is climbed")
	does.append("is solid" if not asset.play.cells.is_empty() else "only looks")
	if asset.has("knobs"): does.append("has settings")
	if "run" in roles(asset).values(): does.append("is laid in runs")
	if asset.sockets.any(func(x: Dictionary) -> bool: return x.kind == "mount"): does.append("is mounted")
	var span := maxi(int(asset.size[0]),int(asset.size[1]))
	return {"made":made.keys().filter(func(n: String) -> bool: return made[n]*5 >= total),"does":does,"scale":"small" if span <= 48 else "medium" if span <= 200 else "large"}


# ---- turning it round ------------------------------------------------------------------------

## What each included part can do, with the reason when it cannot.
static func abilities(asset: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var kept: Array = asset.get("fixed",[])
	for owner: String in owners(asset):
		var row := {"owner":owner,"move":"","mirror":"","turn":""}
		match owner:
			"lights":
				if asset.lights.any(func(l: Dictionary) -> bool: return l.kind == "key"):
					row.mirror = "The sky key lights the whole map."
					row.turn = row.mirror
			"structures":
				if asset.structures.foreground.any(func(f: Dictionary) -> bool: return f.has("traversal")): row.turn = "A deck or ladder cannot lie on its side."
			"crew":
				row.mirror = "Machines have a left and a right."
				if asset.crew.any(func(a: Dictionary) -> bool: return a.has("control") and a.control.get("source","") == "policy"): row.turn = "A driven machine keeps its wheels down."
			"cast":
				row.mirror = "Machines have a left and a right."
		rows.append(row)
	for row: Dictionary in rows:
		for move: String in kept: if row[move].is_empty(): row[move] = "Its author fixed it."
	return rows


static func can(asset: Dictionary, turns: int, mirror: bool) -> String:
	# What its author lets stand only one way does not stand on its head either.
	if turns != 0 and "turn" in asset.get("fixed",[]): return "%s cannot be turned. Its author fixed it." % asset.title
	for row: Dictionary in abilities(asset):
		if mirror and not row.mirror.is_empty(): return "%s cannot be mirrored. %s" % [OWNER_NAMES[row.owner],row.mirror]
		if turns%2 and not row.turn.is_empty(): return "%s cannot be turned. %s" % [OWNER_NAMES[row.owner],row.turn]
	return ""


static func map_point(p: Vector2i, size: Vector2i, turns: int, mirror: bool) -> Vector2i:
	if mirror: p.x = size.x-1-p.x
	for i: int in turns:
		p = Vector2i(size.y-1-p.y,p.x)
		size = Vector2i(size.y,size.x)
	return p


static func map_box(box: Array, size: Vector2i, turns: int, mirror: bool) -> Array:
	var a := map_point(Vector2i(box[0],box[1]),size,turns,mirror)
	var b := map_point(Vector2i(box[0]+box[2]-1,box[1]+box[3]-1),size,turns,mirror)
	var out := [mini(a.x,b.x),mini(a.y,b.y),absi(a.x-b.x)+1,absi(a.y-b.y)+1]
	if box.size() == 5: out.append(box[4])
	return out


static func map_facing(facing: String, turns: int, mirror: bool) -> String:
	var i := FACINGS.find(facing)
	if mirror and i%2 == 0: i = 2-i
	return FACINGS[(i+turns)%4]


static func step(facing: String) -> Vector2i: return [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP][FACINGS.find(facing)]


## The cells of a socket's face. `at` is its middle, or the first of the two middles.
static func face(socket: Dictionary) -> Rect2i:
	var span := int(socket.get("span",1))
	var at := Structures.point(socket.at)
	var back := (span-1)/2
	return Rect2i(at-Vector2i(0,back),Vector2i(1,span)) if socket.facing in ["left","right"] else Rect2i(at-Vector2i(back,0),Vector2i(span,1))


static func _turn_socket(socket: Dictionary, size: Vector2i, turns: int, mirror: bool) -> void:
	var cells := face(socket)
	var box := map_box([cells.position.x,cells.position.y,cells.size.x,cells.size.y],size,turns,mirror)
	socket.facing = map_facing(socket.facing,turns,mirror)
	socket.at = [int(box[0])+(int(box[2])-1)/2,int(box[1])+(int(box[3])-1)/2]


## Why two sockets that face each other will not join. "" when they will.
static func misfit(a: Dictionary, b: Dictionary) -> String:
	if a.has("join") or b.has("join"): return "holds a tie"
	if a.kind != b.kind: return "%s does not join %s" % [a.kind,b.kind]
	var fa: String = a.get("family","")
	var fb: String = b.get("family","")
	if not fa.is_empty() and not fb.is_empty() and fa != fb: return "%s does not join %s" % [fa,fb]
	var wide := int(a.get("span",1))
	var other := int(b.get("span",1))
	if absi(wide-other) > maxi(int(a.get("give",0)),int(b.get("give",0))) and wide > 1 and other > 1: return "%d wide meets %d wide" % [wide,other]
	var sa: String = a.get("stock","any")
	var sb: String = b.get("stock","any")
	return "%s does not join %s" % [sa,sb] if sa != "any" and sb != "any" and sa != sb else ""


## What the way a piece stands does to what hangs in it: the names of what is not under its tie.
## Turned cells are not turned behaviour.
static func unhung(asset: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var loads := asset.structures.foreground.filter(func(f: Dictionary) -> bool: return f.physical and not f.joins.is_empty()) as Array
	loads.append_array(asset.structures.regions.filter(func(r: Dictionary) -> bool: return not r.get("fixed",false)))
	for load_: Dictionary in loads:
		var box := Structures.rect(load_)
		var held := false
		var under := false
		for join: Dictionary in asset.structures.joins:
			if load_.has("joins") and join.id not in load_.joins: continue
			var a := Structures.point(join.a)
			var b := Structures.point(join.b)
			if box.has_point(a) == box.has_point(b) and not load_.has("joins"): continue
			if box.has_point(a) and not box.has_point(b): a = b
			held = true
			under = under or (a.y < box.get_center().y and a.x >= box.position.x-2 and a.x < box.end.x+2)
		if held and not under: out.append(str(load_.get("name",str(load_.id).get_slice("~",0))))
	return out


## Cells beside or below its liquid that the piece itself says nothing about.
static func outlets(asset: Dictionary) -> Array:
	var out := []
	var size := size_of(asset)
	if not asset.play.cells.any(func(row: Array) -> bool: return int(row[4]) & 65535 in LIQUIDS): return out
	var raw := raster(asset.play,size)
	var seen := {}
	for i: int in raw.size():
		if raw[i] <= 0 or raw[i] & 65535 not in LIQUIDS: continue
		for way: Vector2i in [Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var c := Vector2i(i%size.x,i/size.x)+way
			if seen.has(c) or (Rect2i(Vector2i.ZERO,size).has_point(c) and raw[c.y*size.x+c.x] > 0): continue
			seen[c] = true
			out.append(c)
	return out


## A recipe says how a piece was made the way it was first made. `frame` says how it has been
## turned since: mirrored first, then turned, as everywhere. Made again it is made the first way
## and turned after, so it comes out the same. Nothing here claims that it works the same.
static func frame_of(recipe: Dictionary) -> Dictionary:
	var f: Dictionary = recipe.get("frame",{})
	return {"turns":int(f.get("turns",0)),"mirror":bool(f.get("mirror",false))}


static func frame_ok(recipe: Dictionary) -> bool:
	var f: Variant = recipe.get("frame",{"turns":0,"mirror":false})
	return f is Dictionary and Setup._keys(f,["turns","mirror"]) and Setup._integer(f.turns,0,3) and f.mirror is bool


static func set_frame(recipe: Dictionary, turns: int, mirror: bool) -> void:
	recipe.erase("frame")
	if turns == 0 and not mirror: return
	recipe.frame = {"turns":turns,"mirror":mirror}
	# A build that knows nothing of frames must not make it the wrong way round.
	recipe.version = maxi(2,int(recipe.get("version",1)))


## A way or a distance, turned with a piece; and back.
static func swing(v: Vector2i, turns: int, mirror: bool) -> Vector2i:
	if mirror: v.x = -v.x
	for i: int in turns: v = Vector2i(-v.y,v.x)
	return v


static func unswing(v: Vector2i, turns: int, mirror: bool) -> Vector2i:
	for i: int in turns: v = Vector2i(v.y,-v.x)
	return Vector2i(-v.x,v.y) if mirror else v


static func _turn_recipe(row: Dictionary, size: Vector2i, turns: int, mirror: bool) -> void:
	var recipe: Dictionary = row.recipe
	var was := frame_of(recipe)
	match recipe.get("kind",""):
		"run":
			# Its route is where the run is now. Places along it are counted the first way.
			for key: String in ["route","tees"]:
				recipe[key] = recipe[key].map(func(p: Array) -> Array:
					var q := map_point(Vector2i(p[0],p[1]),size,turns,mirror)
					return [q.x,q.y])
			if recipe.has("start"): recipe.start = map_facing(recipe.start,turns,mirror)
		"brush":
			# Where in the piece the stroke itself begins, when a hand has added to it.
			if recipe.has("off"):
				var odd: bool = was.turns%2 == 1
				recipe.off = map_box([recipe.off[0],recipe.off[1],recipe.size[1 if odd else 0],recipe.size[0 if odd else 1]],size,turns,mirror).slice(0,2)
		"mechanism": pass
		"net":
			# What it is made of stands in places, and those turn.
			load("res://scripts/worldsmith/net.gd").turned(recipe,size,turns,mirror)
			return
		"kit":
			# Its parts are made upright. Turned, it is a drawing of one.
			if turns%4 != 0 or mirror: row.erase("recipe")
			return
		"region":
			load("res://scripts/worldsmith/regions.gd").turned(recipe,size,turns,mirror)
			return
		_: row.erase("recipe"); return
	var now := Groups.turned_by(was,turns,mirror)
	set_frame(recipe,now.turns,now.mirror)


## Mirrored left to right first, then turned clockwise. {"asset":…} or {"error":…}.
static func turned(asset: Dictionary, turns: int, mirror: bool) -> Dictionary:
	turns = posmod(turns,4)
	if turns == 0 and not mirror: return {"asset":asset}
	var why := can(asset,turns,mirror)
	if not why.is_empty(): return {"error":why}
	var size := size_of(asset)
	var out := asset.duplicate(true)
	if turns%2: out.size = [size.y,size.x]
	var o := map_point(origin_of(asset),size,turns,mirror)
	out.origin = [o.x,o.y]
	var boxes := func(rows: Array) -> Array: return rows.map(func(box: Array) -> Array: return map_box(box,size,turns,mirror))
	for key: String in ["protect","clearance"]: out[key] = boxes.call(asset[key])
	for layer: Dictionary in [out.play]+out.rear.values():
		for key: String in ["cells","carve"]: layer[key] = boxes.call(layer[key])
	for socket: Dictionary in out.sockets: _turn_socket(socket,size,turns,mirror)
	for group: Dictionary in out.get("groups",[]):
		var held := Groups.rect(group).size
		for layer: String in group.masks: group.masks[layer] = Groups.pack(Groups.turned_mask(Groups.mask(group,layer),held,turns,mirror))
		group.area = map_box(group.area,size,turns,mirror)
		for device: Dictionary in group.get("gear",[]): device.box = map_box(device.box,size,turns,mirror)
		for i: int in group.lamps.size():
			var p := map_point(Vector2i(group.lamps[i][0],group.lamps[i][1]),size,turns,mirror)
			group.lamps[i] = [p.x,p.y]
		for socket: Dictionary in group.sockets: _turn_socket(socket,size,turns,mirror)
		if group.has("recipe"): _turn_recipe(group,held,turns,mirror)
	if out.has("recipe"): _turn_recipe(out,size,turns,mirror)
	if out.has("crew"): out.crew = Crew.turned(asset.crew,size,turns)
	if out.has("gear"): out.gear = Gear.turned(asset.gear,size,turns,mirror,map_box)
	for light: Dictionary in out.lights:
		var p := map_point(Vector2i(light.at[0],light.at[1]),size,turns,mirror)
		light.at = [p.x,p.y]
		light.aim = fposmod((180.0-float(light.aim) if mirror else float(light.aim))+90.0*turns,360.0)
		if mirror: light.drift = -float(light.drift)
	for join: Dictionary in out.structures.joins:
		for end: String in ["a","b"]:
			var p := map_point(Structures.point(join[end]),size,turns,mirror)
			join[end] = [p.x,p.y]
	for table: String in ["regions","foreground"]:
		for row: Dictionary in out.structures[table]: row.box = map_box(row.box,size,turns,mirror)
	for front: Dictionary in out.structures.foreground:
		if not front.has("com_x") and not front.has("com_y"): continue
		var com := Vector2(float(front.get("com_x",0.0))*(-1.0 if mirror else 1.0),float(front.get("com_y",0.0)))
		for i: int in turns: com = Vector2(-com.y,com.x)
		front.com_x = com.x
		front.com_y = com.y
	if out.has("fit"):
		# The zone follows the piece. A turn swaps the axis; running backwards swaps its ends.
		var across: bool = out.fit.axis == "x"
		var length := size.x if across else size.y
		var back := (mirror if across else false)
		for i: int in turns:
			# A clockwise turn carries x onto y as it was, and y onto x backwards.
			if not across: back = not back
			across = not across
		if back:
			out.fit.from = length-int(asset.fit.to)
			out.fit.to = length-int(asset.fit.from)
		out.fit.axis = "x" if across else "y"
		if out.fit.has("edge"):
			var edge := "up" if asset.fit.axis == "x" else "left"
			if asset.fit.edge == "far": edge = FACINGS[(FACINGS.find(edge)+2)%4]
			out.fit.edge = "near" if map_facing(edge,turns,mirror) in ["up","left"] else "far"
	return {"asset":out}


## The same piece in another rectangle, `box` in its own coordinates. Everything keeps its place.
static func framed(asset: Dictionary, box: Rect2i) -> Dictionary:
	var out := asset.duplicate(true)
	var by := -box.position
	out.size = [box.size.x,box.size.y]
	var shift := func(rows: Array) -> void: for row: Array in rows: row[0] += by.x; row[1] += by.y
	for rows: Array in [[out.origin],out.protect,out.clearance,out.play.cells,out.play.carve,out.sockets.map(func(x: Dictionary) -> Array: return x.at),out.lights.map(func(x: Dictionary) -> Array: return x.at),out.get("crew",[]).map(func(x: Dictionary) -> Array: return x.spawn)]: shift.call(rows)
	for layer: Dictionary in out.rear.values():
		shift.call(layer.cells)
		shift.call(layer.carve)
	for table: String in TABLES: for row: Dictionary in out.structures[table]: for key: String in ["a","b","box"]: if row.has(key): shift.call([row[key]])
	if out.has("gear"): out.gear = Gear.moved(out.gear,by)
	if out.has("groups"): out.groups = out.groups.map(func(g: Dictionary) -> Dictionary: return Groups.moved(g,by))
	if out.has("recipe") and out.recipe.has("off"): shift.call([out.recipe.off])
	out.erase("fit")
	return out


# ---- fitting ---------------------------------------------------------------------------------

## `fit` is the author's declaration: along `axis`, the cells from..to are one module, and may
## stand least..most times. Everything else keeps its real size. With `step`, each further module
## loses that many cells from one `edge`, so a branch may taper. Nothing is ever stretched.
static func fit_problem(asset: Dictionary) -> String:
	var fit: Variant = asset.fit
	if not fit is Dictionary or not Setup._keys(fit,["axis","from","to","least","most"]+(["step","edge"] if fit.has("step") else [])): return "Invalid fitting rule."
	if fit.axis not in ["x","y"]: return "Invalid fitting rule."
	var along := int(asset.size[0 if fit.axis == "x" else 1])
	var across := int(asset.size[1 if fit.axis == "x" else 0])
	if not Setup._integer(fit.from,0,along-1) or not Setup._integer(fit.to,int(fit.from)+1,along) or not Setup._integer(fit.least,1,1) or not Setup._integer(fit.most,2,64): return "The repeating module must lie on the piece and repeat 1–64 times."
	if along+(int(fit.most)-1)*(int(fit.to)-int(fit.from)) > SIDE: return "At its longest the piece would pass %d cells." % SIDE
	if fit.has("step") and (fit.edge not in ["near","far"] or not Setup._integer(fit.step,1,64) or int(fit.step)*(int(fit.most)-1) >= across): return "The taper would use the module up."
	var k := 0 if fit.axis == "x" else 1
	if asset.has("gear"):
		for row: Dictionary in Gear.rows(asset.gear)+asset.gear.get("links",[]).map(func(l: Dictionary) -> Dictionary: return {"kind":"link","box":l.at}):
			if maxi(row.box[k],int(fit.from)) < mini(row.box[k]+row.box[k+2],int(fit.to)): return "A liquid device cannot be repeated. Keep it outside the module."
	var crosses := func(from: int, to: int) -> bool: # partly in the module
		var inside := maxi(from,int(fit.from)) < mini(to,int(fit.to))
		return inside and (from < int(fit.from) or to > int(fit.to))
	for join: Dictionary in asset.structures.joins:
		if crosses.call(mini(join.a[k],join.b[k]),maxi(join.a[k],join.b[k])+1): return "Tie %s crosses the edge of the repeating module." % join.id
	for front: Dictionary in asset.structures.foreground:
		if crosses.call(int(front.box[k]),int(front.box[k])+int(front.box[k+2])): return "%s would have to stretch. Keep it whole, inside or outside the module." % front.id
	return ""


static func modules(asset: Dictionary, count_: int) -> Dictionary:
	if not asset.has("fit"): return {"asset":asset} if count_ == 1 else {"error":"This piece has one size."}
	var fit: Dictionary = asset.fit
	if count_ < int(fit.least) or count_ > int(fit.most): return {"error":"This piece takes %d–%d modules." % [int(fit.least),int(fit.most)]}
	if count_ == 1: return {"asset":asset}
	if asset.has("crew"): return {"error":"Machines are not repeated with a length. Leave them out, or keep one module."}
	var k := 0 if fit.axis == "x" else 1
	var from := int(fit.from)
	var to := int(fit.to)
	var period := to-from
	var more := (count_-1)*period
	var size := size_of(asset)
	var step := int(fit.get("step",0))
	var out := asset.duplicate(true)
	out.size[k] = size[k]+more
	# Before the module as it stands, the module again and again, and the rest moved along.
	var spread := func(rows: Array) -> Array:
		var made := []
		for box: Array in rows:
			var a := int(box[k])
			var b := a+int(box[k+2])
			if step == 0 and a <= from and b >= to:
				var whole := box.duplicate()
				whole[k+2] = b-a+more
				made.append(whole)
				continue
			for part: Array in [[a,mini(b,from),0],[maxi(a,to),b,more]]:
				if part[0] >= part[1]: continue
				var piece := box.duplicate()
				piece[k] = part[0]+part[2]
				piece[k+2] = part[1]-part[0]
				made.append(piece)
			var lo := maxi(a,from)
			var hi := mini(b,to)
			if lo >= hi: continue
			for i: int in count_:
				var piece := box.duplicate()
				piece[k] = lo+i*period
				piece[k+2] = hi-lo
				if step > 0 and i > 0:
					var j := 1-k
					var near := maxi(int(box[j]),step*i if fit.edge == "near" else 0)
					var far := mini(int(box[j])+int(box[j+2]),size[j]-(step*i if fit.edge == "far" else 0))
					if near >= far: continue
					piece[j] = near
					piece[j+2] = far-near
				made.append(piece)
		return made
	for key: String in ["protect","clearance"]: out[key] = spread.call(asset[key])
	for layer: Dictionary in [out.play]+out.rear.values():
		for key: String in ["cells","carve"]: layer[key] = spread.call(layer[key])
	# Points and rows with a name: one each outside, one a module inside.
	var shifts := func(at: int) -> Array:
		if at < from: return [0]
		if at >= to: return [more]
		return range(0,count_*period,period)
	if int(out.origin[k]) >= to: out.origin[k] += more
	if out.has("gear"):
		for row: Array in out.gear.valves+[out.gear.drain,out.gear.nozzle]+out.gear.get("links",[]).map(func(l: Dictionary) -> Array: return l.at): if not row.is_empty() and int(row[k]) >= to: row[k] += more
	out.lights = []
	for light: Dictionary in asset.lights:
		for by: int in shifts.call(int(light.at[k])):
			var copy := light.duplicate(true)
			copy.at[k] += by
			out.lights.append(copy)
	if out.lights.size() > Lights.MOST: return {"error":"%d modules would need %d lamps. A map holds %d." % [count_,out.lights.size(),Lights.MOST]}
	var suffix := func(id: String, by: int) -> String: return id if by == 0 else id.left(56)+"#%d" % (by/period+1)
	out.sockets = []
	for socket: Dictionary in asset.sockets:
		var all: Array = shifts.call(int(socket.at[k]))
		for by: int in all:
			var copy := socket.duplicate(true)
			copy.at[k] += by
			if all.size() > 1:
				copy.id = suffix.call(str(socket.id).left(36),by)
				if copy.has("join"): copy.join = suffix.call(socket.join,by)
			out.sockets.append(copy)
	out.structures.joins = []
	for join: Dictionary in asset.structures.joins:
		var all: Array = shifts.call(int(join.b[k]))
		for by: int in all:
			var copy := join.duplicate(true)
			copy.a[k] += by
			copy.b[k] += by
			if all.size() > 1: copy.id = suffix.call(join.id,by)
			out.structures.joins.append(copy)
	out.structures.foreground = []
	for front: Dictionary in asset.structures.foreground:
		var all: Array = shifts.call(int(front.box[k]))
		for by: int in all:
			var copy := front.duplicate(true)
			copy.box[k] += by
			if all.size() > 1:
				copy.id = suffix.call(front.id,by)
				copy.joins = front.joins.map(func(id: String) -> String: return suffix.call(id,by))
			out.structures.foreground.append(copy)
	out.structures.regions = []
	for region: Dictionary in asset.structures.regions:
		var made: Array = spread.call([region.box])
		for i: int in made.size():
			var copy := region.duplicate(true)
			copy.box = made[i]
			if i > 0: copy.id = str(region.id).left(56)+"#%d" % (i+1)
			out.structures.regions.append(copy)
	out.erase("fit")
	out.erase("recipe")
	out.erase("groups")          # a lengthened piece is one piece
	if out.has("knobs"):
		var lamps := {}
		var n := 0
		for i: int in asset.lights.size():
			lamps[str(i)] = []
			for by: int in shifts.call(int(asset.lights[i].at[k])):
				lamps[str(i)].append(str(n))
				n += 1
		for knob: Dictionary in out.knobs:
			var ids := []
			for id: String in knob.ids:
				if knob.part == "lights": ids.append_array(lamps.get(id,[]))
				else: for row: Dictionary in out.structures[knob.part]: if row.id == id or str(row.id).begins_with(id+"#"): ids.append(row.id)
			knob.ids = ids
	var why := problem(out)
	return {"error":"At %d modules: %s" % [count_,why]} if not why.is_empty() else {"asset":out}


# ---- cells -----------------------------------------------------------------------------------

const ABSENT := -1

## Row by row, what the piece has to say about each cell: nothing (-1), open (0) or a value.
static func raster(layer: Dictionary, size: Vector2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size.x*size.y)
	out.fill(ABSENT)
	for group: Array in [layer.carve,layer.cells]:
		for box: Array in group:
			var value := int(box[4]) if box.size() == 5 else 0
			for y: int in range(box[1],box[1]+box[3]):
				var at := y*size.x
				for x: int in range(at+box[0],at+box[0]+box[2]): out[x] = value
	return out


## The flat authored colours, for shelves and headless checks. A real view replaces it when there is one.
static func picture(asset: Dictionary, most := 192) -> Image:
	var size := size_of(asset)
	var image := Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	image.fill(Color("0b141c"))
	for id: String in REAR:
		if not asset.rear.has(id): continue
		for box: Array in asset.rear[id].cells: image.fill_rect(rect(box),ink(int(box[4])).darkened({"background":0.62,"scripted":0.34,"effects":0.15}[id]))
	for box: Array in asset.play.cells: image.fill_rect(rect(box),ink(int(box[4])))
	for front: Dictionary in asset.structures.foreground: if front.physical: image.fill_rect(rect(front.box),ink(int(front.material)).lightened(0.08))
	for actor: Dictionary in asset.get("crew",[]): for c: Vector2i in Crew.cells(actor): if Rect2i(Vector2i.ZERO,size).has_point(c): image.set_pixelv(c,Color("75d9c6"))
	for light: Dictionary in asset.lights: image.fill_rect(Rect2i(int(light.at[0])-2,int(light.at[1])-2,5,5),Color.html(light.colour))
	var factor := minf(1.0,float(most)/maxi(size.x,size.y))
	if factor < 1.0: image.resize(maxi(1,roundi(size.x*factor)),maxi(1,roundi(size.y*factor)),Image.INTERPOLATE_LANCZOS)
	return image


static func ink(value: int) -> Color:
	var finish := CyberMaterialFinish.finish_of(value)
	var colour := Color.hex(CyberMaterialFinish.ROWS[finish-1][6] if finish else CyberMaterialAppearanceLut.BASE_RGBA8[CyberMaterialFinish.material_of(value)])
	colour.a = 1.0
	return colour


## Runs of one value, row by row and left to right, later rectangles over earlier ones. What an
## opening says is 0. A wide, thin piece costs what it is made of and not what it spans.
static func spans(layer: Dictionary) -> Array:
	const OPEN := 1 << 24
	var rows: Array = layer.carve.map(func(box: Array) -> Array: return [box[0],box[1],box[2],box[3],OPEN])+layer.cells
	if rows.is_empty(): return []
	var made := Setup._rectangles_boxes({"edits":rows})
	if not made.has("runs"): return []
	var lines := {}
	for i: int in range(0,made.runs.size(),5):
		var value := int(made.runs[i+4])
		for y: int in range(made.runs[i+1],made.runs[i+1]+made.runs[i+3]):
			if not lines.has(y): lines[y] = []
			lines[y].append([y,int(made.runs[i]),int(made.runs[i+2]),0 if value == OPEN else value])
	var order := lines.keys()
	order.sort()
	var out := []
	for y: int in order:
		lines[y].sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
		out.append_array(lines[y])
	return out


# ---- pieces of pieces ------------------------------------------------------------------------

## The group a whole asset makes when it is put down, in the asset's own coordinates.
static func as_group(asset: Dictionary, id: String, parent := "") -> Dictionary:
	var size := size_of(asset)
	var masks := {}
	for layer: String in ["play"]+REAR:
		var rows: Array = asset.play.cells if layer == "play" else asset.rear.get(layer,{"cells":[]}).cells
		if not rows.is_empty(): masks[layer] = Groups.pack(Groups.cover(rows,size))
	var s: Dictionary = asset.structures
	var ids := func(rows: Array) -> Array: return rows.map(func(r: Dictionary) -> String: return r.id)
	var out := {"id":id,"title":asset.title,"parent":parent,"area":[0,0,size.x,size.y],"masks":masks,"ties":ids.call(s.joins),"hung":ids.call(s.foreground),"zones":ids.call(s.regions),
		"lamps":asset.lights.map(func(l: Dictionary) -> Array: return l.at.duplicate()),"sockets":asset.sockets.filter(func(x: Dictionary) -> bool: return not x.has("join")).duplicate(true)}
	if asset.has("crew"): out["crew"] = asset.crew.map(func(a: Dictionary) -> int: return int(a.id))
	if asset.has("gear"): out["gear"] = Gear.naming(asset.gear)
	for key: String in ["knobs","recipe"]: if asset.has(key): out[key] = Groups.plain(asset[key]) if key == "recipe" else asset[key].duplicate(true)
	return out


## Several pieces as one, each still a piece inside it. `parts`: [{asset, at}]. {"asset"} or {"error"}.
static func compose(title: String, parts: Array) -> Dictionary:
	if parts.is_empty(): return {"error":"Nothing to put together."}
	var area := Rect2i(parts[0].at,size_of(parts[0].asset))
	for part: Dictionary in parts: area = area.merge(Rect2i(part.at,size_of(part.asset)))
	if area.size.x > SIDE or area.size.y > SIDE: return {"error":"Together they would span more than %d cells." % SIDE}
	var out := fresh(title,area.size)
	out.category = parts[0].asset.category
	out.tags = parts[0].asset.tags.duplicate()
	out.groups = []
	var taken := {}               # layer -> y -> runs laid so far
	var open := []
	for n: int in parts.size():
		var asset: Dictionary = parts[n].asset
		var by: Vector2i = parts[n].at-area.position
		for layer: String in ["play"]+REAR:
			var held: Dictionary = asset.play if layer == "play" else asset.rear.get(layer,{})
			if held.is_empty(): continue
			for run: Array in spans({"cells":held.cells,"carve":[]}):
				var y: int = run[0]+by.y
				var key := "%s:%d" % [layer,y]
				if not taken.has(key): taken[key] = []
				var x: int = run[1]+by.x
				for other: Array in taken[key]:
					if layer == "play" and x < other[1] and other[0] < x+run[2] and other[2] != run[3]: return {"error":"%s and another part would stand in the same place." % asset.title}
				if layer == "play": taken[key].append([x,x+run[2],run[3]])
			if layer != "play" and not out.rear.has(layer): out.rear[layer] = {"cells":[],"carve":[],"depth":held.depth,"opacity":held.opacity}
			var to: Dictionary = out.play if layer == "play" else out.rear[layer]
			for key: String in ["cells","carve"]:
				for box: Array in held[key]:
					var copy := box.duplicate()
					copy[0] += by.x
					copy[1] += by.y
					to[key].append(copy)
		var names := {}
		for actor: Dictionary in asset.get("crew",[]):
			var copy := actor.duplicate(true)
			copy.id = out.get("crew",[]).size()+1
			names["crew:%d" % int(actor.id)] = copy.id
			copy.spawn = [float(actor.spawn[0])+by.x,float(actor.spawn[1])+by.y]
			var links: Dictionary = copy.get("control",{}).get("ambient",{}).get("relations",{})
			if int(links.get("peer_id",-1)) != -1: links.peer_id = copy.id-int(actor.id)+int(links.peer_id)
			if not out.has("crew"): out["crew"] = []
			out.crew.append(copy)
		if asset.has("gear"):
			var held := Gear.planned(out.get("gear",{}),[],Gear.moved(asset.gear,by),Vector2i.ZERO)
			if held.has("error"): return {"error":"%s: %s" % [asset.title,str(held.error).replace("This map","The piece")]}
			out["gear"] = held.after
		stamp(out)
		for table: String in TABLES: for row: Dictionary in asset.structures[table]: names[row.id] = str(row.id).get_slice("~",0).left(44)+"~p%d" % n
		for table: String in TABLES:
			for row: Dictionary in asset.structures[table]:
				var copy := row.duplicate(true)
				copy.id = names[row.id]
				for key: String in ["a","b","box"]:
					if copy.has(key):
						copy[key][0] += by.x
						copy[key][1] += by.y
				if copy.has("joins"): copy.joins = copy.joins.map(func(id: String) -> String: return names[id])
				out.structures[table].append(copy)
		for rule: Dictionary in asset.structures.materials:
			if not out.structures.materials.any(func(r: Dictionary) -> bool: return int(r.material) == int(rule.material)): out.structures.materials.append(rule.duplicate(true))
		for light: Dictionary in asset.lights:
			var copy := light.duplicate(true)
			copy.at = [copy.at[0]+by.x,copy.at[1]+by.y]
			out.lights.append(copy)
		for box: Array in asset.protect: out.protect.append([box[0]+by.x,box[1]+by.y,box[2],box[3]])
		for box: Array in asset.clearance: out.clearance.append([box[0]+by.x,box[1]+by.y,box[2],box[3]])
		var whole := Groups.moved(as_group(asset,"part%d" % n),by)
		var inner: Array = asset.get("groups",[]).map(func(g: Dictionary) -> Dictionary:
			var copy := Groups.moved(g,by)
			copy.id = "part%d/%s" % [n,str(g.id).right(40)]
			copy.parent = "part%d" % n if g.parent.is_empty() else "part%d/%s" % [n,str(g.parent).right(40)]
			return copy)
		for group: Dictionary in [whole]+inner:
			for key: String in ["ties","hung","zones"]: group[key] = group[key].map(func(id: String) -> String: return names.get(id,id))
			if group.has("crew"): group.crew = group.crew.map(func(id: int) -> int: return names.get("crew:%d" % id,id))
			for knob: Dictionary in group.get("knobs",[]):
				if knob.part == "crew": knob.ids = knob.ids.map(func(id: String) -> String: return "crew:%d" % names.get(id,0))
				elif knob.part not in ["lights","gear"]: knob.ids = knob.ids.map(func(id: String) -> String: return names.get(id,id))
				if knob.has("with"): knob.with = names.get(knob.with,knob.with)
			out.groups.append(group)
		for socket: Dictionary in asset.sockets:
			var copy := socket.duplicate(true)
			copy.at = [copy.at[0]+by.x,copy.at[1]+by.y]
			if copy.has("join"): copy.join = names[copy.join]
			copy.id = "%d %s" % [n+1,str(copy.id).left(34)]
			open.append(copy)
	if out.lights.size() > Lights.MOST: return {"error":"Together they would need %d lamps. A map holds %d." % [out.lights.size(),Lights.MOST]}
	# What two parts make of each other is no longer a place to join.
	for a: Dictionary in open:
		if not open.any(func(b: Dictionary) -> bool: return mates(a,b)) and out.sockets.size() < MOST_SOCKETS: out.sockets.append(a)
	out.origin = [area.size.x/2,area.size.y/2]
	# What one part may not do, the whole may not do with it in it.
	var kept := {}
	for part: Dictionary in parts: for move: String in part.asset.get("fixed",[]): kept[move] = true
	if not kept.is_empty(): out["fixed"] = kept.keys()
	var why := problem(out)
	return {"error":why} if not why.is_empty() else {"asset":canonical(out)}


static func mates(a: Dictionary, b: Dictionary) -> bool:
	return not a.has("join") and not b.has("join") and Structures.point(a.at)+step(a.facing) == Structures.point(b.at) and b.facing == FACINGS[(FACINGS.find(a.facing)+2)%4] and misfit(a,b).is_empty()


# ---- settings --------------------------------------------------------------------------------

static func knobs_problem(knobs: Variant, asset: Dictionary) -> String:
	if not knobs is Array or knobs.size() > 16: return "Use up to 16 settings."
	for knob: Variant in knobs:
		if not knob is Dictionary or not Setup._keys(knob,["label","part","ids","field","least","most","value"]+(["with"] if knob.has("with") else [])): return "Invalid setting."
		if not _words(knob.label,32) or not SETTINGS.has(knob.part) or knob.field not in SETTINGS[knob.part] or not knob.ids is Array or knob.ids.is_empty(): return "Invalid setting."
		for key: String in ["least","most","value"]: if not Setup._number(knob[key],-100000.0,100000.0): return "Invalid setting."
		if knob.least >= knob.most or knob.value < knob.least or knob.value > knob.most: return "%s has no range." % knob.label
		for id: Variant in knob.ids:
			if knob.part == "lights":
				if not id is String or not id.is_valid_int() or int(id) < 0 or int(id) >= asset.lights.size(): return "%s sets a lamp that is not there." % knob.label
			elif knob.part == "crew":
				if not asset.get("crew",[]).any(func(a: Dictionary) -> bool: return "crew:%d" % int(a.id) == id): return "%s sets a machine that is not there." % knob.label
			elif knob.part == "gear":
				if not Gear.can_set(str(id),knob.field) or Gear.read(asset.get("gear",{}),str(id),knob.field) == null: return "%s sets a device that is not there." % knob.label
			elif not asset.structures[knob.part].any(func(r: Dictionary) -> bool: return r.id == id): return "%s sets a part that is not there." % knob.label
		if (knob.field == "linked") != knob.has("with") or (knob.has("with") and not asset.structures.joins.any(func(r: Dictionary) -> bool: return r.id == knob.with)): return "%s links a tie that is not there." % knob.label
	return ""


## A row with one setting made. The same for a piece in hand and for one that already stands.
static func set_row(row: Dictionary, knob: Dictionary, value: float) -> void:
	if knob.field == "linked":
		if value >= 0.5 and knob.with not in row.joins: row.joins.append(knob.with)
		elif value < 0.5: row.joins.erase(knob.with)
	elif knob.part == "crew": row.options[knob.field] = value
	else: row[knob.field] = value


static func tuned(asset: Dictionary, values: Dictionary) -> Dictionary:
	if values.is_empty() or not asset.has("knobs"): return asset
	var out := asset.duplicate(true)
	for i: int in out.knobs.size():
		var knob: Dictionary = out.knobs[i]
		if not values.has(i): continue
		knob.value = clampf(float(values[i]),knob.least,knob.most)
		for id: String in knob.ids:
			if knob.part == "gear": Gear.write(out.gear,id,knob.field,knob.value)
			elif knob.part == "lights": set_row(out.lights[int(id)],knob,knob.value)
			elif knob.part == "crew":
				for actor: Dictionary in out.get("crew",[]): if "crew:%d" % int(actor.id) == id: set_row(actor,knob,knob.value)
			else: for row: Dictionary in out.structures[knob.part]: if row.id == id: set_row(row,knob,knob.value)
	return out


# ---- what a piece is for ---------------------------------------------------------------------

## The families it joins and its part in each: run, corner, tee, cross or end, from where its
## sockets face. {family: role}.
static func roles(asset: Dictionary) -> Dictionary:
	var faces := {}
	for socket: Dictionary in asset.sockets:
		if socket.has("join") or socket.kind not in ["edge","pipe","decor"] or str(socket.get("family","")).is_empty(): continue
		if not faces.has(socket.family): faces[socket.family] = []
		faces[socket.family].append(FACINGS.find(socket.facing))
	var out := {}
	for family: String in faces:
		var ways: Array = faces[family]
		if faces.size() > 1: out[family] = "change"; continue      # from one family to another
		match ways.size():
			1: out[family] = "end"
			2: out[family] = "run" if absi(ways[0]-ways[1]) == 2 else "corner" if ways[0] != ways[1] else ""
			3: out[family] = "tee"
			4: out[family] = "cross"
			_: out[family] = ""
	return out
