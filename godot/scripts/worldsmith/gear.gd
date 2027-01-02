extends RefCounted

## Liquid devices as part of a piece: valves, a drain, a nozzle with its supply, and the links by
## which the World itself works them. A piece keeps them in the very form their owner has in a
## start (`workbench_liquid_equipment.gd`), measured from its corner, and that owner's own check
## judges them. A map has one circuit: up to eight valves, one drain and one nozzle. So a device
## may not fit where a piece is put, and that is said, never worked round.
##
## The map knows a device by what it is and where it stands. A remembered piece names its own the
## same way: [{"kind","box","name"}]. A valve keeps its number when its piece is moved or made
## again, since keys and course steps go by that.
const Equipment = preload("res://scripts/workbench_liquid_equipment.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const KEY := "gear"
const KINDS := ["valve","drain","nozzle"]
const TITLES := {"valve":"Valve","drain":"Drain","nozzle":"Nozzle"}
const ROOM := 8                     # the owner keeps devices a little way in from the edge of a map
const MOST := Equipment.MAX_VALVES
const DO := {"drain":"drain","nozzle":"nozzle"}


static func rect(box: Array) -> Rect2i: return Rect2i(int(box[0]),int(box[1]),int(box[2]),int(box[3]))
static func empty(config: Dictionary) -> bool: return config.is_empty() or (config.valves.is_empty() and config.drain.is_empty() and config.nozzle.is_empty())


## Every device of a circuit: [{"kind","box","index"}]. A nozzle is where its muzzle is.
static func rows(config: Dictionary) -> Array:
	var out := []
	if config.is_empty(): return out
	for i: int in config.valves.size(): out.append({"kind":"valve","box":config.valves[i].slice(0,4).map(func(n: Variant) -> int: return int(n)),"index":i})
	if not config.drain.is_empty(): out.append({"kind":"drain","box":config.drain.slice(0,4).map(func(n: Variant) -> int: return int(n)),"index":0})
	if not config.nozzle.is_empty(): out.append({"kind":"nozzle","box":[int(config.nozzle[0]),int(config.nozzle[1]),1,1],"index":0})
	return out


static func key_of(row: Dictionary) -> String: return "%s:%d,%d,%d,%d" % ([row.kind]+row.box)
static func do_of(row: Dictionary) -> String: return DO.get(row.kind,"valve %d" % row.index)


static func line(config: Dictionary) -> String:
	var out := PackedStringArray()
	if not config.valves.is_empty(): out.append("%d valve%s" % [config.valves.size(),"" if config.valves.size() == 1 else "s"])
	if not config.drain.is_empty(): out.append("a drain")
	if not config.nozzle.is_empty(): out.append("a nozzle")
	if config.has("links"): out.append("%d link%s" % [config.links.size(),"" if config.links.size() == 1 else "s"])
	return " · ".join(out)


# ---- as part of a piece ----------------------------------------------------------------------

## The same circuit somewhere else.
static func moved(config: Dictionary, by: Vector2i) -> Dictionary:
	var out := config.duplicate(true)
	for row: Array in out.valves+[out.drain,out.nozzle]+out.get("links",[]).map(func(l: Dictionary) -> Array: return l.at):
		if row.is_empty(): continue
		row[0] += by.x
		row[1] += by.y
	return out


## "" for a sound block, as its owner judges it.
static func problem(config: Variant, size: Vector2i) -> String:
	if not config is Dictionary or not config.get("valves") is Array or not config.get("drain") is Array or not config.get("nozzle") is Array: return "Unreadable liquid devices."
	if empty(config): return "An empty list of liquid devices."
	for row: Variant in config.valves+[config.drain,config.nozzle]+(config.links.map(func(l: Variant) -> Variant: return l.get("at") if l is Dictionary else null) if config.get("links") is Array else []):
		if not row is Array or (not row.is_empty() and (row.size() < 2 or not Setup._integer(row[0],0,size.x-1) or not Setup._integer(row[1],0,size.y-1))): return "A liquid device lies outside the piece."
	var why := Equipment.validate(moved(config,Vector2i.ONE*ROOM),size+Vector2i.ONE*ROOM*2)
	if not why.is_empty(): return "Liquid devices · "+why
	for row: Dictionary in rows(config): if not Rect2i(Vector2i.ZERO,size).encloses(rect(row.box)): return "A liquid device lies outside the piece."
	for link: Dictionary in config.get("links",[]): if not Rect2i(Vector2i.ZERO,size).encloses(rect(link.at)): return "A link watches a place outside the piece."
	return ""


static func canonical(config: Dictionary) -> Dictionary: return Equipment.canonical(config)


## Turned with the piece. Water still falls down, so a turned circuit is a drawing until it is tried.
static func turned(config: Dictionary, size: Vector2i, turns: int, mirror: bool, box_of: Callable) -> Dictionary:
	var out := config.duplicate(true)
	for i: int in out.valves.size(): out.valves[i] = box_of.call(config.valves[i],size,turns,mirror)
	if not out.drain.is_empty(): out.drain = box_of.call(config.drain,size,turns,mirror)
	if not out.nozzle.is_empty():
		var at: Array = box_of.call([int(config.nozzle[0]),int(config.nozzle[1]),1,1],size,turns,mirror)
		var aim := float(config.nozzle[2])
		if mirror: aim = 180.0-aim
		out.nozzle = [at[0],at[1],wrapf(aim+90.0*turns,-180.0,180.0),config.nozzle[3],config.nozzle[4]]
	for i: int in out.get("links",[]).size(): out.links[i].at = box_of.call(config.links[i].at,size,turns,mirror)
	return out


## What of the map's circuit lies in `area`, as a piece has it. `is_in`: whether a device, by its
## row, belongs. {"gear","rows","left":[[name, why]],"blocked":[[name, why]]}. With `whole` a device
## that is only half in, or a link that would be parted from its device, may not be left unsaid.
static func taken(config: Dictionary, area: Rect2i, is_in: Callable) -> Dictionary:
	var out := {"gear":{},"rows":[],"left":[],"blocked":[]}
	if empty(config): return out
	var made := Equipment.empty_config()
	var local := {}
	for row: Dictionary in rows(config):
		var name_: String = TITLES[row.kind]+(" %d" % (row.index+1) if row.kind == "valve" else "")
		if not rect(row.box).intersects(area) and not is_in.call(row): continue
		if not is_in.call(row): out.left.append([name_,"It is not in the selection."]); continue
		if not area.encloses(rect(row.box)): out.blocked.append([name_,"It is cut by the selection. Take all of it, or leave liquid devices out."]); continue
		match row.kind:
			"valve":
				local[do_of(row)] = "valve %d" % made.valves.size()
				made.valves.append([row.box[0]-area.position.x,row.box[1]-area.position.y,row.box[2],row.box[3]])
			"drain":
				local["drain"] = "drain"
				made.drain = [row.box[0]-area.position.x,row.box[1]-area.position.y,row.box[2],row.box[3],int(config.drain[4])]
			"nozzle":
				local["nozzle"] = "nozzle"
				made.nozzle = [row.box[0]-area.position.x,row.box[1]-area.position.y]+config.nozzle.slice(2)
				made.supply = int(config.supply)
				made.pump = bool(config.pump)
		out.rows.append(row)
	if out.rows.is_empty(): return out
	made.pipe_capacity = int(config.pipe_capacity)
	var links := []
	for link: Dictionary in config.get("links",[]):
		if not local.has(link.do): continue
		if not area.encloses(rect(link.at)): out.left.append(["Link to "+str(link.do),"It watches a place outside the piece."]); continue
		links.append({"when":link.when,"at":[int(link.at[0])-area.position.x,int(link.at[1])-area.position.y,int(link.at[2]),int(link.at[3])],"do":local[link.do]})
	if not links.is_empty(): made.links = links
	out.gear = made
	return out


# ---- what the circuit would be ---------------------------------------------------------------

## The map's circuit with some devices gone and these put in. `gone`: rows of the map. `arriving`:
## a block in the map's coordinates, {} for none. Devices that go and come take the same numbers,
## in the order both have them. {"after","index"} or {"error"}.
static func planned(now: Dictionary, gone: Array, arriving: Dictionary, extent: Vector2i) -> Dictionary:
	var next: Dictionary = now.duplicate(true) if not now.is_empty() else Equipment.empty_config()
	var leaves := {}
	for row: Dictionary in gone: leaves[do_of(row)] = true
	var links: Array = next.get("links",[]).filter(func(l: Dictionary) -> bool: return not leaves.has(l.do))
	next.erase("links")
	if leaves.has("drain"): next.drain = []
	if leaves.has("nozzle"):
		next.nozzle = []
		next.supply = 0
		next.pump = false
	# Valves: the places that come free are filled again first, the rest close up.
	var slots: Array = range(next.valves.size()).filter(func(i: int) -> bool: return leaves.has("valve %d" % i))
	var comes := {}
	var spare := []
	if not arriving.is_empty():
		for i: int in arriving.valves.size():
			if i < slots.size():
				next.valves[slots[i]] = arriving.valves[i].duplicate()
				comes[i] = slots[i]
			else: spare.append(i)
	for i: int in spare:
		comes[i] = next.valves.size()
		next.valves.append(arriving.valves[i].duplicate())
	var left: Array = slots.slice(comes.size()-spare.size())
	var index := {}
	var kept := []
	for i: int in next.valves.size():
		if i in left: continue
		index["valve %d" % i] = "valve %d" % kept.size()
		kept.append(next.valves[i])
	next.valves = kept
	for link: Dictionary in links: link.do = index.get(link.do,link.do)
	if not arriving.is_empty():
		for kind: String in ["drain","nozzle"]:
			if arriving[kind].is_empty(): continue
			if not next[kind].is_empty(): return {"error":"This map has its %s already. It can have one. Leave liquid devices out, or take the other away first." % kind}
			next[kind] = arriving[kind].duplicate()
			if kind == "nozzle":
				next.supply = int(arriving.supply)
				next.pump = bool(arriving.pump)
		if next.valves.size() > MOST: return {"error":"This map would have %d valves. It can have %d." % [next.valves.size(),MOST]}
		next.pipe_capacity = maxi(int(next.pipe_capacity),int(arriving.pipe_capacity))
		for link: Dictionary in arriving.get("links",[]):
			var copy := link.duplicate(true)
			if str(link.do).begins_with("valve "): copy.do = index["valve %d" % comes[int(str(link.do).substr(6))]]
			links.append(copy)
	if empty(next): return {"after":{},"index":index}
	if not links.is_empty(): next.links = links
	if extent == Vector2i.ZERO: return {"after":next,"index":index}        # a piece being put together is judged whole
	var why := Equipment.validate(next,extent)
	return {"error":why} if not why.is_empty() else {"after":canonical(next),"index":index}


## Which rows of the map these named devices are, by what and where they are.
static func found(config: Dictionary, named: Array) -> Array:
	var keys := {}
	for row: Dictionary in named: keys[key_of(row)] = true
	return rows(config).filter(func(row: Dictionary) -> bool: return keys.has(key_of(row)))


# ---- as a remembered piece names them ---------------------------------------------------------

static func sound(value: Variant) -> bool:
	return value is Array and not value.is_empty() and value.size() <= MOST+2 and value.all(func(r: Variant) -> bool:
		return r is Dictionary and Setup._keys(r,["kind","box","name"]) and r.kind in KINDS and r.name is String and r.name.length() <= 40 \
			and r.box is Array and r.box.size() == 4 and r.box.all(func(n: Variant) -> bool: return Setup._integer(n,0,8192)))


## The names a piece gives its devices when nobody has: by kind, and by number when there are several.
static func naming(config: Dictionary, old: Array = []) -> Array:
	var was := {}
	for row: Dictionary in old: was[key_of(row)] = row.name
	return rows(config).map(func(row: Dictionary) -> Dictionary:
		return {"kind":row.kind,"box":row.box,"name":was.get(key_of(row),TITLES[row.kind]+(" %d" % (row.index+1) if row.kind == "valve" and config.valves.size() > 1 else ""))})


# ---- settings ---------------------------------------------------------------------------------

const FIELDS := {"drain":{"rate":4},"nozzle":{"angle":2,"speed":3,"rate":4}}

static func can_set(kind: String, field: String) -> bool: return (kind == "nozzle" and field == "supply") or FIELDS.get(kind,{}).has(field)


## One number of a circuit, by kind and field. null when the map has no such device.
static func read(config: Dictionary, kind: String, field: String) -> Variant:
	if config.is_empty() or config.get(kind,[]).is_empty(): return null
	return float(config.supply) if field == "supply" else float(config[kind][FIELDS[kind][field]])


static func write(config: Dictionary, kind: String, field: String, value: float) -> void:
	if config.get(kind,[]).is_empty(): return
	if field == "supply":
		config.supply = roundi(value)
		config.pipe_capacity = maxi(int(config.pipe_capacity),config.supply)
	else: config[kind][FIELDS[kind][field]] = roundi(value) if field == "rate" else value
