extends RefCounted

## Two forms of one piece: what differs, in the parts an author thinks in, and a form that takes
## some of those parts from the one and the rest from the other. Nothing here reads or writes a
## map or a shelf.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")

## shape: what is solid, its ties, zones and sockets. look: the finish of what is solid in both.
## rear: what is drawn behind. lamps. settings: what each setting comes as.
const PARTS := {"shape":"Shape","look":"Finish","rear":"Behind","lamps":"Lamps","settings":"Settings"}


static func _rows(a: Array, b: Array) -> Array:
	var x := a.map(func(r: Dictionary) -> String: return JSON.stringify(r,"",true))
	var y := b.map(func(r: Dictionary) -> String: return JSON.stringify(r,"",true))
	return [y.filter(func(s: String) -> bool: return s not in x).size(),x.filter(func(s: String) -> bool: return s not in y).size()]


# The same structure rows without what a setting may change, so the two are told apart.
static func _bare(asset: Dictionary, table: String) -> Array:
	return asset.structures[table].map(func(row: Dictionary) -> Dictionary:
		var out := row.duplicate(true)
		for knob: Dictionary in asset.get("knobs",[]):
			if knob.part != table or row.id not in knob.ids: continue
			if knob.field == "linked": out.joins.erase(knob.with)
			else: out.erase(knob.field)
		return out)


static func _lamps(asset: Dictionary) -> Array:
	var out: Array = asset.lights.duplicate(true)
	for knob: Dictionary in asset.get("knobs",[]): if knob.part == "lights": for id: String in knob.ids: if int(id) < out.size(): out[int(id)].erase(knob.field)
	return out


## {part: a line in words}, for the parts that differ from `a` to `b`. Empty when none does.
static func differences(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	var from := Assembly.size_of(a)
	var to := Assembly.size_of(b)
	var shape := PackedStringArray()
	if from != to: shape.append("%d × %d, was %d × %d" % [to.x,to.y,from.x,from.y])
	var x := Assembly.raster(a.play,from)
	var y := Assembly.raster(b.play,to)
	var came := 0
	var went := 0
	var stock := 0
	var look := 0
	for j: int in maxi(from.y,to.y): for i: int in maxi(from.x,to.x):
		var v := maxi(0,x[j*from.x+i]) if i < from.x and j < from.y else 0
		var w := maxi(0,y[j*to.x+i]) if i < to.x and j < to.y else 0
		if v == w: continue
		if v == 0: came += 1
		elif w == 0: went += 1
		elif (v & 65535) != (w & 65535): stock += 1
		else: look += 1
	if came+went > 0: shape.append("%d cells come, %d go" % [came,went])
	if stock > 0: shape.append("%d of another stock" % stock)
	for table: Array in [["joins","ties"],["foreground","hung"],["regions","zones"]]:
		var n := _rows(_bare(a,table[0]),_bare(b,table[0]))
		if n[0]+n[1] > 0: shape.append("%s +%d −%d" % [table[1],n[0],n[1]])
	var joints := _rows(a.sockets,b.sockets)
	if joints[0]+joints[1] > 0: shape.append("sockets +%d −%d" % [joints[0],joints[1]])
	if not shape.is_empty(): out["shape"] = ", ".join(shape)
	if look > 0: out["look"] = "%d cells in another finish" % look
	var behind := PackedStringArray()
	for id: String in Assembly.REAR:
		var p: Array = a.rear[id].cells if a.rear.has(id) else []
		var q: Array = b.rear[id].cells if b.rear.has(id) else []
		if p != q: behind.append("%s %d → %d cells" % [Assembly.OWNER_NAMES[id].to_lower(),Assembly.count(p),Assembly.count(q)])
	if not behind.is_empty(): out["rear"] = ", ".join(behind)
	var lit := _rows(_lamps(a),_lamps(b))
	if lit[0]+lit[1] > 0: out["lamps"] = "%d lamps, was %d" % [b.lights.size(),a.lights.size()] if a.lights.size() != b.lights.size() else "%d set otherwise" % lit[0]
	var set_ := PackedStringArray()
	for knob: Dictionary in b.get("knobs",[]):
		var was: Array = a.get("knobs",[]).filter(func(k: Dictionary) -> bool: return k.label == knob.label)
		if was.is_empty(): set_.append(knob.label+" is new")
		elif not is_equal_approx(float(was[0].value),float(knob.value)): set_.append("%s %s, was %s" % [knob.label,knob.value,was[0].value])
	for knob: Dictionary in a.get("knobs",[]): if not b.get("knobs",[]).any(func(k: Dictionary) -> bool: return k.label == knob.label): set_.append(knob.label+" is gone")
	if not set_.is_empty(): out["settings"] = ", ".join(set_)
	return out


static func words(found: Dictionary) -> String:
	if found.is_empty(): return "Nothing drawn or set is different."
	return "\n".join(found.keys().map(func(k: String) -> String: return "%s: %s" % [PARTS[k],found[k]]))


## The older form with the ticked parts of the newer. {"asset"} or {"error"}.
static func mixed(old: Dictionary, new: Dictionary, take: Array) -> Dictionary:
	var found := differences(old,new)
	if found.keys().all(func(k: String) -> bool: return k in take): return {"asset":new}
	if not found.keys().any(func(k: String) -> bool: return k in take): return {"asset":old}
	var size := Assembly.size_of(old)
	# A part of one size does not lie on a body of another.
	if size != Assembly.size_of(new): return {"error":"Its size changed, so it can only be taken whole."}
	var out := (new if "shape" in take else old).duplicate(true)
	out.title = new.title
	# Neither recipe says how this was made.
	out.erase("recipe")
	if ("shape" in take) != ("look" in take):
		var x := Assembly.raster(old.play,size)
		var y := Assembly.raster(new.play,size)
		var body := y if "shape" in take else x
		var skin := x if "shape" in take else y
		for i: int in body.size():
			body[i] = maxi(0,body[i])
			if body[i] > 0 and skin[i] > 0 and (body[i] & 65535) == (skin[i] & 65535): body[i] = skin[i]
		out.play.cells = Foundry.pack(body,size)
	out.rear = (new if "rear" in take else old).rear.duplicate(true)
	var lamps: Dictionary = new if "lamps" in take else old
	if out.lights != lamps.lights:
		out.lights = lamps.lights.duplicate(true)
		# Their settings name them by their turn in this very list.
		var knobs: Array = out.get("knobs",[]).filter(func(k: Dictionary) -> bool: return k.part != "lights")+lamps.get("knobs",[]).filter(func(k: Dictionary) -> bool: return k.part == "lights")
		if knobs.is_empty(): out.erase("knobs")
		else: out.knobs = knobs.duplicate(true)
		for group: Dictionary in out.get("groups",[]): group.lamps = []
	var values := {}
	var wanted: Dictionary = new if "settings" in take else old
	for i: int in out.get("knobs",[]).size(): for knob: Dictionary in wanted.get("knobs",[]): if knob.label == out.knobs[i].label: values[i] = knob.value
	out = Assembly.tuned(out,values)
	var why := Assembly.problem(out)
	return {"error":"These parts do not go together: "+why} if not why.is_empty() else {"asset":Assembly.canonical(out)}
