extends RefCounted

## One user action across the owners of a map. PAINT keeps the chronology and writes Play last,
## since that is the one write that is not finished when it returns. Just before it does, the
## parts here go in, each through its own owner: rear layers, then structures, then lamps.
## If any of them or the Play write refuses, all of them go back to exactly what they were,
## histories included, before anything is shown as done.
##
## An ordinary lamp or structure edit is the same record without cells, which is how it takes its
## turn in Undo beside painting.
const Structures = preload("res://scripts/workbench_structures_document.gd")
const Groups = preload("res://scripts/worldsmith/groups.gd")
const Marks = preload("res://scripts/worldsmith/marks.gd")

var wb: Control
var token := ""
var label := ""
var rear := {}                    # plane -> {cells, expected}
var structures := {}              # {before, after}: whole documents
var lights := {}                  # {before, after}: whole lists
var change := {}                  # what a plan does to the circuit, so that several can be done as one
var surfaces := {}
var gear := {}                    # {before, after}: the whole circuit of liquid devices, {} for none
var pieces := {}                  # {before, after}: what the map remembers of its pieces
var identities := {}              # the piece's own name for a part -> its name in this map
var fence := {}
var check: Callable               # asked for the fence once, at the first commit
var applied := false
var refused := ""
var refusal := ""                # known before the first commit: answered there, like any other
var _undo: Array[Callable] = []
var _forward := true


static func _fresh_id(id: String) -> String:
	return id.get_slice("~",0).left(36)+"~"+Crypto.new().generate_random_bytes(10).hex_encode()


## Names are given here and only here, so a preview or a refusal never uses one up.
static func from_plan(bench: Control, plan: Dictionary, fence_now: Callable, same := {}) -> RefCounted:
	var out: RefCounted = load("res://scripts/worldsmith/transaction.gd").new()
	out.wb = bench
	out.token = Crypto.new().generate_random_bytes(12).hex_encode()
	out.label = plan.title
	out.rear = plan.rear
	out.fence = plan.fence
	out.check = fence_now
	for id: int in plan.get("crew",{}).get("names",{}): out.identities["crew:%d" % id] = plan.crew.names[id]
	if not plan.structures.is_empty():
		var before: Dictionary = bench.applied.get("structures",Structures.fresh()).duplicate(true)
		var after := before.duplicate(true)
		for table: String in ["regions","joins","foreground"]:
			for row: Dictionary in plan.structures[table]:
				out.identities[row.id] = same.names[row.id] if same.get("names",{}).has(row.id) else _fresh_id(row.id)
		# What keeps its name keeps its place in the list, and what an author had set on it.
		var held := {}
		if not same.is_empty(): for table: String in ["regions","joins","foreground"]: for row: Dictionary in after[table]: held[row.id] = row
		for table: String in ["regions","joins","foreground"]:
			for row: Dictionary in plan.structures[table]:
				var copy := row.duplicate(true)
				copy.id = out.identities[row.id]
				if copy.has("joins"): copy.joins = copy.joins.map(func(id: String) -> String: return out.identities[id])
				if held.has(copy.id):
					var own: Dictionary = held[copy.id]
					var set_: bool = row.id in same.get("settled",[])
					if not set_: own.clear()
					for key: String in copy: if not set_ or key in ["a","b","ma","mb","box","material"]: own[key] = copy[key]
				else: after[table].append(copy)
		for rule: Dictionary in plan.structures.materials:
			if not after.materials.any(func(own: Dictionary) -> bool: return int(own.material) == int(rule.material)): after.materials.append(rule.duplicate(true))
		out.structures = {"before":before,"after":after}
	if not plan.lights.is_empty():
		var before: Array = bench.strata.placed_lights().duplicate(true)
		out.lights = {"before":before,"after":CyberLightFixtures.canonical(before+plan.lights)}
	if not plan.get("groups",[]).is_empty():
		var held: Array = bench.applied.get(Groups.KEY,[]).duplicate(true)
		out.pieces = {"before":held,"after":held.duplicate(true)+Groups.renamed(plan.groups,out.identities,same.get("ids",{}))}
	if plan.has("gear"): out.gear = {"before":bench.applied.get("equipment",{}).duplicate(true),"after":plan.gear.after.duplicate(true)}
	out.change = plan.get("gear",{})
	if not plan.surfaces.is_empty():
		var before: Dictionary = bench.strata.surfaces().duplicate(true)
		out.surfaces = {"before":before,"after":before.merged(plan.surfaces,true)}
	return out


## Takes a part of this map from one place to another. Its ties, hung pieces, whole support zones
## and lamps stay the same ones, under the same names and in the same order, somewhere else. A
## zone that reaches past the piece stays, and the part that came along gets a name of its own.
static func relocating(bench: Control, plan: Dictionary, lifted: Dictionary, gone: Dictionary, fence_now: Callable) -> RefCounted:
	var bare := plan.duplicate(false)
	bare.structures = {}
	bare.lights = []
	bare.surfaces = {}
	bare.groups = []
	var out: RefCounted = from_plan(bench,bare,fence_now)
	out.label = "Move "+str(plan.title)
	if not plan.structures.is_empty():
		var before: Dictionary = bench.applied.structures.duplicate(true)
		var after := before.duplicate(true)
		for table: String in ["regions","joins","foreground"]:
			for row: Dictionary in plan.structures[table]:
				if not gone.has(row.id):
					var part := row.duplicate(true)
					part.id = _fresh_id(row.id)
					out.identities[row.id] = part.id
					after[table].append(part)
					continue
				out.identities[row.id] = row.id
				for own: Dictionary in after[table]:
					if own.id != row.id: continue
					for key: String in ["a","b","ma","mb","box","material","com_x","com_y"]: if row.has(key): own[key] = row[key].duplicate() if row[key] is Array else row[key]
		# Worth as much as where it stood, whatever zone it has come into.
		for i: int in after.joins.size():
			var own: Dictionary = after.joins[i]
			if not gone.has(own.id): continue
			var was := Structures.effective(before,Structures.point(before.joins[i].b),int(before.joins[i].mb),before.joins[i])
			var now := Structures.effective(after,Structures.point(own.b),int(own.mb),own)
			for key: String in Structures.LOCAL_FIELDS.joins: if was[key] != now[key]: own[key] = was[key]
		out.structures = {"before":before,"after":after}
	if not plan.lights.is_empty():
		var before: Array = bench.strata.placed_lights().duplicate(true)
		var after := before.duplicate(true)
		var used := {}
		for n: int in plan.lights.size():
			var there: Dictionary = lifted.asset.lights[n].duplicate(true)
			there.at = [there.at[0]+lifted.area.position.x,there.at[1]+lifted.area.position.y]
			for i: int in before.size():
				if used.has(i) or CyberLightFixtures.canonical([before[i]]) != CyberLightFixtures.canonical([there]): continue
				used[i] = true
				after[i] = plan.lights[n]
				break
		if used.size() != plan.lights.size(): out.refusal = "A lamp of the piece is no longer where it was. Take it in hand again."
		out.lights = {"before":before,"after":CyberLightFixtures.canonical(after)}
	# The same pieces under the same names, somewhere else.
	var went: Array = lifted.get("pieces",[])
	if not went.is_empty():
		var before: Array = bench.applied.get(Groups.KEY,[]).duplicate(true)
		var after := before.duplicate(true)
		for i: int in after.size():
			if after[i].id not in went: continue
			for now: Dictionary in plan.groups:
				var is_it: bool = now.id == after[i].id or (now.id == "whole" and after[i].id == lifted.get("whole",""))
				if not is_it: continue
				for key: String in ["area","masks","lamps","sockets"]: after[i][key] = now[key].duplicate(true)
				if now.has("gear"):
					var called := Groups.Gear.naming({"valves":[],"drain":[],"nozzle":[]})
					for n: int in now.gear.size(): called.append(now.gear[n].merged({"name":after[i].gear[n].name} if n < after[i].get("gear",[]).size() else {},true))
					after[i]["gear"] = called
				if now.has("crew"): after[i]["crew"] = now.crew.map(func(id: int) -> int: return plan.crew.names.get(id,id))
				# A recipe that no longer says how this was made is dropped. One that turned along stays.
				if after[i].has("recipe") and not now.has("recipe"): after[i].erase("recipe")
				elif now.has("recipe"): after[i].recipe = now.recipe.duplicate(true)
				if after[i].has("link") and (lifted.get("turns",0) != 0 or lifted.get("mirror",false)): after[i].link.merge(Groups.turned_by(after[i].link,lifted.turns,lifted.mirror),true)
				if now.id == "whole" and now.has("knobs"): after[i].knobs = now.knobs.duplicate(true)
				break
		out.pieces = {"before":before,"after":after}
	return out


## One piece instead of another, in the same place: the old one's parts go, the new one's come in
## under names of their own. When it is the `same` piece made again, it stays that piece: its
## name, the parts of it that did not change, and everything set on those.
static func replacing(bench: Control, plan: Dictionary, lifted: Dictionary, gone: Dictionary, fence_now: Callable, same := false) -> RefCounted:
	var match_ := {}
	if same:
		match_ = Groups.matching(plan.groups,bench.applied.get(Groups.KEY,[]),lifted)
		match_.settled = []
		for row: Dictionary in match_.kept: match_.settled.append_array(row.ties+row.hung+row.zones)
	var out: RefCounted = from_plan(bench,plan,fence_now,match_)
	if same:
		gone = gone.duplicate()
		for id: String in match_.names.values(): gone.erase(id)
	var held: Dictionary = bench.applied.get("structures",{})
	if not held.is_empty() and not gone.is_empty():
		if out.structures.is_empty(): out.structures = {"before":held.duplicate(true),"after":held.duplicate(true)}
		for table: String in ["regions","joins","foreground"]: out.structures.after[table] = out.structures.after[table].filter(func(r: Dictionary) -> bool: return not gone.has(r.id))
	if not lifted.asset.lights.is_empty():
		var before: Array = bench.strata.placed_lights().duplicate(true)
		if out.lights.is_empty(): out.lights = {"before":before,"after":before.duplicate(true)}
		_dim(out.lights.after,lifted.asset.lights,lifted.area.position)
	out.label = str(plan.title)
	if not same:
		_forget(out,bench,lifted.get("pieces",[]))
		return out
	# The old rows go, the new ones stand where the piece stood in the list and in its group.
	var rows: Array = out.pieces.before
	var whole := Groups.find(rows,lifted.get("whole",""))
	var fresh: Array = out.pieces.after.slice(rows.size())
	for row: Dictionary in fresh:
		var was := Groups.find(rows,row.id)
		if row.id == whole.get("id","?"):
			row.parent = whole.parent
			row.title = whole.title
			if whole.has("link") and not row.has("link"): row.link = whole.link.duplicate(true)
		elif not was.is_empty(): for key: String in ["knobs","link","recipe"]: if was.has(key): row[key] = was[key].duplicate(true)
	var at: int = rows.find(whole)
	# What was laid on the piece is no part of how it is made, and stays on it.
	var stays := func(g: Dictionary) -> bool: return g.id not in lifted.pieces or Marks.is_mark(g)
	var left: Array = out.pieces.after.slice(0,rows.size()).filter(stays)
	var there := {}
	for row: Dictionary in left+fresh: there[row.id] = true
	for row: Dictionary in left: if Marks.is_mark(row) and not row.parent.is_empty() and not there.has(row.parent): row.parent = whole.get("id","")
	at = clampi(rows.slice(0,maxi(at,0)).filter(stays).size(),0,left.size())
	out.pieces.after = left.slice(0,at)+fresh+left.slice(at)
	return out


static func _dim(rows: Array, lights: Array, from: Vector2i) -> void:
	for light: Dictionary in lights:
		var there := light.duplicate(true)
		there.at = [light.at[0]+from.x,light.at[1]+from.y]
		for i: int in rows.size():
			if CyberLightFixtures.canonical([rows[i]]) == CyberLightFixtures.canonical([there]): rows.remove_at(i); break


static func _forget(out: RefCounted, bench: Control, ids: Array) -> void:
	var before: Array = bench.applied.get(Groups.KEY,[])
	if ids.is_empty() or before.is_empty(): return
	if out.pieces.is_empty(): out.pieces = {"before":before.duplicate(true),"after":before.duplicate(true)}
	out.pieces.after = out.pieces.after.filter(func(g: Dictionary) -> bool: return g.id not in ids)
	var left := {}
	for group: Dictionary in out.pieces.after: left[group.id] = true
	for group: Dictionary in out.pieces.after: if not left.has(group.parent): group.parent = ""


## Takes a captured part of this map away. `names` are the map's own structure names inside it.
static func clearing(bench: Control, plan: Dictionary, area: Rect2i, taken: Dictionary, fence_now: Callable, went: Array = []) -> RefCounted:
	var out: RefCounted = from_plan(bench,plan,fence_now)
	var held: Dictionary = bench.applied.get("structures",{})
	var gone := {}
	for table: String in ["joins","foreground"]: for row: Dictionary in taken.structures[table]: gone[row.id] = true
	if not held.is_empty():
		var after := held.duplicate(true)
		for table: String in ["joins","foreground"]: after[table] = after[table].filter(func(row: Dictionary) -> bool: return not gone.has(row.id))
		# A support zone goes only when all of it was in hand. Part of a larger one still holds the rest.
		after.regions = after.regions.filter(func(row: Dictionary) -> bool: return not taken.structures.regions.any(func(r: Dictionary) -> bool: return r.id == row.id) or not area.encloses(Structures.rect(row)))
		if after != held: out.structures = {"before":held.duplicate(true),"after":after}
	if not taken.lights.is_empty():
		var before: Array = bench.strata.placed_lights().duplicate(true)
		var left := before.duplicate(true)
		_dim(left,taken.lights,area.position)
		if left.size() != before.size(): out.lights = {"before":before,"after":left}
	_forget(out,bench,went)
	return out


## Several edits worked out against the same map, as one. Each says what it takes away, changes and
## adds; together they do all of it, or nothing.
static func merged(bench: Control, name: String, parts: Array) -> RefCounted:
	var out: RefCounted = load("res://scripts/worldsmith/transaction.gd").new()
	out.wb = bench
	out.token = Crypto.new().generate_random_bytes(12).hex_encode()
	out.label = name
	out.fence = parts[0].fence
	out.check = parts[0].check
	for part: RefCounted in parts:
		for id: String in part.rear:
			if not out.rear.has(id): out.rear[id] = {"cells":PackedInt32Array(),"expected":PackedInt32Array()}
			out.rear[id].cells.append_array(part.rear[id].cells)
			out.rear[id].expected.append_array(part.rear[id].expected)
		if not part.pieces.is_empty():
			if out.pieces.is_empty(): out.pieces = {"before":part.pieces.before,"after":part.pieces.before.duplicate(true)}
			out.pieces.after = _folded(out.pieces.after,part.pieces.before,part.pieces.after)
		if not part.structures.is_empty():
			if out.structures.is_empty(): out.structures = {"before":part.structures.before,"after":part.structures.before.duplicate(true)}
			for table: String in ["regions","joins","foreground"]: out.structures.after[table] = _folded(out.structures.after[table],part.structures.before[table],part.structures.after[table])
			for rule: Dictionary in part.structures.after.materials: if not out.structures.after.materials.any(func(r: Dictionary) -> bool: return int(r.material) == int(rule.material)): out.structures.after.materials.append(rule.duplicate(true))
		if not part.gear.is_empty():
			if out.gear.is_empty(): out.gear = {"before":part.gear.before,"after":part.gear.before.duplicate(true)}
			var made := Groups.Gear.planned(out.gear.after,Groups.Gear.found(out.gear.after,part.change.gone),part.change.arriving,Groups.Setup.extent_of(bench.applied))
			if made.has("error"): out.refusal = made.error
			else: out.gear.after = made.after
		if not part.lights.is_empty():
			if out.lights.is_empty(): out.lights = {"before":part.lights.before,"after":part.lights.before.duplicate(true)}
			var left: Array = part.lights.after.duplicate(true)
			for lamp: Dictionary in part.lights.before:
				if lamp in left: left.erase(lamp)
				else: out.lights.after.erase(lamp)
			out.lights.after.append_array(left)
	if not out.lights.is_empty(): out.lights.after = CyberLightFixtures.canonical(out.lights.after)
	for id: String in out.rear: out.rear[id] = ordered(out.rear[id].cells,out.rear[id].expected)
	return out


## Cells of several edits in the one order every owner takes them in: row by row.
static func ordered(cells: PackedInt32Array, expected: PackedInt32Array) -> Dictionary:
	var keys := PackedInt64Array()
	keys.resize(expected.size())
	for i: int in expected.size(): keys[i] = (cells[i*3+1]*65536+cells[i*3])*1048576+i
	keys.sort()
	var out := {"cells":PackedInt32Array(),"expected":PackedInt32Array()}
	out.cells.resize(cells.size())
	out.expected.resize(expected.size())
	for n: int in keys.size():
		var i := keys[n] & 1048575
		for k: int in 3: out.cells[n*3+k] = cells[i*3+k]
		out.expected[n] = expected[i]
	return out


# What turned `before` into `after`, done to another list of the same rows.
static func _folded(rows: Array, before: Array, after: Array) -> Array:
	var was := {}
	var now := {}
	for row: Dictionary in before: was[row.id] = row
	for row: Dictionary in after: now[row.id] = row
	var out := []
	for row: Dictionary in rows:
		if was.has(row.id) and not now.has(row.id): continue
		out.append(now[row.id].duplicate(true) if was.has(row.id) and now[row.id] != was[row.id] else row)
	for row: Dictionary in after: if not was.has(row.id): out.append(row.duplicate(true))
	return out


## A stroke that only changes what is there, remembered as that. `was`: the mark it takes the place of.
static func marking(bench: Control, plan: Dictionary, row: Dictionary, was: String, fence_now: Callable) -> RefCounted:
	var out: RefCounted = from_plan(bench,plan,fence_now)
	var before: Array = bench.applied.get(Groups.KEY,[]).duplicate(true)
	var after := before.duplicate(true)
	var old := Groups.find(after,was)
	row.parent = Marks.home(after,row)
	if old.is_empty():
		if after.size() >= Groups.MOST: return out
		after.append(row)
	else:
		var now := Marks.standing(row)
		var box := Groups.rect(row)
		Marks.hand_on(after,old,func(id: String, c: Vector2i, under: int) -> int:
			if not now.has(id) or not box.has_point(c): return under
			var v: int = now[id].laid[(c.y-box.position.y)*box.size.x+c.x-box.position.x]
			return under if v == Marks.NONE else v)
		row.merge({"id":old.id,"title":old.title},true)
		after[after.find(old)] = row
	Groups.canonical([row])
	out.pieces = {"before":before,"after":after}
	return out


## Remembering pieces differently: grouped, taken apart, renamed. Nothing is drawn.
static func remembering(bench: Control, name: String, after: Array) -> RefCounted:
	var out: RefCounted = load("res://scripts/worldsmith/transaction.gd").new()
	out.wb = bench
	out.token = Crypto.new().generate_random_bytes(12).hex_encode()
	out.label = name
	out.pieces = {"before":bench.applied.get(Groups.KEY,[]).duplicate(true),"after":after}
	return out


## An edit another panel has already made and its owner has accepted.
static func done(bench: Control, name: String, what: String, before: Variant, after: Variant) -> RefCounted:
	var out: RefCounted = load("res://scripts/worldsmith/transaction.gd").new()
	out.wb = bench
	out.token = Crypto.new().generate_random_bytes(12).hex_encode()
	out.label = name
	out.set(what,{"before":before.duplicate(true),"after":after.duplicate(true)})
	out.applied = true
	return out


## The authored record as PAINT has to weigh it: with this structure document in place.
func dress(setup: Dictionary, forward: bool) -> void:
	if not pieces.is_empty(): _remember(setup,forward)
	if not gear.is_empty(): _circuit(setup,forward)
	if structures.is_empty(): return
	var doc: Dictionary = structures.after if forward else structures.before
	if doc == Structures.fresh(): setup.erase("structures")
	else: setup.structures = doc.duplicate(true)


# What the saved scene has left for its layers once Play has its share.
func _room() -> int:
	var setup: Dictionary = wb.PaintContext.snapshot(wb)
	var source: Dictionary = wb.StrataDocument._source(setup,wb._generated_active,wb._material_baseline,false)
	return 0 if source.has("error") else wb.StrataDocument.MANIFEST_LIMIT-wb.StrataDocument.manifest_bytes(wb.strata._document.version,setup,source.metadata,{}).size()+2


func _remember(setup: Dictionary, forward: bool) -> void:
	var rows: Array = pieces.after if forward else pieces.before
	if rows.is_empty(): setup.erase(Groups.KEY)
	else: setup[Groups.KEY] = rows.duplicate(true)


func _circuit(setup: Dictionary, forward: bool) -> void:
	var config: Dictionary = gear.after if forward else gear.before
	if config.is_empty(): setup.erase("equipment")
	else: setup.equipment = config.duplicate(true)


func _stands(forward: bool) -> String:
	var side := "before" if forward else "after"
	if not pieces.is_empty() and wb.applied.get(Groups.KEY,[]) != pieces[side]: return "The map's pieces changed since. Undo that first."
	if not structures.is_empty() and wb.applied.get("structures",Structures.fresh()) != structures[side]: return "Ties changed since. Undo that first."
	if not gear.is_empty() and wb.applied.get("equipment",{}) != gear[side]: return "Liquid devices changed since. Undo that first."
	if not lights.is_empty() and wb.strata.placed_lights() != lights[side]: return "Lamps changed since. Undo that first."
	if not surfaces.is_empty() and wb.strata.surfaces() != surfaces[side]: return "Surface tuning changed since. Undo that first."
	return ""


## Everything but Play. "" when all of it stands; otherwise why, with nothing changed.
func apply(forward: bool) -> String:
	refused = ""
	_undo.clear()
	if not refusal.is_empty(): return _back(refusal)
	if check.is_valid():
		if check.call() != fence: return _back("The map changed after the preview. Look again and place it.")
		check = Callable()       # from here on the chronology vouches for it
	elif applied == forward: return _back("This edit is already %s." % ("in place" if forward else "undone"))
	_forward = forward
	var why := _stands(forward)
	if not why.is_empty(): return _back(why)
	if not rear.is_empty():
		var owner: RefCounted = wb.strata.layer_owner
		var receipt: Dictionary = owner.assembly_apply(rear,token,forward,_room())
		if not receipt.ok: return _back(receipt.error)
		_undo.append(func() -> bool: return owner.assembly_restore(receipt.held))
	if not structures.is_empty():
		why = wb.adopt_structures(structures.after if forward else structures.before)
		if not why.is_empty(): return _back(why)
		_undo.append(func() -> bool: return wb.adopt_structures(structures.before if forward else structures.after).is_empty())
	if not pieces.is_empty():
		why = Groups.problem(pieces.after if forward else pieces.before,Vector2i(wb.applied.extent[0],wb.applied.extent[1])) if not (pieces.after if forward else pieces.before).is_empty() else ""
		if not why.is_empty(): return _back(why)
		_remember(wb.applied,forward)
		_undo.append(func() -> bool:
			_remember(wb.applied,not forward)
			return true)
	if not gear.is_empty():
		why = wb.equipment.check(gear.after if forward else gear.before)
		if not why.is_empty(): return _back(why)
		_circuit(wb.applied,forward)
		_undo.append(func() -> bool:
			_circuit(wb.applied,not forward)
			return true)
	var patch := {}
	var old := {}
	for what: String in ["lights","surfaces"]:
		var part: Dictionary = get(what)
		if part.is_empty(): continue
		patch[what] = part.after if forward else part.before
		old[what] = part.before if forward else part.after
	if not patch.is_empty():
		if not wb.strata.set_scenery(patch): return _back(str(wb.strata.layer_owner.last_error))
		_undo.append(func() -> bool: return wb.strata.set_scenery(old))
	applied = forward
	return ""


func _back(why: String) -> String:
	refused = why
	if not revert(): refused += " Restore the start before saving."
	return refused


## Takes back what the last `apply` did. False when an owner could not be restored.
func revert() -> bool:
	var whole := true
	if not _undo.is_empty() and applied == _forward: applied = not _forward
	while not _undo.is_empty(): whole = _undo.pop_back().call() and whole
	return whole


## Play has answered for all of its cells: this is now the map.
func settle() -> void:
	_undo.clear()
	if not rear.is_empty(): wb.strata.publish_assembly(rear.keys())
	# The World is told only now: until Play has answered it may take no other command.
	if not gear.is_empty(): wb.equipment.adopted()
