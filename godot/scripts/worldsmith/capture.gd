extends RefCounted

## Makes an assembly out of a part of the authored start. Everything that touches the selection is
## accounted for: it is inside and comes along, it holds on from outside and becomes a socket, the
## author left it out, or it cannot be carried and the capture says so before anything is saved.
const Assembly = preload("res://scripts/worldsmith/assembly.gd")
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Setup = preload("res://scripts/workbench_setup.gd")
const Foundry = preload("res://scripts/workbench_art_foundry.gd")
const Crew = preload("res://scripts/worldsmith/crew.gd")
const Gear = preload("res://scripts/worldsmith/gear.gd")
const Document = preload("res://scripts/depth/workbench_layer_document.gd")
const Planes = preload("res://scripts/worldsmith/authored_planes.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Marks = preload("res://scripts/worldsmith/marks.gd")

enum Kind { INSIDE, SOCKET, LEFT_OUT, BLOCKED }


static func _facing(from: Vector2i, area: Rect2i) -> String:
	if from.y < area.position.y: return "up"
	if from.y >= area.end.y: return "down"
	return "left" if from.x < area.position.x else "right"


## `mask` is one byte a cell of `area`, zero where the author left a Play cell out; empty takes all.
## `rear_mask` says the same for everything behind and around Play: layers, lamps and hung pieces.
## `drop` names stock to leave behind, as "layer:value". `skip` names whole owners to leave out. Returns {"asset","relations","blocked"} or {"error"}.
static func take(wb: Control, planes: Planes, area: Rect2i, mask: PackedByteArray, skip: Array, title: String, rear_mask := PackedByteArray(), drop := {}, layers := {}, named := {}) -> Dictionary:
	if wb.applied.is_empty(): return {"error":"Open a map first."}
	var canvas := Rect2i(Vector2i.ZERO,Setup.extent_of(wb.applied))
	if not area.has_area() or not canvas.encloses(area): return {"error":"Draw a selection on the map first."}
	if area.size.x > Assembly.SIDE or area.size.y > Assembly.SIDE or area.get_area() > Assembly.AREA: return {"error":"Select up to %d cells in all." % Assembly.AREA}
	for held: PackedByteArray in [mask,rear_mask]: if not held.is_empty() and held.size() != area.get_area(): return {"error":"The selection changed. Draw it again."}
	var asset := Assembly.fresh(title,area.size)
	var relations: Array[Dictionary] = []
	var say := func(kind: Kind, owner: String, id: String, why: String) -> void: relations.append({"kind":kind,"owner":owner,"id":id.left(200),"why":why.left(200)})
	var taken := func(cell: Vector2i) -> bool:
		if not area.has_point(cell): return false
		var i := (cell.y-area.position.y)*area.size.x+cell.x-area.position.x
		return mask.is_empty() or mask[i] != 0 or rear_mask.is_empty() or rear_mask[i] != 0
	if "play" not in skip: asset.play.cells = _cells(planes.bytes("play",area),layers.get("play",mask),area.size,_dropped(drop,"play"))
	else: say.call(Kind.LEFT_OUT,"play","Play material","Left out by you.")
	if is_instance_valid(wb.strata) and wb.strata.has_document():
		var document: Dictionary = wb.strata._document
		for id: String in Assembly.REAR:
			if id in skip: say.call(Kind.LEFT_OUT,id,Assembly.OWNER_NAMES[id],"Left out by you."); continue
			var rows := _cells(planes.bytes(id,area),layers.get(id,rear_mask),area.size,_dropped(drop,id))
			if rows.is_empty(): continue
			var plane := Document.plane(document,id)
			asset.rear[id] = {"cells":rows,"carve":[],"depth":float(plane.depth),"opacity":float(plane.opacity)}
		_lamps(asset,wb.strata.placed_lights(),area,(func(cell: Vector2i) -> bool: return named.has("lamp:%d,%d" % [cell.x,cell.y])) if not named.is_empty() else taken,"lights" in skip,say)
	var doc: Dictionary = wb.applied.get("structures",{})
	if not doc.is_empty(): _ties(asset,doc,area,taken,"structures" in skip or "play" in skip,say,named)
	var crew := _crew(asset,wb,area,taken,named,"crew" in skip,say)
	_gear(asset,wb,area,taken,named,"gear" in skip,say)
	_neighbours(wb,area,say)
	var surfaces: Dictionary = wb.strata.surfaces() if is_instance_valid(wb.strata) else {}
	if not surfaces.is_empty() and "surfaces" not in skip: _surfaces(asset,surfaces)
	if Assembly.owners(asset).is_empty(): return {"error":"Nothing authored lies in this selection."}
	var pieces := _pieces(asset,wb.applied.get(Groups.KEY,[]),area,skip,crew)
	pieces["crew"] = crew
	# The machines of a piece are numbered here as they are in the piece.
	for group: Dictionary in asset.get("groups",[]):
		if not group.has("crew"): continue
		group.crew = group.crew.filter(func(id: int) -> bool: return id in crew).map(func(id: int) -> int: return crew.find(id)+1)
		if group.crew.is_empty(): group.erase("crew")
		for knob: Dictionary in group.get("knobs",[]): if knob.part == "crew": knob.ids = knob.ids.map(func(id: String) -> String: return "crew:%d" % (crew.find(int(id.get_slice(":",1)))+1))
	if int(wb.host.latest_snapshot.tick_index if wb.host.latest_snapshot != null else 0) > 0:
		say.call(Kind.INSIDE,"play","The start","Taken as it was drawn. What has moved, run or broken since is not part of a piece.")
	# Where it was made, for people. Nothing is looked up from it again.
	asset.provenance = {"map":str(wb._name.text).left(64),"extent":[canvas.size.x,canvas.size.y],"region":[area.position.x,area.position.y,area.size.x,area.size.y],
		"captured":Time.get_datetime_string_from_system(true)}
	asset.origin = [area.size.x/2,area.size.y/2]
	for row: Dictionary in relations:
		if row.kind == Kind.LEFT_OUT and asset.left_out.size() < 64: asset.left_out.append({"owner":row.owner,"id":row.id,"why":row.why})
	var blocked: Array = relations.filter(func(row: Dictionary) -> bool: return row.kind == Kind.BLOCKED)
	if not blocked.is_empty(): return {"asset":asset,"relations":relations,"blocked":blocked,"pieces":pieces}
	var error := Assembly.problem(asset)
	if not error.is_empty(): return {"error":error,"relations":relations}
	return {"asset":Assembly.canonical(asset),"relations":relations,"blocked":[],"pieces":pieces}


## Remembered pieces that are in hand whole come along as pieces. When all that is in hand is one
## of them, it is that piece again: its title, sockets and settings, and `whole` names it.
static func _pieces(asset: Dictionary, held: Array, area: Rect2i, skip: Array, crew := []) -> Dictionary:
	var out := {"whole":"","ids":[]}
	if held.is_empty() or "play" in skip: return out
	var size := area.size
	var has := {}
	for layer: String in Groups.LAYERS:
		var rows: Array = asset.play.cells if layer == "play" else asset.rear.get(layer,{"cells":[]}).cells
		if not rows.is_empty(): has[layer] = Groups.cover(rows,size)
	var drawn := 0
	for layer: String in has: drawn += has[layer].count(1)
	var inside := []
	for group: Dictionary in held:
		var box := Groups.rect(group)
		if not area.encloses(box): continue
		if Marks.is_mark(group):
			if Marks.lies_in(group,has,area): inside.append([group,0])
			continue
		# Most of its cells: a few may have been cut away or drawn over since.
		var own := 0
		var here := 0
		for layer: String in group.masks:
			if not has.has(layer): own += 1; continue
			var mask := Groups.mask(group,layer)
			for y: int in box.size.y:
				var from := (box.position.y-area.position.y+y)*size.x+box.position.x-area.position.x
				var mine := mask.slice(y*box.size.x,(y+1)*box.size.x)
				var n := mine.count(1)
				if n == 0: continue
				own += n
				var there: PackedByteArray = has[layer].slice(from,from+box.size.x)
				if n == box.size.x: here += there.count(1)
				else: for x: int in box.size.x: if mine[x] and there[x]: here += 1
		if own > 0 and here >= own*0.9: inside.append([group,here])
	# What was laid on a piece goes where it goes.
	for group: Dictionary in held: if Marks.is_mark(group) and area.encloses(Groups.rect(group)) and inside.any(func(r: Array) -> bool: return r[0].id == group.parent) and not inside.any(func(r: Array) -> bool: return r[0].id == group.id): inside.append([group,0])
	for row: Array in inside:
		if row[1] >= drawn*0.98 and row[0].parent.is_empty() and out.whole.is_empty(): out.whole = row[0].id
	var local := []
	for row: Array in inside:
		out.ids.append(row[0].id)
		if row[0].id == out.whole:
			asset.title = row[0].title if not str(row[0].title).is_empty() else asset.title
			for socket: Dictionary in row[0].sockets:
				var copy := socket.duplicate(true)
				copy.at = [copy.at[0]-area.position.x,copy.at[1]-area.position.y]
				if Rect2i(Vector2i.ZERO,size).has_point(Vector2i(copy.at[0],copy.at[1])): asset.sockets.append(copy)
			if row[0].has("knobs"): asset.knobs = _settings(row[0].knobs,row[0],asset,area.position,crew)
			if asset.has("knobs") and asset.knobs.is_empty(): asset.erase("knobs")
			if row[0].has("recipe"):
				asset.recipe = row[0].recipe.duplicate(true)
				if asset.recipe.get("kind","") == "run":
					for key: String in ["route","tees"]: for p: Array in asset.recipe[key]:
						p[0] += int(row[0].area[0])-area.position.x
						p[1] += int(row[0].area[1])-area.position.y
			continue
		var copy := Groups.moved(row[0],-area.position)
		if copy.parent == out.whole or not inside.any(func(o: Array) -> bool: return o[0].id == copy.parent): copy.parent = ""
		local.append(copy)
	if not local.is_empty(): asset.groups = local
	return out


# A lamp setting names lamps by their turn in the piece's own list; here the list is the capture's.
static func _settings(knobs: Array, group: Dictionary, asset: Dictionary, from: Vector2i, crew := []) -> Array:
	var out := []
	for knob: Dictionary in knobs:
		var copy := knob.duplicate(true)
		if knob.part == "lights":
			copy.ids = []
			for id: String in knob.ids:
				if int(id) >= group.lamps.size(): continue
				var at: Array = [group.lamps[int(id)][0]-from.x,group.lamps[int(id)][1]-from.y]
				for i: int in asset.lights.size(): if asset.lights[i].at == at and str(i) not in copy.ids: copy.ids.append(str(i)); break
		elif knob.part == "gear": copy.ids = knob.ids.filter(func(id: String) -> bool: return Gear.read(asset.get("gear",{}),id,knob.field) != null)
		elif knob.part == "crew": copy.ids = knob.ids.filter(func(id: String) -> bool: return int(id.get_slice(":",1)) in crew).map(func(id: String) -> String: return "crew:%d" % (crew.find(int(id.get_slice(":",1)))+1))
		else: copy.ids = knob.ids.filter(func(id: String) -> bool: return asset.structures[knob.part].any(func(r: Dictionary) -> bool: return r.id == id))
		if not copy.ids.is_empty() and (not copy.has("with") or asset.structures.joins.any(func(r: Dictionary) -> bool: return r.id == copy.with)): out.append(copy)
	return out


## What in a captured part does something, and what becomes of each. {part, n, goes, why}: `goes`
## is "along", "stays" or "refused". Only what an owner can really carry is said to go along.
static func works(asset: Dictionary, relations: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var say := func(part: String, n: int, goes: String, why: String) -> void: if n > 0: out.append({"part":part,"n":n,"goes":goes,"why":why})
	var s: Dictionary = asset.structures
	var outside: int = asset.sockets.filter(func(x: Dictionary) -> bool: return x.has("join")).size()
	say.call("Ties",s.joins.size()-outside,"along","Cut one in play and what hangs on it alone comes down.")
	say.call("Ties from outside",outside,"along","Each needs something of its stock to hold on to where it goes.")
	say.call("Hung loads and gates",s.foreground.filter(func(f: Dictionary) -> bool: return f.physical).size(),"along","Fall as one body when their last linked tie goes.")
	say.call("Decks and ladders",s.foreground.filter(func(f: Dictionary) -> bool: return f.has("traversal")).size(),"along","Afterimage and Cableworks use them.")
	say.call("Support zones",s.regions.size(),"along","Hold, or break, as their numbers say.")
	say.call("Lamps",asset.lights.size(),"along","Aim, colour and reach turn with the piece.")
	say.call("Mounts",asset.sockets.filter(func(x: Dictionary) -> bool: return x.kind == "mount").size(),"along","Need something solid behind them.")
	var wet := 0
	for box: Array in asset.play.cells: if CyberMaterialFinish.material_of(int(box[4])) in [3,4,5,6,9,10]: wet += int(box[2])*int(box[3])
	say.call("Liquid and loose cells",wet,"along","As drawn. They run as soon as the World does.")
	say.call("Machines",asset.get("crew",[]).size(),"along","Real bodies, each with its own settings and driver. Placing them sets up a new machine session; drawing and Undo are kept.")
	say.call("Liquid devices",Gear.rows(asset.get("gear",{})).size(),"along","They join the circuit of the next map. That has up to eight valves, one drain and one nozzle.")
	for kind: Array in [["course","Course steps","They name the map's own machines."],["fieldwork","Surveys","They measure this map."],["source","Powder source","A map has one."]]:
		say.call(kind[1],relations.filter(func(r: Dictionary) -> bool: return r.owner == kind[0]).size(),"stays",kind[2])
	return out


static func _dropped(drop: Dictionary, layer: String) -> Dictionary:
	var out := {0:true}
	for key: String in drop: if key.get_slice(":",0) == layer: out[int(key.get_slice(":",1))] = true
	return out


static func _cells(raw: PackedByteArray, mask: PackedByteArray, size: Vector2i, drop: Dictionary) -> Array:
	# Most of a long run's rectangle is empty, and rows of nothing are passed over whole.
	var out := []
	var open := {}
	var w := size.x
	for y: int in size.y:
		if not mask.is_empty() and mask.find(1,y*w) >= (y+1)*w: continue
		if not mask.is_empty() and mask.find(1,y*w) < 0: break
		var line := raw.slice(y*w*3,(y+1)*w*3)
		if line.count(0) == line.size(): continue
		var x := 0
		while x < w:
			var v := line[x*3] | line[x*3+1] << 8 | line[x*3+2] << 16
			if v == 0 or (not mask.is_empty() and mask[y*w+x] == 0) or drop.has(v): x += 1; continue
			var from := x
			x += 1
			while x < w and (line[x*3] | line[x*3+1] << 8 | line[x*3+2] << 16) == v and (mask.is_empty() or mask[y*w+x] != 0): x += 1
			var k := Vector3i(from,x-from,v)
			var i: int = open.get(k,-1)
			if i >= 0 and out[i][1]+out[i][3] == y: out[i][3] += 1
			else:
				open[k] = out.size()
				out.append([from,y,x-from,1,v])
	return out


static func _lamps(asset: Dictionary, lights: Array, area: Rect2i, taken: Callable, skip: bool, say: Callable) -> void:
	for light: Dictionary in lights:
		var at := Vector2i(int(light.at[0]),int(light.at[1]))
		if not taken.call(at): continue
		if skip: say.call(Kind.LEFT_OUT,"lights",light.name,"Left out by you."); continue
		if light.kind == "key": say.call(Kind.LEFT_OUT,"lights",light.name,"A sky key lights the whole map and stays with it."); continue
		var copy := light.duplicate(true)
		copy.at = [at.x-area.position.x,at.y-area.position.y]
		asset.lights.append(copy)
		say.call(Kind.INSIDE,"lights",light.name,"")


## Ties, hung pieces and support zones. A zone is cut to the selection, since holding part of a
## wall is still holding it. A tie keeps what it was worth here, whatever presets its next map has.
static func _ties(asset: Dictionary, doc: Dictionary, area: Rect2i, taken: Callable, skip: bool, say: Callable, named := {}) -> void:
	var exact := not named.is_empty()
	var shift := func(p: Vector2i) -> Array: return [p.x-area.position.x,p.y-area.position.y]
	var fronts := []
	var wanted := {}
	for front: Dictionary in doc.foreground:
		var box := Structures.rect(front)
		if not box.intersects(area) or (exact and not named.has("tie:"+front.id)): continue
		var whole := area.encloses(box)
		if whole and not exact:
			for corner: Vector2i in [box.position,box.end-Vector2i.ONE,Vector2i(box.end.x-1,box.position.y),Vector2i(box.position.x,box.end.y-1)]: whole = whole and taken.call(corner)
		if skip: say.call(Kind.LEFT_OUT,"structures",front.id,"Left out by you."); continue
		if not whole: say.call(Kind.BLOCKED,"structures",front.id,"Hung piece is cut by the selection. Take all of it, or leave ties out."); continue
		fronts.append(front)
		for id: String in front.joins: wanted[id] = front.id
	var joins := {}
	for join: Dictionary in doc.joins:
		var a := Structures.point(join.a)
		var b := Structures.point(join.b)
		var has_a: bool = taken.call(a)
		var has_b: bool = taken.call(b)
		if not has_a and not has_b and not wanted.has(join.id): continue
		if skip: say.call(Kind.LEFT_OUT,"structures",join.id,"Left out by you."); continue
		if not has_b:
			if wanted.has(join.id): say.call(Kind.BLOCKED,"structures",join.id,"Holds %s, but its load end lies outside. Select the whole tie." % wanted[join.id])
			else: say.call(Kind.LEFT_OUT,"structures",join.id,"Holds something outside the selection.")
			continue
		var copy := join.duplicate(true)
		copy.a = shift.call(a)
		copy.b = shift.call(b)
		# What it was worth where it stood: map, material and zone presets, then its own.
		var held := Structures.effective(doc,b,int(join.mb),join)
		for key: String in Structures.LOCAL_FIELDS.joins: copy[key] = held[key]
		joins[join.id] = true
		asset.structures.joins.append(copy)
		if has_a: say.call(Kind.INSIDE,"structures",join.id,""); continue
		if area.has_point(a): say.call(Kind.BLOCKED,"structures",join.id,"Its support is inside but not selected. Add it, or move the edge."); continue
		asset.sockets.append({"id":"support "+str(asset.sockets.size()+1),"at":shift.call(a),"facing":_facing(a,area),"kind":"support","join":join.id,"material":int(join.ma)})
		say.call(Kind.SOCKET,"structures",join.id,"Hangs from outside. Needs its support wherever it goes.")
	for front: Dictionary in fronts:
		var copy := front.duplicate(true)
		copy.box = shift.call(Structures.rect(front).position)+[int(front.box[2]),int(front.box[3])]
		var gone: Array = front.joins.filter(func(id: String) -> bool: return not joins.has(id))
		if not gone.is_empty(): say.call(Kind.BLOCKED,"structures",front.id,"Needs tie %s, which is not in the piece." % gone[0]); continue
		asset.structures.foreground.append(copy)
		say.call(Kind.INSIDE,"structures",front.id,"")
	for region: Dictionary in doc.regions:
		var cut := Structures.rect(region).intersection(area)
		if not cut.has_area(): continue
		# A piece brings its own zones, and of the map's only those that hold up one of its ties.
		if exact and not named.has("zone:"+region.id) and not doc.joins.any(func(j: Dictionary) -> bool: return joins.has(j.id) and cut.has_point(Structures.point(j.a))): continue
		if skip: say.call(Kind.LEFT_OUT,"structures",region.id,"Left out by you."); continue
		var copy := region.duplicate(true)
		copy.box = shift.call(cut.position)+[cut.size.x,cut.size.y]
		asset.structures.regions.append(copy)
		say.call(Kind.INSIDE,"structures",region.id,"" if area.encloses(Structures.rect(region)) else "Cut to the selection.")
	if skip: return
	var stocks := {}
	for row: Array in asset.play.cells: stocks[CyberMaterialFinish.material_of(int(row[4]))] = true
	for rule: Dictionary in doc.materials:
		if stocks.has(int(rule.material)): asset.structures.materials.append(rule.duplicate(true))


# Machines that start here. One that another owner looks after, or that reaches out of the piece,
# stays where it is; when the piece is known by name it may not be left behind unsaid.
static func _crew(asset: Dictionary, wb: Control, area: Rect2i, taken: Callable, named: Dictionary, skip: bool, say: Callable) -> Array:
	var ids := []
	for actor: Dictionary in wb.applied.get("actors",[]):
		var id := int(actor.id)
		var mine: bool = named.has("crew:%d" % id)
		if not mine and (not named.is_empty() or not taken.call(Vector2i(Setup.point(actor.spawn)))): continue
		var name_ := "%s #%d" % [Crew.title_of(actor.model),id]
		if skip: say.call(Kind.LEFT_OUT,"crew",name_,"Left out by you."); continue
		var why := Crew.refusal(actor.model)
		if why.is_empty(): why = Crew.lived(actor)
		if why.is_empty() and not Rect2(area).encloses(Crew.bounds(actor)): why = "It reaches out of the selection."
		if why.is_empty(): ids.append(id)
		else: say.call(Kind.BLOCKED if mine else Kind.LEFT_OUT,"crew",name_,why)
	if ids.is_empty(): return ids
	var got := Crew.taken(wb.applied,ids,area)
	if got.has("error"):
		say.call(Kind.BLOCKED,"crew","%d machines" % ids.size(),got.error)
		return []
	asset["crew"] = got.crew
	Assembly.stamp(asset)
	for id: int in ids: say.call(Kind.INSIDE,"crew","#%d" % id,"")
	return ids


# Liquid devices, in their owner's own form. By name when the piece is known, else by what is selected.
static func _gear(asset: Dictionary, wb: Control, area: Rect2i, taken: Callable, named: Dictionary, skip: bool, say: Callable) -> void:
	var config: Dictionary = wb.applied.get(Setup.EQUIPMENT_KEY,{})
	var got := Gear.taken(config,area,func(row: Dictionary) -> bool:
		if not named.is_empty(): return named.has(Gear.key_of(row))
		var box := Gear.rect(row.box)
		for y: int in range(box.position.y,box.end.y): for x: int in range(box.position.x,box.end.x): if taken.call(Vector2i(x,y)): return true
		return false)
	if skip:
		if not got.rows.is_empty() or not got.blocked.is_empty(): say.call(Kind.LEFT_OUT,"gear","Liquid devices","Left out by you.")
		return
	for row: Array in got.blocked: say.call(Kind.BLOCKED,"gear",row[0],row[1])
	for row: Array in got.left: say.call(Kind.LEFT_OUT,"gear",row[0],row[1])
	if got.gear.is_empty(): return
	asset["gear"] = got.gear
	Assembly.stamp(asset)
	for row: Dictionary in got.rows: say.call(Kind.INSIDE,"gear",Gear.TITLES[row.kind]+(" %d" % (row.index+1) if row.kind == "valve" else ""),"")


# What lies here and has no portable form yet. Said, never approximated.
static func _neighbours(wb: Control, area: Rect2i, say: Callable) -> void:
	for event: Dictionary in wb.applied.get(Setup.ROUTE_EVENTS,[]): if Assembly.rect(event.region).intersects(area): say.call(Kind.LEFT_OUT,"course",event.label,"Course steps belong to the map.")
	for survey: Dictionary in wb.applied.get(Setup.SURVEYS,[]): if Assembly.rect(survey.region).intersects(area): say.call(Kind.LEFT_OUT,"fieldwork",survey.label,"Surveys belong to the map.")
	if wb.applied.get("source",[]).size() == 3 and Rect2i(int(wb.applied.source[0]),int(wb.applied.source[1]),4,24).intersects(area): say.call(Kind.LEFT_OUT,"source","Powder source","A map has one. It stays with this map.")


static func _surfaces(asset: Dictionary, surfaces: Dictionary) -> void:
	# Tuning is map-wide. Carry only the looks this piece shows, and let placement decide.
	var used := {}
	for layer: Dictionary in [asset.play]+asset.rear.values():
		for row: Array in layer.cells:
			var stock := CyberMaterialFinish.material_of(int(row[4]))
			var look := CyberMaterialFinish.finish_of(int(row[4]))
			used["stock:%d" % stock] = true
			if look: used["look:%d" % look] = true
			used["family:"+CyberMaterialSurface.family_of(stock,look)] = true
	var kept := {}
	for key: String in surfaces: if used.has(key): kept[key] = surfaces[key].duplicate(true)
	if not kept.is_empty(): asset.surfaces = kept
