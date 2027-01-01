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
const FORMAT := "cybersand-assembly"
const VERSION := 1
const BYTES := 4*1024*1024
const SIDE := 2048
const AREA := 1048576
const CELLS := 262144                 # what one PAINT request takes, and so the most a layer may carry
const REAR := ["background","scripted","effects"]      # back to front, as they are drawn
const FACINGS := ["right","down","left","up"]          # clockwise
const SOCKETS := ["support","edge","pipe","decor"]
const TABLES := ["regions","joins","foreground"]
const MOST_SOCKETS := 32
const MARGIN := 2048                  # a tie may reach this far out of the piece to what holds it
const KEYS := ["format","version","looks","title","note","category","tags","size","origin","sockets","protect","clearance",
	"play","rear","lights","structures","left_out","provenance"]
const OPTIONAL := ["surfaces","cast","fit","fixed"]
const MOVES := ["mirror","turn"]


static func fresh(title: String, size: Vector2i) -> Dictionary:
	return {"format":FORMAT,"version":VERSION,"looks":CyberMaterialFinish.VERSION,"title":title,"note":"","category":"Unsorted","tags":[],
		"size":[size.x,size.y],"origin":[0,0],"sockets":[],"protect":[],"clearance":[],"play":{"cells":[],"carve":[]},"rear":{},"lights":[],
		"structures":{"materials":[],"regions":[],"joins":[],"foreground":[]},"left_out":[],"provenance":{}}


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
	if asset.has("fixed") and (not asset.fixed is Array or not asset.fixed.all(func(v: Variant) -> bool: return v in MOVES)): return "Unknown transform restriction."
	if asset.has("fit"):
		why = fit_problem(asset)
		if not why.is_empty(): return why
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
		if not socket is Dictionary or not Setup._keys(socket,["id","at","facing","kind"]+(["join","material"] if socket.has("join") else [])): return "Invalid socket."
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
		if socket.has("material"): socket.material = int(socket.material)
	for key: String in ["extent","region"]: if out.provenance.get(key) is Array: out.provenance[key] = Array(PackedInt32Array(out.provenance[key]))
	out.lights = Lights.canonical(out.lights)
	var doc: Dictionary = out.structures.merged({"version":1})
	Structures.canonical(doc)
	doc.erase("version")
	out.structures = doc
	if out.has("surfaces"): out.surfaces = CyberMaterialSurface.canonical(out.surfaces)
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

const OWNER_NAMES := {"play":"Play material","background":"Background","scripted":"Rear architecture","effects":"Effects","lights":"Lamps","structures":"Ties and supports","surfaces":"Surface tuning","cast":"Cast"}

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
			_: out.rear.erase(owner)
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
	return out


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
			"cast":
				row.mirror = "Machines have a left and a right."
		rows.append(row)
	for row: Dictionary in rows:
		for move: String in kept: if row[move].is_empty(): row[move] = "Its author fixed it."
	return rows


static func can(asset: Dictionary, turns: int, mirror: bool) -> String:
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
	for socket: Dictionary in out.sockets:
		var p := map_point(Structures.point(socket.at),size,turns,mirror)
		socket.at = [p.x,p.y]
		socket.facing = map_facing(socket.facing,turns,mirror)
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
	for front: Dictionary in asset.structures.foreground: image.fill_rect(rect(front.box),ink(int(front.material)).lightened(0.08))
	for light: Dictionary in asset.lights: image.fill_rect(Rect2i(int(light.at[0])-2,int(light.at[1])-2,5,5),Color.html(light.colour))
	var factor := minf(1.0,float(most)/maxi(size.x,size.y))
	if factor < 1.0: image.resize(maxi(1,roundi(size.x*factor)),maxi(1,roundi(size.y*factor)),Image.INTERPOLATE_LANCZOS)
	return image


static func ink(value: int) -> Color:
	var finish := CyberMaterialFinish.finish_of(value)
	var colour := Color.hex(CyberMaterialFinish.ROWS[finish-1][6] if finish else CyberMaterialAppearanceLut.BASE_RGBA8[CyberMaterialFinish.material_of(value)])
	colour.a = 1.0
	return colour
